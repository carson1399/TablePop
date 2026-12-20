import Foundation

/// Shared by pass-and-play and LAN. UI and transport only collect answers.
enum PartyRules {
    static func tally<T: Hashable>(_ votes: [T]) -> [T: Int] {
        Dictionary(grouping: votes, by: { $0 }).mapValues(\.count)
    }

    static func matches(_ choices: [Int]) -> Set<Int> {
        let counts = tally(choices)
        guard let largest = counts.values.max(), largest >= 2 else { return [] }
        let leaders = counts.keys.filter { counts[$0] == largest }
        return leaders.count == 1 ? Set(leaders) : []
    }

    static func hasTiedPlurality(_ choices: [Int]) -> Bool {
        let counts = tally(choices)
        guard let largest = counts.values.max(), largest >= 2 else { return false }
        return counts.values.filter { $0 == largest }.count > 1
    }

    static func estimatePoints(distance: UInt, closest: UInt?) -> Int {
        distance == 0 ? 2 : (distance == closest ? 1 : 0)
    }

    static func fingersLeft(_ count: Int, hasDoneIt: Bool) -> Int {
        max(0, count - (hasDoneIt ? 1 : 0))
    }

    static func memoryQuiz(_ card: ExpansionCard) -> (study: [Int], missing: Int, options: [Int]) {
        let study = Array(card.options.indices.prefix(4)).shuffled()
        let missing = study.randomElement() ?? 0
        return (study, missing, ([missing] + card.options.indices.dropFirst(4)).shuffled())
    }

    static func maxImposters(_ count: Int) -> Int { count >= 6 ? 2 : 1 }

    static func guessedWord(_ answer: String, item: ImposterWordItem, displayed: String) -> Bool {
        let chinese = PromptTranslator.imposterWord(item, lang: .chinese).word
        return PromptTranslator.acceptsAnswer(answer, english: item.word, chinese: chinese, displayed: displayed)
    }

    static func drawingPartnerIndex(turn: Int, players: Int) -> Int {
        guard players > 1 else { return 0 }
        let rotation = (turn / players) % (players - 1)
        return (turn + rotation + 1) % players
    }

    static func nextDrawingCard(_ deck: inout [ExpansionCard], after index: Int) -> Int {
        if index + 1 < deck.count { return index + 1 }
        guard deck.count > 1 else { return 0 }
        let last = deck.last?.id
        deck.shuffle()
        if deck.first?.id == last { deck.swapAt(0, 1) }
        return 0
    }
}

extension GameType {
    var hasParallelLANRounds: Bool { self == .sketchRelay }
    var minLANPlayers: Int {
        if self == .goldRush { return 2 }
        return hasParallelLANRounds ? 3 : minPlayers
    }

    func parallelLANDescription(_ lang: AppLanguage) -> String? {
        switch self {
        case .sketchRelay:
            return L10n.t("Draw your secret scene. Pass the picture, then pass the guess.", "每人一题，画完传给下一位。看图写猜测，再把猜测传给下一位重画。", lang: lang)
        case .roomSync:
            return expansion?.tagline.text(lang)
        default:
            return nil
        }
    }

