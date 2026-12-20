import Foundation

enum GameDeviceMode { case singlePhone, multiPhoneLAN }
extension LANPartyServer.HTTPResponse {
  static func detectiveArt() -> Self { .png(Data()) }
  static func playerAvatar(_ avatar: PlayerAvatar) -> Self { .png(Data(avatar.assetName.utf8)) }
}
struct SoundHapticsManager {
  func oneNightResult(townWon: Bool) {}

  static let shared = Self()
  enum RoundFeedback { case success, miss, setback }
  func roundResult(_ g: GameType, feedback: RoundFeedback = .success) {}
  func tap() {}
  func tick() {}
  func success() {}
  func timeUp(for game: GameType? = nil) {}
}

final class FakeHTTP: URLProtocol, @unchecked Sendable {
  @MainActor static var route: ((LANPartyServer.HTTPRequest) -> LANPartyServer.HTTPResponse)?
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for req: URLRequest) -> URLRequest { req }
  override func startLoading() {
    Task { @MainActor in
      guard let fn = FakeHTTP.route else {
        client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
        return
      }
      let url = request.url!
      let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
      var body = request.httpBody ?? Data()
      if let stream = request.httpBodyStream {
        stream.open()
        var buf = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
          let n = stream.read(&buf, maxLength: buf.count)
          if n <= 0 { break }
          body.append(contentsOf: buf.prefix(n))
        }
        stream.close()
      }
      let r = fn(
        .init(
          method: request.httpMethod!, path: url.path,
          query: Dictionary(uniqueKeysWithValues: q.map { ($0.name, $0.value ?? "") }), body: body))
      let res = HTTPURLResponse(
        url: url, statusCode: r.status, httpVersion: nil, headerFields: nil)!
      client?.urlProtocol(self, didReceive: res, cacheStoragePolicy: .notAllowed)
      client?.urlProtocol(self, didLoad: r.body)
      client?.urlProtocolDidFinishLoading(self)
    }
  }
  override func stopLoading() {}
}
@MainActor func testConnectionsAndVoting() async {
  let address = "http://room.test:8088"
  let blocked: [GameType] = [.truthOrDare, .fiveSecondChallenge, .clueLimit, .soundOff]
  precondition(GameType.lanGames.count == 11 && GameType.acceptsRoom("onenight"))
  for game in blocked {
    let e = UniversalLANEngine()
    e.startHosting(
      hostName: "Host", avatar: .king, language: .chinese, initialGame: game, initialPackID: nil,
      canPlayPack: { _ in true })
    precondition(!GameType.acceptsRoom(game.rawValue) && e.hostPlayer == nil && !e.canStartMatch)
  }
  print("PASS LAN filters")
  fflush(stdout)
  for g in GameType.lanGames {
    let e = UniversalLANEngine()
    e.startHosting(
      hostName: "Host", avatar: .king, language: .chinese, initialGame: g, initialPackID: nil,
      canPlayPack: { _ in true })
    FakeHTTP.route = e.route
    let a = UniversalLANClientController()
    let ok = await a.join(
      baseURL: address, playerName: "Test", avatar: .painter, roomCode: e.roomCode)
    precondition(ok, a.errorMessage ?? "Join")
    e.debugSeatFakePlayers(["Bob"])
    let id = a.state!.playerId!
    let token = a.token
    e.players[1].lastSeen -= 10
    precondition(!e.canStartMatch)
    _ = await a.fetchStateOnce()
    precondition(e.canStartMatch)
    e.startMatch()
    _ = await a.fetchStateOnce()
    if g == .imposter || g == .mostLikelyTo {
      await a.submit(action: "vote", targetId: e.hostPlayerID, partyTurnID: a.state!.standardTurnID)
      precondition(a.state!.mySubmitted && a.state!.mySelectionText == "Host")
    }
    let st = a.state!
    FakeHTTP.route = nil
    for _ in 0..<3 { _ = await a.fetchStateOnce() }
    precondition(a.isDisconnected)
    FakeHTTP.route = e.route
    await a.reconnect()
    precondition(
      !a.isDisconnected && a.state!.playerId == id && a.token == token
        && a.state!.privateTitle == st.privateTitle)
    a.leaveRoom()
    precondition(
      LANSeat.resume(address: address, code: "0000", oneNight: false) == nil
        && LANSeat.resume(address: address, code: e.roomCode, oneNight: true) == nil)
    let b = UniversalLANClientController()
    let joined = await b.join(
      baseURL: address, playerName: "Other", avatar: .king, roomCode: e.roomCode)
    precondition(
      joined && b.token == token && e.players.count == 3 && b.state?.mySubmitted == st.mySubmitted
        && b.state?.playerId == id && b.state?.playerName == "Test"
        && b.state?.partyRound == st.partyRound)
    let stranger = UniversalLANClientController()
    let accepted = await stranger.join(
      baseURL: address, playerName: "Other", avatar: .king, roomCode: "0000")
    precondition(!accepted && e.players.count == 3)
    b.disconnect()
    LANSeat.forget(token: token)
    print("PASS disconnect + rejoin", g)
    fflush(stdout)
  }
  let night = OneNightLANEngine()
  night.startHosting(hostName: "Host", avatar: .king, language: .chinese)
  FakeHTTP.route = night.route
  let c = OneNightLANClientController()
  let ok = await c.join(
    baseURL: address, playerName: "Test", avatar: .painter, roomCode: night.roomCode)
  precondition(ok)
  night.debugSeatFakePlayers(["Bob"])
  night.startGame()
  _ = await c.fetchStateOnce()
  let role = c.state!.myInitialRole!.id
  let token = c.token
  let action = role == "cleric" ? "peek_player" : "skip"
  await c.submitNightAction(
    actionType: action, targetIds: [night.hostPlayerID!], centerIndices: [0])
  precondition(c.state!.nightSubmitted)
  FakeHTTP.route = nil
  for _ in 0..<3 { _ = await c.fetchStateOnce() }
  precondition(c.isDisconnected)
  FakeHTTP.route = night.route
  await c.reconnect()
  precondition(!c.isDisconnected && c.state?.myInitialRole?.id == role && c.state!.nightSubmitted)
  c.leaveRoom()
  let d = OneNightLANClientController()
  let again = await d.join(
    baseURL: address, playerName: "Test", avatar: .king, roomCode: night.roomCode)
  precondition(
    again && d.token == token && d.state!.nightSubmitted && d.state!.myInitialRole!.id == role
      && night.players.count == 3)
  d.disconnect()
  LANSeat.forget(token: token)
  print("PASS disconnect + rejoin One Night")
  fflush(stdout)
  FakeHTTP.route = nil
  for n in [3, 5, 6, 12] {
    for iteration in 0..<15 {
      let e = UniversalLANEngine()
      e.startHosting(
        hostName: "Host", avatar: .king, language: .chinese, initialGame: .imposter,
        initialPackID: nil, canPlayPack: { _ in true })
      e.debugSeatFakePlayers((1..<n).map { "P\($0)" })
      e.allowImposterGuess = iteration % 4 != 0
      e.imposterCount = iteration.isMultiple(of: 2) ? 1 : 2
      e.startMatch()
      @MainActor func view(_ i: Int) -> UniversalClientStateDTO {
        i == 0 ? e.buildClientStateForHost() : e.buildClientState(forToken: "faketoken\(i-1)")
      }
      let color = view(0).cardHex!
      precondition(PlayerAvatar.allCases.contains { $0.cardHex == color })
      precondition(Set(e.players.map(\.avatar)).count == n)
      for i in 0..<n {
        let st = view(i)
        precondition(st.cardHex == color && st.secretWord == nil && st.ballotHistory == nil)
        precondition(st.isBallot && st.ballotCandidates.count == n - 1)
        precondition(!st.ballotCandidates.contains { $0.id == st.playerId })
        precondition(st.players.first { $0.id == st.playerId }?.avatar == e.players[i].avatar)
      }
      let bad = (0..<n).filter { view($0).privateBadgeEvil }
      let good = (0..<n).filter { !bad.contains($0) }
      precondition(bad.count == (n >= 6 && e.imposterCount == 2 ? 2 : 1))
      let original = view(good[0]).privateTitle!
      @MainActor @discardableResult func vote(_ i: Int, _ j: Int, _ key: String? = nil) -> String? {
        e.submitAction(
          playerID: e.players[i].id,
          dto: .init(
            token: "", action: "vote", targetId: e.players[j].id, choiceIndex: nil,
            numberValue: nil, orderIndices: nil, textValue: nil,
            partyTurnID: key ?? view(i).standardTurnID))
      }
      precondition(vote(0, 0) != nil)
      for (step, target) in bad.enumerated() {
        let before = view(0).standardTurnID!
        for i in 0..<n where !view(i).isSpectating {
          let choice = i == target ? good[0] : target
          precondition(vote(i, choice) == nil)
          if view(i).standardTurnID == before {
            precondition(view(i).mySelectionText == e.players[choice].name)
            precondition(e.buildPublicClientState().mySelectionText == nil)
            precondition(view(i).cardHex == color)
          }
        }
        if step + 1 < bad.count {
          precondition(e.phase == .active && e.players.allSatisfy { $0.score == 0 })
          precondition(view(target).cardHex == color && view(target).mySelectionText == nil)
          precondition(view(target).isSpectating && view(good[0]).privateTitle == original)
          precondition(view(target).ballotCandidates.isEmpty)
          precondition(view(good[0]).ballotCandidates.count == n - 2)
          precondition(view(0).eligiblePlayers.count == n - 1 && view(0).standardTurnID != before)
          precondition(vote(target, good[0]) != nil && vote(good[0], target) != nil)
          vote(good[0], bad.last!, before)
          precondition(!view(good[0]).mySubmitted)
          try! JSONEncoder().encode(view(target)).write(
            to: URL(fileURLWithPath: "states/spectator.json"))
          try! JSONEncoder().encode(view(good[0])).write(
            to: URL(fileURLWithPath: "states/stillPlaying.json"))
        }
      }
      let steal = iteration % 4 == 1
      if e.allowImposterGuess {
        let last = bad.last!
        let v = view(last)
        precondition(v.interactionMode == "final_guess" && v.spotlightPlayerId == v.playerId && !v.mySubmitted)
        for i in 0..<n {
          precondition(view(i).privateTitle == nil && view(i).secretWord == nil && !view(i).isBallot)
        }
        for i in [last,good[0]] {
          let label = i == last ? "guesser" : "observer"
          try! JSONEncoder().encode(view(i)).write(to:URL(fileURLWithPath:"states/final_\(label).json"))
        }
        @MainActor func guess(_ i:Int,_ action:String,_ text:String, _ key:String? = nil) -> String? {
          e.submitAction(playerID:e.players[i].id,dto:.init(token:"",action:action,targetId:nil,choiceIndex:nil,
            numberValue:nil,orderIndices:nil,textValue:text,partyTurnID:key ?? v.standardTurnID))
        }
        precondition(guess(good[0],"final_guess",original) != nil && guess(last,"final_guess"," ") != nil)
        precondition(guess(last,"final_guess",original,"old") == nil && e.phase == .active)
        precondition(guess(last, iteration % 4 == 2 ? "pass_guess":"final_guess",steal ? original : "xyz-not-a-word") == nil)
        precondition(guess(last,"final_guess",original) != nil)
      }
      precondition(
        e.phase == .reveal && e.revealPositive == !steal && good.allSatisfy { e.players[$0].score == (steal ? 0 : 1) }
          && bad.allSatisfy { e.players[$0].score == (steal ? 2 : 0) })
      precondition(view(0).secretWord == original && view(0).ballotHistory?.count == bad.count - 1)
      e.nextRoundOrSummary()
      precondition(view(0).cardHex != color && view(0).secretWord == nil)
      precondition(
        view(0).eligiblePlayers.count == n && view(0).roundIndex == 2 && !view(0).mySubmitted)
    }
    print("PASS imposter ballots", n)
  }
}
@MainActor func testRotation() {
  for n in 3...12 {
    let e = UniversalLANEngine()
    e.startHosting(
      hostName: "Host", avatar: .king, language: .chinese, initialGame: .roomSync,
      initialPackID: nil, canPlayPack: { _ in true })
    e.debugSeatFakePlayers((1..<n).map { "P\($0)" })
    e.totalRounds = 3
    e.startMatch()
    let local = LocalExpansion()
    local.mode = .roomSync
    local.packID = e.buildClientStateForHost().packId
    let team = (1...n).map { Player(name:"P\($0)", avatar:.king) }
    local.store.players = team
    local.roundsPerPlayer = 3
    local.startMatch()
    let ballots = [Array(repeating: 0, count:n), (0..<n).map { $0%3 }, (0..<n).map { $0%2 }]
    for picks in ballots {
      let v = e.buildClientStateForHost()
      let card = ExpansionQuestionBank.cards(in:v.packId).first { $0.prompt.text(.chinese) == v.publicPrompt }!
      precondition(v.choices.map(\.label) == card.options.map { $0.text(.chinese) } && v.partyRound == nil)
      local.deck[local.turn] = card
      for i in picks.indices {
        local.reveal()
        local.submitGroupAnswer(picks[i])
        let d = UniversalSubmitDTO(token:"",action:"choice",targetId:nil,choiceIndex:picks[i],numberValue:nil,
                                   orderIndices:nil,textValue:nil,partyTurnID:v.standardTurnID)
        precondition(e.submitAction(playerID:e.players[i].id,dto:d) == nil)
        if i+1 < n {
          let publicView = e.buildPublicClientState()
          precondition(publicView.choices.allSatisfy { $0.count == nil && !$0.isCorrect })
          precondition(publicView.mySelectionText == nil && e.phase == .active)
        }
      }
      precondition(e.phase == .reveal && e.players.map(\.score) == team.map { local.scores[$0.id,default:0] })
      e.nextRoundOrSummary()
      local.advance()
    }
    precondition(e.phase == .summary)
  }
  print("PASS roomSync local vs LAN 3…12, identical cards, group ties, private votes")
  for skip in [false, true] {
    let e = OneNightLANEngine()
    e.startHosting(hostName: "Host", avatar: .king, language: .chinese)
    e.debugSeatFakePlayers(["A", "B"])
    e.startGame()
    precondition(e.rolesDeck.count == 6 && e.centerInitialRoles.count == 3)
    for (i, role) in [OneNightRole.demon, .cleric, .dj].enumerated() {
      e.players[i].initialRole = role
      e.players[i].finalRole = role
    }
    e.centerInitialRoles = [.detective, .magician, .demon]
    e.centerFinalRoles = e.centerInitialRoles
    let id = e.players[0].id
    precondition(e.submitNightAction(playerID: id, actionType: "demon_peek", targetIds: [], centerIndices: [0,1]) != nil)
    precondition(e.submitNightAction(playerID: id, actionType: skip ? "skip" : "demon_peek", targetIds: [], centerIndices: skip ? [] : [0]) == nil)
    let clue = e.players[0].nightNote
    precondition(clue.contains("窃贼") == !skip)
    _ = e.submitNightAction(playerID: id, actionType: "demon_peek", targetIds: [], centerIndices: [1])
    precondition(e.players[0].nightNote == clue)
    precondition(e.submitNightAction(playerID: e.players[1].id, actionType: "skip", targetIds: [], centerIndices: []) == nil)
    e.forceStartDay()
    precondition(e.phase == .discuss && e.centerFinalRoles == e.centerInitialRoles)
  }
  do {
    let e = OneNightLANEngine()
    e.startHosting(hostName: "Host", avatar: .king, language: .chinese)
    e.debugSeatFakePlayers(["A", "B", "C"])
    e.startGame()
    for (i, role) in [OneNightRole.king, .demon, .demon, .dj].enumerated() {
      e.players[i].initialRole = role
      e.players[i].finalRole = role
    }
    e.centerInitialRoles = [.detective, .magician, .cleric]
    e.centerFinalRoles = e.centerInitialRoles
    e.forceStartDay()
    precondition(e.phase == .discuss && e.centerFinalRoles.contains(.king) && e.players[0].finalRole != .king)
  }
  print("PASS One Night · lone peek, center Robber, skip, forced blind swap")
  for n in 3...10 {
    for k in 0..<10 {
      let e = OneNightLANEngine()
      e.startHosting(hostName: "Host", avatar: .king, language: .chinese)
      e.debugSeatFakePlayers((1..<n).map { "P\($0)" })
      e.startGame()
      for i in e.players.indices {
        let role = e.players[i].initialRole!
        let action =
          role == .demon ? "demon_peek" : role == .cleric
          ? "peek_center" : role == .magician ? "swap" : role == .detective ? "steal" : "confirm"
        let err = e.submitNightAction(
          playerID: e.players[i].id, actionType: action,
          targetIds: [e.players[(i + 1) % n].id, e.players[(i + 2) % n].id], centerIndices: role == .cleric ? [0, 1] : [0])
        precondition(err == nil)
      }
      precondition(e.phase == .discuss)
      let deck = (e.players.compactMap(\.finalRole) + e.centerFinalRoles).map(\.rawValue).sorted()
      precondition(deck == e.rolesDeck.map(\.rawValue).sorted())
      for i in e.players.indices {
        let j = k % 2 == 0 ? (i + 1) % n : i == 0 ? 1 : 0
        e.submitVote(playerID: e.players[i].id, targetID: e.players[j].id)
      }
      let evil = e.players.filter { $0.finalRole == .demon }
      precondition(
        e.phase == .result
          && e.townWon == (k % 2 == 0 ? evil.isEmpty : e.players[0].finalRole == .demon))
      precondition(e.eliminatedIDs.count == (k % 2 == 0 ? 0 : 1))
    }
  }
  print("PASS One Night 3…10, swaps, split + majority, final roles")
}

