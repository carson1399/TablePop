import Network

// Exercise the real NWListener, stream parser and HTTP serializer on loopback only.
private func request<T: Decodable>(_ root: String, _ path: String, _ body: Data? = nil) async throws -> T {
    var req = URLRequest(url: URL(string: root + path)!, timeoutInterval: 5)
    if let body {
        req.httpMethod = "POST"
        req.httpBody = body
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
    }
    let (data, response) = try await URLSession.shared.data(for: req)
    guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
    return try JSONDecoder().decode(T.self, from: data)
}

@MainActor func checkHTTP() async throws {
    for game in GameType.lanGames.map(Optional.some) + [nil] {
        let engine = UniversalLANEngine()
        let night = OneNightLANEngine()
        if let game {
            engine.startHosting(hostName:"Host",avatar:.king,language:.english,initialGame:game,
                                initialPackID:nil,canPlayPack:{ _ in true })
        } else {
            night.startHosting(hostName:"Host",avatar:.king,language:.english)
        }
        let server = LANPartyServer { req, reply in
            Task { @MainActor in
                reply(game == nil ? night.route(request:req) : engine.route(request:req))
            }
        }
        defer { server.stop() }
        let port: UInt16 = try await withCheckedThrowingContinuation { continuation in
            server.start(preferredPort:0) { continuation.resume(with:$0) }
        }
        let root = "http://127.0.0.1:\(port)"
        let count = game == nil ? 9 : 11
        let guests = try await withThrowingTaskGroup(of: JoinResponseDTO.self) { tasks in
            for i in 0..<count {
                let join = JoinRequestDTO(name:"Guest \(i)",token:nil,clientType:i%2 == 0 ? "app":"web",avatar:.dj)
                tasks.addTask { try await request(root,"/api/join",JSONEncoder().encode(join)) }
            }
            var seated = [JoinResponseDTO]()
            for try await g in tasks { seated.append(g) }
            return seated
        }
        precondition(Set(guests.map(\.playerId)).count == count)
        if game == nil { night.startGame() } else { engine.startMatch() }
        let first = guests[0]
        let join = JoinRequestDTO(name:"Reconnect",token:first.token,clientType:"web")
        let resumed: JoinResponseDTO = try await request(root,"/api/join",JSONEncoder().encode(join))
        precondition(resumed.playerId == first.playerId && resumed.name == first.name)
        let turn = engine.buildClientStateForHost().standardTurnID
        let hostID = engine.hostPlayerID
        try await withThrowingTaskGroup(of: Void.self) { tasks in
            for guest in guests {
                tasks.addTask {
                    // Reconnect every seat at once, including a second retry from the first guest.
                    let retry = JoinRequestDTO(name:"Retry", token:guest.token, clientType:"web")
                    let rejoined: JoinResponseDTO = try await request(root,"/api/join",JSONEncoder().encode(retry))
                    precondition(rejoined.playerId == guest.playerId && rejoined.name == guest.name)
                    precondition(rejoined.token == guest.token)
                    let url = "/api/state?token=" + guest.token
                    if game == nil {
                        let v: PlayerClientStateDTO = try await request(root,url)
                        precondition(v.playerId == guest.playerId && v.phase != "lobby")
                    } else {
                        let v: UniversalClientStateDTO = try await request(root,url)
                        precondition(v.playerId == guest.playerId && v.phase != "lobby" && v.players.count == 12)
                    }
                }
                if game == .mostLikelyTo {
                    for _ in 0..<2 {
                        tasks.addTask {
                            let vote = UniversalSubmitDTO(token:guest.token,action:"vote",targetId:hostID,choiceIndex:nil,
                                                          numberValue:nil,orderIndices:nil,textValue:nil,partyTurnID:turn)
                            let v: UniversalClientStateDTO = try await request(root,"/api/submit",JSONEncoder().encode(vote))
                            precondition(v.mySubmitted && v.mySelectionText == "Host")
                        }
                    }
                }
            }
            try await tasks.waitForAll()
        }
        if game == .mostLikelyTo {
            let vote = UniversalSubmitDTO(token:"",action:"vote",targetId:first.playerId,choiceIndex:nil,
                                          numberValue:nil,orderIndices:nil,textValue:nil,partyTurnID:turn)
            precondition(engine.submitAction(playerID:hostID!,dto:vote) == nil)
            precondition(engine.phase == .reveal && engine.hostPlayer?.score == 11)
            precondition(engine.players.first { $0.id == first.playerId }?.score == 1)
            precondition(engine.players.map(\.score).reduce(0,+) == 12)
        }
        if game == .imposter {
            let states = guests.map { engine.buildClientState(forToken: $0.token) }
            let host = engine.buildClientStateForHost()
            let secret = ([host]+states).first { !$0.privateBadgeEvil }!.privateTitle!
            let target = ([host]+states).first { $0.privateBadgeEvil }!.playerId!
            let alternate = engine.players.first { $0.id != target }!.id
            for guest in guests {
                let vote = UniversalSubmitDTO(token:guest.token,action:"vote",
                    targetId:guest.playerId == target ? alternate : target,choiceIndex:nil,
                    numberValue:nil,orderIndices:nil,textValue:nil,partyTurnID:turn)
                let _: UniversalClientStateDTO = try await request(root,"/api/submit",JSONEncoder().encode(vote))
            }
            let hostVote = UniversalSubmitDTO(token:"",action:"vote",targetId:hostID == target ? alternate : target,
                choiceIndex:nil,numberValue:nil,orderIndices:nil,textValue:nil,partyTurnID:turn)
            precondition(engine.submitAction(playerID:hostID!,dto:hostVote) == nil)
            let final = engine.buildClientStateForHost()
            precondition(final.interactionMode == "final_guess" && final.standardTurnID != turn)
            for guest in guests {
                let rejoin = JoinRequestDTO(name:"again",token:guest.token,clientType:"web")
                let seat: JoinResponseDTO = try await request(root,"/api/join",JSONEncoder().encode(rejoin))
                let v: UniversalClientStateDTO = try await request(root,"/api/state?token="+seat.token)
                precondition(v.playerId == guest.playerId && v.standardTurnID == final.standardTurnID)
                precondition(v.privateTitle == nil && v.secretWord == nil && v.spotlightPlayerId == target && !v.mySubmitted)
            }
            let last = guests.first { $0.playerId == target }
            let guess = UniversalSubmitDTO(token:last?.token ?? "",action:"final_guess",targetId:nil,
                choiceIndex:nil,numberValue:nil,orderIndices:nil,textValue:secret,partyTurnID:final.standardTurnID)
            if last != nil {
                let v: UniversalClientStateDTO = try await request(root,"/api/submit",JSONEncoder().encode(guess))
                precondition(v.phase == "reveal" && v.secretWord == secret && !v.revealPositive)
            } else {
                precondition(engine.submitAction(playerID:target,dto:guess) == nil)
            }
            precondition(engine.phase == .reveal && !engine.revealPositive)
            print("PASS HTTP 12-seat ballot and final guess after all guests rejoin")
        }
        print("PASS HTTP join, rejoin, state", game?.rawValue ?? "One Night", count+1)
        fflush(stdout)
    }
}