    func parallelLANRules(_ lang: AppLanguage) -> [String] {
        switch self {
        case .goldRush:
            return [
                L10n.t("2–3 players share one mine. Tap your own screen to drop your hook.", "2–3 人共用一片矿场，各自点击手机出钩。", lang: lang),
                L10n.t("Reach the shared cash goal before time runs out. Only items pulled back count.", "在倒计时结束前一起攒够目标金额。矿物拉回才计入余额。", lang: lang),
                L10n.t("Everyone can shop with shared cash after each stage. Gear helps the whole team. The host starts the next stage.", "过关后每个人都能用共同余额购物，道具全队生效。由房主开启下一关。", lang: lang),
                L10n.t("The team shares three lives. Miss the goal and lose one life. If any remain, retry with the stage’s starting cash and gear.", "全队共用 3 条命。未达标扣 1 条，有剩余生命时可重试，恢复本关开始时的余额和道具。", lang: lang)
            ]
        case .imposter:
            return [
                L10n.t("Check your card on your phone. Everyone except the Imposters sees the same word.", "在自己的手机上查看手牌。除卧底外，所有人看到相同的词。", lang: lang),
                L10n.t("Give a clue without saying the word, then vote privately. A tie gets one revote. Another tie lets the Imposters escape.", "轮流描述，不能直接说出题目。讨论后各自投票，最高票并列时重投一次，仍平票则卧底获胜。", lang: lang),
                L10n.t("With 6+ players you can choose two Imposters. Catch them both without voting out a civilian.", "6 人及以上可选双卧底，需连续找出两人。投出平民则卧底获胜。", lang: lang),
                L10n.t("If enabled, the last caught Imposter can win by guessing the word once.", "开启最后猜词时，最后出局的卧底有一次猜词翻盘的机会。", lang: lang)
            ]
        case .mostLikelyTo:
            return [
                L10n.t("Read the question and vote privately on your phone. You can vote for yourself.", "看题后各自在手机上投票，可以投给自己。", lang: lang),
                L10n.t("Each vote counts toward your total. Most votes wins.", "每张得票都计入总票数，累计票数最多的玩家获胜。", lang: lang)
            ]
        case .neverHaveIEver:
            return [
                L10n.t("Start with five fingers. Answer each prompt on your own phone.", "每人开局有 5 根手指，在自己的手机上回答每道题。", lang: lang),
                L10n.t("Lose one finger each time you have done it. Stop when someone runs out or the last round ends.", "每次选「我做过」扣一根手指，有人扣完或完成最后一轮就结束。", lang: lang)
            ]
        case .wouldYouRather:
            return [
                L10n.t("Choose A or B privately, then confirm your choice.", "在自己的手机上选择 A 或 B，确认后不能更改。", lang: lang),
                L10n.t("Reveal both groups together and share why you chose your side. There are no points.", "一起揭晓双方人数和名单，聊聊选择的理由。本局不计分。", lang: lang)
            ]
        case .flashMemory:
            return [
                L10n.t("Everyone has 8 seconds to remember the same four items.", "全员同时记住四个物品，限时 8 秒。", lang: lang),
                L10n.t("Pick the missing item for 1 point.", "从选项中找出消失的物品，答对得 1 分。", lang: lang)
            ]
        case .factDash:
            return [
                L10n.t("Everyone gets the same question and 12 seconds to answer.", "全员同时答同一道题，限时 12 秒。", lang: lang),
                L10n.t("Confirm your answer before time runs out. Each correct answer earns 1 point.", "倒计时结束前确认答案，答对得 1 分。", lang: lang)
            ]
        case .orderUp:
            return [
                L10n.t("Tap all three items in the requested order on your phone.", "在自己的手机上按题目要求依次点选三项。", lang: lang),
                L10n.t("You can reset before confirming. A correct order earns 2 points.", "确认前可以重新排序，顺序全对得 2 分。", lang: lang)
            ]
        case .closestCall:
            return [
                L10n.t("Enter a whole number privately and confirm your estimate.", "在自己的手机上输入整数，确认提交你的估算。", lang: lang),
                L10n.t("Everyone closest gets 1 point, or 2 for an exact answer.", "最接近答案的玩家得 1 分，完全猜中得 2 分，并列者都得分。", lang: lang)
            ]
        case .drawAndGuess:
            return [
                L10n.t("Each artist has 60 seconds to draw as many words as possible. Only the artist sees the word.", "每人轮流画 60 秒，时间内可连续画多题，只有画手能看到题目。", lang: lang),
                L10n.t("Only the assigned partner guesses. Others watch. In a duo the artist can confirm spoken answers.", "指定搭档猜词，其他人观战。双人局画手也可以确认口头答案。", lang: lang),
                L10n.t("Duos earn one team point per word. With more players, both partners score one each. Switch artists only when time runs out.", "双人每题团队加 1 分，三人以上画手和搭档各加 1 分。猜中或跳过后继续画，时间到才换人。", lang: lang)
            ]
        case .sketchRelay:
            return [
                L10n.t("Everyone gets a private prompt and draws at the same time.", "每人收到一个私密题目，同时开始画。", lang: lang),
                L10n.t("Pass around the full table: alternate between describing the drawing you receive and redrawing the guess.", "按人数传递完整一圈：轮流看图写猜测、看猜测重画。", lang: lang),
                L10n.t("Everyone submits before the next step. Compare every full chain from original prompt to final turn at the end.", "全员提交后自动传递，最后一起回顾每条链条从原题到结尾的完整演变。", lang: lang)
            ]
        case .roomSync:
            return [L10n.t("Choose one of three answers privately on your phone.", "每人在自己的手机上秘密三选一。", lang: lang)]
                + ExpansionGame.roomSync.rules.dropFirst().map { $0.text(lang) }
        default:
            return localizedHowToPlay(lang)
        }
    }
}

