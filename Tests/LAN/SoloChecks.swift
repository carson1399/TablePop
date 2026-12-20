// Runs actual game handlers in the headless shells assembled by Offline.py.
func checkSolo() {
    let access = TestStore()
    for p in QuestionBank.allPacks {
        for pro in [true,false] {
            for spicy in [true,false] {
                access.settings.allowSpicyContent = spicy
                access.isProUnlocked = pro
                precondition(access.isPackPlayable(id:p.id) == ((!p.isPremium || pro) && (p.rating != .spicy || spicy)))
            }
        }
    }
    var previous: String?
    for _ in 0..<100 {
        let dare = access.drawPlayableDare(replacing:previous)!
        precondition(!dare.isTruth && dare.id != previous && access.isPackPlayable(id:dare.packId))
        previous = dare.id
    }
    let exhausted = Array(QuestionBank.imposterWords.prefix(3))
    for word in exhausted { access.markSeen(word.id) }
    for _ in 0..<100 {
        let word = access.drawUnseen(exhausted, count:1).first!
        precondition(word.id != access.lastSeenPromptID)
        access.markSeen(word.id)
    }
    func pack(_ g:GameType) -> String { QuestionBank.packs(for:g).first!.id }
    for n in 2...12 {
        let team = (1...n).map{ Player(name:"P\($0)", avatar:.king) }
        let f = LocalFiveSecondChallenge()
        f.store.players = team
        f.selectedPackId = pack(.fiveSecondChallenge)
        f.roundsPerPlayer = 4
        f.startGame()
        for i in 0..<(n*4) {
            precondition(f.currentPlayerIndex == i % n && f.currentPromptIndex == i)
            if i > 0 { precondition(f.prompts[i].id != f.prompts[i-1].id) }
            f.nextTurn()
        }
        precondition(f.phase == .summary)

        let t = LocalTruthOrDare()
        t.store.players = team
        t.turnOrder = .random
        t.selectedPackId = pack(.truthOrDare)
        for _ in 0..<3 {
            var seen = Set<Int>()
            for i in 0..<n {
                let old = t.currentPlayerIndex
                t.advancePlayer()
                precondition(t.currentPlayerIndex != old && seen.insert(t.currentPlayerIndex).inserted)
                t.pickPrompt(isTruth:i%2 == 0)
                guard case .prompt(let card) = t.phase, card.isTruth == (i%2 == 0) else { fatalError() }
            }
        }
        let w = LocalWouldYouRather()
        w.store.players = team
        w.selectedPackId = pack(.wouldYouRather)
        w.startGame()
        precondition(w.prompts.allSatisfy{$0.optionA != $0.optionB} && !w.prompts.isEmpty)

        let ch = LocalCharades()
        ch.store.players = team
        ch.selectedPackId = pack(.charades)
        ch.teamMode = true
        ch.prepareWords()
        ch.beginPlayingRound()
        ch.recordAnswer(correct:true)
        ch.recordAnswer(correct:false)
        ch.deadline = 0
        ch.recordAnswer(correct:true)
        precondition(ch.teamAScore == 1 && ch.roundResults.count == 2)
        let tower = LocalCrownDrop()
        tower.store.players = team
        tower.players = tower.roster
        precondition(tower.players.count == min(n,6))
        tower.startRound(at:0)
        for _ in tower.players { tower.handle(.pulled) }
        tower.handle(.fallen)
        precondition(tower.turn == 0 && tower.status == .fallen)

        let croc = LocalCrocBite()
        croc.store.players = team
        for size in [10,12,16] {
            for traps in 1...3 {
                croc.toothCount = size
                croc.trapCount = traps
                croc.startRound(advanceStartPlayer:false)
                precondition(croc.trapTeeth.count == traps)
                for tooth in 0..<size where !croc.trapTeeth.contains(tooth) {
                    croc.tapTooth(tooth)
                    croc.tapTooth(tooth)
                }
                croc.tapTooth(croc.trapTeeth.first!)
                precondition(croc.isCleared && !croc.isChomped && croc.winningPlayer == team[(size-traps-1)%n])
                croc.startRound(advanceStartPlayer:false)
                croc.tapTooth(croc.trapTeeth.first!)
                precondition(croc.victimPlayer == team[0] && croc.currentDare?.isTruth == false)
            }
        }
        let balloon = LocalBalloonPop()
        balloon.store.players = team
        balloon.minPumpsPerTurn = 2
        for level in LocalBalloonPop.RiskLevel.allCases {
            balloon.riskLevel = level
            balloon.startRound(advanceStartPlayer:false)
            balloon.pumpBalloon()
            balloon.passTurn()
            precondition(balloon.currentPlayerIndex == 0)
            balloon.pumpBalloon()
            balloon.passTurn()
            for _ in 0...balloon.hiddenPopLimit { balloon.pumpBalloon() }
            precondition(balloon.isPopped && balloon.totalPumps == balloon.hiddenPopLimit && balloon.victimPlayer == team[1])
        }
        if n >= 3 {
            let imp = LocalImposter()
            imp.store.players = team
            imp.imposterCount = 2
            imp.allowImposterGuess = false
            imp.selectedPackId = pack(.imposter)
            imp.startNewRound(resetRoundNumber:true)
            precondition(imp.imposterIDs.count == (n >= 6 ? 2 : 1))
            for id in imp.imposterIDs { imp.selectedSuspectID = id; imp.submitVote() }
            guard case .result(true,_) = imp.phase else { fatalError() }
            imp.startNewRound(resetRoundNumber:false)
            imp.selectedSuspectID = team.first{!imp.imposterIDs.contains($0.id)}!.id
            imp.submitVote()
            guard case .result(false,_) = imp.phase else { fatalError() }
            // Solo Imposter tie -> revote among tied candidates -> 2nd tie Imposters win
            imp.startNewRound(resetRoundNumber:false)
            imp.tiedSuspectIDs = Set([team[0].id, team[1].id])
            imp.beginRevoteForTie()
            precondition(imp.isRevote && imp.voteCandidates.count == 2)
            imp.resolveSecondTie()
            guard case .result(false,_) = imp.phase else { fatalError() }
            let m = LocalMostLikelyTo()
            m.store.players = team
            m.selectedPackId = pack(.mostLikelyTo)
            m.startGame()
            for _ in m.prompts { m.advanceQuestion() }
            precondition(m.phase == .summary)
            let never = LocalNeverHaveIEver()
            never.store.players = team
            never.selectedPackId = pack(.neverHaveIEver)
            never.mode = .fingers
            never.startGame()
            for _ in 0..<(4*n+1) { never.recordAnswer(hasDoneIt:true) }
            precondition(never.phase == .playing, "5-Fingers must finish the full question before ending")
            for _ in 0..<(n-1) { never.recordAnswer(hasDoneIt:true) }
            precondition(never.phase == .summary && team.allSatisfy { never.fingersLeft[$0.id] == 0 })
            let potato = LocalHotPotato()
            potato.store.players = team
            potato.selectedPackId = pack(.hotPotato)
            for preset in LocalHotPotato.DurationPreset.allCases {
                potato.durationPreset = preset
                potato.startRound()
                precondition(preset.range.contains(potato.totalHiddenDuration))
                potato.updateTimerPause(true)
                potato.updateTimerPause(false)
                potato.explode()
                precondition(potato.phase == .exploded && potato.pausedAt == nil)
            }
        }
        for mode in ExpansionGame.allCases where n >= mode.game.minPlayers {
            let e = LocalExpansion()
            e.store.players = team
            e.mode = mode
            e.packID = pack(mode.game)
            e.roundsPerPlayer = 2
            e.startMatch()
            precondition(e.matchRoundCount == ((mode.isGroupRound || mode == .sketchRelay) ? 2 : 2*n))
            for i in 0..<e.matchRoundCount {
                if mode != .sketchRelay { e.reveal() }
                switch mode {
                case .roomSync,.closestCall:
                    for j in team.indices {
                        precondition(e.player == team[j])
                        e.submitGroupAnswer(e.card.target ?? 1)
                        if j+1<n { e.reveal() }
                    }
                case .sketchRelay: break
                case .drawAndGuess:
                    precondition(e.player == team[i%n] && e.drawingPartner != e.player)
                    e.startPlay(timed:true)
                    e.continueDrawing(scored:true)
                    e.finishDrawingTurn()
                case .flashMemory:
                    e.deadline = 0
                    e.updateClock()
                    precondition(e.phase == .play && Set(e.memorySet).intersection(e.options) == [e.correctOption])
                    e.choose(e.correctOption)
                case .factDash: e.choose(0)
                case .orderUp:
                    precondition(e.options != [0,1,2])
                    for j in 0...2 { e.choose(j) }
                    e.finish(success:e.order == [0,1,2],points:2)
                case .clueLimit,.soundOff:
                    e.startPlay(timed:true)
                    e.deadline = 0
                    e.updateClock()
                }
                if mode != .sketchRelay { precondition(e.phase == .result) }
                e.advance()
            }
            precondition(e.phase == .summary)
            if mode == .drawAndGuess && n == 2 {
                precondition(e.teamDrawingsSolved == 4 && e.scores.isEmpty)
            } else {
                let points: [ExpansionGame:Int] = [.roomSync:2,.closestCall:4,.flashMemory:2,.factDash:2,.orderUp:4,.drawAndGuess:4]
                precondition(team.allSatisfy{e.scores[$0.id,default:0] == points[mode,default:0]},mode.rawValue)
            }
        }
    }
    // Strict plurality check for Room Sync (ties score 0)
    precondition(PartyRules.matches([0, 0, 1, 1]).isEmpty && PartyRules.hasTiedPlurality([0, 0, 1, 1]))
    precondition(PartyRules.matches([0, 0, 1, 1, 2]).isEmpty && PartyRules.hasTiedPlurality([0, 0, 1, 1, 2]))
    precondition(PartyRules.matches([0, 0, 1]) == [0] && !PartyRules.hasTiedPlurality([0, 0, 1]))
    precondition(PartyRules.matches([0, 0, 0]) == [0])
    precondition(PartyRules.matches([0, 1, 2]).isEmpty && !PartyRules.hasTiedPlurality([0, 1, 2]))
    print("PASS solo handlers · roster 2...12, turn rotation, deck exhaustion, scoring, timers, packs")
}
