import Foundation

func checkBank() {
    precondition(AppLanguage.releasedLanguages == [.english, .chinese, .traditionalChinese])
    for language in AppLanguage.allCases {
        let expected: AppLanguage = language.usesChineseArtwork ? language : .english
        precondition(language.releasedLanguage == expected)
        let saved = #"{"language":"\#(language.rawValue)","lanNickname":"Alex","soundEnabled":false,"hasCompletedOnboarding":true}"#
        let settings = try! JSONDecoder().decode(AppSettings.self, from: Data(saved.utf8))
        precondition(settings.language == expected && settings.lanNickname == "Alex")
        precondition(!settings.soundEnabled && settings.hasCompletedOnboarding)
        precondition(AppLanguage.defaultLanguage(for: language.rawValue) == expected)
    }
    for code in ["zh-TW", "zh_HK", "zh-Hant-MO"] {
        precondition(AppLanguage.defaultLanguage(for: code) == .traditionalChinese)
    }
    precondition(AppLanguage.defaultLanguage(for: "zh-Hans-CN") == .chinese)
    precondition(AppLanguage.defaultLanguage(for: "it-IT") == .english)
    for guess in ["皮搋子", "马桶吸", "馬桶吸盤", "plunger", "马桶", "吸盘", ""] {
        let valid = PromptTranslator.acceptsDrawingAnswer(guess, english: "Plunger", chinese: "皮搋子", displayed: "皮搋子")
        precondition(valid == !["马桶", "吸盘", ""].contains(guess))
    }
    let packs = QuestionBank.allPacks
    var ids = Set<String>()
    var failures = [String]()
    var counts: [GameType: Int] = [:]
    var owners = [String: GameType]()
    func check(_ ok: Bool, _ message: String) {
        if !ok { failures.append(message) }
    }
    check(Set(packs.map(\.id)).count == packs.count, "duplicate pack")
    for game in GameType.allCases {
        for language in AppLanguage.allCases {
            let steps = game.localizedHowToPlay(language)
            check(!steps.isEmpty && steps.allSatisfy{!$0.isEmpty}, "rules \(game) \(language)")
            if game.supportsLAN {
                let lan = game.parallelLANRules(language)
                check(!lan.isEmpty && lan.allSatisfy{!$0.isEmpty}, "LAN rules \(game) \(language)")
            }
        }
    }
    for item in QuestionBank.imposterWords {
        for language in [AppLanguage.chinese,.traditionalChinese,.english] {
            let title = PromptTranslator.imposterWord(item,lang:language).word
            let zh = PromptTranslator.imposterWord(item,lang:.chinese).word
            check(PromptTranslator.acceptsAnswer(title,english:item.word,chinese:zh,displayed:zh), "guess \(item.id)")
        }
    }
    for lang in AppLanguage.allCases {
        var sameCards = 0, sameTitles = 0, total = 0
        for pack in packs {
            let base = QuestionBank.cards(for: pack, lang: .english)
            let cards = QuestionBank.cards(for: pack, lang: lang)
            let title = pack.localizedTitle(lang)
            if title == pack.localizedTitle(.english) { sameTitles += 1 }
            check(!title.isEmpty && !pack.localizedSubtitle(lang).isEmpty, "pack label \(lang) \(pack.id)")
            check(base.map(\.id) == cards.map(\.id), "card IDs \(lang) \(pack.id)")
            for (original, card) in zip(base, cards) {
                total += 1
                if card.text == original.text { sameCards += 1 }
                check(!card.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                      !card.text.contains("{0}") && !card.text.contains("�"), "bad content \(lang) \(card.id)")
            }
            for card in ExpansionQuestionBank.cards(in: pack.id) {
                let options = card.options.map { $0.text(lang).trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                check(Set(options).count == options.count && !options.contains(""), "options \(lang) \(card.id) \(options)")
            }
        }
        print("LOCALE",lang.rawValue,"same as EN",sameCards,"of",total,"titles",sameTitles,"of",packs.count)
    }
    for p in packs {
        let en = QuestionBank.cards(for:p, lang:.english)
        let zh = QuestionBank.cards(for:p, lang:.chinese)
        counts[p.game,default:0] += en.count
        check(en.count >= 40, "underfilled pack \(p.id): \(en.count)")
        let expansion = ExpansionQuestionBank.cards(in:p.id)
        for lang in [AppLanguage.english, .chinese] {
            var seen = Set<String>()
            for (index, item) in (lang == .english ? en : zh).enumerated() {
                var parts = [item.text]
                if index < expansion.count {
                    let card = expansion[index]
                    // Memory and ordering share instructions. Compare the playable sets.
                    if p.game == .flashMemory || p.game == .orderUp {
                        parts = card.options.map { $0.text(lang) }
                    } else {
                        parts = [card.prompt.text(lang)]
                    }
                }
                let key = parts.map(PromptTranslator.answerKey).sorted().joined(separator: "|")
                check(seen.insert(key).inserted, "repeated question \(item.id) \(key)")
                if let owner = owners[key] {
                    check(owner == p.game, "shared question \(owner) \(item.id) \(key)")
                }
                owners[key] = p.game
            }
        }
        check(!en.isEmpty && en.count == p.count && en.map(\.id) == zh.map(\.id), "count \(p.id) \(p.count) vs \(en.count)")
        for c in en { check(ids.insert(c.id).inserted,"duplicate id \(c.id)") }
        for cards in [en,zh] {
            var values = Set<String>()
            for c in cards {
                let text = c.text.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()
                check(!text.isEmpty && values.insert(text).inserted,"empty/duplicate \(p.id) \(c.id) \(text)")
            }
        }
        for (a,b) in zip(en,zh) {
            check(a.text != b.text,"missing zh \(a.id) \(a.text)")
        }
        if p.game == .truthOrDare {
            check(Set(QuestionBank.truthOrDarePrompts.filter{$0.packId == p.id}.map(\.isTruth)).count == 2,"missing truth/dare \(p.id)")
        }
        for card in ExpansionQuestionBank.cards(in:p.id) {
            let sizes: [GameType:Int] = [.orderUp:3,.factDash:3,.flashMemory:6,.roomSync:3,.clueLimit:2]
            check(card.options.count == sizes[p.game,default:0],"choices \(card.id) \(card.options.count)")
            check((card.target != nil) == (p.game == .closestCall),"target \(card.id)")
            for lang in [AppLanguage.english,.chinese] {
                let opts = card.options.map{$0.text(lang).lowercased()}
                check(Set(opts).count == opts.count && !opts.contains(""),"ambiguous \(card.id) \(opts)")
            }
        }
    }
    for g in GameType.allCases where counts[g] != nil {
        print("BANK",g,counts[g]!)
        check(packs.contains{$0.game == g && !$0.isPremium && $0.rating != .spicy},"no free pack \(g)")
    }
    let raw = QuestionBank.imposterWords.map(\.id) + QuestionBank.truthOrDarePrompts.map(\.id)
        + QuestionBank.wouldYouRatherPrompts.map(\.id)
    let prompts = [QuestionBank.mostLikelyToPrompts, QuestionBank.charadesWords, QuestionBank.neverHaveIEverPrompts,
                   QuestionBank.fiveSecondPrompts, QuestionBank.hotPotatoPrompts].flatMap { $0 }
    let sourceIDs = raw + prompts.map(\.id) + ExpansionQuestionBank.packs.flatMap { ExpansionQuestionBank.cards(in:$0.id).map(\.id) }
    check(ids == Set(sourceIDs) && sourceIDs.count == ids.count, "orphan question")
    for item in prompts {
        check(packs.contains{$0.game == item.game && $0.id == item.packId && $0.rating == item.rating}, "pack mismatch \(item.id)")
    }
    print("BANK",packs.count,"packs",ids.count,"cards", failures.count,"issues")
    for f in failures { print("ISSUE", f) }
    precondition(failures.isEmpty)
}

@MainActor func checkFullMatches() {
    do {
        let game = GameType.factDash
        let pack = QuestionBank.packs(for: game)[0]
        let engine = UniversalLANEngine()
        engine.startHosting(hostName:"Host",avatar:.king,language:.english,initialGame:game,
                            initialPackID:pack.id,canPlayPack:{ _ in true })
        engine.debugSeatFakePlayers(["A","B"])
        engine.totalRounds = 1
        var questions = Set<String>()
        for _ in 0..<pack.count {
            engine.startMatch()
            precondition(engine.phase == .active && questions.insert(engine.publicPrompt).inserted)
            engine.returnToLobby()
        }
        print("PASS unique short matches",questions.count)
    }
    var rounds = 0
    var staleLobby = 0, wrongGuess = 0, fixedCycles = 0
    for lang in [AppLanguage.english, .chinese, .traditionalChinese] {
        for game in [GameType.factDash, .orderUp, .closestCall, .flashMemory, .drawAndGuess] {
            for pack in QuestionBank.packs(for: game) {
                let e = UniversalLANEngine()
                e.startHosting(hostName:"Host",avatar:.king,language:lang,initialGame:game,
                               initialPackID:pack.id,canPlayPack:{ _ in true })
                e.debugSeatFakePlayers((1...11).map { "Guest \($0)" })
                e.turnsPerPlayer = 3
                e.totalRounds = 15
                e.startMatch()
                let cards = ExpansionQuestionBank.cards(in:pack.id)
                var order = [String]()
                var old: UniversalSubmitDTO?
                var expected = Array(repeating:0,count:12)
                for i in 0..<e.totalRounds {
                    rounds += 1
                    let start = e.buildClientStateForHost()
                    if game == .flashMemory { e.handleTimerExpired() }
                    let v = e.buildClientStateForHost()
                    precondition(v.phase == "active" && v.roundIndex == i+1 && v.packId == pack.id)
                    precondition(v.choices.allSatisfy{ !$0.isCorrect && $0.count == nil })
                    if let old {
                        _ = e.submitAction(playerID:e.players[0].id,dto:old)
                        precondition(!e.players[0].hasSubmitted && e.phase == .active)
                    }
                    var d = Answer(turn:v.standardTurnID ?? v.drawTurnID)
                    let labels = v.choices.map(\.label)
                    switch game {
                    case .drawAndGuess:
                        let artist = i % 12, guesser = (i+1+i/12) % 12
                        let state = artist == 0 ? v : e.buildClientState(forToken:"faketoken\(artist-1)")
                        precondition(state.canDraw && state.privateTitle != nil && e.buildPublicClientState().privateTitle == nil)
                        d.action = "guess"
                        d.textValue = state.privateTitle
                        order.append(state.privateTitle!)
                        _ = e.submitAction(playerID:e.players[guesser].id,dto:d.dto)
                        let next = artist == 0 ? e.buildClientStateForHost() : e.buildClientState(forToken:"faketoken\(artist-1)")
                        if next.drawTurnID == state.drawTurnID { wrongGuess += 1 }
                        precondition(next.canDraw && next.secondsLeft == state.secondsLeft && next.phase == "active")
                        order.append(next.privateTitle!)
                        expected[artist] += 1
                        expected[guesser] += 1
                        e.handleTimerExpired()
                    case .flashMemory:
                        let match = labels.indices.filter{start.studyItems.contains(labels[$0])}
                        precondition(match.count == 1 && v.studyItems.count == 3 && Set(start.studyItems).subtracting(v.studyItems) == [labels[match[0]]])
                        d.choiceIndex = match[0]
                        order.append(start.studyItems.sorted().joined(separator:"|"))
                    case .factDash:
                        let c = cards.first{$0.prompt.text(lang) == v.publicPrompt}!
                        d.choiceIndex = labels.firstIndex(of:c.options[0].text(lang))!
                        order.append(c.id)
                    case .orderUp:
                        let c = cards.first{Set($0.options.map{$0.text(lang)}) == Set(labels)}!
                        d.action = "order"
                        d.orderIndices = c.options.map{labels.firstIndex(of:$0.text(lang))!}
                        order.append(c.id)
                    case .closestCall:
                        let c = cards.first{$0.prompt.text(lang) == v.publicPrompt}!
                        d.action = "number"
                        d.numberValue = c.target!
                        order.append(c.id)
                    default: fatalError()
                    }
                    if game != .drawAndGuess {
                        for j in e.players.indices {
                            var answer = d
                            if j % 2 == 1 {
                                if let n = d.choiceIndex { answer.choiceIndex = (n+1)%labels.count }
                                if let n = d.numberValue { answer.numberValue = n+1 }
                                if let seq = d.orderIndices { answer.orderIndices = Array(seq.reversed()) }
                            } else { expected[j] += game == .orderUp || game == .closestCall ? 2 : 1 }
                            precondition(e.submitAction(playerID:e.players[j].id,dto:answer.dto) == nil)
                            if j < 11 { _ = e.submitAction(playerID:e.players[j].id,dto:d.dto) }
                        }
                    }
                    old = d.dto
                    precondition(e.phase == .reveal && e.players.map(\.score) == expected, "\(game) \(i)")
                    e.nextRoundOrSummary()
                }
                precondition(e.phase == .summary)
                for i in stride(from:0,to:order.count,by:pack.count) {
                    let cycle = order[i..<min(order.count,i+pack.count)]
                    precondition(Set(cycle).count == cycle.count)
                    if i > 0 { precondition(order[i-1] != order[i]) }
                    if i > 0 && cycle.elementsEqual(order[(i-pack.count)..<(i-pack.count+cycle.count)]) { fixedCycles += 1 }
                }
                e.returnToLobby()
                let lobby = e.buildClientStateForHost()
                if !lobby.choices.isEmpty || lobby.mySubmitted || !lobby.publicPrompt.isEmpty { staleLobby += 1 }
            }
        }
    }
    print("MATCHES", rounds,"rounds, rejected displayed words",wrongGuess,"stale lobbies",staleLobby,"identical cycle prefixes",fixedCycles)
    fflush(stdout)
    precondition(wrongGuess == 0 && staleLobby == 0 && fixedCycles == 0)
}

private struct Answer {
    let turn: String?
    var action = "choice"
    var choiceIndex: Int?
    var numberValue: Int?
    var orderIndices: [Int]?
    var textValue: String?
    var dto: UniversalSubmitDTO {
        UniversalSubmitDTO(token:"",action:action,targetId:nil,choiceIndex:choiceIndex,
            numberValue:numberValue,orderIndices:orderIndices,textValue:textValue,partyTurnID:turn)
    }
}