enum LANPartyStage: String, Codable {
    case relayDraw, relayGuess, relayRedraw, relayGallery
    case spectrumClue, spectrumGuess, spectrumReveal
    case complete

    var seconds: Int {
        switch self {
        case .spectrumClue, .spectrumGuess: return 40
        default: return 0
        }
    }
}

/// A single-device chain exposes only the last contribution until the group reveal.
struct PassPhoneRelay {
    enum Entry {
        case text(String)
        case drawing([LANDrawStroke])
    }

    let prompt: String
    let playerCount: Int
    private(set) var entries: [Entry] = []
    var complete: Bool { entries.count == playerCount }
    var received: Entry { entries.last ?? .text(prompt) }

    mutating func add(_ entry: Entry) {
        guard !complete else { return }
        switch (received, entry) {
        case (.text, .drawing(let strokes)) where !strokes.isEmpty:
            entries.append(entry)
        case (.drawing, .text(let text)):
            let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !clean.isEmpty { entries.append(.text(String(clean.prefix(80)))) }
        default: break
        }
    }
}

struct LANRelayStep: Codable, Equatable, Identifiable {
    let id: Int
    let author: String
    let kind: String // "drawing" or "caption"
    var drawing: [LANDrawStroke]?
    var caption: String?
}

struct LANRelayChain: Codable, Equatable {
    let prompt: String
    let firstArtist: String
    let interpreter: String
    let lastArtist: String
    var firstDrawing: [LANDrawStroke]?
    var caption: String?
    var lastDrawing: [LANDrawStroke]?
    var steps: [LANRelayStep] = []
}

struct LANSpectrumGuess: Codable, Equatable, Identifiable {
    let id: String
    let name: String
    let position: Int
}

struct LANPartyRoundDTO: Codable, Equatable {
    let id: String
    let stage: LANPartyStage
    var prompt: String?
    var drawing: [LANDrawStroke]?
    var chain: LANRelayChain?
    var galleryIndex: Int?
    var galleryCount: Int?
    var left: String?
    var right: String?
    var target: Int?
    var clue: String?
    var groupGuess: Int?
    var guesses: [LANSpectrumGuess]?
    var teamScore: Int?
}

struct LANSpectrumAxis {
    let left: PartyText
    let right: PartyText

    static func deck(for packID: String) -> [LANSpectrumAxis] {
        let index = packID.split(separator: "_").last.flatMap { Int($0) } ?? 0
        return topics[topics.indices.contains(index) ? index : 0]
    }