@main struct Test {
  @MainActor static func main() async {
    checkBank()
    #if !LAN_ONLY
    checkSolo()
    #endif
    checkFullMatches()
    #if !LAN_ONLY
    await testGoldRush()
    #endif
    testRotation()
    await testConnectionsAndVoting()
    try! await checkHTTP()
    for night in [false, true] {
      let u = UniversalLANEngine()
      u.startHosting(
        hostName: "Host", avatar: .detective, language: .chinese, initialGame: .imposter,
        initialPackID: nil, canPlayPack: { _ in true })
      let o = OneNightLANEngine()
      o.startHosting(hostName: "Host", avatar: .detective, language: .chinese)
      @MainActor func call(_ path: String, _ data: JoinRequestDTO? = nil)
        -> LANPartyServer.HTTPResponse
      {
        let req = LANPartyServer.HTTPRequest(
          method: data == nil ? "GET" : "POST", path: path, query: [:],
          body: try! JSONEncoder().encode(data))
        return night ? o.route(request: req) : u.route(request: req)
      }
      let prefix = "" + (night ? "night" : "universal")
      try! call("/").body.write(to: URL(fileURLWithPath: prefix + ".html"))
      try! call("/api/state").body.write(to: URL(fileURLWithPath: prefix + "lobby.json"))
      let guest = try! JSONDecoder().decode(
        JoinResponseDTO.self,
        from: call(
          "/api/join", .init(name: "Host", token: nil, clientType: "web", avatar: .painter)
        ).body)
      let app = try! JSONDecoder().decode(
        JoinResponseDTO.self,
        from: call("/api/join", .init(name: "App", token: nil, clientType: "app", avatar: .lawyer))
          .body)
      precondition(guest.name == "Host 2" && app.name == "App")
      let edit = JoinRequestDTO(name: "New", token: guest.token, clientType: "web", avatar: .angel)
      precondition(call("/api/profile", edit).status == 200)
      precondition(
        call(
          "/api/profile", .init(name: "New", token: app.token, clientType: "app", avatar: .skater)
        ).status == 400)
      precondition(
        call("/api/profile", .init(name: "Foo", token: "bad", clientType: "web", avatar: .skater))
          .status == 400)
      precondition(
        call(
          "/api/profile", .init(name: "App", token: app.token, clientType: "app", avatar: .skater)
        ).status == 200)
      precondition(call("/api/join", edit).status == 200)
      if night {
        let v = o.buildClientState(forToken: app.token)
        precondition(
          v.players.map { $0.avatar } == [.detective, .angel, .skater] && v.players[1].name == "New"
        )
        o.startGame()
      } else {
        let v = u.buildClientState(forToken: app.token)
        precondition(
          v.players.map { $0.avatar } == [.detective, .angel, .skater] && v.players[1].name == "New"
        )
        u.startMatch()
        for state in [u.buildClientStateForHost(), u.buildClientState(forToken: app.token),
                      u.buildClientState(forToken: guest.token)] {
          precondition(state.players.map(\.avatar) == [.detective, .angel, .skater])
        }
      }
      precondition(call("/api/profile", edit).status == 400)
      print("PROFILE PASS", night)
    }

    func dumpState<T: Encodable>(_ st: T, _ file: String) {
      try! JSONEncoder().encode(st).write(to: URL(fileURLWithPath: "states/" + file + ".json"))
    }
    for lang in AppLanguage.allCases {
      for g in UniversalLANEngine.supportedGames {
        let packs = QuestionBank.packs(for: g)
        for pack in packs where pack.count > 0 {
          let match = UniversalLANEngine()
          match.startHosting(
            hostName: "Host", avatar: .king, language: lang, initialGame: g, initialPackID: pack.id,
            canPlayPack: { _ in true })
          match.debugSeatFakePlayers(["Guest", "Player 3"])
          match.startMatch()
          let s = match.buildClientStateForHost()
          precondition(s.packId == pack.id && s.phase != "lobby", pack.id)
          precondition(!s.publicPrompt.isEmpty)
        }
        print("Packs", g, packs.filter { $0.count > 0 }.count)
        fflush(stdout)
        let e = UniversalLANEngine()
        e.startHosting(
          hostName: "Host", avatar: .king, language: lang, initialGame: g, initialPackID: nil,
          canPlayPack: { _ in true })
        e.debugSeatFakePlayers(["Amy", "Bob"])
        e.startMatch()
        let idxs = Array(e.players.indices)
        @MainActor func view(_ i: Int) -> UniversalClientStateDTO {
          i == 0 ? e.buildClientStateForHost() : e.buildClientState(forToken: "faketoken\(i-1)")
        }
        @MainActor @discardableResult func send(
          _ i: Int, _ a: String, _ text: String? = nil, _ n: Int = 1, _ key: String? = nil
        ) -> String? {
          let st = view(i)
          var d = UniversalSubmitDTO(
            token: "", action: a, targetId: e.players[(i + 1) % 3].id, choiceIndex: n,
            numberValue: 40, orderIndices: [0, 1, 2], textValue: text)
          d.partyTurnID = key ?? st.standardTurnID ?? st.drawTurnID ?? st.partyRound?.id
          if a == "relay_drawing" {
            d.drawing = [
              LANDrawStroke(id: "test", colorHex: "#1E1630", points: [[0.1, 0.2], [0.5, 0.7]])
            ]
          }
          return e.submitAction(playerID: e.players[i].id, dto: d)
        }
        let st = view(0)
        @MainActor func snap(_ id: String) {
          for i in idxs { dumpState(view(i), "\(g.rawValue)_\(lang)_\(id)_\(i)") }
        }
        snap("start")
        precondition(
          st.playerId != nil && view(1).playerId != nil && st.gameId == g.rawValue
            && st.phase != "lobby", g.rawValue)
        switch g {
        case .imposter:
          let states = idxs.map { view($0) }
          precondition(
            e.buildPublicClientState().privateTitle == nil
              && states.allSatisfy { $0.privateTitle != nil })
          precondition(
            states.filter { $0.privateBadgeEvil }.count == 1
              && Set(states.compactMap { $0.privateTitle }).count == 2)
          precondition(
            states.filter { !$0.privateBadgeEvil }.allSatisfy {
              $0.privateTitle == states.first(where: { !$0.privateBadgeEvil })?.privateTitle
            })
          fallthrough
        case .mostLikelyTo:
          if g == .mostLikelyTo { precondition(st.ballotCandidates.count == idxs.count) }
          precondition(send(0, "vote") == nil)
          precondition(view(0).mySubmitted && view(0).ballotCandidates.isEmpty)
          let locked = view(0).mySelectionText
          precondition(locked != nil && idxs.dropFirst().allSatisfy { view($0).mySelectionText == nil })
          precondition(e.buildPublicClientState().mySelectionText == nil)
          precondition(send(0, "vote") == nil && view(0).mySelectionText == locked)
          snap("voted")
          for i in idxs.dropFirst() { precondition(send(i, "vote") == nil) }
          if g == .imposter {
            precondition(e.phase == .active && view(0).standardTurnID != st.standardTurnID)
            precondition(view(0).cardHex == st.cardHex && view(0).mySelectionText == nil)
            snap("tie")
            for i in idxs { precondition(send(i, "vote") == nil) }
            precondition(!e.revealPositive)
          }
          precondition(view(idxs.last!).mySelectionText != nil && view(0).phase == "reveal")
          precondition(e.buildPublicClientState().mySelectionText == nil)
        case .flashMemory:
          precondition(!st.studyItems.isEmpty && st.choices.isEmpty)
          e.handleTimerExpired()
          snap("quiz")
          precondition(view(0).studyItems.count == 3 && !view(0).choices.isEmpty)
          fallthrough
        case .wouldYouRather, .neverHaveIEver, .factDash, .roomSync:
          for i in idxs { precondition(send(i, "choice") == nil) }
        case .closestCall: for i in idxs { precondition(send(i, "number") == nil) }
        case .orderUp: for i in idxs { precondition(send(i, "order") == nil) }
        case .sketchRelay:
          let relaySteps = max(3, idxs.count)
          for step in 0..<relaySteps {
            let action = step.isMultiple(of: 2) ? "relay_drawing" : "relay_caption"
            for i in idxs { precondition(send(i, action, "Sun") == nil) }
          }
        case .drawAndGuess:
          precondition(st.canDraw && !view(1).canDraw && view(1).privateTitle == nil)
          e.secondsLeft = 37
          precondition(send(1, "guess", st.privateTitle) == nil)
          let next = view(0)
          precondition(next.canDraw && next.secondsLeft == 37 && next.drawTurnID != st.drawTurnID)
          precondition(send(2, "guess", next.privateTitle, 1, st.drawTurnID) == nil)
          precondition(view(0).drawTurnID == next.drawTurnID)
          precondition(send(0, "skip") == nil && view(0).canDraw && view(0).secondsLeft == 37)
          let live = view(0)
          precondition(view(1).canGuess && !view(2).canGuess)
          precondition(send(2, "guess", live.privateTitle) == nil && view(0).drawTurnID == live.drawTurnID)
          precondition(send(1, "guess", live.privateTitle) == nil)
          precondition(e.phase == .active && view(0).canDraw)
          e.handleTimerExpired()
        default: fatalError()
        }
        precondition(e.phase == .reveal || e.phase == .summary, g.rawValue)
        let result = view(0)
        switch g {
        case .imposter:
          precondition(result.players.allSatisfy { $0.score == ($0.isHighlighted ? 2 : 0) })
        case .mostLikelyTo:
          precondition(result.players.allSatisfy { $0.votesReceived == 1 && $0.score == 1 })
        case .wouldYouRather:
          precondition(result.choices.compactMap(\.count) == [0, 3])
        case .neverHaveIEver:
          precondition(result.players.allSatisfy { $0.fingers == 4 })
        case .flashMemory, .factDash:
          let correct = result.choices.filter(\.isCorrect)
          precondition(correct.count == 1)
          if g == .flashMemory {
            precondition(st.studyItems.contains(correct[0].label))
          }
          precondition(result.players.allSatisfy { $0.score == (correct[0].id == 1 ? 1 : 0) })
        case .closestCall:
          let target = ExpansionQuestionBank.cards(in: st.packId).first {
            $0.prompt.text(lang) == st.publicPrompt
          }!.target!
          precondition(result.players.allSatisfy { $0.score == (target == 40 ? 2 : 1) })
        case .orderUp:
          let answer = st.choices.map(\.label).joined(separator: " → ")
          precondition(
            result.players.allSatisfy { $0.score == (result.revealReason == answer ? 2 : 0) })
        case .drawAndGuess:
          precondition(result.players.map(\.score) == [2, 2, 0])
        default: break
        }
        snap("end")
        if e.phase == .reveal && !e.usesPlayerTurns {
          e.totalRounds = 1
          e.nextRoundOrSummary()
          precondition(e.phase == .summary)
          snap("summary")
        }
        print("PASS", lang, g)
        fflush(stdout)
      }
      let o = OneNightLANEngine()
      o.startHosting(hostName: "Host", avatar: .king, language: lang)
      o.debugSeatFakePlayers(["Amy", "Bob"])
      o.startGame()
      let guest = o.buildClientState(forToken: "faketoken0")
      precondition(
        o.hostPlayer?.initialRole != nil && guest.myInitialRole != nil
          && guest.players.allSatisfy { $0.initialRole == nil })
      dumpState(guest, "night_\(lang)")
      for i in o.players.indices {
        let x = o.players[i]
        let action =
          x.initialRole == .cleric ? "peek_player" : x.initialRole == .magician || x.initialRole == .demon ? "skip" : "confirm"
        let err = o.submitNightAction(
          playerID: x.id, actionType: action, targetIds: [o.players[(i + 1) % 3].id],
          centerIndices: [0])
        precondition(err == nil, err ?? "")
      }
      precondition(o.phase == .discuss)
      dumpState(o.buildClientState(forToken: "faketoken0"), "day_\(lang)")
      for i in o.players.indices {
        o.submitVote(playerID: o.players[i].id, targetID: o.players[(i + 1) % 3].id)
      }
      dumpState(o.buildClientState(forToken: "faketoken0"), "result_\(lang)")
      precondition(o.phase == .result)
      print("PASS", lang, "One Night")
    }
    for n in [2, 3, 12] {
      for g in [GameType.drawAndGuess, .imposter] where g.minLANPlayers <= n {
        let e = UniversalLANEngine()
        e.startHosting(
          hostName: "Host", avatar: .king, language: .chinese, initialGame: g, initialPackID: nil,
          canPlayPack: { _ in true })
        e.debugSeatFakePlayers((1..<n).map { "Guest\($0)" })
        e.turnsPerPlayer = 2
        e.startMatch()
        @MainActor func view(_ i: Int) -> UniversalClientStateDTO {
          i == 0 ? e.buildClientStateForHost() : e.buildClientState(forToken: "faketoken\(i-1)")
        }
        @MainActor func act(_ i: Int, _ a: String, _ text: String? = nil) {
          let st = view(i)
          let dto = UniversalSubmitDTO(
            token: "", action: a, targetId: e.players[(i + 1) % n].id, choiceIndex: 1,
            numberValue: nil, orderIndices: nil, textValue: text,
            partyTurnID: st.standardTurnID ?? st.drawTurnID)
          precondition(e.submitAction(playerID: e.players[i].id, dto: dto) == nil)
        }
        if g == .imposter {
          let s = (0..<n).map { view($0) }
          precondition(
            s.filter { $0.privateBadgeEvil }.count == 1
              && s.allSatisfy { $0.privateTitle != nil })
          for _ in 0..<2 { for i in 0..<n { act(i, "vote") } }
          precondition(e.phase == .reveal)
        } else {
          precondition(e.totalRounds == n * 2)

          for r in 0..<(2 * n) {
            let i = r % n
            let other = (i + 1 + (r/n)%(n-1)) % n
            let a = view(i)
            precondition(a.playerId == a.spotlightPlayerId && a.roundIndex == r + 1)
            switch g {
            case .drawAndGuess:
              precondition(a.canDraw && view(other).privateTitle == nil)
              precondition(view(other).canGuess && (0..<n).filter { view($0).canGuess }.count == 1)
              act(other, "guess", a.privateTitle)
              precondition(view(i).drawTurnID != a.drawTurnID)
              e.handleTimerExpired()
              e.handleTimerExpired()
            default: fatalError()
            }
          }
          precondition(e.phase == .summary)
          precondition(e.players.allSatisfy { $0.score == (n == 2 ? 2 : 4) })
          if n == 2 { dumpState(view(1), "duo_summary") }
        }
        print("ROTATE", g, n)
        fflush(stdout)
      }
    }

    let stroke = LANDrawStroke(id: "x", colorHex: "#FFFFFF", points: [[0.1, 0.2], [0.8, 0.7]])
    for n in 2...12 {
      var chain = PassPhoneRelay(prompt: "兔子骑自行车", playerCount: n)
      chain.add(.text("bad"))
      chain.add(.drawing([]))
      precondition(chain.entries.isEmpty)
      for i in 0..<n {
        if i % 2 == 0 {
          guard case .text(let t) = chain.received, t == (i == 0 ? chain.prompt : "Guess \(i-1)")
          else { fatalError() }
          chain.add(.drawing([stroke]))
        } else {
          guard case .drawing(let d) = chain.received, d == [stroke] else { fatalError() }
          chain.add(.text("  "))
          precondition(chain.entries.count == i)
          chain.add(.text("Guess \(i)"))
        }
      }
      precondition(chain.complete && chain.entries.count == n)
    }
    print("PASS offline relay 2...12")
    for lang in [AppLanguage.chinese, .english] {
      for pack in QuestionBank.packs(for: .sketchRelay) {
        let cards = ExpansionQuestionBank.cards(in: pack.id)
        let prompts = Set(cards.map { $0.prompt.text(lang) })
        precondition(prompts.count == cards.count && cards.count >= 12 && !prompts.contains(""))
        for n in [3, 4, 12] {
          let e = UniversalLANEngine()
          e.startHosting(
            hostName: "Host", avatar: .king, language: lang, initialGame: .sketchRelay,
            initialPackID: pack.id, canPlayPack: { _ in true })
          e.debugSeatFakePlayers((1..<n).map { "Guest\($0)" })
          e.startMatch()
          @MainActor func v(_ i: Int) -> UniversalClientStateDTO {
            i == 0 ? e.buildClientStateForHost() : e.buildClientState(forToken: "faketoken\(i-1)")
          }
          @MainActor func act(_ i: Int, caption: Bool, stale: String? = nil) {
            var d = UniversalSubmitDTO(
              token: "", action: caption ? "relay_caption" : "relay_drawing", targetId: nil,
              choiceIndex: nil, numberValue: nil, orderIndices: nil,
              textValue: caption ? "Guess \(i)" : nil, partyTurnID: stale ?? v(i).partyRound!.id)
            if !caption {
              d.drawing = [LANDrawStroke(id: "img\(i)", colorHex: "#252133", points: stroke.points)]
            }
            let err = e.submitAction(playerID: e.players[i].id, dto: d)
            precondition((err != nil) == (stale != nil))
          }
          let initial = (0..<n).map { v($0).partyRound!.prompt! }
          precondition(Set(initial).count == n && Set(initial).isSubset(of: prompts))
          let first = v(0).partyRound!.id
          precondition(!v(0).timerRunning && e.buildClientState(forToken: "").partyRound == nil)
          for step in 0..<n {
            let isCaption = !step.isMultiple(of: 2)
            for i in 0..<n {
              if step == 0 { e.revealRound() }
              let item = v(i).partyRound!
              if step == 0 {
                precondition(item.stage == .relayDraw)
              } else if isCaption {
                precondition(
                  item.stage == .relayGuess && item.prompt == nil
                    && item.drawing?.first?.id == "img\((i+n-1)%n)")
                if n == 3 && step == 1 { dumpState(v(i), "sketchRelay_\(lang)_guess_\(i)") }
              } else {
                precondition(
                  item.stage == .relayRedraw && item.prompt == "Guess \((i+n-1)%n)"
                    && item.drawing == nil)
                if n == 3 && step == 2 { dumpState(v(i), "sketchRelay_\(lang)_redraw_\(i)") }
              }
              act(i, caption: isCaption)
            }
            if step == 0 { act(0, caption: false, stale: first) }
          }
          for i in 0..<n {
            let chain = v(1).partyRound!.chain!
            precondition(
              chain.prompt == initial[i] && chain.steps.count == n
                && chain.firstDrawing!.first!.id == "img\(i)"
                && chain.caption == "Guess \((i+1)%n)"
                && chain.steps[2].drawing!.first!.id == "img\((i+2)%n)")
            e.moveRelayGallery(by: 1)
          }
        }
      }
      print("RELAY PASS", lang)
    }

  }
}
