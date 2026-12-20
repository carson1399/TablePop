import Foundation

@MainActor func testGoldRush() async {
  var profile = try! JSONDecoder().decode(AppSettings.self, from: Data(#"{"lanNickname":"脑洞玩家","language":"zh"}"#.utf8))
  profile.language = .english
  precondition(profile.localizedLANNickname == "VibeMaker")
  profile.saveLANProfile(name: "VibeMaker", previousName: "VibeMaker", avatar: .king)
  profile.language = .chinese
  precondition(profile.localizedLANNickname == "脑洞玩家")
  profile.saveLANProfile(name: "PartyFox", previousName: "脑洞玩家", avatar: .king)
  let restored = try! JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(profile))
  precondition(restored.localizedLANNickname == "PartyFox")
  for winch in [false, true] {
    for strength in [false, true] {
      let empty = GoldRushEngine.retractionSpeed(weight: nil, hasWinchBoost: winch, hasStrength: strength)
      for kind in [GoldRushItemKind.diamond, .rockSmall, .goldSmall, .goldLarge, .rockLarge] {
        let loaded = GoldRushEngine.retractionSpeed(weight: kind.weight, hasWinchBoost: winch, hasStrength: strength)
        precondition(loaded <= empty * 0.85)
      }
    }
  }
  let address = "http://room.test:8090"
  let e = GoldRushEngine()
  e.startHosting(hostName: "Host", avatar: .king, language: .chinese)
  defer { e.stopHosting(); FakeHTTP.route = nil }
  FakeHTTP.route = e.route
  let app = GoldRushLANClientController()
  let joined = await app.join(baseURL: address, playerName: "Guest", avatar: .lawyer, roomCode: e.roomCode)
  precondition(joined)
  await app.fetchStateOnce()
  let id = app.state!.playerId!
  let token = LANSeat.resume(address: address, code: e.roomCode, oneNight: false)!
  let encoder = JSONEncoder()
  func save(_ name: String) {
    let st = e.buildStateDTO(forPlayerID: id)
    try! encoder.encode(st).write(to: URL(fileURLWithPath: "gold-" + name + ".json"))
  }
  func post(_ dto: GoldRushActionDTO) -> Bool {
    let response = e.route(request: .init(method: "POST", path: "/api/action", query: [:],
                                         body: try! encoder.encode(dto)))
    return (try? JSONDecoder().decode([String: Bool].self, from: response.body))?["ok"] == true
  }
  func finish(_ earned: Int) {
    e.miners[0].score = earned
    e.timeLeft = 0.01
    e.advance(0.01)
    precondition(e.phase == (e.stage.cleared ? .shop : .result))
  }
  precondition(e.miners.count == 2 && e.stage.goal == 1300)
  save("lobby")
  let quota = TestHostStore()
  quota.reload()
  precondition(quota.freeLANMatchesRemainingToday == 2)
  quota.performLANStart({ e.startLANMatch() }) { preconditionFailure() }
  quota.performLANStart({ e.startLANMatch() }) { preconditionFailure() }
  quota.reload()
  precondition(quota.freeLANMatchesRemainingToday == 1)
  e.stopLocalGame()
  let st = e.buildStateDTO(forPlayerID: id)
  let drop = GoldRushActionDTO(token: token, action: "drop", attempt: st.attempt, cast: 0, angle: 0.1)
  precondition(st.readyIn == 2 && !post(drop))
  precondition(st.livesRemaining == 3 && st.difficulty == .easy && st.duration == 60)
  save("ready")
  e.advance(2)
  save("play")
  e.miners[1].angle = 0.14
  precondition(post(drop) && !post(drop) && e.miners[1].angle == 0.1)
  e.miners[0].angle = -0.1
  e.triggerDrop(playerID: e.miners[0].id, angle: 1.3)
  precondition(e.miners[0].angle == -0.1)
  // Both claws reach the same piece on the same tick. Only one can collect.
  for i in e.miners.indices {
    e.miners[i].anchorX = 500
    e.miners[i].angle = 0
    e.miners[i].hookLength = 200
  }
  e.items = (1...7).map { n in
    GoldRushItem(id: 100+n, kind: .diamond, x: n == 1 ? 500 : 100, y: 490,
                 radius: 19, value: 600, weight: 1)
  }
  e.advance(1/60)
  precondition(e.miners.compactMap(\.caughtItemID).count == 1)
  for _ in 0..<170 { e.advance(1/60) }
  precondition(e.stage.earned == 600 && !post(drop))
  app.leaveRoom()
  let resumed = await app.join(baseURL: address, playerName: "Other", avatar: .dj, roomCode: e.roomCode)
  precondition(resumed)
  await app.fetchStateOnce()
  precondition(app.state?.playerId == id && e.miners.count == 2 && e.miners[1].avatar == .lawyer)
  FakeHTTP.route = nil
  for _ in 0..<2 { await app.fetchStateOnce() }
  precondition(app.isDisconnected)
  FakeHTTP.route = e.route
  await app.fetchStateOnce()
  precondition(!app.isDisconnected && app.state?.stage.earned == 600)
  app.disconnect()
  finish(e.stage.goal + 150)
  save("pass")
  let host = e.hostPlayerID!
  func hostAdvance(_ revision: Int = 0) {
    let st = e.buildStateDTO(forPlayerID: host)
    e.applyAction("advance", playerID: host, attempt: st.attempt, cast: revision, angle: nil)
  }
  let offer = e.shop!.offers[0]
  let buy = GoldRushActionDTO(token: token, action: "buy:" + offer.id.rawValue, attempt: st.attempt, cast: 0, angle: nil)
  precondition(post(buy) && !post(buy))
  precondition(!post(.init(token: token, action: "advance", attempt: st.attempt, cast: 1, angle: nil)))
  let wallet = 1450 - offer.price
  let target = e.shop!.nextGoal
  precondition(target == 2400) // Surplus earnings carry forward without raising the target.
  precondition(e.shop!.balance == wallet)
  save("bought")
  let rejoin = await app.join(baseURL: address, playerName: "Guest", avatar: .king, roomCode: e.roomCode)
  precondition(rejoin)
  await app.fetchStateOnce()
  precondition(app.state?.shop?.balance == wallet && app.state?.playerId == id)
  app.disconnect()
  LANSeat.forget(token: token)
  hostAdvance()
  precondition(e.phase == .shop) // purchase raced with a host looking at old prices
  hostAdvance(1)
  e.advance(2)
  let initialStock = e.miners[0].dynamite
  precondition(!post(drop) && !post(buy) && e.stageNumber == 2 && e.stage.balance == wallet)
  precondition(e.stage.goal == target && e.buildStateDTO(forPlayerID: id).perks == [offer.id])
  e.miners[0].dynamite = 0
  finish(900)
  save("fail")
  precondition(!e.stage.cleared && e.livesRemaining == 2)
  hostAdvance()
  precondition(e.stage.balance == wallet && e.stageNumber == 2 && e.miners[0].dynamite == initialStock)
  for stage in 2...7 {
    precondition(e.stageNumber == stage && e.livesRemaining == 2)
    e.advance(2)
    finish(e.stage.goal - e.stage.balance)
    precondition(e.shop != nil && e.stage.cleared)
    precondition(!post(buy))
    hostAdvance()
  }
  for expectedLives in [1, 0] {
    e.advance(2)
    finish(0)
    precondition(e.livesRemaining == expectedLives && e.stageNumber == 8)
    if expectedLives == 0 { save("game-over") }
    let attempt = e.buildStateDTO(forPlayerID: host).attempt
    precondition(!post(.init(token: token, action: "advance", attempt: attempt, cast: 0, angle: nil)))
    if expectedLives > 0 {
      hostAdvance()
      continue
    }
    // A normal advance cannot bypass the host limit after the final life.
    hostAdvance()
    precondition(e.needsLANRestart && quota.freeLANMatchesRemainingToday == 1)
    func restart(_ pid: String, _ token: Int) {
      quota.performLANStart({ e.restartLANRun(playerID: pid, attempt: token) }) { preconditionFailure() }
    }
    let lastSeen = e.miners[1].lastSeen
    e.miners[1].lastSeen = 0
    restart(host, attempt)
    e.miners[1].lastSeen = lastSeen
    restart(host, attempt - 1)
    restart(id, attempt)
    precondition(e.needsLANRestart && quota.freeLANMatchesRemainingToday == 1)
    restart(host, attempt)
    quota.reload()
    precondition(!quota.canHostLANMatch && !e.needsLANRestart)
    var blocked = false
    quota.performLANStart({ preconditionFailure() }) { blocked = true }
    precondition(blocked)
    quota.isProUnlocked = true
    var resumed = false
    quota.performLANStart({ resumed = true; return true }) { preconditionFailure() }
    quota.isProUnlocked = false
    precondition(resumed && quota.lanHostMatchesUsedToday == 2)
    quota.simulateNewDay()
    precondition(quota.freeLANMatchesRemainingToday == 2)
    quota.performLANStart({ true }) { preconditionFailure() }
    precondition(quota.freeLANMatchesRemainingToday == 1)
    print("PASS LAN host quota: duplicate, offline, stale, guest, retry, restart, Pro, persistence and rollover")
  }
  precondition(e.stageNumber == 1 && e.stage.balance == 0 && e.livesRemaining == 3)
  e.returnToLobby()
  precondition(e.shop == nil && e.stageNumber == 1 && e.stage.balance == 0)
  for count in 2...3 {
    if count > 2 {
      let req = JoinRequestDTO(name: "<b>Guest</b>", token: nil, clientType: "web", avatar: .cleric)
      let resp = e.route(request: .init(method: "POST", path: "/api/join", query: [:], body: try! encoder.encode(req)))
      precondition(resp.status == 200)
    }
    precondition(e.miners.count == count)
    e.startLANMatch()
    precondition(e.difficulty == .easy && e.livesRemaining == 3 && e.timeLeft == 60)
    precondition(!e.items.contains { [.diamond, .diamondPig, .tnt].contains($0.kind) })
    e.advance(2)
    for _ in 0..<125 { e.advance(1/60) }
    precondition(e.miners.allSatisfy { abs($0.angle) <= GoldRushEngine.maxSwingAngle })
    precondition(e.items.allSatisfy { $0.y - $0.radius > GoldRushEngine.railY })
    let itemIDs = e.items.map(\.id)
    e.timeLeft = 15
    e.advance(0.01)
    precondition(e.items.map(\.id) == itemIDs && e.swingSpeed == st.swingSpeed)
    if count == 3 { save("three") }
    e.returnToLobby()
  }
  let fourth = JoinRequestDTO(name:"Full",token:nil,clientType:"web",avatar:.king)
  let response = e.route(request:.init(method:"POST",path:"/api/join",query:[:],body:try! encoder.encode(fourth)))
  precondition(response.status == 400 && e.miners.count == 3)
  e.miners[1].lastSeen -= 20
  e.startLANMatch()
  precondition(e.phase == .lobby)
  e.miners[1].lastSeen = Date().timeIntervalSince1970
  e.startLANMatch()
  e.advance(2)
  finish(e.stage.goal - 1)
  e.miners[1].lastSeen -= 20
  hostAdvance()
  precondition(e.stageNumber == 1 && e.miners.count == 2 && e.stage.earned == 0)
  let local = GoldRushEngine()
  for count in 1...2 {
    let players = [Player(name:"A",avatar:.king),Player(name:"B",avatar:.detective)]
    local.startLocal(players:Array(players.prefix(count)),course:.easy,lang:.chinese)
    local.stopLocalGame()
    let hero = local.hostPlayerID!
    func snapshot() -> GoldRushStateDTO { local.buildStateDTO(forPlayerID: hero) }
    let initial = snapshot()
    precondition(!initial.isLAN && initial.sharedScreen == (count==2))
    precondition(initial.stage.goal == 650 * count && initial.timeLeft == 60)
    precondition(initial.livesRemaining == (count == 1 ? 1 : 3) && initial.swingSpeed == st.swingSpeed)
    try! encoder.encode(initial).write(to: URL(fileURLWithPath: count==1 ? "gold-solo.json" : "gold-shared.json"))
    if count == 1 {
      let anchor = local.miners[0].anchorX
      local.miners[0].angle = 0
      local.miners[0].hookLength = 200
      local.miners[0].hookState = .extending
      local.items = [GoldRushItem(id: 501, kind: .tnt, x: anchor, y: GoldRushEngine.railY + 212,
                                  radius: 30, value: 0, weight: 1)]
      local.advance(1/60)
      precondition(!local.items[0].alive)
      let barrelBlast = local.effects.last(where: { $0.kind == "blast" })!

      local.items = [GoldRushItem(id: 502, kind: .rockLarge, x: anchor, y: GoldRushEngine.railY + 212,
                                  radius: 45, value: 20, weight: 5, grabbedBy: hero)]
      local.miners[0].caughtItemID = 502
      local.miners[0].dynamite = 1
      local.triggerDynamite(playerID: hero)
      precondition(!local.items[0].alive && local.miners[0].dynamite == 0)
      precondition(local.effects.last(where: { $0.kind == "blast" })!.id > barrelBlast.id)

      let dt = 1.0 / 60
      for load in [nil, GoldRushItemKind.diamond, .rockSmall] {
        local.miners[0].hookState = .retracting
        local.miners[0].hookLength = 400
        local.miners[0].boostLeft = 5
        if let load {
          local.items = [GoldRushItem(id: 503, kind: load, x: anchor, y: GoldRushEngine.railY + 400,
                                      radius: load.radius, value: load.value, weight: load.weight, grabbedBy: hero)]
          local.miners[0].caughtItemID = 503
        } else {
          local.items = []
          local.miners[0].caughtItemID = nil
        }
        let speed = snapshot().miners[0].retractSpeed!
        let emptySpeed = GoldRushEngine.emptyRetractSpeed
        precondition(load == nil ? speed == emptySpeed : speed < emptySpeed)
        local.advance(dt)
        precondition(abs(local.miners[0].hookLength - (400 - speed * dt)) < 0.001)
      }
      // Video-calibrated feel check: diamond ~210, small gold ~180, medium gold ~140, huge gold ~100 (~8.5s), small rock ~82, big rock ~64.
      let bigRockSpeed = GoldRushEngine.retractionSpeed(weight: GoldRushItemKind.rockLarge.weight, hasWinchBoost: false, hasStrength: false)
      let bigGoldSpeed = GoldRushEngine.retractionSpeed(weight: GoldRushItemKind.goldLarge.weight, hasWinchBoost: false, hasStrength: false)
      let mediumGoldSpeed = GoldRushEngine.retractionSpeed(weight: GoldRushItemKind.goldMedium.weight, hasWinchBoost: false, hasStrength: false)
      let smallRockSpeed = GoldRushEngine.retractionSpeed(weight: GoldRushItemKind.rockSmall.weight, hasWinchBoost: false, hasStrength: false)
      let smallGoldSpeed = GoldRushEngine.retractionSpeed(weight: GoldRushItemKind.goldSmall.weight, hasWinchBoost: false, hasStrength: false)
      let diamondSpeed = GoldRushEngine.retractionSpeed(weight: GoldRushItemKind.diamond.weight, hasWinchBoost: false, hasStrength: false)
      let bigRockWithStrength = GoldRushEngine.retractionSpeed(weight: GoldRushItemKind.rockLarge.weight, hasWinchBoost: false, hasStrength: true)
      precondition(bigRockSpeed < smallRockSpeed && smallRockSpeed < bigGoldSpeed && bigGoldSpeed < mediumGoldSpeed)
      precondition(mediumGoldSpeed < smallGoldSpeed && smallGoldSpeed < diamondSpeed)
      precondition(bigGoldSpeed >= 95 && bigGoldSpeed <= 105 && bigRockSpeed >= 60 && bigRockSpeed <= 70)
      precondition(diamondSpeed >= 195 && diamondSpeed <= 225)
      precondition(GoldRushEngine.emptyRetractSpeed >= 900)
      precondition(abs(bigRockWithStrength - bigRockSpeed * 2) < 0.1)
      // Authentic 2003 values, reference-proportioned huge $500 gold, big ? bag & $1 coin decoy.
      precondition(GoldRushItemKind.goldSmall.value == 50 && GoldRushItemKind.goldMedium.value == 100)
      precondition(GoldRushItemKind.goldLarge.value == 500 && GoldRushItemKind.goldLarge.radius == 108)
      precondition(GoldRushItemKind.mysteryBag.radius == 52 && GoldRushItemKind.mysteryBag.value == 100)
      precondition(GoldRushItemKind.coin.value == 1 && !GoldRushEngine.isValuable(.coin))
      precondition(GoldRushItemKind.mouse.value == 2 && !GoldRushEngine.isValuable(.mouse))
      precondition(GoldRushItemKind.pig.value == 2 && GoldRushItemKind.diamondPig.value == 602)
    }
    local.miners[0].score = local.stage.goal
    local.timeLeft = 0.01
    local.advance(0.01)
    precondition(local.phase == .shop)
    try! encoder.encode(snapshot()).write(to: URL(fileURLWithPath: "gold-store.json"))
    let stock = local.shop!.offers
    for item in stock {
      local.applyAction("buy:"+item.id.rawValue, playerID:hero, attempt:initial.attempt,cast:0,angle:nil)
    }
    let bought = local.shop!.offers.filter(\.bought)
    let remaining = local.shop!.balance
    precondition(remaining == local.stage.balance - bought.reduce(0) { $0 + $1.price })
    local.applyAction("advance",playerID:hero,attempt:initial.attempt,cast:bought.count,angle:nil)
    precondition(local.stageNumber == 2 && local.stage.balance == remaining)
    precondition(snapshot().perks == bought.map(\.id))
    if count == 1 {
      local.timeLeft = 0.01
      local.advance(0.01)
      precondition(local.phase == .result && local.livesRemaining == 0)
      local.applyAction("advance",playerID:hero,attempt:snapshot().attempt,cast:0,angle:nil)
      precondition(local.stageNumber == 1 && local.livesRemaining == 1 && local.stage.balance == 0)
    }
    local.stopLocalGame()
  }
  for count in 1...2 {
    let players = Array([Player(name:"A",avatar:.king), Player(name:"B",avatar:.detective)].prefix(count))
    let course = GoldRushEngine()
    course.startLocal(players: players, course: .classic, lang: .chinese)
    course.stopLocalGame()
    let opening = course.items
    course.startLocal(players: players, course: .classic, lang: .chinese)
    course.stopLocalGame()
    precondition(course.items == opening)

    var playedLayouts: [[GoldRushItem]] = []
    var prevGoal = 0
    var prevIncrement = 0
    var stage1Swing = 0.0
    var stage10Swing = 0.0
    var stage15Swing = 0.0
    var sawStrengthMissing = false
    for level in 1...25 {
      precondition(course.stage.number == level && course.phase == .playing)
      let board = course.items
      precondition(!playedLayouts.contains(board), "Repeated board on level \(level)")
      playedLayouts.append(board)
      if level == 1 {
        stage1Swing = course.swingSpeed
        precondition(course.miners.allSatisfy { $0.dynamite == 0 }, "Classic Stage 1 starts with 0 dynamite")
      }
      if level <= 20 {
        precondition(!board.contains { $0.kind == .ruby }, "Classic Stages 1–20 have no rubies (stage \(level))")
        let rockCount = board.filter { $0.kind == .rockSmall || $0.kind == .rockLarge }.count
        if level == 5 || level == 15 {
          let goldCount = board.filter { [.goldSmall, .goldMedium, .goldLarge].contains($0.kind) }.count
          precondition(rockCount == 0 && goldCount >= 18, "Stage \(level) is a Bonus Gold Pyramid (rocks=\(rockCount), gold=\(goldCount))")
        } else if level == 10 || level == 20 {
          let diamondCount = board.filter { $0.kind == .diamond }.count
          precondition(rockCount == 0 && diamondCount >= 7, "Stage \(level) is a Bonus Diamond Sea (rocks=\(rockCount), diamonds=\(diamondCount))")
        } else if level == 12 {
          let bagCount = board.filter { $0.kind == .mysteryBag }.count
          precondition(bagCount == 9, "Stage 12 is the 9 Mystery Bags V-Funnel (bags=\(bagCount))")
        } else {
          precondition(rockCount >= 4, "Classic Stage \(level) should have at least 4 rocks (found \(rockCount))")
        }
        if level == 1 {
          precondition(!board.contains { $0.kind == .diamond }, "Classic Stage 1 should have zero diamonds")
        }
      }
      if level == 10 { stage10Swing = course.swingSpeed }
      if level == 15 { stage15Swing = course.swingSpeed }
      let goal = course.stage.goal
      let increment = goal - prevGoal
      if level >= 3 {
        precondition(increment > prevIncrement, "Quota increment must keep rising on level \(level)")
      }
      if level >= 21 {
        let boardValue = board.reduce(0) { $0 + $1.value }
        precondition(boardValue >= Int(Double(increment) * 1.45), "Stage \(level) board value \(boardValue) too tight for quota \(increment)")
        let hazards = board.filter { [.rockSmall, .rockLarge, .tnt, .pig, .mouse].contains($0.kind) }.count
        precondition(hazards >= 3, "Stage \(level) should escalate obstacle density")
      }
      prevGoal = goal
      prevIncrement = increment
      for (index, piece) in board.enumerated() {
        precondition(piece.x - piece.radius > 24 && piece.x + piece.radius < GoldRushEngine.worldWidth - 24)
        precondition(piece.y - piece.radius > GoldRushEngine.railY && piece.y + piece.radius < GoldRushEngine.worldHeight - 24)
        if count == 2 && (piece.x - piece.radius < 230 || piece.x + piece.radius > 770) {
          precondition(piece.y - piece.radius >= 475, "Piece under a shared-screen control on level \(level)")
        }
        for other in board.prefix(index) {
          precondition(hypot(piece.x - other.x, piece.y - other.y) > piece.radius + other.radius)
        }
      }
      if level == 8 {
        let moving = board.filter { $0.kind == .diamondPig || $0.kind == .pig || $0.kind == .mouse }
        precondition(moving.count >= 6 && moving.contains { $0.kind == .mouse } && Set(moving.map(\.y)).count == 3)
        course.advance(1/60)
        for piece in moving {
          let updated = course.items.first { $0.id == piece.id }!
          precondition(updated.x != piece.x && piece.patrol!.contains(updated.x) && updated.y == piece.y)
        }
      }
      if level == 11 {
        let barrels = board.filter { $0.kind == .tnt }
        precondition(barrels.count == 2)
        precondition(hypot(barrels[0].x - barrels[1].x, barrels[0].y - barrels[1].y) < GoldRushEngine.tntBlastRadius)
        let barrel = barrels[0]
        course.miners[0].anchorX = barrel.x
        course.miners[0].angle = 0
        course.triggerDrop(playerID: course.miners[0].id)
        course.miners[0].hookLength = barrel.y - GoldRushEngine.railY - 20
        course.advance(1/60)
        precondition(course.items.filter { $0.kind == .tnt }.allSatisfy { !$0.alive })
      }
      if level == 1 && count == 1 {
        // Clearing every valuable item with plenty of time left must finish into the shop immediately.
        let probe = GoldRushEngine()
        probe.startLocal(players: players, course: .classic, lang: .chinese)
        probe.stopLocalGame()
        for i in probe.items.indices where GoldRushEngine.isValuable(probe.items[i].kind) {
          probe.items[i].alive = false
        }
        probe.miners[0].score = probe.stage.goal
        probe.timeLeft = 42
        probe.advance(1/60)
        precondition(probe.phase == .shop && probe.timeLeft > 40, "Clearing all valuables should advance immediately without waiting")
      }
      course.miners[0].score = goal - course.stage.balance
      course.timeLeft = 0.01
      course.advance(0.01)
      precondition(course.phase == .shop && course.shop?.balance == goal)
      if let offers = course.shop?.offers {
        precondition(!offers.isEmpty && offers.count <= 5)
        if !offers.contains(where: { $0.id == .strength }) { sawStrengthMissing = true }
      }
      let host = course.hostPlayerID!
      course.applyAction("advance", playerID: host,
                         attempt: course.buildStateDTO(forPlayerID: host).attempt, cast: 0, angle: nil)
      course.stopLocalGame()
    }
    precondition(stage15Swing > stage10Swing && stage10Swing > stage1Swing)
    precondition(sawStrengthMissing, "Classic shop should not guarantee Strength Drink on every stage")
  }
  print("PASS Gold Rush solo, shared, 2–3 LAN, 4th blocked, 7 stages, shared store, stale purchases, reconnect, shared lives, restart")
  print("PASS Gold Rush fixed opening boards, mine bounds, co-op lanes, TNT chain spacing, and 22-stage escalating progression")
}