    private static let topics: [[LANSpectrumAxis]] = [
        [
            .init(left: .init("Pocket-sized", "口袋大小"), right: .init("Takes up a whole room", "占满一整间房")),
            .init(left: .init("Cheap", "便宜"), right: .init("Expensive", "昂贵")),
            .init(left: .init("Quiet", "安静"), right: .init("Loud", "吵闹")),
            .init(left: .init("Easy to break", "容易坏"), right: .init("Hard to break", "非常结实")),
            .init(left: .init("Daily necessity", "每天都会用"), right: .init("Rarely comes out", "几乎用不到")),
            .init(left: .init("Quick task", "一下就能做完"), right: .init("Takes all day", "要花一整天")),
            .init(left: .init("Comfortable", "舒服"), right: .init("Uncomfortable", "难受")),
            .init(left: .init("Easy to carry", "方便携带"), right: .init("Hard to carry", "很难搬动"))
        ],
        [
            .init(left: .init("Mild", "很清淡"), right: .init("Very spicy", "辣到冒汗")),
            .init(left: .init("Plain", "没有甜味"), right: .init("Very sweet", "特别甜")),
            .init(left: .init("Soft", "软糯"), right: .init("Crunchy", "酥脆")),
            .init(left: .init("Light snack", "垫垫肚子"), right: .init("Filling meal", "吃得很饱")),
            .init(left: .init("Quick to cook", "做起来很快"), right: .init("Slow to cook", "做起来很慢")),
            .init(left: .init("Served cold", "冰着吃"), right: .init("Served hot", "趁热吃"))
        ],
        [
            .init(left: .init("Tiny", "很小"), right: .init("Enormous", "巨大")),
            .init(left: .init("Moves slowly", "行动缓慢"), right: .init("Moves fast", "行动飞快")),
            .init(left: .init("Easy to spot", "容易发现"), right: .init("Hard to spot", "很难发现")),
            .init(left: .init("Silent", "几乎没声音"), right: .init("Noisy", "很吵")),
            .init(left: .init("Usually alone", "常独处"), right: .init("Usually in groups", "常成群"))
        ],
        [
            .init(left: .init("Day trip", "当天来回"), right: .init("Long vacation", "长假旅行")),
            .init(left: .init("Pack light", "轻装出发"), right: .init("Bring a big suitcase", "得带大行李箱")),
            .init(left: .init("Quiet getaway", "安静度假"), right: .init("Busy city break", "热闹出游")),
            .init(left: .init("Slow ride", "慢悠悠"), right: .init("Fast ride", "飞快")),
            .init(left: .init("Plan ahead", "需要提前规划"), right: .init("Go on a whim", "说走就走"))
        ],
        [
            .init(left: .init("Soft", "声音很轻"), right: .init("Loud", "声音震耳")),
            .init(left: .init("Slow beat", "节奏慢"), right: .init("Fast beat", "节奏快")),
            .init(left: .init("Easy to learn", "容易上手"), right: .init("Takes years to learn", "要练很多年")),
            .init(left: .init("One performer", "适合独演"), right: .init("Big ensemble", "适合大合奏")),
            .init(left: .init("Helps you relax", "让人放松"), right: .init("Makes you dance", "让人想跳舞"))
        ],
        [
            .init(left: .init("Easy to learn", "规则简单"), right: .init("Hard to learn", "规则复杂")),
            .init(left: .init("Solo", "独自运动"), right: .init("Team", "团队运动")),
            .init(left: .init("Needs almost no gear", "几乎不用装备"), right: .init("Needs lots of gear", "装备很多")),
            .init(left: .init("Low impact", "动作轻缓"), right: .init("High impact", "动作激烈")),
            .init(left: .init("Quick game", "一会儿就结束"), right: .init("Long game", "一局很久"))
        ],
        [
            .init(left: .init("Dry", "干燥"), right: .init("Wet", "潮湿")),
            .init(left: .init("Freezing", "很冷"), right: .init("Scorching", "很热")),
            .init(left: .init("Calm weather", "风平浪静"), right: .init("Wild weather", "天气猛烈")),
            .init(left: .init("Flat", "平坦"), right: .init("Steep", "陡峭")),
            .init(left: .init("Common sight", "经常见到"), right: .init("Rare sight", "难得一见"))
        ],
        [
            .init(left: .init("Simple", "操作简单"), right: .init("Complicated", "操作复杂")),
            .init(left: .init("Old-fashioned", "老式"), right: .init("Futuristic", "有未来感")),
            .init(left: .init("Pocket gadget", "能放进口袋"), right: .init("Big machine", "大台机器")),
            .init(left: .init("Short battery life", "续航很短"), right: .init("Long battery life", "续航很长")),
            .init(left: .init("Useful every day", "每天都用得上"), right: .init("Useful once in a while", "偶尔才用得上"))
        ],
        [
            .init(left: .init("Small get-together", "小聚"), right: .init("Big celebration", "大型庆典")),
            .init(left: .init("Relaxed", "随意"), right: .init("Formal", "正式")),
            .init(left: .init("Quiet", "清静"), right: .init("Lively", "热闹")),
            .init(left: .init("Quick to set up", "准备很快"), right: .init("Takes days to plan", "要提前几天准备")),
            .init(left: .init("Simple decoration", "装饰简单"), right: .init("Over-the-top decoration", "装饰夸张"))
        ],
        [
            .init(left: .init("Ordinary", "普通"), right: .init("Magical", "充满魔法")),
            .init(left: .init("Friendly creature", "友善生物"), right: .init("Scary creature", "吓人生物")),
            .init(left: .init("Small power", "不起眼的能力"), right: .init("Huge power", "强大的能力")),
            .init(left: .init("Cozy place", "温馨的地方"), right: .init("Eerie place", "阴森的地方")),
            .init(left: .init("Easy to imagine", "容易想象"), right: .init("Very strange", "非常离奇"))
        ]
    ]
}
