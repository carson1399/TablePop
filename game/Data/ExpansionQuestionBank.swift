import SwiftUI

struct PartyText {
    let en: String
    let zh: String

    init(_ en: String, _ zh: String) {
        self.en = en
        self.zh = zh
    }

    func text(_ lang: AppLanguage) -> String {
        L10n.content(en, zh, lang: lang)
    }
}

enum ExpansionGame: String, CaseIterable {
    case sketchRelay, clueLimit, soundOff, roomSync, flashMemory, factDash, orderUp, closestCall, drawAndGuess

    var game: GameType { GameType(rawValue: rawValue) ?? .imposter }

    static func estimateDistance(_ guess: Int, from target: Int) -> UInt {
        // The unsigned distance also represents gaps larger than Int.max.
        UInt(bitPattern: max(guess, target) &- min(guess, target))
    }

    var name: PartyText {
        switch self {
        case .sketchRelay: return .init("Sketch Relay", "涂鸦接力")
        case .clueLimit: return .init("Clue Limit", "禁词猜猜")
        case .soundOff: return .init("Sound Off", "声音模仿")
        case .roomSync: return .init("Room Sync", "默契匹配")
        case .flashMemory: return .init("Flash Memory", "闪记挑战")
        case .factDash: return .init("Fact Dash", "常识快答")
        case .orderUp: return .init("Order Up", "顺序挑战")
        case .closestCall: return .init("Closest Call", "最接近")
        case .drawAndGuess: return .init("Draw & Guess", "你画我猜")
        }
    }

    var tagline: PartyText {
        switch self {
        case .sketchRelay: return .init("Pass a drawing, guess it, then draw the guess.", "看题画图，传图猜词，再把猜测画出来。")
        case .clueLimit: return .init("Give clues without using the blocked words.", "避开禁词，让大家猜出答案。")
        case .soundOff: return .init("Make the sound. Let the room name it.", "只用声音，让大家猜是什么。")
        case .roomSync: return .init("Find out who thinks like you.", "各自秘密作答，看看谁最有默契。")
        case .flashMemory: return .init("Study a scene, then spot the missing detail.", "快速记住场景，找出被藏起来的细节。")
        case .factDash: return .init("Beat the clock and pick the right answer.", "在倒计时结束前选对答案。")
        case .orderUp: return .init("Put three cards in the right order.", "把三张卡按题目要求排好顺序。")
        case .closestCall: return .init("Lock in an estimate. Closest to the answer wins.", "各自提交估计值，最接近答案的人得分。")
        case .drawAndGuess: return .init("One draws, one guesses. How many can you get in a minute?", "一人画，一人猜。看看一分钟能猜中几题。")
        }
    }

    var rules: [PartyText] {
        switch self {
        case .sketchRelay: return [
            .init("The first player draws the secret scene, then passes the phone.", "第一位看题画图，完成后把手机传给下一位。"),
            .init("Only look at the last drawing or guess. Write what you see or draw what you read.", "只看上一位的内容。看到图就写猜测，看到文字就画出来。"),
            .init("After everyone has a turn, reveal the original prompt and the whole chain.", "每人接一次，最后一起回看原题、画作和猜测。")
        ]
        case .clueLimit: return [
            .init("The clue giver sees the answer and two blocked words.", "只有提示者看答案和两个禁词。"),
            .init("You have 30 seconds to get a correct guess without saying any of those words.", "在 30 秒内提示朋友猜词，不能说答案或禁词。"),
            .init("A clean guess gets 2 points. A slip or time-out scores zero.", "没说禁词且猜中得 2 分。说漏或超时记 0 分。")
        ]
        case .soundOff: return [
            .init("The performer secretly checks the prompt. Keep the screen pointed away from the room.", "表演者独自看题，屏幕背对其他人。"),
            .init("Use sound effects only. No words or gestures.", "只用声音，可以模仿音效，不能说词或打手势。"),
            .init("A correct guess within 25 seconds earns the performer 1 point.", "25 秒内有人猜中，表演者得 1 分。")
        ]
        case .roomSync: return [
            .init("Pass the phone. Everyone secretly picks one of three answers.", "轮流传手机，每人秘密选一个答案。"),
            .init("Reveal together. Everyone in the unique largest group gets 1 point if at least two matched.", "一起揭晓。人数唯一最多的一组每人得 1 分（至少两人相同）。"),
            .init("If two or more answers tie for the most votes, nobody scores.", "如果多个答案并列最高票，本轮无人得分。")
        ]
        case .flashMemory: return [
            .init("A player has 8 seconds to memorize four objects.", "轮到的玩家有 8 秒记住四个物品。"),
            .init("One object vanishes. Pick which one was there.", "一个物品会消失，选出原来出现过的物品。"),
            .init("A correct answer earns 1 point. Take turns until everyone has played.", "答对得 1 分，依次轮流作答。")
        ]
        case .factDash: return [
            .init("Read a new question on your turn. The clock gives you 12 seconds.", "轮到你时读题，限时 12 秒。"),
            .init("Tap the correct answer before time runs out to score 1 point.", "在时间到之前选出正确答案，答对得 1 分。")
        ]
        case .orderUp: return [
            .init("Read the clue, then tap the three cards in the requested order.", "读题后，按要求的先后顺序点三张卡。"),
            .init("You can reset the order before you check it. A perfect order earns 2 points.", "确认前可以重排。顺序全部正确得 2 分。")
        ]
        case .closestCall: return [
            .init("Read the estimation puzzle. Pass the phone and enter guesses privately.", "读完估算题后轮流传手机，秘密输入估计值。"),
            .init("Closest guesses earn 1 point each. An exact guess earns 2.", "最接近的估计各得 1 分，完全猜中得 2 分。")
        ]
        case .drawAndGuess: return [
            .init("The artist peeks at the phrase, then shows only the drawing to their guesser. No letters, numbers or spoken clues.", "画手看词后，只给搭档看画板。不能写字、写数字或口头提示。"),
            .init("Keep going for 60 seconds. A correct guess gives both players 1 point, and a pass moves on without points.", "60 秒内连续作答。猜中后两人各得 1 分，跳过不计分。"),
            .init("The next artist and guesser take over when time is up.", "时间到后换下一位画手和搭档。")
        ]
        }
    }

    var symbol: String {
        switch self {
        case .sketchRelay: return "pencil.and.scribble"
        case .clueLimit: return "text.bubble.fill"
        case .soundOff: return "waveform"
        case .roomSync: return "heart.circle.fill"
        case .flashMemory: return "bolt.fill"
        case .factDash: return "questionmark.circle.fill"
        case .orderUp: return "list.number"
        case .closestCall: return "scope"
        case .drawAndGuess: return "paintbrush.pointed.fill"
        }
    }

    var fill: Color {
        switch self {
        case .sketchRelay: return PCColor.lightPink
        case .clueLimit, .factDash: return PCColor.lightBlue
        case .soundOff, .closestCall: return PCColor.mintGreen
        case .roomSync: return PCColor.lightPurple
        case .flashMemory: return PCColor.softYellow
        case .orderUp: return PCColor.lightOrange
        case .drawAndGuess: return PCColor.lightPurple
        }
    }

    var tint: Color {
        switch self {
        case .sketchRelay: return PCColor.adaptive("A92B61", "FFA5D0")
        case .clueLimit, .factDash: return PCColor.adaptive("205F9F", "A5D9FF")
        case .soundOff, .closestCall: return PCColor.adaptive("17644E", "9CE8C9")
        case .roomSync: return PCColor.accentInk
        case .flashMemory, .orderUp: return PCColor.adaptive("814610", "FFC391")
        case .drawAndGuess: return PCColor.adaptive("5A3A9E", "D9C0FF")
        }
    }

    var tile: HomePalette.Tile {
        switch self {
        case .sketchRelay: return HomePalette.truth
        case .clueLimit, .factDash: return HomePalette.choice
        case .soundOff: return HomePalette.charades
        case .roomSync: return HomePalette.mostLikely
        case .flashMemory, .orderUp: return HomePalette.imposter
        case .closestCall: return HomePalette.potato
        case .drawAndGuess: return HomePalette.timer
        }
    }

    var isGroupRound: Bool { self == .roomSync || self == .closestCall }

    var timer: Int? {
        switch self {
        case .clueLimit: return 30
        case .soundOff: return 25
        case .flashMemory: return 8
        case .factDash: return 12
        case .drawAndGuess: return 60
        default: return nil
        }
    }
}

struct ExpansionCard: Identifiable {
    let id: String
    let prompt: PartyText
    let options: [PartyText]
    let target: Int?

    func libraryText(_ lang: AppLanguage) -> String {
        ([prompt.text(lang)] + options.map { $0.text(lang) } + [target.map(String.init)].compactMap { $0 })
            .joined(separator: "\n")
    }
}

struct ExpansionDeck {
    let title: PartyText
    let subtitle: PartyText
    let cards: [ExpansionCard]
    let pack: GamePack

    init(_ mode: ExpansionGame, index: Int, title: PartyText,
         subtitle: PartyText, entries: [(PartyText, [PartyText], Int?)]) {
        let id = "exp_\(mode.rawValue)_\(index)"
        self.title = title
        self.subtitle = subtitle
        let cardPrefix = mode == .sketchRelay ? "\(id)_scene" : (mode == .drawAndGuess ? "\(id)_visual" : id)
        cards = entries.enumerated().map { position, entry in
            ExpansionCard(id: "\(cardPrefix)_\(position)", prompt: entry.0, options: entry.1, target: entry.2)
        }
        pack = GamePack(id: id, game: mode.game, title: title.en, subtitle: subtitle.en,
                        rating: .everyone, isPremium: index >= 3, count: cards.count)
    }
}

enum ExpansionQuestionBank {
    static let topics: [PartyText] = [
        .init("Everyday Life", "日常生活"), .init("Food & Drinks", "吃喝"),
        .init("Animals", "动物世界"), .init("Travel", "出门旅行"),
        .init("Music & Stage", "音乐舞台"), .init("Sports", "运动场"),
        .init("Nature", "大自然"), .init("Tech", "科技"),
        .init("Celebrations", "节日聚会"), .init("Make Believe", "奇思妙想")
    ]

    private static let decks: [ExpansionDeck] = ExpansionGame.allCases.flatMap { mode in
        topics.enumerated().map { index, topic in
            let title: PartyText
            switch mode {
            case .drawAndGuess: title = drawingTopics[index]
            case .closestCall: title = estimatePacks[index].title
            case .orderUp where index == topics.count - 1: title = .init("Everyday Steps", "生活步骤")
            case .soundOff where index == topics.count - 1: title = .init("Cartoon Sounds", "动画音效")
            default: title = topic
            }
            return ExpansionDeck(mode, index: index, title: title,
                                 subtitle: mode == .drawAndGuess ? drawingTopicsDescription : mode.tagline,
                                 entries: entries(mode, topic: index))
        }
    }

    private static let decksByID = Dictionary(uniqueKeysWithValues: decks.map { ($0.pack.id, $0) })
    static let packs = decks.map(\.pack)
    static func deck(_ id: String) -> ExpansionDeck? { decksByID[id] }
    static func cards(in packID: String) -> [ExpansionCard] { deck(packID)?.cards ?? [] }
}

private extension ExpansionQuestionBank {
    typealias Entry = (PartyText, [PartyText], Int?)

    static func pairs(_ line: String) -> [PartyText] {
        line.split(separator: ";").map { pair in
            let pieces = pair.split(separator: "|", maxSplits: 1)
            return PartyText(String(pieces[0]), String(pieces[1]))
        }
    }

    static func quizEntries(_ block: String) -> [Entry] {
        block.split(separator: "\n").map {
            let fields = pairs(String($0))
            return (fields[0], Array(fields.dropFirst()), nil)
        }
    }

    static func entries(_ mode: ExpansionGame, topic: Int) -> [Entry] {
        let themedWords = pairs(objects[topic])
        switch mode {
        case .sketchRelay:
            return pairs(relayScenes[topic]).map { ($0, [], nil) }
        case .drawAndGuess:
            return pairs(drawingWords[topic]).map { ($0, [], nil) }
        case .clueLimit:
            return quizEntries(clues[topic])
        case .soundOff:
            return pairs(sounds[topic]).map { ($0, [], nil) }
        case .roomSync:
            return quizEntries(sync[topic])
        case .flashMemory:
            // Preserve the original windows and add a second pass with spaced distractors.
            return (0..<(themedWords.count * 2)).map { index in
                let offsets = index < themedWords.count ? [0, 1, 2, 3, 4, 5] : [0, 3, 7, 12, 14, 20]
                let items = offsets.map { themedWords[(index + $0) % themedWords.count] }
                return (.init("Remember these four things.", "记住这四样东西。"), items, nil)
            }
        case .factDash:
            return quizEntries(facts[topic])
        case .orderUp:
            return ordering[topic].1.map { (ordering[topic].0, pairs($0), nil) }
        case .closestCall:
            return estimatePacks[topic].entries
        }
    }

    // Short visual scenes for the drawing and guessing chain.
    static let relayScenes = [
        "A cat brushing its teeth|刷牙的猫;An alarm clock running away|长腿逃跑的闹钟;A dog hanging laundry|晾衣服的小狗;A shoe full of flowers|长满花的鞋子;A fish in the bathtub|浴缸里的鱼;A sleeping umbrella|睡着的雨伞;A mouse stealing a sock|偷袜子的老鼠;A bear riding a vacuum cleaner|骑吸尘器的熊;A bird delivering mail|送信的小鸟;A plant watching TV|看电视的盆栽;A baby wearing a saucepan|头顶锅子的小宝宝;A snake tying a bow|打蝴蝶结的蛇;A toaster launching toast into space|把吐司发射到太空的烤面包机;A frog ironing a shirt|熨衬衫的青蛙;A cat driving a shopping cart|推购物车的猫;A dog folding a newspaper|叠报纸的小狗;A broom dancing with a mop|和拖把跳舞的扫帚;A turtle carrying a sofa|背着沙发的乌龟;A squirrel brushing its hair|梳头发的松鼠;A teapot pouring stars|倒出星星的茶壶;A duck wearing slippers|穿拖鞋的鸭子;A hamster lifting a spoon|举起勺子的仓鼠;A pillow riding a scooter|骑滑板车的枕头;A penguin watering a cactus|给仙人掌浇水的企鹅;A toaster wearing a crown|戴皇冠的烤面包机;A sofa eating noodles|吃面的沙发;A sock taking a selfie|自拍的袜子;A kettle riding a skateboard|踩滑板的水壶;A toaster inside a snow globe|住在水晶球里的烤面包机;A sofa doing a handstand|倒立的沙发;A sock under an umbrella|打伞的袜子;A kettle with butterfly wings|长蝴蝶翅膀的水壶;A toaster flying a plane|开飞机的烤面包机;A sofa in a bathtub|泡澡的沙发;A sock on a swing|荡秋千的袜子;A kettle roasting marshmallows|烤棉花糖的水壶;A toaster blowing a trumpet|吹小号的烤面包机;A sofa holding a fishing rod|拿鱼竿的沙发;A sock hugging a cactus|抱仙人掌的袜子;A kettle flying a kite|放风筝的水壶",
        "A pizza riding a bike|骑自行车的披萨;A donut wearing glasses|戴眼镜的甜甜圈;A watermelon boat|西瓜小船;A dancing carrot|跳舞的胡萝卜;A burger tower|汉堡高塔;A banana on a skateboard|滑滑板的香蕉;A snowman drinking hot cocoa|喝热可可的雪人;A duck in a teacup|茶杯里的鸭子;A strawberry with a crown|戴皇冠的草莓;A volcano of noodles|面条火山;An egg under an umbrella|撑伞的鸡蛋;A pancake flying saucer|松饼飞碟;A taco surfing a wave|冲浪的玉米卷;A croissant wearing a beret|戴贝雷帽的可颂;A sushi roll riding a train|坐火车的寿司卷;A meatball rolling down a ski slope|从雪坡滚下的肉丸;A broccoli lifting dumbbells|举哑铃的西兰花;A hot dog sleeping in a hammock|睡在吊床里的热狗;A cherry playing golf|打高尔夫的樱桃;A cupcake rowing a boat|划船的纸杯蛋糕;A bowl of soup wearing a scarf|围围巾的汤碗;A pretzel tied in a yoga pose|做瑜伽的椒盐卷饼;A pineapple wearing sunglasses|戴墨镜的菠萝;A waffle flying a kite|放风筝的华夫饼;A croissant in a bathtub|泡澡的可颂;A pineapple on a swing|荡秋千的菠萝;A taco roasting marshmallows|烤棉花糖的玉米卷;An egg blowing a trumpet|吹小号的鸡蛋;A croissant holding a fishing rod|拿鱼竿的可颂;A pineapple hugging a cactus|抱仙人掌的菠萝;A taco flying a kite|放风筝的玉米卷;An egg in a hot air balloon|乘热气球的鸡蛋;A croissant with a pirate hat|戴海盗帽的可颂;A pineapple lifting weights|举重的菠萝;A taco wearing roller skates|穿轮滑鞋的玉米卷;An egg wearing a crown|戴皇冠的鸡蛋;A croissant eating noodles|吃面的可颂;A pineapple taking a selfie|自拍的菠萝;A taco riding a skateboard|踩滑板的玉米卷;An egg inside a snow globe|住在水晶球里的鸡蛋",
        "A penguin sunbathing|晒太阳的企鹅;An elephant blowing bubbles|吹泡泡的大象;A giraffe wearing a scarf|围围巾的长颈鹿;A snail racing a rabbit|和兔子赛跑的蜗牛;A panda on a swing|荡秋千的熊猫;A lion getting a haircut|理发的狮子;A turtle with wings|长翅膀的乌龟;An octopus juggling|抛球的章鱼;A monkey taking a selfie|自拍的猴子;A frog in rain boots|穿雨靴的青蛙;A whale with a tiny hat|戴小帽子的鲸鱼;A crab flying a kite|放风筝的螃蟹;A koala baking cookies|烤饼干的考拉;A hippo riding a tiny bike|骑迷你单车的河马;A llama wearing headphones|戴耳机的羊驼;A hedgehog floating with balloons|被气球吊起来的刺猬;A raccoon painting a portrait|画肖像的浣熊;A flamingo playing chess|下国际象棋的火烈鸟;A bear fishing from a cloud|在云上钓鱼的熊;A kangaroo delivering pizzas|送披萨的袋鼠;A fox reading a comic book|看漫画书的狐狸;A sloth driving a race car|开赛车的树懒;A shark brushing its teeth|刷牙的鲨鱼;A beaver building a treehouse|盖树屋的河狸;A zebra lifting weights|举重的斑马;A crab wearing roller skates|穿轮滑鞋的螃蟹;A hippo wearing a crown|戴皇冠的河马;A hedgehog eating noodles|吃面的刺猬;A zebra taking a selfie|自拍的斑马;A crab riding a skateboard|踩滑板的螃蟹;A hippo inside a snow globe|住在水晶球里的河马;A hedgehog doing a handstand|倒立的刺猬;A zebra under an umbrella|打伞的斑马;A crab with butterfly wings|长蝴蝶翅膀的螃蟹;A hippo flying a plane|开飞机的河马;A hedgehog in a bathtub|泡澡的刺猬;A zebra on a swing|荡秋千的斑马;A crab roasting marshmallows|烤棉花糖的螃蟹;A hippo blowing a trumpet|吹小号的河马;A hedgehog holding a fishing rod|拿鱼竿的刺猬",
        "A suitcase on the beach|沙滩上的行李箱;A train crossing a rainbow|穿过彩虹的火车;A bear camping on the moon|在月球露营的小熊;A taxi with wings|长翅膀的出租车;A lighthouse in a bottle|瓶子里的灯塔;A submarine under a sailboat|帆船下的潜水艇;A balloon carrying a house|吊着房子的气球;A pirate reading a map|看地图的海盗;A camel at a bus stop|等公交的骆驼;A bicycle on a mountain|山顶的自行车;A dog in an airplane|飞机里的小狗;A tent in a tree|树上的帐篷;A flamingo checking in at the airport|在机场办值机的火烈鸟;A turtle pulling a rolling suitcase|拉行李箱的乌龟;A bus floating on clouds|漂在云上的公交车;A crab sunbathing on a deck chair|躺在沙滩椅晒太阳的螃蟹;A penguin reading a subway map|看地铁图的企鹅;A boat sailing across a desert|在沙漠里航行的小船;A backpack walking up stairs|自己爬楼梯的背包;A cat taking photos on a bridge|在桥上拍照的猫;A hot-air balloon shaped like a whale|鲸鱼形状的热气球;A koala riding a cable car|坐缆车的考拉;A compass spinning like a top|像陀螺旋转的指南针;A scooter crossing a rainbow bridge|骑过彩虹桥的小踏板;A bus with butterfly wings|长蝴蝶翅膀的公交车;A train flying a plane|开飞机的火车;A sailboat in a bathtub|泡澡的帆船;A helicopter on a swing|荡秋千的直升机;A bus roasting marshmallows|烤棉花糖的公交车;A train blowing a trumpet|吹小号的火车;A sailboat holding a fishing rod|拿鱼竿的帆船;A helicopter hugging a cactus|抱仙人掌的直升机;A bus flying a kite|放风筝的公交车;A train in a hot air balloon|乘热气球的火车;A sailboat with a pirate hat|戴海盗帽的帆船;A helicopter lifting weights|举重的直升机;A bus wearing roller skates|穿轮滑鞋的公交车;A train wearing a crown|戴皇冠的火车;A sailboat eating noodles|吃面的帆船;A helicopter taking a selfie|自拍的直升机",
        "A rabbit playing drums|打鼓的兔子;A singing microphone|唱歌的麦克风;A piano on wheels|装轮子的钢琴;A ballet dancing bear|跳芭蕾的小熊;A guitar on fire|着火的吉他;A star wearing headphones|戴耳机的星星;A magician pulling out a fish|变出鱼的魔术师;A snake playing the flute|吹笛子的蛇;A disco ball over a cat|猫头上的迪斯科球;A ghost on stage|舞台上的幽灵;A bird playing violin|拉小提琴的小鸟;A drum with legs|长腿的鼓;An elephant playing a tiny harmonica|吹迷你口琴的大象;A cactus strumming a ukulele|弹尤克里里的仙人掌;A frog singing opera on a lily pad|在荷叶上唱美声的青蛙;A robot breakdancing under a spotlight|聚光灯下跳街舞的机器人;A whale conducting an orchestra|指挥交响乐团的鲸鱼;A giraffe playing the saxophone|吹萨克斯的长颈鹿;A cat DJing with vinyl records|用黑胶打碟的猫;A penguin tap-dancing in a top hat|戴礼帽跳踢踏舞的企鹅;A trumpet blowing musical bubbles|吹出音符泡泡的小号;A violin floating on a cloud|漂在云上的小提琴;A dog howling into a megaphone|对着大喇叭嚎叫的小狗;A panda playing an accordion|拉手风琴的熊猫;A drum in a hot air balloon|乘热气球的鼓;A violin with a pirate hat|戴海盗帽的小提琴;A trumpet lifting weights|举重的小号;A microphone wearing roller skates|穿轮滑鞋的麦克风;A drum wearing a crown|戴皇冠的鼓;A violin eating noodles|吃面的小提琴;A trumpet taking a selfie|自拍的小号;A microphone riding a skateboard|踩滑板的麦克风;A drum inside a snow globe|住在水晶球里的鼓;A violin doing a handstand|倒立的小提琴;A trumpet under an umbrella|打伞的小号;A microphone with butterfly wings|长蝴蝶翅膀的麦克风;A drum flying a plane|开飞机的鼓;A violin in a bathtub|泡澡的小提琴;A trumpet on a swing|荡秋千的小号;A microphone roasting marshmallows|烤棉花糖的麦克风",
        "A dinosaur playing tennis|打网球的恐龙;A dog surfing|冲浪的小狗;A duck playing basketball|打篮球的鸭子;A football with wings|长翅膀的足球;A snowman skiing|滑雪的雪人;A banana lifting weights|举重的香蕉;An elephant skipping rope|跳绳的大象;A frog diving|跳水的青蛙;A turtle winning a medal|拿奖牌的乌龟;A panda doing yoga|练瑜伽的熊猫;A fish on roller skates|穿轮滑鞋的鱼;A rabbit boxing|打拳击的兔子;A giraffe playing volleyball|打排球的长颈鹿;A penguin bowling a snowball|滚雪球打保龄球的企鹅;A bear skateboarding down a ramp|滑下坡道的滑板熊;A cat doing a high jump|跳高的猫;A turtle riding a racing bike|骑公路车的乌龟;A monkey swinging a golf club|挥高尔夫球杆的猴子;An octopus playing table tennis|打乒乓球的章鱼;A lion jumping over hurdles|跨栏的狮子;A kangaroo doing archery|射箭的袋鼠;A hippo doing a cannonball dive|炸弹跳水的河马;A koala climbing a rock wall|攀岩的考拉;A dog catching a frisbee on a surfboard|踩冲浪板接飞盘的狗;A soccer ball doing a handstand|倒立的足球;A tennis racket under an umbrella|打伞的网球拍;A bowling pin with butterfly wings|长蝴蝶翅膀的保龄球瓶;A skateboard flying a plane|开飞机的滑板;A soccer ball in a bathtub|泡澡的足球;A tennis racket on a swing|荡秋千的网球拍;A bowling pin roasting marshmallows|烤棉花糖的保龄球瓶;A skateboard blowing a trumpet|吹小号的滑板;A soccer ball holding a fishing rod|拿鱼竿的足球;A tennis racket hugging a cactus|抱仙人掌的网球拍;A bowling pin flying a kite|放风筝的保龄球瓶;A skateboard in a hot air balloon|乘热气球的滑板;A soccer ball with a pirate hat|戴海盗帽的足球;A tennis racket lifting weights|举重的网球拍;A bowling pin wearing roller skates|穿轮滑鞋的保龄球瓶;A skateboard wearing a crown|戴皇冠的滑板",
        "A rainbow growing in a pot|花盆里长出的彩虹;A cloud sneezing|打喷嚏的云;A sun with sunglasses|戴墨镜的太阳;A cactus holding a balloon|拿气球的仙人掌;A butterfly in the snow|雪地里的蝴蝶;A tree with a face|长着脸的大树;A mushroom house|蘑菇小屋;A moon fishing for stars|钓星星的月亮;A volcano erupting flowers|喷出花朵的火山;A bee sleeping on a leaf|睡在树叶上的蜜蜂;A flower under an umbrella|撑伞的小花;A waterfall in a cup|杯子里的瀑布;A mountain wearing a snow scarf|围着雪围巾的大山;A river shaped like a ribbon|丝带一样的河流;A sunflower holding an umbrella|打伞的向日葵;A frog sailing on a maple leaf|乘枫叶漂流的青蛙;A lightning bolt juggling clouds|抛云朵的闪电;A squirrel camping inside a pumpkin|在南瓜里露营的松鼠;A rainbow bridge over a teacup|架在茶杯上的彩虹桥;A pine tree wearing sunglasses|戴墨镜的松树;A whale jumping out of a puddle|从水坑跃出的鲸鱼;A snail carrying a glowing lantern|背着发光灯笼的蜗牛;A cloud pouring lemonade|下柠檬水雨的云朵;A bird nesting inside a boot|在靴子里筑巢的小鸟;A mushroom hugging a cactus|抱仙人掌的蘑菇;A volcano flying a kite|放风筝的火山;A pine tree in a hot air balloon|乘热气球的松树;A snowflake with a pirate hat|戴海盗帽的雪花;A mushroom lifting weights|举重的蘑菇;A volcano wearing roller skates|穿轮滑鞋的火山;A pine tree wearing a crown|戴皇冠的松树;A snowflake eating noodles|吃面的雪花;A mushroom taking a selfie|自拍的蘑菇;A volcano riding a skateboard|踩滑板的火山;A pine tree inside a snow globe|住在水晶球里的松树;A snowflake doing a handstand|倒立的雪花;A mushroom under an umbrella|打伞的蘑菇;A volcano with butterfly wings|长蝴蝶翅膀的火山;A pine tree flying a plane|开飞机的松树;A snowflake in a bathtub|泡澡的雪花",
        "A robot watering flowers|浇花的机器人;A phone growing legs|长腿的手机;A drone carrying pizza|送披萨的无人机;A cat on a keyboard|趴在键盘上的猫;A computer with a fever|发烧的电脑;A mouse using a mouse|用鼠标的老鼠;A robot walking a dog|遛狗的机器人;A battery eating lightning|吃闪电的电池;A camera taking a selfie|自拍的相机;A rocket in a backpack|背包里的火箭;A TV with wings|长翅膀的电视机;A fish wearing headphones|戴耳机的鱼;A smartwatch running on a treadmill|在跑步机上跑步的智能手表;A toaster syncing with a tablet|和平板同步的烤面包机;A penguin charging its phone at a glacier|在冰川给手机充电的企鹅;A laptop flying like a butterfly|像蝴蝶飞翔的笔记本电脑;A robot tangled in charging cables|被充电线缠住的机器人;A speaker blasting visible sound waves|震出音浪的音箱;A mouse taking a video call|开视频会议的老鼠;A VR headset on a dinosaur|戴 VR 眼镜的恐龙;A printer printing paper airplanes|打印纸飞机的打印机;A robot playing a handheld console|玩掌机的机器人;A satellite fishing for Wi-Fi|钓 Wi-Fi 信号的卫星;A keyboard floating in outer space|漂浮在太空里的键盘;A laptop riding a skateboard|踩滑板的笔记本电脑;A camera inside a snow globe|住在水晶球里的相机;A battery doing a handstand|倒立的电池;A printer under an umbrella|打伞的打印机;A laptop with butterfly wings|长蝴蝶翅膀的笔记本电脑;A camera flying a plane|开飞机的相机;A battery in a bathtub|泡澡的电池;A printer on a swing|荡秋千的打印机;A laptop roasting marshmallows|烤棉花糖的笔记本电脑;A camera blowing a trumpet|吹小号的相机;A battery holding a fishing rod|拿鱼竿的电池;A printer hugging a cactus|抱仙人掌的打印机;A laptop flying a kite|放风筝的笔记本电脑;A camera in a hot air balloon|乘热气球的相机;A battery with a pirate hat|戴海盗帽的电池;A printer lifting weights|举重的打印机",
        "A balloon blowing out candles|吹蜡烛的气球;A cake wearing a party hat|戴派对帽的蛋糕;A rabbit jumping out of a gift|礼盒里蹦出的兔子;A dancing Christmas tree|跳舞的圣诞树;A pumpkin with a bow tie|戴领结的南瓜;A cat tangled in ribbons|缠满彩带的猫;A snowman holding a sparkler|拿仙女棒的雪人;A heart made of fireworks|爱心形的烟花;A dog opening a present|拆礼物的小狗;A lantern hanging from the moon|挂在月亮上的灯笼;A crown on a cupcake|纸杯蛋糕上的皇冠;A birthday party underwater|水下生日派对;A penguin wrapping a giant gift|包超大礼物的企鹅;A dragon lighting birthday candles|喷火点生日蜡烛的龙;A bear holding a bouquet of balloons|抓着一束气球的熊;A firework shaped like a smiling cat|笑脸猫咪形状的烟花;A snowman popping confetti|放礼花筒的雪人;A dinosaur wearing a party hat|戴派对帽的恐龙;A fox pulling a holiday sled|拉节日雪橇的狐狸;A cupcake parachuting down|跳伞降落的纸杯蛋糕;A lantern parade led by a duck|小鸭子带队的灯笼游行;A clock ringing bells at midnight|午夜敲钟的闹钟;A gingerbread man riding a candy cane|骑拐杖糖的姜饼人;A panda blowing a party horn|吹派对哨子的熊猫;A pumpkin blowing a trumpet|吹小号的南瓜;A gift box holding a fishing rod|拿鱼竿的礼物盒;A party hat hugging a cactus|抱仙人掌的派对帽;A snowman flying a kite|放风筝的雪人;A pumpkin in a hot air balloon|乘热气球的南瓜;A gift box with a pirate hat|戴海盗帽的礼物盒;A party hat lifting weights|举重的派对帽;A snowman wearing roller skates|穿轮滑鞋的雪人;A pumpkin wearing a crown|戴皇冠的南瓜;A gift box eating noodles|吃面的礼物盒;A party hat taking a selfie|自拍的派对帽;A snowman riding a skateboard|踩滑板的雪人;A pumpkin inside a snow globe|住在水晶球里的南瓜;A gift box doing a handstand|倒立的礼物盒;A party hat under an umbrella|打伞的派对帽;A snowman with butterfly wings|长蝴蝶翅膀的雪人",
        "A dragon blowing bubbles|吐泡泡的龙;A unicorn on the moon|月亮上的独角兽;A flying carpet taxi|飞毯出租车;A wizard riding a pencil|骑铅笔的巫师;An alien eating ice cream|吃冰淇淋的外星人;A castle on a cloud|云上的城堡;A mermaid reading a book|看书的美人鱼;A ghost wearing a crown|戴皇冠的幽灵;A UFO lifting a cow|吸走奶牛的飞碟;A tiny knight riding a snail|骑蜗牛的小骑士;A fairy inside a light bulb|灯泡里的精灵;A dinosaur hatching from a star|从星星里孵出的恐龙;A wizard cooking soup in a cauldron|用大锅熬汤的巫师;A dragon sleeping on a pile of pillows|睡在枕头堆上的龙;A knight jousting on a giant duck|骑巨鸭比武的骑士;An alien walking a three-eyed dog|遛三眼狗的外星人;A mermaid riding a seahorse chariot|乘海马战车的美人鱼;A ghost playing hide-and-seek|玩捉迷藏的幽灵;A phoenix roasting marshmallows|烤棉花糖的凤凰;A unicorn painting a rainbow|画彩虹的独角兽;A pirate ship sailing through stars|在星海航行的海盗船;A genie emerging from a teapot|从茶壶钻出来的精灵;A giant wearing clouds as shoes|把云当鞋穿的巨人;A tiny castle on a turtle's back|龟背上的迷你城堡;A ghost eating noodles|吃面的幽灵;A wizard taking a selfie|自拍的巫师;A mermaid riding a skateboard|踩滑板的美人鱼;A goblin inside a snow globe|住在水晶球里的哥布林;A ghost doing a handstand|倒立的幽灵;A wizard under an umbrella|打伞的巫师;A mermaid with butterfly wings|长蝴蝶翅膀的美人鱼;A goblin flying a plane|开飞机的哥布林;A ghost in a bathtub|泡澡的幽灵;A wizard on a swing|荡秋千的巫师;A mermaid roasting marshmallows|烤棉花糖的美人鱼;A goblin blowing a trumpet|吹小号的哥布林;A ghost holding a fishing rod|拿鱼竿的幽灵;A wizard hugging a cactus|抱仙人掌的巫师;A mermaid flying a kite|放风筝的美人鱼;A goblin in a hot air balloon|乘热气球的哥布林"
    ]

    static let objects = [
        "Umbrella|雨伞;Alarm clock|闹钟;Key ring|钥匙串;Toothbrush|牙刷;Scissors|剪刀;Backpack|背包;Desk lamp|台灯;Glasses|眼镜;Comb|梳子;Wallet|钱包;Mirror|镜子;Pillow|枕头;Slippers|拖鞋;Watch|手表;Thermos|保温杯;Notebook|笔记本;Stapler|订书机;Candle|蜡烛;Towel|毛巾;Hanger|衣架;Teapot|茶壶;Flashlight|手电筒;Soap|香皂;Clock|挂钟",
        "Bubble tea|奶茶;Watermelon|西瓜;Pineapple|菠萝;Ramen|拉面;Pizza|披萨;Dumplings|饺子;Ice cream cone|甜筒;Fried egg|荷包蛋;Burger|汉堡;Sushi|寿司;Donut|甜甜圈;Popcorn|爆米花;Croissant|可颂;Taco|玉米卷;Pancake|松饼;Strawberry|草莓;Avocado|牛油果;Cupcake|纸杯蛋糕;French fries|薯条;Pretzel|椒盐卷饼;Mango|芒果;Noodles|面条;Cheese|奶酪;Coffee cup|咖啡杯",
        "Octopus|章鱼;Penguin|企鹅;Giraffe|长颈鹿;Seahorse|海马;Panda|熊猫;Kangaroo|袋鼠;Flamingo|火烈鸟;Jellyfish|水母;Elephant|大象;Koala|考拉;Fox|狐狸;Owl|猫头鹰;Dolphin|海豚;Turtle|乌龟;Hedgehog|刺猬;Squirrel|松鼠;Peacock|孔雀;Whale|鲸鱼;Crab|螃蟹;Bee|蜜蜂;Butterfly|蝴蝶;Llama|羊驼;Sloth|树懒;Raccoon|浣熊",
        "Hot-air balloon|热气球;Suitcase|行李箱;Airplane|飞机;Camera|相机;Tent|帐篷;Train|火车;Windmill|风车;Lighthouse|灯塔;Passport|护照;Compass|指南针;Map|地图;Bicycle|自行车;Sailboat|帆船;Submarine|潜水艇;Helicopter|直升机;Taxi|出租车;Cable car|缆车;Backpack|双肩包;Anchor|船锚;Ticket|车票;Binoculars|望远镜;Scooter|滑板车;Bridge|大桥;Globe|地球仪",
        "Guitar|吉他;Piano|钢琴;Violin|小提琴;Microphone|麦克风;Harp|竖琴;Ballet shoes|芭蕾舞鞋;Drum kit|架子鼓;Saxophone|萨克斯;Trumpet|小号;Flute|长笛;Accordion|手风琴;Ukulele|尤克里里;Tambourine|铃鼓;Cello|大提琴;Metronome|节拍器;Spotlight|聚光灯;Vinyl record|黑胶唱片;Speaker|音箱;Music stand|乐谱架;Disco ball|迪斯科球;Top hat|魔术礼帽;Stage mask|戏剧面具;Whistle|哨子;Megaphone|大喇叭",
        "Badminton racket|羽毛球拍;Basketball hoop|篮球筐;Skateboard|滑板;Boxing gloves|拳击手套;Ping-pong paddle|乒乓球拍;Bowling pins|保龄球瓶;Surfboard|冲浪板;Archery target|射箭靶;Soccer ball|足球;Tennis ball|网球;Volleyball|排球;Golf club|高尔夫球杆;Ice skates|冰刀鞋;Helmet|头盔;Trophy|奖杯;Medal|奖牌;Stopwatch|秒表;Dumbbell|哑铃;Jump rope|跳绳;Frisbee|飞盘;Kayak|皮划艇;Baseball bat|棒球棒;Ski poles|滑雪杖;Dartboard|飞镖盘",
        "Volcano|火山;Snowflake|雪花;Cactus|仙人掌;Waterfall|瀑布;Sunflower|向日葵;Mushroom|蘑菇;Seashell|贝壳;Rainbow|彩虹;Pinecone|松果;Maple leaf|枫叶;Acorn|橡果;Tornado|龙卷风;Lightning|闪电;Glacier|冰川;Coral|珊瑚;Pebble|鹅卵石;Lotus|荷花;Bamboo|竹子;Feather|羽毛;Cloud|云朵;Crescent moon|弯月;Campfire|篝火;Starfish|海星;Fern|蕨类植物",
        "Laptop|笔记本电脑;Drone|无人机;Game controller|游戏手柄;Headphones|耳机;Computer mouse|鼠标;Remote control|遥控器;Smartphone|手机;Battery|电池;Keyboard|键盘;Tablet|平板电脑;Smartwatch|智能手表;VR headset|VR 头显;Router|路由器;Power bank|充电宝;USB drive|U 盘;Webcam|摄像头;Printer|打印机;Microchip|芯片;Solar panel|太阳能板;Satellite|卫星;Projector|投影仪;Microphone|话筒;Calculator|计算器;E-reader|电子书阅读器",
        "Party hat|派对帽;Paper lantern|纸灯笼;Birthday cake|生日蛋糕;Gift box|礼物盒;Confetti cannon|彩纸礼炮;Sparkler|仙女棒;Fireworks|烟花;Christmas tree|圣诞树;Balloon|气球;Ribbon|丝带;Bouquet|花束;Champagne|香槟;Crown|皇冠;Mask|面具;Envelope|红包;Candy cane|拐杖糖;Bell|铃铛;Garland|花环;Cupcake|杯子蛋糕;Pinata|皮纳塔;Banner|横幅;Candle|蜡烛;Teddy bear|泰迪熊;Greeting card|贺卡",
        "Dragon|龙;Magic wand|魔杖;Treasure map|藏宝图;Mermaid|美人鱼;Flying carpet|飞毯;Unicorn|独角兽;UFO|飞碟;Genie lamp|神灯;Crystal ball|水晶球;Wizard hat|巫师帽;Potion bottle|药水瓶;Spell book|魔法书;Shield|盾牌;Sword|宝剑;Castle|城堡;Phoenix|凤凰;Griffin|狮鹫;Compass rose|罗盘玫瑰;Hourglass|沙漏;Crown|王冠;Broomstick|飞天扫帚;Pirate ship|海盗船;Portal|传送门;Elf ear|精灵耳"
    ]

    static let drawingTopics: [PartyText] = [
        .init("Easy Objects", "入门物品"), .init("Food & Snacks", "美食零食"),
        .init("Animals", "动物世界"), .init("On the Move", "交通出行"),
        .init("Musical Instruments", "乐器舞台"), .init("Sports & Play", "运动游乐"),
        .init("Outdoors", "自然户外"), .init("Gadgets", "电子设备"),
        .init("Party & Holidays", "节日派对"), .init("Fantasy & Space", "奇幻太空")
    ]

    static let drawingTopicsDescription = PartyText("Quick, recognizable things to sketch", "几笔就能画出特征的词")

    static let drawingWords = [
        "Umbrella|雨伞;Toothbrush|牙刷;Key|钥匙;Scissors|剪刀;Teapot|茶壶;Glasses|眼镜;Alarm clock|闹钟;Comb|梳子;Cup|杯子;Sock|袜子;Shoe|鞋子;Chair|椅子;Bed|床;Light bulb|灯泡;Hammer|锤子;Ladder|梯子;Spoon|勺子;Backpack|书包;Pencil|铅笔;Broom|扫帚;Mirror|镜子;Pillow|枕头;Candle|蜡烛;Bucket|水桶;Envelope|信封;Wallet|钱包;Bell|铃铛;Lock|挂锁;Hanger|衣架;Thermometer|温度计;Toilet|马桶;Bathtub|浴缸;Couch|沙发;Rocking chair|摇椅;Crutch|拐杖;Plunger|皮搋子;Window|窗户;Mailbox|信箱;Pushpin|图钉;Paper clip|回形针;Spool|线轴;Safety pin|别针;Vase|花瓶",
        "Banana|香蕉;Pizza|披萨;Ice cream cone|甜筒;Watermelon|西瓜;Strawberry|草莓;Popcorn|爆米花;Donut|甜甜圈;Hamburger|汉堡;French fries|薯条;Hot dog|热狗;Bubble tea|奶茶;Sandwich|三明治;Sushi|寿司;Dumplings|饺子;Ramen|拉面;Carrot|胡萝卜;Mushroom|蘑菇;Fried egg|煎蛋;Grapes|葡萄;Popsicle|冰棒;Croissant|可颂;Taco|玉米卷;Cupcake|纸杯蛋糕;Avocado|牛油果;Pineapple|菠萝;Cherries|樱桃;Cheese|奶酪;Corn|玉米;Pancake|松饼;Pretzel|椒盐卷饼;Radish|萝卜;Artichoke|洋蓟;Broccoli|西兰花;Pea pod|豌豆荚;Fried chicken leg|炸鸡腿;Garlic|蒜头;Onion|洋葱;Kiwi slice|猕猴桃片;Fortune cookie|幸运饼干;Meat skewer|肉串;Waffle|格子饼;Bagel|贝果",
        "Cat|猫;Dog|狗;Rabbit|兔子;Fish|鱼;Snail|蜗牛;Octopus|章鱼;Crab|螃蟹;Whale|鲸鱼;Shark|鲨鱼;Penguin|企鹅;Elephant|大象;Giraffe|长颈鹿;Turtle|乌龟;Owl|猫头鹰;Flamingo|火烈鸟;Snake|蛇;Frog|青蛙;Bee|蜜蜂;Butterfly|蝴蝶;Spider|蜘蛛;Panda|熊猫;Lion|狮子;Fox|狐狸;Koala|考拉;Dolphin|海豚;Hedgehog|刺猬;Bat|蝙蝠;Camel|骆驼;Peacock|孔雀;Jellyfish|水母;Rhino|犀牛;Walrus|海象;Zebra|斑马;Skunk|臭鼬;Kangaroo|袋鼠;Rooster|公鸡;Flamingo chick|小火烈鸟;Beaver|河狸;Crocodile|鳄鱼;Starling|椋鸟;Swan|天鹅;Ladybug|瓢虫;Seal|海豹",
        "Bicycle|自行车;Train|火车;Airplane|飞机;Hot-air balloon|热气球;Helicopter|直升机;Motorcycle|摩托车;Fire truck|消防车;Scooter|滑板车;Sailboat|帆船;Submarine|潜水艇;Parachute|降落伞;Ambulance|救护车;Tractor|拖拉机;Cable car|缆车;Traffic light|红绿灯;Suitcase|行李箱;Lighthouse|灯塔;Steering wheel|方向盘;Crosswalk|斑马线;Anchor|船锚;Rocket|火箭;Train station|火车站;Bridge|大桥;Compass|指南针;Map|地图;Passport|护照;Bus|公交车;Yacht|游艇;Tunnel|隧道;Road sign|路标;Canoe|独木舟;Zeppelin|飞艇;Unicycle|独轮车;Wheelbarrow|手推车;Train tracks|铁轨;Scooter ramp|滑板坡道;Life ring|救生圈;Toll booth|收费亭;Roundabout|环岛;Tow truck|拖车;Taxi sign|出租车顶灯;Double decker bus|双层巴士",
        "Guitar|吉他;Piano|钢琴;Drum|鼓;Trumpet|小号;Violin|小提琴;Music note|音符;Megaphone|大喇叭;Spotlight|聚光灯;Saxophone|萨克斯;Harp|竖琴;Whistle|哨子;Cassette tape|磁带;Microphone|麦克风;Sheet music|乐谱;Stage curtain|舞台幕布;Speaker|音箱;Record player|黑胶唱机;Ballet shoes|芭蕾舞鞋;Mask|面具;Disco ball|迪斯科球;Flute|长笛;Accordion|手风琴;Tambourine|铃鼓;Cello|大提琴;Ukulele|尤克里里;Metronome|节拍器;Baton|指挥棒;Headset|耳麦;Gong|铜锣;Bass drum|大鼓;Pan pipes|排箫;Guitar pick|吉他拨片;Triangle|三角铁;Drumsticks|鼓槌;Maracas|沙锤;Music stand|谱架;Grand piano|三角钢琴;Tuba|大号;Bagpipes|风笛;Tuning fork|音叉;Stage stairs|舞台楼梯",
        "Soccer ball|足球;Basketball hoop|篮球筐;Tennis racket|网球拍;Boxing gloves|拳击手套;Bowling pin|保龄球瓶;Skateboard|滑板;Surfboard|冲浪板;Ice skates|冰刀鞋;Golf club|高尔夫球杆;Ping-pong paddle|乒乓球拍;Archery target|射箭靶;Dumbbell|哑铃;Jump rope|跳绳;Badminton|羽毛球;Trophy|奖杯;Medal|奖牌;Seesaw|跷跷板;Slide|滑梯;Swing|秋千;Kite|风筝;Volleyball|排球;Baseball bat|棒球棒;Frisbee|飞盘;Stopwatch|秒表;Dartboard|飞镖盘;Helmet|头盔;Roller skates|旱冰鞋;Kayak|皮划艇;Trampoline|蹦床;Chessboard|棋盘;Hula hoop|呼啦圈;Bowling ball|保龄球;Soccer goal|球门;Snooker table|台球桌;Tennis court|网球场;Stopwatch button|秒表按钮;Skipping stone|打水漂;Rugby ball|橄榄球;Roller coaster|过山车;Sandcastle|沙堡;Hockey stick|冰球杆;Dice|骰子",
        "Rainbow|彩虹;Snowman|雪人;Snowflake|雪花;Cactus|仙人掌;Pine tree|松树;Palm tree|棕榈树;Waterfall|瀑布;Volcano|火山;Mountain|山峰;Lightning|闪电;Tornado|龙卷风;Sunflower|向日葵;Campfire|篝火;Tent|帐篷;Binoculars|望远镜;Maple leaf|枫叶;Sun|太阳;Seashell|贝壳;Fishing rod|鱼竿;Bird nest|鸟窝;Cloud|云朵;Moon|月亮;Star|星星;Flower|花朵;River|河流;Island|海岛;Acorn|橡果;Starfish|海星;Coral|珊瑚;Pine cone|松果;Lily pad|睡莲叶;Watering can|浇水壶;Spiderweb|蜘蛛网;Log cabin|小木屋;Igloo|冰屋;Footprints|脚印;Raindrop|雨滴;Iceberg|冰山;Water well|水井;Windmill|风车;Birdhouse|鸟屋;Bamboo|竹子",
        "Mobile phone|手机;Laptop|笔记本电脑;Keyboard|键盘;Computer mouse|鼠标;Headphones|耳机;Game controller|游戏手柄;Camera|相机;Drone|无人机;Refrigerator|冰箱;Remote control|遥控器;Desk lamp|台灯;Power plug|插头;Battery|电池;Flashlight|手电筒;Television|电视;Calculator|计算器;Microwave|微波炉;Fan|电风扇;Washing machine|洗衣机;Hair dryer|吹风机;Smartwatch|智能手表;Tablet|平板电脑;Router|路由器;USB drive|U 盘;Projector|投影仪;Printer|打印机;VR headset|VR 眼镜;Power bank|充电宝;Solar panel|太阳能板;Webcam|摄像头;Microchip|芯片;Power strip|插线板;Satellite dish|卫星锅;Electric kettle|电水壶;Arcade machine|街机;Joystick|摇杆;Walkie talkie|对讲机;Drone controller|无人机遥控器;Earbud|耳塞式耳机;Mouse pad|鼠标垫;Toaster|烤面包机",
        "Birthday cake|生日蛋糕;Balloon|气球;Gift box|礼盒;Party hat|派对帽;Jack-o'-lantern|南瓜灯;Sparkler|仙女棒;Santa Claus|圣诞老人;Christmas tree|圣诞树;Fireworks|烟花;Paper lantern|纸灯笼;Firecracker|鞭炮;Diamond ring|钻戒;Bouquet|花束;Love letter|情书;Bow tie|领结;Wine glass|红酒杯;Stocking|圣诞袜;Teddy bear|泰迪熊;Lollipop|棒棒糖;Crown|皇冠;Confetti|彩纸;Ribbon|蝴蝶结;Banner|彩旗;Candy cane|拐杖糖;Gift bag|礼物袋;Champagne|香槟;Snow globe|水晶雪景球;Gingerbread man|姜饼人;Elf hat|精灵帽;Easter egg|复活节彩蛋;Wreath|花环;Reindeer|驯鹿;Sleigh|雪橇;Piñata|糖果彩罐;Cupid|爱神;Mistletoe|槲寄生;Wedding dress|婚纱;Disco lights|舞池彩灯;Birthday card|生日贺卡;Ice sculpture|冰雕",
        "UFO|飞碟;Saturn|土星;Shooting star|流星;Astronaut|宇航员;Alien|外星人;Robot|机器人;Castle|城堡;Treasure chest|宝箱;Magic wand|魔杖;Wizard hat|巫师帽;Mermaid|美人鱼;Ghost|幽灵;Dragon|龙;Unicorn|独角兽;Pirate flag|海盗旗;Crystal ball|水晶球;Genie lamp|神灯;Telescope|天文望远镜;Comet|彗星;Black hole|黑洞;Potion|魔法药水;Shield|盾牌;Sword|宝剑;Spell book|魔法书;Hourglass|沙漏;Broomstick|飞天扫帚;Pirate ship|海盗船;Space station|空间站;Moon rover|月球车;Fairy wings|仙女翅膀;Elf ears|精灵耳;Monster claw|怪兽爪子;Witch nose|巫婆鼻子;Magic mirror|魔镜;Cauldron|大魔锅;Drawbridge|吊桥;Crystal cluster|水晶簇;Flying carpet|飞毯;Genie|灯神;Goblin|哥布林;Planet rings|行星环;Constellation|星座"
    ]

    static let sounds = [
        "Doorbell|门铃;Sneeze|打喷嚏;Door creaking|门吱呀响;Snoring|打呼噜;Brushing your teeth|刷牙声;Sound of alarm clock|闹钟响的声音;Hiccup|打嗝;Yawning|打哈欠;Zipping a jacket|拉拉链;Tearing paper|撕纸声;Flipping book pages|翻书声;Knocking on wood|敲门声;Clicking a pen|按圆珠笔;Gargling water|漱口声;Blowing your nose|擤鼻涕;Clapping hands|拍手声;Snapping fingers|打响指;Coughing|咳嗽声;Vacuum cleaner|吸尘器嗡嗡响;Sound of hair dryer|吹风机呼呼吹的声音;Flushing a toilet|马桶冲水;A dripping tap|水龙头滴答;Sewing machine running|缝纫机运转;Velcro ripping|撕魔术贴;Shaking keys|摇钥匙串;Clock ticking|挂钟滴答;Rubber squeak|橡胶摩擦;A lock turning|门锁转动;Heavy boots on stairs|靴子上楼;Mopping a floor|拖地声;A baby crying|婴儿啼哭;Stifled giggle|憋笑;Teeth chattering|牙齿打颤;A big sigh|长叹一口气;Soap dispenser sputtering|洗手液快用完;Electric toothbrush buzz|电动牙刷振动;Mattress springs squeaking|床垫弹簧响;Blinds rolling up|卷帘拉起;A shower starting|淋浴开水;A fly against glass|苍蝇撞玻璃",
        "Microwave ding|微波炉叮一声;Popcorn popping|爆米花噼啪响;Slurping soup|吸溜喝汤;Crunching chips|嚼薯片;Sizzling pan|热油滋啦响;Opening a soda|开汽水;Eating something too hot|吃太烫直哈气;Slurping the last drop|吸管吸到底;Pouring water into a glass|倒水咕嘟声;Biting a crisp apple|咬脆苹果;Sound of chopping vegetables|切菜笃笃声的声音;Boiling kettle whistling|水壶烧开呜呜响;Blending a smoothie|榨汁机轰鸣;Frying bacon|煎培根滋滋响;Opening a bag of chips|撕薯片袋;Stirring ice in a cup|搅拌冰块哗啦响;Sipping hot tea|小心吹气喝热茶;Sound of cracking an egg|敲鸡蛋壳的声音;Chewing gum bubble pop|吹泡泡糖啵一声;Coffee machine steaming|咖啡机打奶泡嘶嘶声;Grinding coffee beans|研磨咖啡豆;Ice cubes dropping into a glass|冰块落入杯中;Pouring cereal|倒麦片;Soda fizz|汽水冒泡;A pot boiling over|锅里水沸腾溢出;Whisking eggs|快速打蛋;Sound of shaking a cocktail|摇鸡尾酒的声音;Slurping noodles|吸溜面条;Squeezing an empty ketchup bottle|挤空番茄酱瓶;Toast popping up|吐司弹起;Cracking nuts|夹碎坚果壳;A hungry stomach|肚子咕咕叫;Grinding pepper|磨胡椒;A knife scraping toast|刮吐司抹黄油;A spoon tapping a cup|勺子敲杯子;Dishes clattering|碗碟碰撞;A mixer changing speeds|搅拌器换挡;A can opening|拉开罐头;Munching celery|咔嚓嚼芹菜;Gulping water|大口吞水",
        "Dog barking|狗汪汪叫;Lion roaring|狮子吼;Cat meowing|猫喵喵叫;Duck quacking|鸭子嘎嘎叫;Frog croaking|青蛙呱呱叫;Wolf howling|狼嚎;Cow mooing|牛哞哞叫;Rooster crowing|公鸡打鸣;Pig oinking|猪哼哼叫;Horse neighing|马嘶鸣;Sheep baaing|羊咩咩叫;Monkey chattering|猴子吱吱叫;Elephant trumpeting|大象鸣叫;Snake hissing|蛇嘶嘶吐信;Owl hooting|猫头鹰咕咕叫;Crow cawing|乌鸦哇哇叫;Mosquito buzzing|蚊子嗡嗡飞;Pigeon cooing|鸽子咕咕叫;Donkey braying|驴叫;Seal barking|海豹拍手嗷嗷叫;Turkey gobble|火鸡咯咯叫;Hen clucking|母鸡咯咯叫;Kitten purring|小猫呼噜;Cat hissing|猫哈气;Puppy whimpering|小狗呜咽;Hyena laughing|鬣狗笑;Goose honking|鹅叫;Mouse squeaking|老鼠吱吱叫;Dolphin clicks|海豚咔哒叫;Whale song|鲸歌;Woodpecker tapping|啄木鸟啄树;Rattlesnake rattle|响尾蛇尾巴响;Parrot squawking|鹦鹉尖叫;Gorilla chest beat|猩猩捶胸;Bear growling|熊低吼;Pig squeal|小猪尖叫;Horse snorting|马打响鼻;Ducks splashing|鸭子扑水;Bird wings flapping|鸟拍翅膀;Cuckoo calling|布谷鸟叫",
        "Airplane taking off|飞机起飞;Train whistle|火车鸣笛;Starting a car engine|汽车发动;Car braking hard|急刹车;Bicycle bell|自行车铃;Car horn|汽车喇叭;Police siren|警车鸣笛;Sound of helicopter|直升机的声音;Subway doors closing|地铁关门滴滴声;Ship foghorn|轮船鸣笛;Motorcycle revving|摩托车轰油门;Turn signal clicking|转向灯咔嗒声;Windshield wipers|雨刷刮玻璃;Rolling suitcase on tiles|行李箱滚轮轰隆声;Seatbelt clicking|安全带咔嗒扣上;Bus air brakes|公交车气刹嘶声;Rowing oars splashing|划桨泼水声;Horse hooves galloping|马蹄哒哒跑;Airport boarding chime|登机广播叮咚声;Tire losing air|轮胎漏气嘶嘶声;Steam train chugging|蒸汽火车行驶;Train wheels on tracks|火车轮过铁轨;A car refusing to start|汽车点不着火;Reversing truck beeps|卡车倒车提示;Tires on gravel|轮胎碾过碎石;Plane landing wheels touching down|飞机落地轮胎响;A racing car passing|赛车呼啸而过;Scooter sputtering|小摩托突突声;Ferry engine rumble|渡轮引擎轰鸣;Airport luggage belt starting|行李传送带启动;A toll gate beep|收费站抬杆提示;Crossing bells|铁路道口警铃;Bus doors folding|公交折门开合;Car keys jingling|车钥匙叮当;Car window lowering|车窗降下;Pothole bump|车轮撞坑;A subway rushing by|地铁飞驰过站;Sail flapping|船帆拍风;Boat motor starting|快艇马达启动;Bicycle chain slipping|自行车掉链",
        "Sound of trumpet|吹小号的声音;Sound of drum roll|打鼓的声音;Opera singing|唱美声;DJ scratching|DJ 打碟;Metronome ticking|节拍器滴答;Whistling a tune|吹口哨;Warming up vocals|歌手开嗓;Audience applause|观众鼓掌;Guitar strumming|扫吉他弦;Violin tuning|小提琴拉弦;Beatboxing|B-Box 口技;Cymbal crash|镲片哐一声;Triangle ding|三角铁叮一声;Piano scale up|弹钢琴音阶;Sound of accordion wheezing|拉手风琴的声音;Sound of harmonica blues|吹口琴的声音;Singing off-key|唱歌跑调;Record needle scratch|唱针划盘吱一声;Sound of tap dancing|踢踏舞哒哒声的声音;Choir humming|合唱团哼鸣;Bass guitar riff|贝斯短句;Harp glissando|竖琴滑奏;Drum solo ending|架子鼓独奏收尾;A tuba marching beat|大号进行曲;Bass singer|低音歌手;Yodeling|约德尔唱法;Crowd booing|观众嘘声;Guitar feedback|吉他音箱啸叫;Xylophone run|木琴连奏;Plucking a banjo|弹班卓琴;Gong ringing|锣声回荡;Musical saw wobble|锯琴颤音;A broken record looping|唱片卡住循环;A high note cracking|唱高音破音;Humming a waltz|哼圆舞曲;Vocal echo|歌声回音;Castanets clicking|响板咔哒;Jazz scat|爵士拟声唱法;Cymbal roll|镲片滚奏;Slide whistle|滑哨声",
        "Referee whistle|裁判哨;Bouncing a basketball|拍篮球;Boxing bell|拳击铃声;Diving into a pool|跳水扑通声;Running out of breath|跑完步喘气;Ping-pong ball bouncing|乒乓球来回弹跳;Crowd cheering|观众欢呼;Starting pistol|发令枪响;Tennis racket hitting ball|网球拍击球嘭声;Golf swing whoosh|高尔夫挥杆呼声;Bowling strike crash|保龄球全中撞击声;Swimming freestyle splash|自由泳划水声;Jumping rope swishing|跳绳呼呼甩;Sneakers squeaking on court|球鞋摩擦地板吱吱声;Archery arrow flying|射箭嗖一声;Soccer kick thud|踢足球砰一声;Skateboard rolling|滑板滑行呼噜声;Ice skates carving|冰刀刮冰唰唰声;Buzzer beater horn|篮球终场蜂鸣器;Weightlifter grunting|举重发力哼哈声;A ball hitting the rim|篮球打铁;Baseball bat crack|球棒击球;A ski jump landing|跳台滑雪落地;A stadium chant|球迷齐喊;Swimming underwater|水下吐泡泡;A punch bag thudding|击打沙袋;Speed bag rhythm|速度球连击;Runners at the finish|冲刺脚步;Bicycle freewheel|自行车空转;A tennis grunt|网球发力喊声;A diving board spring|跳板回弹;A ball losing air|球漏气;Hockey puck hitting boards|冰球撞护板;Rowing crew|一齐划船;A dart hitting cork|飞镖扎靶;A heavy weight dropping|杠铃落地;Skateboard trick landing|滑板落地;Volleyball spike|排球扣杀;Crowd gasping at a miss|没进球全场叹气;Swishing through the net|空心入网",
        "Thunder|打雷;Waves crashing|海浪拍岸;Wind whistling|风声呼啸;Heavy rain|大雨;Water dripping|水滴声;Birds chirping|小鸟叽喳叫;Fire crackling|篝火噼啪响;Bee buzzing|蜜蜂嗡嗡叫;Leaves rustling|树叶沙沙响;Cricket chirping|蟋蟀叫;Waterfall roaring|瀑布轰鸣;Snow crunching underfoot|踩雪咯吱声;Volcano rumbling|火山轰隆响;Cicada buzzing in summer|夏天蝉鸣;Stream babbling|溪水潺潺;Hail hitting a roof|冰雹噼里啪啦砸屋顶;Tree branch snapping|树枝咔嚓折断;Seagulls calling|海鸥鸣叫;Owl in the woods|林间猫头鹰叫;Pebble plopping into pond|石子扑通落水;Distant thunder rolling|远处闷雷;Waves pulling pebbles|退潮卷石子;Mud squelching|踩泥巴;Dry grass rustling|干草窸窣;Wind through a crack|风吹门缝;Ice cracking on a lake|湖冰开裂;Rain on a tent|雨打帐篷;A geyser erupting|间歇泉喷发;Avalanche rumble|雪崩;Tree falling|大树倒下;Splashing through puddles|踩水坑;Water in a cave|山洞水滴回声;A swarm of flies|苍蝇成群飞过;Reed whistling|芦苇吹响;Leaves crunching|踩碎落叶;Sand blowing|沙子吹过;A branch scraping glass|树枝刮窗玻璃;Bamboo knocking|竹子相撞;Rapids rushing|急流奔涌;A gust lifting a roof tile|狂风掀瓦",
        "Phone dialing tones|电话拨号音;Phone vibrating|手机震动;Barcode scanner|扫码滴一声;Notification ping|消息提示音;Camera shutter|相机快门;Heartbeat monitor|心电图滴声;Phone ringing|电话铃响;Fast keyboard typing|飞快敲键盘;Old dial-up modem|老式拨号上网声;Printer jamming|打印机卡纸嘎吱响;Game over jingle|游戏失败音效;Power-up coin chime|吃金币叮当声;Mouse double-click|鼠标双击咔哒;Smart assistant wake chime|语音助手唤醒叮咚;Error buzz|错误提示嘀一声;Battery low beep|低电量滴滴声;Walkie-talkie static|对讲机滋啦电流声;Elevator ding|电梯到达叮一声;Microwave humming|微波炉运转嗡嗡声;Electric shaver buzzing|电动剃须刀嗡嗡响;Game level up|游戏升级提示;A computer starting|电脑开机;Disc drive spinning|光驱旋转;Camera focusing|相机对焦;Busy phone signal|电话忙音;Synthesizer sweep|合成器扫频;Radio tuning|收音机调台;Scanner moving|扫描仪移动;A digital countdown|电子倒计时;Robot vacuum stuck|扫地机被卡住;Drone taking off|无人机起飞;Phone unlocking|手机解锁提示;Car alarm|汽车防盗警报;ATM dispensing cash|取款机吐钞;Electric drill starting|电钻启动;Rewinding tape|磁带倒带;A fan speeding up|风扇加速;Bluetooth pairing|蓝牙配对成功;A glitchy video call|视频通话卡顿;Muted TV turning on|电视开机音",
        "Balloon bursting|气球爆裂;Sound of popping champagne|开香槟的声音;Firecrackers|放鞭炮;Fireworks popping|烟花爆响;Blowing out candles|吹蜡烛;Glasses clinking|碰杯;Blowing a kiss|飞吻;Humming Happy Birthday|哼生日歌;Party horn toot|派对哨子嘟一声;Confetti popper bang|礼花筒砰一声;Ripping gift wrap|撕礼物包装纸;Cork popping off bottle|拔木塞啵一声;Sleigh bells jingling|圣诞雪橇铃铛响;Counting down 3-2-1|倒数 3-2-1;Cheering woo-hoo|全场欢呼耶;Accordion birthday tune|手风琴拉生日歌;Sparkler fizzing|仙女棒滋滋燃放;Champagne fizzing|香槟气泡滋滋响;Drumroll before winner|颁奖前敲鼓造势;Blowing bubbles|吹泡泡咕噜声;Sound of inflating a balloon|吹气球的声音;Balloon leaking|气球撒气;Twisting balloon animals|拧气球造型;Crowd cheering a toast|举杯欢呼;Wedding bells|婚礼钟声;Wedding march|婚礼进行曲;Holiday carol|哼圣诞颂歌;Parade drums|游行鼓声;Party horn winding down|派对喇叭拖长音;Firework whistling up|烟花升空尖啸;Group laughter|众人大笑;Confetti falling|彩纸飘落;Shaking a gift|摇礼物盒;Unrolling tape|扯胶带;Camera burst|合照连拍;Table tapping for attention|敲桌子请大家安静;Pouring punch|倒果汁;Punch bowl ladle|碰到碗的长勺;Happy surprise gasp|惊喜吸气声;A noisemaker spinning|旋转响板",
        "Ghost moaning|幽灵呜呜叫;Robot beeping|机器人哔哔声;Evil laugh|反派奸笑;Rocket launch|火箭升空;UFO flying by|飞碟飞过;Spring bouncing|弹簧蹦跳声;Dinosaur roar|恐龙咆哮;Laser gun|激光枪;Magic wand sparkle|魔杖施法叮铃声;Lightsaber humming|光剑嗡嗡挥舞;Teleport whoosh|瞬间移动嗖一声;Dragon breathing fire|巨龙喷火呼啸;Witch cackling|女巫桀桀笑;Giant footsteps booming|巨人沉重脚步咚咚;Potion bubbling|魔法药水咕嘟冒泡;Treasure chest creaking open|宝箱吱呀打开;Time machine spinning|时光机启动嗡鸣;Superhero taking off|超人起飞音爆;Fairy wings fluttering|小精灵扇翅膀扑棱声;Monster stomping|怪兽咆哮踏步;Cartoon fall|卡通坠落;Slipping on a peel|踩到果皮打滑;Eyes popping out|眼珠弹出;Cartoon sprint|原地加速跑;Magic shrinking|魔法缩小;Giant sneeze|巨人喷嚏;Tiny mouse giggle|小老鼠偷笑;Bubble shield popping|泡泡盾破裂;Robot powering down|机器人没电;A genie emerging|灯神出场;Magic door unlocking|魔法门解锁;Giant stomach growling|巨人肚子叫;Invisible footsteps|隐形脚步;Cartoon bonk|撞头咚一声;Rubber arms stretching|橡皮手臂拉长;Toy car winding up|玩具车上发条;Monster hiccups|怪物打嗝;Ghost sneezing|幽灵打喷嚏;Fairy dust falling|仙尘飘落;Villain vanishing|反派消失",
    ]

    static let clues = [
        """
        Toothpaste|牙膏;Brush|刷;Mint|薄荷
        Blanket|毯子;Warm|暖和;Bed|床
        Calendar|日历;Date|日期;Month|月份
        Laundry|洗衣服;Soap|洗衣液;Machine|洗衣机
        Keychain|钥匙扣;Door|门;Unlock|开锁
        Toothpick|牙签;Teeth|牙齿;Wood|木头
        Curtain|窗帘;Window|窗户;Light|光线
        Napkin|餐巾纸;Wipe|擦;Mouth|嘴
        Shampoo|洗发水;Bathroom|浴室;Hair|头发
        Towel|毛巾;Bathroom|浴室;Dry|擦干
        Shower cap|浴帽;Bathroom|浴室;Wet|湿
        Duvet|被子;Bedroom|卧室;Warm|暖和
        Mattress|床垫;Bedroom|卧室;Sleep|睡觉
        Nightstand|床头柜;Bedroom|卧室;Bed|床
        Dustpan|簸箕;Cleaning|清洁;Broom|扫帚
        Bleach|漂白剂;Cleaning|清洁;White|白色
        Sponge|海绵块;Cleaning|清洁;Wash|清洗
        Mop|拖把;Cleaning|清洁;Floor|地板
        Cashier|收银员;Money|钱;Store|商店
        Piggy bank|存钱罐;Money|钱;Coins|硬币
        Tip|小费;Money|钱;Service|服务
        Refund|退款;Money|钱;Return|退货
        Homework|作业;School|学校;Teacher|老师
        Recess|课间;School|学校;Break|休息
        Report card|成绩单;School|学校;Grades|分数
        Chalk|粉笔;School|学校;Blackboard|黑板
        Chimney|烟囱;House|房子;Smoke|烟
        Doorstep|门阶;House|房子;Entrance|入口
        Attic|阁楼;House|房子;Roof|屋顶
        Fence|栅栏;House|房子;Yard|院子
        Coupon|优惠券;Shopping|购物;Discount|折扣
        Checkout|结账;Shopping|购物;Pay|付款
        Basket|购物篮;Shopping|购物;Carry|提
        Carryout|外带;Shopping|购物;Food|食物
        Snooze|赖床;Morning|早晨;Alarm|闹铃
        Breakfast|早餐;Morning|早晨;Meal|一餐
        Commute|通勤;Morning|早晨;Work|工作
        Sunrise|日出;Morning|早晨;Sun|太阳
        Diary|日记;Paper|纸;Secret|秘密
        Newspaper|报纸;Paper|纸;News|新闻
        """,
        """
        Noodles|面条;Long|长;Soup|汤
        Ice cream|冰淇淋;Summer|夏天;Melt|融化
        Coffee|咖啡;Beans|咖啡豆;Awake|提神
        Chocolate|巧克力;Sweet|甜;Cocoa|可可
        Honey|蜂蜜;Bee|蜜蜂;Sweet|甜
        Brownie|布朗尼;Sweet|甜;Chocolate|巧克力
        Caramel|焦糖;Sweet|甜;Sugar|糖
        Marshmallow|棉花软糖;Sweet|甜;Toast|烤
        Smoothie|果昔;Drink|饮料;Fruit|水果
        Cola|可乐;Drink|饮料;Soda|汽水
        Cocoa|可可;Drink|饮料;Milk|牛奶
        Peach|桃子;Fruit|水果;Fuzzy|绒毛
        Mango|芒果;Fruit|水果;Tropical|热带
        Lemon|柠檬;Fruit|水果;Sour|酸
        Olive|橄榄;Fruit|水果;Oil|油
        Omelet|煎蛋卷;Breakfast|早餐;Egg|鸡蛋
        Cereal|麦片;Breakfast|早餐;Milk|牛奶
        Bacon|培根;Breakfast|早餐;Pig|猪
        Toast|吐司;Breakfast|早餐;Bread|面包
        Mustard|芥末;Sauce|酱汁;Yellow|黄色
        Ketchup|番茄酱;Sauce|酱汁;Tomato|番茄
        Mayonnaise|蛋黄酱;Sauce|酱汁;Egg|鸡蛋
        Soy sauce|酱油;Sauce|酱汁;Salty|咸
        Flour|面粉;Bake|烘焙;Wheat|小麦
        Yeast|酵母;Bake|烘焙;Rise|发酵
        Dough|面团;Bake|烘焙;Knead|揉
        Crust|饼皮;Bake|烘焙;Edge|边缘
        Waiter|服务员;Restaurant|餐厅;Table|桌子
        Menu|菜单;Restaurant|餐厅;Order|点单
        Bill|账单;Restaurant|餐厅;Pay|付款
        Reservation|预订;Restaurant|餐厅;Seat|座位
        Cinnamon|肉桂;Spice|香料;Roll|卷
        Ginger|生姜;Spice|香料;Root|根
        Pepper|胡椒;Spice|香料;Black|黑
        Vanilla|香草;Spice|香料;Ice cream|冰淇淋
        Trail mix|什锦果仁;Snack|零食;Nuts|坚果
        Cracker|苏打饼干;Snack|零食;Crisp|脆
        Raisin|葡萄干;Snack|零食;Grape|葡萄
        Granola bar|燕麦棒;Snack|零食;Oats|燕麦
        Frozen yogurt|冻酸奶;Cold|冷;Milk|牛奶
        """,
        """
        Cheetah|猎豹;Fast|快;Spots|斑点
        Parrot|鹦鹉;Talk|说话;Bird|鸟
        Chameleon|变色龙;Color|颜色;Hide|伪装
        Ostrich|鸵鸟;Bird|鸟;Run|跑
        Eagle|鹰;Bird|鸟;Fly|飞
        Woodpecker|啄木鸟;Bird|鸟;Tree|树
        Ant|蚂蚁;Insect|昆虫;Colony|群体
        Mosquito|蚊子;Insect|昆虫;Bite|叮咬
        Dragonfly|蜻蜓;Insect|昆虫;Wings|翅膀
        Grasshopper|蚱蜢;Insect|昆虫;Jump|跳
        Goat|山羊;Farm|农场;Beard|胡子
        Donkey|驴;Farm|农场;Mule|骡子
        Sheep|绵羊;Farm|农场;Wool|羊毛
        Otter|水獭;Fur|皮毛;River|河流
        Raccoon|浣熊;Fur|皮毛;Mask|面罩
        Badger|獾;Fur|皮毛;Dig|挖
        Ferret|雪貂;Fur|皮毛;Pet|宠物
        Gecko|壁虎;Reptile|爬行动物;Wall|墙
        Python|蟒蛇;Reptile|爬行动物;Squeeze|缠绕
        Alligator|短吻鳄;Reptile|爬行动物;Teeth|牙齿
        Hamster|仓鼠;Pet|宠物;Wheel|轮子
        Goldfish|金鱼;Pet|宠物;Bowl|鱼缸
        Kitten|小猫;Pet|宠物;Meow|喵
        Puppy|小狗;Pet|宠物;Bark|汪
        Calf|小牛;Baby|幼崽;Cow|牛
        Cub|熊仔;Baby|幼崽;Bear|熊
        Foal|小马;Baby|幼崽;Horse|马
        Duckling|小鸭子;Baby|幼崽;Pond|池塘
        Hyena|鬣狗;Wild|野生;Laugh|笑
        Gazelle|瞪羚;Wild|野生;Horn|角
        Warthog|疣猪;Wild|野生;Tusks|獠牙
        Lemur|狐猴;Tail|尾巴;Ring|环
        Possum|负鼠;Tail|尾巴;Dead|死
        Chipmunk|花栗鼠;Tail|尾巴;Stripes|条纹
        Armadillo|犰狳;Tail|尾巴;Shell|壳
        Mole|鼹鼠;Animal|动物;Underground|地下
        Platypus|鸭嘴兽;Animal|动物;Duck|鸭子
        Anteater|食蚁兽;Animal|动物;Ant|蚂蚁
        Porcupine|豪猪;Quills|尖刺;Rodent|啮齿动物
        Pelican|鹈鹕;Beak|嘴;Fish|鱼
        """,
        """
        Hotel|酒店;Room|房间;Check in|入住
        Tourist|游客;Camera|相机;Sightseeing|景点
        Souvenir|纪念品;Gift|礼物;Trip|旅程
        Jet lag|倒时差;Time zone|时区;Tired|困
        Postcard|明信片;Stamp|邮票;Mail|寄信
        Beach|沙滩;Sand|沙子;Waves|海浪
        Backpackers|背包客;Hostel|青旅;Budget|穷游
        Layover|转机;Flight|航班;Wait|等待
        Boarding pass|登机牌;Flight|航班;Gate|登机口
        Turbulence|气流颠簸;Flight|航班;Bumpy|颠簸
        Reception|前台;Hotel|酒店;Desk|桌
        Check-in|入住;Hotel|酒店;Room|房间
        Room service|客房服务;Hotel|酒店;Food|食物
        Concierge|礼宾员;Hotel|酒店;Help|帮助
        Sunscreen|防晒霜;Beach|海滩;Burn|晒伤
        Surf lessons|冲浪课;Beach|海滩;Waves|海浪
        Sunburn|晒伤;Beach|海滩;Red|红色
        Detour|绕路;Road|公路;Route|路线
        Shortcut|近路;Road|公路;Faster|更快
        Traffic jam|堵车;Road|公路;Cars|汽车
        Speed limit|限速;Road|公路;Fast|快
        Itinerary|行程表;Vacation|假期;Plan|计划
        Resort|度假村;Vacation|假期;Pool|泳池
        Tour guide|导游;Vacation|假期;Show|介绍
        Platform|站台;Train|火车;Station|车站
        Conductor|列车员;Train|火车;Ticket|车票
        Sleeper berth|卧铺;Train|火车;Bed|床
        Customs|海关;Border|边境;Declare|申报
        Visa|签证;Border|边境;Passport|护照
        Currency exchange|货币兑换;Border|边境;Money|钱
        Immigration|入境检查;Border|边境;Country|国家
        Port|港口;Sea|海;Ship|船
        Cabin|船舱;Sea|海;Room|房间
        Seasick|晕船;Sea|海;Nausea|恶心
        Captain|船长;Sea|海;Sail|航行
        Rental|租车;Car|车;Pay|付钱
        Passenger|乘客;Car|车;Ride|乘坐
        Trunk|后备箱;Car|车;Luggage|行李
        Gas station|加油站;Car|车;Fuel|燃料
        Packing list|行李清单;Trip|旅行;Bag|包
        """,
        """
        Orchestra|管弦乐团;Conductor|指挥;Instruments|乐器
        Applause|掌声;Clap|拍手;Hands|手
        Ballet|芭蕾;Dance|跳舞;Toes|脚尖
        Concert|演唱会;Stage|舞台;Ticket|门票
        Chorus|副歌;Song|歌曲;Repeat|重复
        DJ|打碟 DJ;Remix|混音;Club|舞池
        Encore|安可;Again|再来一首;End|结束
        Opera|歌剧;High note|高音;Stage|舞台
        Lyrics|歌词;Words|文字;Sing|唱
        Choir|合唱团;Group|群体;Church|教堂
        Verse|主歌;Song|歌;Lyrics|歌词
        Duet|二重唱;Song|歌;Two|二
        Melody|旋律;Song|歌;Tune|曲调
        Curtain call|谢幕;Stage|舞台;Bow|鞠躬
        Backstage|后台;Stage|舞台;Behind|后面
        Rehearsal|排练;Stage|舞台;Practice|练习
        Ticket stub|票根;Concert|演唱会;Entry|入场
        Front row|前排;Concert|演唱会;Close|近
        Set list|演出歌单;Concert|演唱会;Songs|歌曲
        Rhythm|节奏;Music|音乐;Beat|拍子
        Harmony|和声;Music|音乐;Notes|音符
        Tempo|速度;Music|音乐;Fast|快
        Pitch|音高;Music|音乐;High|高
        Lead singer|主唱;Band|乐队;Voice|嗓音
        Drummer|鼓手;Band|乐队;Sticks|鼓棒
        Bassist|贝斯手;Band|乐队;Low|低
        Guitarist|吉他手;Band|乐队;Strings|弦
        Waltz|华尔兹;Dance|舞蹈;Three|三
        Tango|探戈;Dance|舞蹈;Partner|搭档
        Tap dance|踢踏舞;Dance|舞蹈;Shoes|鞋
        Studio|录音棚;Recording|录音;Microphone|麦克风
        Remix|混音;Recording|录音;DJ|打碟
        Album|专辑;Recording|录音;Tracks|曲目
        Demo|试听样带;Recording|录音;Sample|样本
        Whisper|耳语;Voice|声音;Quiet|安静
        Soprano|女高音;Voice|声音;High|高音
        Humming|哼唱;Voice|声音;Mouth|嘴
        Echo|回声;Voice|声音;Repeat|重复
        Audition|试镜;Show|演出;Role|角色
        Costume|戏服;Show|演出;Wear|穿
        """,
        """
        Goalkeeper|守门员;Net|球网;Save|扑救
        Marathon|马拉松;Run|跑;Race|比赛
        Tennis|网球;Racket|球拍;Serve|发球
        Referee|裁判;Whistle|哨子;Foul|犯规
        Olympics|奥运会;Medals|奖牌;Rings|五环
        Yoga|瑜伽;Mat|垫子;Stretch|拉伸
        Archery|射箭;Bow|弓;Arrow|箭
        Golf|高尔夫;Hole|球洞;Club|球杆
        Penalty kick|点球;Goal|球门;Soccer|足球
        Offside|越位;Soccer|足球;Line|线
        Corner kick|角球;Soccer|足球;Flag|旗
        Finish line|终点线;Race|比赛;End|结束
        Sprint|短跑;Race|比赛;Fast|快
        Relay|接力赛;Race|比赛;Baton|棒
        False start|抢跑;Race|比赛;Early|早
        Spotter|保护伙伴;Gym|健身房;Lift|举
        Squat|深蹲;Gym|健身房;Knees|膝盖
        Push-up|俯卧撑;Gym|健身房;Floor|地面
        Workout|锻炼;Gym|健身房;Exercise|运动
        Coach|教练;Team|团队;Train|训练
        Substitute|替补;Team|团队;Bench|板凳
        Teammate|队友;Team|团队;Player|球员
        Serve|发球;Tennis|网球;Start|开始
        Ace|发球直接得分;Tennis|网球;Return|回击
        Doubles|双打;Tennis|网球;Pair|一对
        Backhand|反手击球;Tennis|网球;Racket|球拍
        Halftime|中场;Game|比赛;Break|休息
        Overtime|加时;Game|比赛;Tie|平局
        Foul|犯规;Game|比赛;Rules|规则
        Breaststroke|蛙泳;Pool|泳池;Frog|青蛙
        Backstroke|仰泳;Pool|泳池;Face up|脸朝上
        Diving board|跳板;Pool|泳池;Jump|跳
        Lap|泳道往返;Pool|泳池;Length|长度
        Home run|本垒打;Baseball|棒球;Hit|击球
        Pitcher|投手;Baseball|棒球;Throw|投
        Catcher|接球手;Baseball|棒球;Glove|手套
        Strikeout|三振出局;Baseball|棒球;Three|三
        Ice hockey|冰球运动;Winter|冬季;Puck|冰球
        Bobsled|雪车;Winter|冬季;Track|赛道
        Cheerleader|啦啦队员;Stadium|体育场;Pom-poms|彩球
        """,
        """
        Desert|沙漠;Camel|骆驼;Dry|干燥
        Tsunami|海啸;Wave|巨浪;Earthquake|地震
        Fossil|化石;Dinosaur|恐龙;Rock|石头
        Glacier|冰川;Ice|冰;Melt|融化
        Quicksand|流沙;Sink|下陷;Sand|沙子
        Geyser|间歇泉;Hot|热;Spray|喷水
        Bark|树皮;Tree|树;Trunk|树干
        Root|树根;Tree|树;Soil|土壤
        Branch|树枝;Tree|树;Leaf|树叶
        Sap|树液;Tree|树;Sticky|黏
        Ripple|涟漪;Water|水;Circle|圆圈
        Tide|潮汐;Water|水;Moon|月亮
        Puddle|水坑;Water|水;Rain|雨
        Pollen|花粉;Flower|花;Allergy|过敏
        Petal|花瓣;Flower|花;Color|颜色
        Nectar|花蜜;Flower|花;Bee|蜜蜂
        Bud|花苞;Flower|花;Open|开放
        Summit|山顶;Mountain|山;Peak|顶峰
        Valley|山谷;Mountain|山;Between|之间
        Cliff|悬崖;Mountain|山;Edge|边缘
        Slope|山坡;Mountain|山;Steep|陡峭
        Mud|泥巴;Ground|地面;Wet|湿
        Sand|沙子;Ground|地面;Beach|海滩
        Pebble|鹅卵石;Ground|地面;Stone|石头
        Clay|黏土;Ground|地面;Pot|陶罐
        Horizon|地平线;Sky|天空;Line|线
        Starlight|星光;Sky|天空;Night|夜晚
        Moonlight|月光;Sky|天空;Silver|银色
        Moss|苔藓;Forest|森林;Green|绿色
        Fern|蕨类;Forest|森林;Leaf|叶
        Vine|藤蔓;Forest|森林;Climb|攀爬
        Clearing|林间空地;Forest|森林;Open|开阔
        Lagoon|潟湖;Water|水;Sea|海
        Swamp|沼泽;Water|水;Mud|泥
        Spring|泉眼;Water|水;Ground|地下
        Rapids|急流;Water|水;Fast|快
        Seedling|幼苗;Plant|植物;Grow|生长
        Thorn|刺;Plant|植物;Sharp|尖锐
        Weed|杂草;Plant|植物;Garden|花园
        Grass|草;Plant|植物;Lawn|草坪
        """,
        """
        Password|密码;Login|登录;Secret|秘密
        Wi-Fi|Wi-Fi;Signal|信号;Router|路由器
        Selfie|自拍;Camera|相机;Face|脸
        QR code|二维码;Scan|扫一扫;Pay|付款
        Video call|视频通话;Camera|摄像头;Meeting|会议
        Bluetooth|蓝牙;Wireless|无线;Connect|连接
        Screenshot|截屏;Phone|手机;Image|图片
        Emoji|表情符号;Face|表情;Chat|聊天
        Podcast|播客;Audio|音频;Listen|听
        Algorithm|算法;Feed|推荐;Code|代码
        Firewall|防火墙;Hacker|黑客;Block|拦截
        Cloud storage|云存储;Backup|备份;Files|文件
        Charger|充电器;Battery|电池;Plug|插座
        Dark mode|深色模式;Black|黑色;Screen|屏幕
        GPS|导航;Map|地图;Location|定位
        Spam|垃圾邮件;Email|邮件;Junk|广告
        Voicemail|语音信箱;Phone|手机;Message|消息
        Ringtone|铃声;Phone|手机;Call|来电
        Airplane mode|飞行模式;Phone|手机;Signal|信号
        Browser|浏览器;Internet|网络;Website|网站
        Search engine|搜索引擎;Internet|网络;Find|查找
        Bookmark|书签;Internet|网络;Save|收藏
        Cursor|光标;Computer|电脑;Mouse|鼠标
        Desktop|桌面;Computer|电脑;Screen|屏幕
        Folder|文件夹;Computer|电脑;Files|文件
        Shortcut key|快捷键;Computer|电脑;Keyboard|键盘
        Buffering|缓冲;Video|视频;Wait|等待
        Livestream|直播;Video|视频;Real time|实时
        Subtitle|字幕;Video|视频;Read|阅读
        Pause|暂停;Video|视频;Stop|停止
        Filter|滤镜;Photo|照片;Color|颜色
        Zoom|变焦;Photo|照片;Close|近
        Flash|闪光灯;Photo|照片;Light|光
        Portrait mode|人像模式;Photo|照片;Background|背景
        Sticker|贴图;Message|消息;Picture|图片
        Group chat|群聊;Message|消息;Friends|朋友
        Voice note|语音条;Message|消息;Record|录制
        High score|最高分;Game|游戏;Points|分数
        Avatar|虚拟形象;Game|游戏;Character|角色
        Boss fight|首领战;Game|游戏;Enemy|敌人
        """,
        """
        Birthday candle|生日蜡烛;Cake|蛋糕;Blow|吹
        Surprise party|惊喜派对;Hide|躲起来;Secret|秘密
        Confetti cannon|彩纸礼炮;Pop|爆响;Paper|纸
        Red envelope|红包;Money|钱;New Year|新年
        Halloween|万圣节;Costume|变装;Candy|糖果
        Gift wrap|包装纸;Present|礼物;Ribbon|丝带
        Secret Santa|神秘圣诞老人;Gift|礼物;Exchange|交换
        Lantern|灯笼;Light|灯;Festival|节日
        Wish|愿望;Birthday|生日;Candles|蜡烛
        Surprise|惊喜;Birthday|生日;Secret|秘密
        Cake slice|蛋糕块;Birthday|生日;Cut|切
        Invitation|邀请函;Birthday|生日;Party|派对
        Bride|新娘;Wedding|婚礼;Dress|裙子
        Groom|新郎;Wedding|婚礼;Suit|西装
        Vows|誓言;Wedding|婚礼;Promise|承诺
        Honeymoon|蜜月;Wedding|婚礼;Trip|旅行
        Gift tag|礼品标签;Gift|礼物;Name|名字
        Unboxing|开箱;Gift|礼物;Open|打开
        Carol|颂歌;Christmas|圣诞节;Sing|唱
        Elf|小精灵;Christmas|圣诞节;Santa|圣诞老人
        Snowball|雪球;Christmas|圣诞节;Throw|扔
        Host|主人;Party|派对;Guests|客人
        Guest list|宾客名单;Party|派对;Names|名字
        Dress code|着装要求;Party|派对;Wear|穿
        Music request|点歌;Party|派对;DJ|打碟
        Parade|游行;Festival|节日;Street|街道
        Feast|盛宴;Festival|节日;Food|食物
        Diploma|文凭;Graduation|毕业;School|学校
        Gown|学位袍;Graduation|毕业;Wear|穿
        Speech|演讲;Graduation|毕业;Talk|讲话
        Class photo|班级照;Graduation|毕业;Camera|相机
        Congratulations|祝贺;Celebration|庆祝;Success|成功
        Reunion|重聚;Celebration|庆祝;Friends|朋友
        Trick or treat|不给糖就捣蛋;Halloween|万圣节;Candy|糖
        Vampire teeth|吸血鬼牙齿;Halloween|万圣节;Bite|咬
        Pumpkin pie|南瓜派;Halloween|万圣节;Bake|烘烤
        Spooky story|鬼故事;Halloween|万圣节;Scary|恐怖
        Resolution|新年计划;New Year|新年;Goal|目标
        Midnight|午夜;New Year|新年;Twelve|十二
        January|一月;New Year|新年;First|第一
        """,
        """
        Wizard|巫师;Magic|魔法;Wand|魔杖
        Invisibility cloak|隐身衣;Hide|藏起来;See|看见
        Time machine|时光机;Future|未来;Past|过去
        Phoenix|凤凰;Ashes|灰烬;Fire|火焰
        Dragon egg|龙蛋;Hatch|孵化;Shell|蛋壳
        Portal|传送门;Teleport|瞬移;World|异世界
        Spell|咒语;Magic|魔法;Words|话语
        Curse|诅咒;Magic|魔法;Bad|坏
        Wand|魔棒;Magic|魔法;Wave|挥动
        Illusion|幻术;Magic|魔法;Trick|把戏
        Moat|护城河;Castle|城堡;Water|水
        Throne|王座;Castle|城堡;King|国王
        Dungeon|地牢;Castle|城堡;Prison|监狱
        Tower|塔;Castle|城堡;Tall|高
        Princess|公主;Fairy tale|童话;Crown|皇冠
        Prince|王子;Fairy tale|童话;Royal|王室
        Ogre|食人魔;Fairy tale|童话;Giant|巨人
        Fairy godmother|仙女教母;Fairy tale|童话;Wish|愿望
        Eyepatch|眼罩;Pirate|海盗;Eye|眼睛
        Treasure map|藏宝图;Pirate|海盗;X|叉号
        Parrot companion|鹦鹉伙伴;Pirate|海盗;Shoulder|肩膀
        Troll|巨魔;Monster|怪物;Bridge|桥
        Cyclops|独眼巨人;Monster|怪物;Eye|眼睛
        Yeti|雪怪;Monster|怪物;Snow|雪
        Black cat|黑猫;Witch|女巫;Pet|宠物
        Hex|魔咒;Witch|女巫;Spell|咒语
        Magic brew|魔药;Witch|女巫;Stir|搅拌
        Galaxy|星系;Space|太空;Stars|星星
        Moon base|月球基地;Space|太空;Astronaut|宇航员
        Wormhole|虫洞;Space|太空;Travel|穿越
        Martian|火星人;Space|太空;Red|红色
        Sidekick|助手;Hero|英雄;Partner|搭档
        Cape|披风;Hero|英雄;Fly|飞
        Secret identity|秘密身份;Hero|英雄;Mask|面具
        Superpower|超能力;Hero|英雄;Special|特殊
        Nightmare|噩梦;Dream|梦;Scary|吓人
        Daydream|白日梦;Dream|梦;Awake|醒着
        Sleepwalker|梦游者;Dream|梦;Night|夜晚
        Fantasy|幻想;Dream|梦;Imagine|想象
        Griffin|狮鹫;Myth|神话;Eagle|鹰
        """
    ]
}

private extension ExpansionQuestionBank {
    static let sync = [
        """
        The best thing about a day off?|休息日最棒的是什么？;Sleeping in|睡懒觉;Going out|出门玩;Having no plans|什么都不安排
        Which chore should disappear?|希望哪种家务消失？;Laundry|洗衣服;Dishes|洗碗;Cleaning the bathroom|清洁浴室
        What's worth paying extra for?|什么东西最值得多花钱买好的？;A good pillow|好枕头;Comfortable shoes|舒服的鞋;Noise-canceling headphones|降噪耳机
        Best sound to fall asleep to?|听着什么最容易睡着？;Rain|雨声;A show in the background|开着视频当背景音;Total silence|完全安静
        What ruins your morning fastest?|早上什么事最毁心情？;Oversleeping|睡过头;Phone not charged|手机忘了充电;Spilling your drink|把饮料洒身上了
        Which room do you spend the most time in?|家里哪个房间你待得最久？;Bedroom|卧室;Living room|客厅;Kitchen|厨房
        Best time of day to get work done?|一天里什么时候效率最高？;Morning|上午;Afternoon|下午;Late at night|深夜
        What do you always forget to bring?|出门最容易忘带什么？;Umbrella|雨伞;Charger|充电器;Reusable bag|环保袋
        Best way to unwind after a long day?|累了一天最想怎么放松？;Hot shower|洗个热水澡;Lying on the couch|瘫在沙发上;Scrolling on your phone|刷手机
        Which season has the best outfits?|哪个季节的穿搭最好看？;Spring|春天;Autumn|秋天;Winter|冬天
        What's the hardest alarm to wake up to?|什么时候的闹钟最难起？;Monday morning|周一早上;Rainy morning|下雨天早上;Cold winter morning|冬天的早上
        Best seat on a crowded subway?|地铁上最想抢哪个位置？;Corner seat|角落靠边位;Middle seat|中间座位;Standing by the door|靠门站着
        What makes a coffee shop great?|一家好咖啡馆最重要的是什么？;Comfy seats|座位舒服;Good drinks|饮品好喝;Quiet vibe|安静氛围
        Pick your ideal Sunday afternoon.|选一个最理想的周日下午。;Long nap|睡个大午觉;Cafe hangout|和朋友喝咖啡;Binge-watching a show|在家追剧
        Which errand feels like it takes forever?|哪种日常杂事最让人觉得漫长？;Waiting at the bank|去银行排队;Grocery shopping|去超市采购;Doing paperwork|填各种表格
        What's the best kind of compliment?|收到哪种夸奖最让人开心？;You look great today|今天状态真好;You're so funny|你太有趣了;You're really reliable|你真靠谱
        How early do you arrive for a meetup?|和朋友约饭你通常什么时候到？;Early|提前到;Right on time|踩点到;A few minutes late|晚几分钟
        What's the first thing you check in the morning?|早上醒来第一件事先看什么？;The time|看时间;Messages|看消息;The weather|看天气
        Best desk snack while working?|办公桌上最适合放什么零食？;Nuts|坚果;Cookies|饼干;Fruit|水果
        What instantly improves a bad day?|心情不好时什么最管用？;Good food|吃顿好的;A good laugh|大笑一场;A good sleep|睡一觉
        Ideal activity for a rainy Sunday?|下雨的周日 · 首选活动？;Cooking|做饭;Reading|阅读;Exploring|探索
        Preferred company for a rainy Sunday?|下雨的周日 · 最想和谁一起？;Nobody|独处;Friends|朋友;Family|家人
        Best soundtrack for a rainy Sunday?|下雨的周日 · 背景音乐？;Jazz|爵士;Pop|流行;Silence|安静
        Best treat for a rainy Sunday?|下雨的周日 · 奖励自己？;A nap|小睡;Cake|蛋糕;A movie|电影
        Ideal activity for a free lunch break?|空闲的午休 · 首选活动？;Reading|阅读;Exploring|探索;Cooking|做饭
        Preferred company for a free lunch break?|空闲的午休 · 最想和谁一起？;Friends|朋友;Family|家人;Nobody|独处
        Best soundtrack for a free lunch break?|空闲的午休 · 背景音乐？;Pop|流行;Silence|安静;Jazz|爵士
        Best treat for a free lunch break?|空闲的午休 · 奖励自己？;Cake|蛋糕;A movie|电影;A nap|小睡
        Ideal activity for a surprise day off?|意外假期 · 首选活动？;Exploring|探索;Cooking|做饭;Reading|阅读
        Preferred company for a surprise day off?|意外假期 · 最想和谁一起？;Family|家人;Nobody|独处;Friends|朋友
        Best soundtrack for a surprise day off?|意外假期 · 背景音乐？;Silence|安静;Jazz|爵士;Pop|流行
        Best treat for a surprise day off?|意外假期 · 奖励自己？;A movie|电影;A nap|小睡;Cake|蛋糕
        Ideal activity for a long weekend?|小长假 · 首选活动？;Cooking|做饭;Reading|阅读;Exploring|探索
        Preferred company for a long weekend?|小长假 · 最想和谁一起？;Nobody|独处;Friends|朋友;Family|家人
        Best soundtrack for a long weekend?|小长假 · 背景音乐？;Jazz|爵士;Pop|流行;Silence|安静
        Best treat for a long weekend?|小长假 · 奖励自己？;A nap|小睡;Cake|蛋糕;A movie|电影
        Ideal activity for a quiet evening?|安静的夜晚 · 首选活动？;Reading|阅读;Exploring|探索;Cooking|做饭
        Preferred company for a quiet evening?|安静的夜晚 · 最想和谁一起？;Friends|朋友;Family|家人;Nobody|独处
        Best soundtrack for a quiet evening?|安静的夜晚 · 背景音乐？;Pop|流行;Silence|安静;Jazz|爵士
        Best treat for a quiet evening?|安静的夜晚 · 奖励自己？;Cake|蛋糕;A movie|电影;A nap|小睡
        """,
        """
        Pick the last slice.|选你要吃的最后一块。;Pizza|披萨;Cheesecake|芝士蛋糕;Watermelon|西瓜
        Ideal movie snack?|看电影最想吃什么？;Popcorn|爆米花;Chips|薯片;Milk tea|奶茶
        Best cold drink on a hot day?|大热天最想喝什么冰饮？;Iced soda|冰可乐;Iced milk tea|冰奶茶;Iced lemonade|冰柠檬水
        Best street food smell?|路过哪种食物香味最让人走不动道？;Freshly baked bread|刚出炉的面包;BBQ skewers|烤串;Fried chicken|炸鸡
        Best late-night craving?|半夜饿了最想吃什么夜宵？;BBQ skewers|烧烤;Fried chicken|炸鸡;Instant noodles|泡面
        Best breakfast staple?|最爱的早餐标配是什么？;Eggs & toast|煎蛋吐司;Baozi & soy milk|包子豆浆;Coffee & pastry|咖啡配面包
        Pick the ultimate comfort food.|选一样最治愈的美食。;Hot pot|火锅;Ramen|拉面;Mac & cheese|芝士焗意面
        How do you take your eggs?|鸡蛋你最爱怎么吃？;Scrambled|炒蛋;Sunny-side up|流心煎蛋;Soft-boiled|溏心煮蛋
        Best dipping sauce for fries?|薯条最绝的蘸酱是什么？;Ketchup|番茄酱;Cheese sauce|芝士酱;Ice cream|冰淇淋
        Pick one fruit forever.|一辈子只能吃一种水果选哪个？;Strawberry|草莓;Mango|芒果;Watermelon|西瓜
        Best ice cream flavor?|最经典的冰淇淋口味？;Vanilla|香草;Chocolate|巧克力;Matcha|抹茶
        Sweet or savory popcorn?|爆米花选甜的还是咸的？;Caramel sweet|焦糖甜味;Butter salty|黄油咸味;Half and half|混合双拼
        Best bubble tea topping?|奶茶里必加的小料是？;Tapioca pearls|珍珠;Coconut jelly|椰果;Cheese foam|芝士奶盖
        What's the best potato form?|土豆最好吃的形态是？;French fries|薯条;Mashed potatoes|土豆泥;Potato chips|薯片
        Best noodle dish?|最顶的面食是哪一种？;Beef noodle soup|牛肉面;Spaghetti Bolognese|番茄肉酱意面;Stir-fried noodles|炒面
        Best pizza topping?|披萨上最不能少的配料？;Pepperoni|意式辣香肠;Extra cheese|双倍芝士;Mushrooms|蘑菇
        Ideal weekend brunch drink?|周末早午餐最想喝什么？;Iced latte|冰拿铁;Fresh orange juice|鲜榨橙汁;Hot tea|热茶
        Best crunchy snack?|追剧最上头的脆零食？;Potato chips|薯片;Fried chicken|炸鸡;Crackers|苏打饼干
        Which dessert wins every time?|饭后甜点选哪个最稳？;Tiramisu|提拉米苏;Brownie|布朗尼;Pudding|布丁
        Best spicy level at hot pot?|吃火锅你通常选什么辣度？;Mild|微辣;Medium|中辣;Non-spicy broth|清汤番茄锅
        Must-have flavor for a road trip meal?|自驾餐 · 必备口味？;Spicy|辣;Sweet|甜;Savory|咸鲜
        Best drink for a road trip meal?|自驾餐 · 首选饮料？;Tea|茶;Soda|汽水;Juice|果汁
        Main pick for a road trip meal?|自驾餐 · 主食选择？;Wrap|卷饼;Burger|汉堡;Rice bowl|盖饭
        Best finish for a road trip meal?|自驾餐 · 收尾甜点？;Fruit|水果;Cookies|饼干;Ice cream|冰淇淋
        Must-have flavor for a midnight feast?|午夜大餐 · 必备口味？;Sweet|甜;Savory|咸鲜;Spicy|辣
        Best drink for a midnight feast?|午夜大餐 · 首选饮料？;Soda|汽水;Juice|果汁;Tea|茶
        Main pick for a midnight feast?|午夜大餐 · 主食选择？;Burger|汉堡;Rice bowl|盖饭;Wrap|卷饼
        Best finish for a midnight feast?|午夜大餐 · 收尾甜点？;Cookies|饼干;Ice cream|冰淇淋;Fruit|水果
        Must-have flavor for a birthday lunch?|生日午餐 · 必备口味？;Savory|咸鲜;Spicy|辣;Sweet|甜
        Best drink for a birthday lunch?|生日午餐 · 首选饮料？;Juice|果汁;Tea|茶;Soda|汽水
        Main pick for a birthday lunch?|生日午餐 · 主食选择？;Rice bowl|盖饭;Wrap|卷饼;Burger|汉堡
        Best finish for a birthday lunch?|生日午餐 · 收尾甜点？;Ice cream|冰淇淋;Fruit|水果;Cookies|饼干
        Must-have flavor for a post-game snack?|赛后点心 · 必备口味？;Spicy|辣;Sweet|甜;Savory|咸鲜
        Best drink for a post-game snack?|赛后点心 · 首选饮料？;Tea|茶;Soda|汽水;Juice|果汁
        Main pick for a post-game snack?|赛后点心 · 主食选择？;Wrap|卷饼;Burger|汉堡;Rice bowl|盖饭
        Best finish for a post-game snack?|赛后点心 · 收尾甜点？;Fruit|水果;Cookies|饼干;Ice cream|冰淇淋
        Must-have flavor for a picnic basket?|野餐篮 · 必备口味？;Sweet|甜;Savory|咸鲜;Spicy|辣
        Best drink for a picnic basket?|野餐篮 · 首选饮料？;Soda|汽水;Juice|果汁;Tea|茶
        Main pick for a picnic basket?|野餐篮 · 主食选择？;Burger|汉堡;Rice bowl|盖饭;Wrap|卷饼
        Best finish for a picnic basket?|野餐篮 · 收尾甜点？;Cookies|饼干;Ice cream|冰淇淋;Fruit|水果
        """,
        """
        Which animal would make the best roommate?|哪种动物最适合当室友？;Capybara|水豚;Rabbit|兔子;Penguin|企鹅
        Best animal to have on a team logo?|哪种动物最适合当队标？;Fox|狐狸;Owl|猫头鹰;Octopus|章鱼
        Which animal sound would you be best at imitating?|你最擅长模仿哪种动物的声音？;Dog|狗;Duck|鸭子;Cow|牛
        What animal would win a staring contest?|什么动物会赢下瞪眼比赛？;Owl|猫头鹰;Cat|猫;Lizard|蜥蜴
        Which animal would you travel to see?|最想专门去一趟看哪种动物？;Whale|鲸鱼;Penguin|企鹅;Panda|熊猫
        Best pet for a small apartment?|小户型最适合养什么宠物？;Cat|猫;Hamster|仓鼠;Goldfish|金鱼
        Which animal looks the happiest?|哪种动物看起来最开心？;Quokka|短尾矮袋鼠;Golden retriever|金毛犬;Dolphin|海豚
        Which animal would be the best detective?|哪种动物最适合当侦探？;Fox|狐狸;Cat|猫;Bloodhound|寻血猎犬
        Pick an animal to ride to work.|选一种动物当通勤坐骑。;Horse|骏马;Giant eagle|巨鹰;Bear|大熊
        Which animal has the best style?|哪种动物自带最酷穿搭？;Penguin|企鹅;Zebra|斑马;Peacock|孔雀
        Cutest baby animal?|哪种动物幼崽最可爱？;Puppy|小奶狗;Kitten|小奶猫;Baby panda|熊猫宝宝
        Which animal would be the worst roommate?|哪种动物最不适合当室友？;Rooster|大公鸡;Raccoon|浣熊;Elephant|大象
        Best animal to talk to for one day?|如果能和一种动物聊天一天选谁？;Dog|狗;Cat|猫;Dolphin|海豚
        Which animal would rule the office?|哪种动物最像办公室老板？;Lion|狮子;Cat|猫;Owl|猫头鹰
        Coolest sea creature?|海洋里最酷的生物是？;Orca|虎鲸;Octopus|章鱼;Manta ray|蝠鲼
        Which bird is the smartest?|你觉得哪种鸟最聪明？;Crow|乌鸦;Parrot|鹦鹉;Owl|猫头鹰
        Best sleepyhead animal?|哪种动物最符合“摆烂睡觉大师”？;Koala|考拉;Sloth|树懒;Cat|猫
        Which animal would make the best bodyguard?|哪种动物最适合当保镖？;Gorilla|大猩猩;Tiger|老虎;Grizzly bear|灰熊
        Fastest animal you'd want to watch live?|最想现场看哪种动物全速奔跑？;Cheetah|猎豹;Horse|赛马;Falcon|游隼
        Which animal belongs in a cartoon?|哪种动物最自带喜剧效果？;Duck|鸭子;Penguin|企鹅;Raccoon|浣熊
        Best star for a team mascot?|队伍吉祥物 · 主角首选？;Panther|黑豹;Otter|水獭;Eagle|鹰
        Winning trait for a team mascot?|队伍吉祥物 · 最吸引人的特点？;Speed|速度;Cuteness|可爱;Intelligence|聪明
        Best pair for a team mascot?|队伍吉祥物 · 最佳搭档？;Two cubs|两只幼兽;Wolf and fox|狼和狐狸;Cat and bird|猫和鸟
        Best color for a team mascot?|队伍吉祥物 · 主色调？;Gold|金色;White|白色;Black|黑色
        Best star for a cartoon sidekick?|卡通搭档 · 主角首选？;Otter|水獭;Eagle|鹰;Panther|黑豹
        Winning trait for a cartoon sidekick?|卡通搭档 · 最吸引人的特点？;Cuteness|可爱;Intelligence|聪明;Speed|速度
        Best pair for a cartoon sidekick?|卡通搭档 · 最佳搭档？;Wolf and fox|狼和狐狸;Cat and bird|猫和鸟;Two cubs|两只幼兽
        Best color for a cartoon sidekick?|卡通搭档 · 主色调？;White|白色;Black|黑色;Gold|金色
        Best star for a zoo poster?|动物园海报 · 主角首选？;Eagle|鹰;Panther|黑豹;Otter|水獭
        Winning trait for a zoo poster?|动物园海报 · 最吸引人的特点？;Intelligence|聪明;Speed|速度;Cuteness|可爱
        Best pair for a zoo poster?|动物园海报 · 最佳搭档？;Cat and bird|猫和鸟;Two cubs|两只幼兽;Wolf and fox|狼和狐狸
        Best color for a zoo poster?|动物园海报 · 主色调？;Black|黑色;Gold|金色;White|白色
        Best star for a plush toy?|毛绒玩具 · 主角首选？;Panther|黑豹;Otter|水獭;Eagle|鹰
        Winning trait for a plush toy?|毛绒玩具 · 最吸引人的特点？;Speed|速度;Cuteness|可爱;Intelligence|聪明
        Best pair for a plush toy?|毛绒玩具 · 最佳搭档？;Two cubs|两只幼兽;Wolf and fox|狼和狐狸;Cat and bird|猫和鸟
        Best color for a plush toy?|毛绒玩具 · 主色调？;Gold|金色;White|白色;Black|黑色
        Best star for a wildlife documentary?|野生动物纪录片 · 主角首选？;Otter|水獭;Eagle|鹰;Panther|黑豹
        Winning trait for a wildlife documentary?|野生动物纪录片 · 最吸引人的特点？;Cuteness|可爱;Intelligence|聪明;Speed|速度
        Best pair for a wildlife documentary?|野生动物纪录片 · 最佳搭档？;Wolf and fox|狼和狐狸;Cat and bird|猫和鸟;Two cubs|两只幼兽
        Best color for a wildlife documentary?|野生动物纪录片 · 主色调？;White|白色;Black|黑色;Gold|金色
        """,
        """
        Pick your perfect long weekend.|选一个理想的长周末。;A beach|海滩;A mountain cabin|山间小屋;A new city|陌生城市
        What's the worst part of a flight?|坐飞机最受不了哪件事？;Crying baby|小孩一直哭;Delayed takeoff|航班延误;No legroom|座位太挤
        First thing you do when you reach a hotel?|到了酒店第一件事做什么？;Jump on the bed|先躺床上;Take a shower|先洗个澡;Check out the view|先看窗外风景
        What should a travel photo always include?|旅行照片里总要有什么？;The group|同行伙伴;The view|风景;Food|美食
        One souvenir only. What comes home?|只能带一件纪念品。你带什么？;Postcard|明信片;Local snack|当地零食;Fridge magnet|冰箱贴
        Window seat or aisle seat?|坐飞机选靠窗还是靠过道？;Window|靠窗;Aisle|靠过道;Exit row|紧急出口大空间
        Best way to explore a new city?|逛一座陌生城市最好的方式？;Walking|暴走漫步;Renting a bike|骑车穿梭;Taking the metro|坐地铁打卡
        What's your travel planning style?|你是哪种旅行规划派？;Detailed schedule|精确到小时的攻略;Loose wishlist|列几个想去的地方;Total wing-it|走到哪算哪
        Best kind of vacation?|最理想的度假类型？;Food tour|纯吃喝美食游;Nature retreat|山海自然躺平;Theme park|乐园狂欢游
        Most essential item in a carry-on?|随身行李最不能少什么？;Power bank|充电宝;Neck pillow|U 型枕;Headphones|降噪耳机
        Best road trip seat?|自驾游最想坐哪个位置？;Driver|主驾;Passenger DJ|副驾点歌员;Backseat napper|后排睡觉
        What makes a hotel unforgettable?|酒店最加分的是什么？;Amazing breakfast|超丰盛早餐;Rooftop pool|无边泳池;City skyline view|落地窗夜景
        Best season to travel?|一年里最适合旅游的季节？;Spring|春季;Autumn|秋季;Winter|冬季
        Worst travel mishap?|哪种旅行意外最崩溃？;Lost luggage|行李丢了;Dead phone battery|手机彻底没电;Rain all week|连下七天雨
        Best place to take a group trip?|最适合一群朋友结伴去哪？;Beach resort|海岛度假;Ski cabin|滑雪木屋;Big foodie city|美食大都市
        How many photos do you take on a trip?|出门旅游你通常拍多少照片？;Hundreds every day|每天狂拍几百张;A few highlights|只拍精华几张;Mostly videos|主要录视频
        Best airport habit?|在机场候机最常做什么？;Grab coffee|买杯咖啡;Browse duty-free|逛免税店;People-watch|坐着发呆看人
        Train or plane for a 4-hour ride?|4 小时车程选高铁还是飞机？;High-speed train|高铁;Airplane|飞机;Road trip car|自己开车
        Best street to stroll at night?|晚上最喜欢逛哪种街区？;Night market|烟火气夜市;Waterfront boardwalk|海滨/江边步道;Old town alleys|古城老街
        What do you miss most after a long trip?|长途旅行回家后最想念什么？;Your own bed|自己的床;Home-cooked food|家里的饭;Your pet|家里的宠物
        Best base for a graduation trip?|毕业旅行 · 落脚点？;Hotel|酒店;Cabin|木屋;Camper|露营车
        Destination for a graduation trip?|毕业旅行 · 目的地？;Coast|海边;Mountains|山区;City|都市
        Travel style for a graduation trip?|毕业旅行 · 出行风格？;Luxury|奢华;Budget|省钱;Spontaneous|随性
        Main attraction for a graduation trip?|毕业旅行 · 最吸引人的项目？;Food|美食;Views|风景;Culture|文化
        Best base for a weekend escape?|周末短途游 · 落脚点？;Cabin|木屋;Camper|露营车;Hotel|酒店
        Destination for a weekend escape?|周末短途游 · 目的地？;Mountains|山区;City|都市;Coast|海边
        Travel style for a weekend escape?|周末短途游 · 出行风格？;Budget|省钱;Spontaneous|随性;Luxury|奢华
        Main attraction for a weekend escape?|周末短途游 · 最吸引人的项目？;Views|风景;Culture|文化;Food|美食
        Best base for a family reunion?|家庭团聚 · 落脚点？;Camper|露营车;Hotel|酒店;Cabin|木屋
        Destination for a family reunion?|家庭团聚 · 目的地？;City|都市;Coast|海边;Mountains|山区
        Travel style for a family reunion?|家庭团聚 · 出行风格？;Spontaneous|随性;Luxury|奢华;Budget|省钱
        Main attraction for a family reunion?|家庭团聚 · 最吸引人的项目？;Culture|文化;Food|美食;Views|风景
        Best base for a solo adventure?|独自冒险 · 落脚点？;Hotel|酒店;Cabin|木屋;Camper|露营车
        Destination for a solo adventure?|独自冒险 · 目的地？;Coast|海边;Mountains|山区;City|都市
        Travel style for a solo adventure?|独自冒险 · 出行风格？;Luxury|奢华;Budget|省钱;Spontaneous|随性
        Main attraction for a solo adventure?|独自冒险 · 最吸引人的项目？;Food|美食;Views|风景;Culture|文化
        Best base for a honeymoon?|蜜月 · 落脚点？;Cabin|木屋;Camper|露营车;Hotel|酒店
        Destination for a honeymoon?|蜜月 · 目的地？;Mountains|山区;City|都市;Coast|海边
        Travel style for a honeymoon?|蜜月 · 出行风格？;Budget|省钱;Spontaneous|随性;Luxury|奢华
        Main attraction for a honeymoon?|蜜月 · 最吸引人的项目？;Views|风景;Culture|文化;Food|美食
        """,
        """
        Pick a soundtrack for a late-night drive.|深夜开车选什么音乐？;Jazz|爵士;Pop|流行;Rock|摇滚
        What makes any party playlist better?|什么能让聚会歌单更有意思？;Throwbacks|怀旧曲;Dance beats|舞曲;Sing-along hits|大合唱金曲
        What role do you want in a band?|如果组乐队，你想当什么？;Drums|鼓手;Lead vocals|主唱;Guitar|吉他手
        Best spot at an outdoor concert?|露天音乐会你最想站哪里？;Near the front|舞台前面;In the middle|观众中间;Near the back|靠后一些
        What's your go-to karaoke move?|去 KTV 你最常干嘛？;Hog the mic|当麦霸;Snack and cheer|干饭加鼓掌;Sing duets|找人对唱
        Best music for working out?|运动健身时最带感的音乐？;Hip-hop|说唱嘻哈;Electronic dance|电音舞曲;Rock|摇滚
        Best instrument to learn as an adult?|成年人最想学的一门乐器？;Guitar|吉他;Piano|钢琴;Drums|架子鼓
        Headphones or speakers at home?|在家听歌用耳机还是音箱？;Over-ear headphones|头戴式耳机;Bluetooth speaker|蓝牙音箱;Earbuds|入耳式耳机
        Best way to discover new songs?|你最常怎么发现新歌？;Short videos|刷短视频;Friends' recs|朋友推荐;Algorithm playlists|音乐软件日推
        Most iconic concert moment?|演唱会最让人起鸡皮疙瘩的瞬间？;Whole crowd singing|全场大合唱;Phone flashlights|全场手电筒星海;Surprise encore|惊喜返场安可
        Best soundtrack genre for studying?|学习/工作时最适合听什么？;Lo-fi beats|Lo-Fi 轻节奏;Classical piano|古典钢琴;Rain & white noise|雨声白噪音
        Which song era hits the hardest?|哪个年代的流行歌最耐听？;90s classics|90 年代经典;2000s hits|千禧年华语/欧美金曲;Latest chart toppers|当下最新热单
        Do you sing in the shower?|你会在洗澡时唱歌吗？;Full concert mode|开个人演唱会;Hum a little|偶尔哼两句;Never|从不唱
        Best live show besides a concert?|除了演唱会最想看哪种现场？;Stand-up comedy|脱口秀;Musical theater|音乐剧;Magic show|魔术秀
        Best music festival essential?|去音乐节最不能少什么？;Portable charger|充电宝;Comfy sneakers|好穿的运动鞋;Sunglasses|墨镜
        What makes a song instantly catchy?|一首歌最容易洗脑的部分是？;The chorus|副歌旋律;The beat|鼓点节奏;The lyrics|歌词共鸣
        If you had a walk-up theme song, what vibe?|如果你出场自带 BGM，选什么风格？;Epic movie score|史诗电影配乐;Upbeat funk|欢快放克;Chill jazz|慵懒爵士
        Best place to listen to music?|哪里听歌最有氛围？;On a train|坐火车看窗外;Late-night walk|深夜散步;Driving at sunset|傍晚开车
        How do you organize your music?|你怎么管理收藏的歌？;One giant liked list|全塞进“我喜欢”;Mood playlists|按心情建歌单;Search on demand|想听啥现搜
        Best dance floor classic?|派对舞池最能炸场的曲风？;Disco|复古迪斯科;K-pop|K-Pop 舞曲;EDM drop|电音高潮
        Best opening for a school concert?|校园演唱会 · 最佳开场？;Drums|鼓点;Dance|舞蹈;Solo|独唱
        Music style for a school concert?|校园演唱会 · 曲风？;Rock|摇滚;Soul|灵魂乐;Pop|流行
        Outfit for a school concert?|校园演唱会 · 服装？;All black|全黑;Sparkles|亮片;Casual|休闲
        Best finale for a school concert?|校园演唱会 · 最佳收尾？;High note|高音;Group bow|集体谢幕;Confetti|彩纸
        Best opening for a talent show?|才艺秀 · 最佳开场？;Dance|舞蹈;Solo|独唱;Drums|鼓点
        Music style for a talent show?|才艺秀 · 曲风？;Soul|灵魂乐;Pop|流行;Rock|摇滚
        Outfit for a talent show?|才艺秀 · 服装？;Sparkles|亮片;Casual|休闲;All black|全黑
        Best finale for a talent show?|才艺秀 · 最佳收尾？;Group bow|集体谢幕;Confetti|彩纸;High note|高音
        Best opening for an open mic?|开放麦 · 最佳开场？;Solo|独唱;Drums|鼓点;Dance|舞蹈
        Music style for an open mic?|开放麦 · 曲风？;Pop|流行;Rock|摇滚;Soul|灵魂乐
        Outfit for an open mic?|开放麦 · 服装？;Casual|休闲;All black|全黑;Sparkles|亮片
        Best finale for an open mic?|开放麦 · 最佳收尾？;Confetti|彩纸;High note|高音;Group bow|集体谢幕
        Best opening for a street performance?|街头演出 · 最佳开场？;Drums|鼓点;Dance|舞蹈;Solo|独唱
        Music style for a street performance?|街头演出 · 曲风？;Rock|摇滚;Soul|灵魂乐;Pop|流行
        Outfit for a street performance?|街头演出 · 服装？;All black|全黑;Sparkles|亮片;Casual|休闲
        Best finale for a street performance?|街头演出 · 最佳收尾？;High note|高音;Group bow|集体谢幕;Confetti|彩纸
        Best opening for a music video?|音乐短片 · 最佳开场？;Dance|舞蹈;Solo|独唱;Drums|鼓点
        Music style for a music video?|音乐短片 · 曲风？;Soul|灵魂乐;Pop|流行;Rock|摇滚
        Outfit for a music video?|音乐短片 · 服装？;Sparkles|亮片;Casual|休闲;All black|全黑
        Best finale for a music video?|音乐短片 · 最佳收尾？;Group bow|集体谢幕;Confetti|彩纸;High note|高音
        """,
        """
        Best casual sport with friends?|最适合跟朋友随便玩玩的运动？;Badminton|羽毛球;Bowling|保龄球;Table tennis|乒乓球
        Which Olympic event is most thrilling to watch?|看奥运会哪个项目最让人紧张？;Table tennis|乒乓球;Swimming|游泳;100m sprint|百米短跑
        Best way to celebrate after a workout?|运动完最爽的事是什么？;An ice-cold drink|喝一大口冰水;A hot shower|冲个热水澡;A huge meal|大吃一顿
        What makes the best team captain?|优秀队长最需要什么？;A cool head|冷静;Big energy|有感染力;A good plan|有计划
        Which sport should be on the big screen?|大屏幕上最想看哪种运动？;Basketball|篮球;Soccer|足球;Tennis|网球
        Best sport to play at the beach?|去海边最想玩什么运动？;Beach volleyball|沙滩排球;Frisbee|飞盘;Swimming|游泳
        Most impressive athletic skill?|哪种运动技能看起来最帅？;Slam dunk|扣篮;Backflip|后空翻;Bicycle kick|倒挂金钩
        Best way to stay active without a gym?|不去健身房最喜欢的锻炼方式？;Brisk walking|快走/散步;Cycling|骑行;Home yoga|居家瑜伽/跟练
        Hardest sport to learn from scratch?|从零开始最难上手的运动？;Ice skating|滑冰;Surfing|冲浪;Tennis|网球
        Best winter sport?|冬天最想尝试哪项运动？;Skiing|双板滑雪;Snowboarding|单板滑雪;Ice skating|滑冰
        Most fun backyard party game?|院子/草坪聚会最好玩的运动？;Cornhole|沙包投掷;Badminton|羽毛球;Tug of war|拔河
        Best time to exercise?|一天中什么时候锻炼最舒服？;Early morning|清晨;Late afternoon|傍晚;Night|晚上
        What keeps you motivated to work out?|坚持运动最大的动力是？;Friends joining|有朋友一起;Good music|听嗨歌;Tracking streaks|打卡记录
        Best sport to watch live in a stadium?|最值得去现场看的比赛？;Soccer|足球;Basketball|篮球;Formula 1|F1 赛车
        Which mini-game gets the most competitive?|哪种休闲项目最容易玩红眼？;Bowling|保龄球;Table tennis|乒乓球;Pool / Billiards|台球
        Best post-game hangout?|打完球最适合干嘛？;BBQ & cold drinks|撸串喝冰饮;Bubble tea run|买奶茶;Stretch & collapse|直接躺平聊天
        Most relaxing outdoor activity?|最放松的户外活动？;Hiking|轻徒步;Kayaking|划皮划艇;Biking by a lake|环湖骑行
        Best gym equipment?|健身房最常练哪个？;Treadmill|跑步机;Dumbbells|哑铃;Rowing machine|划船机
        Which sport needs the best reflexes?|哪项运动最考验反应速度？;Table tennis|乒乓球;Fencing|击剑;Badminton|羽毛球
        Best sports movie vibe?|最爱看哪种体育题材？;Underdog comeback|草根逆袭;Team rivalry|宿敌对决;Olympic glory|奥运夺冠
        Best sport for a friendly match?|友谊赛 · 首选项目？;Tennis|网球;Soccer|足球;Basketball|篮球
        Setting for a friendly match?|友谊赛 · 场地？;Beach|沙滩;Arena|场馆;Park|公园
        Best role for a friendly match?|友谊赛 · 最想担当？;Player|选手;Coach|教练;Spectator|观众
        Best reward for a friendly match?|友谊赛 · 最想获得？;Medal|奖牌;Team photo|合照;Pizza|披萨
        Best sport for a charity event?|慈善运动会 · 首选项目？;Soccer|足球;Basketball|篮球;Tennis|网球
        Setting for a charity event?|慈善运动会 · 场地？;Arena|场馆;Park|公园;Beach|沙滩
        Best role for a charity event?|慈善运动会 · 最想担当？;Coach|教练;Spectator|观众;Player|选手
        Best reward for a charity event?|慈善运动会 · 最想获得？;Team photo|合照;Pizza|披萨;Medal|奖牌
        Best sport for a school tournament?|校内比赛 · 首选项目？;Basketball|篮球;Tennis|网球;Soccer|足球
        Setting for a school tournament?|校内比赛 · 场地？;Park|公园;Beach|沙滩;Arena|场馆
        Best role for a school tournament?|校内比赛 · 最想担当？;Spectator|观众;Player|选手;Coach|教练
        Best reward for a school tournament?|校内比赛 · 最想获得？;Pizza|披萨;Medal|奖牌;Team photo|合照
        Best sport for a televised final?|电视直播的决赛 · 首选项目？;Tennis|网球;Soccer|足球;Basketball|篮球
        Setting for a televised final?|电视直播的决赛 · 场地？;Beach|沙滩;Arena|场馆;Park|公园
        Best role for a televised final?|电视直播的决赛 · 最想担当？;Player|选手;Coach|教练;Spectator|观众
        Best reward for a televised final?|电视直播的决赛 · 最想获得？;Medal|奖牌;Team photo|合照;Pizza|披萨
        Best sport for a holiday workout?|假期锻炼 · 首选项目？;Soccer|足球;Basketball|篮球;Tennis|网球
        Setting for a holiday workout?|假期锻炼 · 场地？;Arena|场馆;Park|公园;Beach|沙滩
        Best role for a holiday workout?|假期锻炼 · 最想担当？;Coach|教练;Spectator|观众;Player|选手
        Best reward for a holiday workout?|假期锻炼 · 最想获得？;Team photo|合照;Pizza|披萨;Medal|奖牌
        """,
        """
        What's the best kind of weather?|最喜欢哪种天气？;Bright sun|晴空;Light rain|小雨;Fresh snow|新雪
        Pick a place to watch the sunrise.|去哪里看日出？;Beach|海边;Hilltop|山顶;Quiet lake|安静的湖边
        What would you plant first?|你会先种什么？;Tomatoes|西红柿;Mint|薄荷;Sunflowers|向日葵
        Best way to spend a sunny afternoon in a park?|晴天下午去公园最想干嘛？;Take a slow walk|慢慢散步;Lie on the grass|躺草坪上晒太阳;Have a picnic|铺垫子野餐
        Which view takes your breath away most?|哪种自然风景最让你震撼？;A starry sky|满天繁星;A glowing sunset|火烧云日落;Snow-capped peaks|雪山
        Best outdoor smell?|大自然里最好闻的味道？;After rain|雨后泥土清香;Ocean breeze|海风咸味;Pine forest|松树林木香
        Most magical natural phenomenon?|最想亲眼看一次的自然奇观？;Northern Lights|极光;Meteor shower|流星雨;Total solar eclipse|日全食
        Best tree to sit under?|夏天最适合坐在哪种树下乘凉？;Big oak tree|大橡树;Willow by water|水边垂柳;Cherry blossom|樱花树
        Mountain person or ocean person?|你是山系还是海系？;Ocean & beach|大海沙滩;Mountains & forests|山野森林;Lakes & rivers|湖泊溪流
        Best sound in nature?|大自然里最治愈的声音？;Ocean waves|海浪声;Rain on leaves|雨打树叶;Crackling campfire|篝火噼啪声
        Best flower to brighten a room?|房间里插什么花最好看？;Sunflowers|向日葵;Tulips|郁金香;Roses|玫瑰
        Best time to be outdoors?|一天里户外最美的时刻？;Golden hour sunset|日落黄金时刻;Crisp early morning|清晨微风;Starry midnight|满天星河的深夜
        Pick a dream national park scene.|选一个梦想中的自然风光。;Waterfalls & cliffs|悬崖瀑布;Snowy peaks|雪山冰川;Desert canyons|沙漠峡谷
        Best picnic food?|公园野餐必带的食物？;Sandwiches|三明治;Fresh fruit|鲜切水果;Fried chicken|炸鸡
        Most relaxing weather to stay inside?|待在家里最舒服的窗外天气？;Heavy rainstorm|窗外瓢泼大雨;Gentle snow|窗外下大雪;Cool autumn wind|凉爽秋风
        Best season for photography?|哪个季节随手拍都出片？;Autumn foliage|金秋落叶;Spring blossoms|春日花海;Winter snow|冬日雪景
        What would you forage for?|去森林里最想体验采摘什么？;Wild berries|野莓;Mushrooms|蘑菇;Chestnuts|板栗
        Best sky color?|天空什么颜色最让你忍不住拍照？;Pink sunset|粉色晚霞;Deep starry indigo|深蓝星空;Rainbow after rain|雨后彩虹
        Best water activity?|夏天玩水最喜欢？;Snorkeling|浮潜;Rafting|漂流;Paddleboarding|桨板
        If you lived off-grid, where?|如果隐居自然一个月选哪里？;Forest cabin|森林木屋;Beach hut|海边小屋;Mountain chalet|雪山木屋
        Best backdrop for a nature photo?|自然摄影 · 最佳背景？;Lake|湖泊;Forest|森林;Desert|沙漠
        Best light for a nature photo?|自然摄影 · 最佳光线？;Dawn|黎明;Noon|中午;Sunset|黄昏
        Best season for a nature photo?|自然摄影 · 季节？;Spring|春天;Autumn|秋天;Winter|冬天
        Best wildlife cameo for a nature photo?|自然摄影 · 最想见的动物？;Deer|鹿;Owl|猫头鹰;Fox|狐狸
        Best backdrop for a camping trip?|露营旅行 · 最佳背景？;Forest|森林;Desert|沙漠;Lake|湖泊
        Best light for a camping trip?|露营旅行 · 最佳光线？;Noon|中午;Sunset|黄昏;Dawn|黎明
        Best season for a camping trip?|露营旅行 · 季节？;Autumn|秋天;Winter|冬天;Spring|春天
        Best wildlife cameo for a camping trip?|露营旅行 · 最想见的动物？;Owl|猫头鹰;Fox|狐狸;Deer|鹿
        Best backdrop for a hiking trail?|徒步路线 · 最佳背景？;Desert|沙漠;Lake|湖泊;Forest|森林
        Best light for a hiking trail?|徒步路线 · 最佳光线？;Sunset|黄昏;Dawn|黎明;Noon|中午
        Best season for a hiking trail?|徒步路线 · 季节？;Winter|冬天;Spring|春天;Autumn|秋天
        Best wildlife cameo for a hiking trail?|徒步路线 · 最想见的动物？;Fox|狐狸;Deer|鹿;Owl|猫头鹰
        Best backdrop for a landscape painting?|风景画 · 最佳背景？;Lake|湖泊;Forest|森林;Desert|沙漠
        Best light for a landscape painting?|风景画 · 最佳光线？;Dawn|黎明;Noon|中午;Sunset|黄昏
        Best season for a landscape painting?|风景画 · 季节？;Spring|春天;Autumn|秋天;Winter|冬天
        Best wildlife cameo for a landscape painting?|风景画 · 最想见的动物？;Deer|鹿;Owl|猫头鹰;Fox|狐狸
        Best backdrop for a nature film?|自然电影 · 最佳背景？;Forest|森林;Desert|沙漠;Lake|湖泊
        Best light for a nature film?|自然电影 · 最佳光线？;Noon|中午;Sunset|黄昏;Dawn|黎明
        Best season for a nature film?|自然电影 · 季节？;Autumn|秋天;Winter|冬天;Spring|春天
        Best wildlife cameo for a nature film?|自然电影 · 最想见的动物？;Owl|猫头鹰;Fox|狐狸;Deer|鹿
        """,
        """
        What daily task do you wish a robot did for you?|最想让机器人替你干哪件事？;Cooking|做饭;Cleaning|打扫卫生;Commuting|开车通勤
        Pick one phone feature to improve.|最想提升哪个手机功能？;Battery life|续航;Camera|拍照;Storage|存储
        What do you most often search for?|平时最常搜索什么？;Recipes|菜谱;Directions|路线;Answers to random questions|冷知识
        What's the best use of a tiny robot?|小机器人最好用来做什么？;Find lost things|找东西;Deliver snacks|送零食;Play music|放音乐
        No Wi-Fi for an hour. What do you do?|断网一小时，你会干嘛？;Take a nap|补个觉;Go for a walk|出门散步;Read a book|看书
        Most used app on your phone?|你手机里每天用最久的 App 是？;Messaging|聊天软件;Short video|短视频;Music|音乐软件
        Dark mode or light mode?|手机界面你用深色还是浅色？;Always dark|永远深色;Always light|永远浅色;Auto by time|随日落自动切换
        How full is your phone storage?|你手机相册和存储现在什么状态？;Almost full|常年爆满警告;Half full|用了一半左右;Super clean|非常宽裕
        What drains your battery fastest?|手机掉电最快通常是因为？;Videos & games|刷视频打游戏;Maps & GPS|出门开导航;Camera & photos|狂拍照录视频
        Best smart home gadget?|家里最值得买的智能设备？;Robot vacuum|扫地机器人;Smart speaker|智能音箱;Smart lights|智能感应灯
        How many unread notifications do you have?|你手机桌面的小红点状态是？;Zero — clear them all|强迫症全清零;A handful|留着几个重要的;Hundreds+|几百上千不管了
        Best way to reply to a text?|回朋友消息你最常用？;Short text|简短打字;Voice note|发语音;Memes & stickers|斗图发表情包
        Which tech upgrade feels best?|换新设备哪个升级最爽？;Faster charging|超级快充;Better screen|高刷好屏幕;Bigger storage|超大内存
        Most annoying tech problem?|哪种数码故障最让人抓狂？;Slow Wi-Fi|Wi-Fi 转圈卡顿;Forgotten password|死活想不起密码;Broken cable|充电线接触不良
        Best device for watching movies?|看电影你最喜欢用什么屏幕？;TV|大电视;Tablet|平板电脑;Laptop|笔记本电脑
        How do you name your alarms?|你怎么设手机闹钟？;Five alarms in a row|连设五六个夺命闹钟;One and done|只设一个准时起;Custom funny labels|每个都写搞笑备注
        Best use of AI in daily life?|日常用 AI 你最常干嘛？;Ask random questions|问各种百科问题;Draft & summarize|写文案做总结;Plan trips & meals|规划旅行和菜谱
        Wired or wireless headphones?|耳机党选有线还是无线？;Wireless earbuds|真无线蓝牙;Over-ear Bluetooth|头戴降噪;Classic wired|经典有线耳机
        What's your phone wallpaper?|你的手机锁屏壁纸通常是？;Travel photo|旅行风景照;Pet or loved ones|宠物或亲友;Minimalist art|极简纯色/插画
        First thing you pack for a tech bag?|数码收纳包里必装什么？;Power bank|充电宝;Earbuds|耳机;Multi-port charger|多口快充头
        Top priority for a new phone?|新手机 · 最看重？;Speed|速度;Price|价格;Looks|外观
        Color for a new phone?|新手机 · 配色？;Silver|银色;Black|黑色;Blue|蓝色
        Best extra for a new phone?|新手机 · 赠品？;Gift card|礼品卡;Case|保护套;Warranty|延保
        When to upgrade for a new phone?|新手机 · 换新时机？;Launch|首发;Sale|促销;Breakdown|旧的坏了
        Top priority for a gaming setup?|游戏设备 · 最看重？;Price|价格;Looks|外观;Speed|速度
        Color for a gaming setup?|游戏设备 · 配色？;Black|黑色;Blue|蓝色;Silver|银色
        Best extra for a gaming setup?|游戏设备 · 赠品？;Case|保护套;Warranty|延保;Gift card|礼品卡
        When to upgrade for a gaming setup?|游戏设备 · 换新时机？;Sale|促销;Breakdown|旧的坏了;Launch|首发
        Top priority for a laptop?|笔记本电脑 · 最看重？;Looks|外观;Speed|速度;Price|价格
        Color for a laptop?|笔记本电脑 · 配色？;Blue|蓝色;Silver|银色;Black|黑色
        Best extra for a laptop?|笔记本电脑 · 赠品？;Warranty|延保;Gift card|礼品卡;Case|保护套
        When to upgrade for a laptop?|笔记本电脑 · 换新时机？;Breakdown|旧的坏了;Launch|首发;Sale|促销
        Top priority for a smartwatch?|智能手表 · 最看重？;Speed|速度;Price|价格;Looks|外观
        Color for a smartwatch?|智能手表 · 配色？;Silver|银色;Black|黑色;Blue|蓝色
        Best extra for a smartwatch?|智能手表 · 赠品？;Gift card|礼品卡;Case|保护套;Warranty|延保
        When to upgrade for a smartwatch?|智能手表 · 换新时机？;Launch|首发;Sale|促销;Breakdown|旧的坏了
        Top priority for a digital camera?|数码相机 · 最看重？;Price|价格;Looks|外观;Speed|速度
        Color for a digital camera?|数码相机 · 配色？;Black|黑色;Blue|蓝色;Silver|银色
        Best extra for a digital camera?|数码相机 · 赠品？;Case|保护套;Warranty|延保;Gift card|礼品卡
        When to upgrade for a digital camera?|数码相机 · 换新时机？;Sale|促销;Breakdown|旧的坏了;Launch|首发
        """,
        """
        What's the best kind of birthday gift?|过生日最想收到哪种礼物？;Something practical|实用好物;A handwritten letter|手写信;A surprise experience|一场惊喜体验
        A guest arrives early. What do they help with?|客人早到了，请他们帮什么？;Music|放音乐;Drinks|准备饮料;Decorations|布置
        Best unexpected good news?|突然收到哪种好消息最开心？;A surprise day off|突然多放一天假;A free upgrade|免费升舱或升级;A refund you forgot about|一笔忘掉的退款
        What goes in the group photo?|聚会合照要加什么？;Props|小道具;A silly pose|搞怪姿势;Nothing extra|自然拍
        What should every party have?|派对最不能少什么？;A good playlist|好听的歌单;Snacks|零食;A group game|多人游戏
        Best holiday of the year?|一年里你最期待哪个节日？;New Year|新年/春节;Halloween|万圣节;Christmas|圣诞节
        Best party icebreaker?|聚会刚开场怎么破冰最快？;Party games|玩桌游/小游戏;Food & drinks|先吃喝开聊;Music & karaoke|放歌或 K 歌
        How do you prefer to celebrate your birthday?|过生日你最喜欢怎么过？;Big dinner with friends|约一大桌朋友聚餐;Cozy night with a few close ones|和三两好友小聚;A solo treat / trip|给自己放假去旅行
        Best party food for a big group?|人多聚会最省心又受欢迎的食物？;Pizza|披萨;Hot pot|火锅;Finger snacks & wings|炸鸡小吃拼盘
        Best gift when you don't know someone well?|不太熟的朋友送什么礼物最稳？;Gift card|礼品卡;Nice snacks or tea|精致零食/茶礼;Scented candle|香薰蜡烛
        Best New Year's Eve activity?|跨年夜最想怎么度过？;House party countdown|在家开派对倒数;Watch fireworks outside|出门看烟花;Cozy movie night|在家看电影吃大餐
        What makes a host awesome?|聚会主人最让人舒服的细节？;Plenty of snacks|零食饮料管够;Great playlist|音乐选得超好;Relaxed vibe|不催不赶很自在
        Best party photo timing?|聚会合照什么时候拍最好？;Right at the start|刚到妆容整齐时;When food arrives|上大菜举杯时;Late night chaos|玩嗨了之后
        Best way to wrap a gift?|送礼物你习惯怎么包装？;Gift bag|好看的礼袋;Classic wrapping paper|经典包装纸配丝带;Minimal box|简约礼盒
        Best decoration for instant party mood?|哪种装饰一挂上瞬间有派对感？;String lights|暖色串灯;Balloons|气球;Disco light|彩灯球
        Favorite wedding moment?|参加婚礼最喜欢的环节？;The banquet food|吃大席;Speeches & toasts|感人致辞;After-party games|互动小游戏
        Best dessert for a birthday?|生日甜品除了传统蛋糕还爱？;Ice cream cake|冰淇淋蛋糕;Cupcake tower|纸杯蛋糕塔;Fruit tart|水果塔
        When should you open birthday gifts?|收到生日礼物你习惯什么时候拆？;Right away|当场拆开开心;After the party|聚会结束慢慢拆;On the exact birthday|留到生日当天
        Best party theme?|主题派对你最想参加哪种？;Pajama night|睡衣派对;Retro 90s|复古 90 年代;Dress as a meme|模仿表情包/电影角色
        What's the best party favor to take home?|聚会散场带走什么伴手礼最开心？;Polaroid photos|拍立得合照;Leftover treats|打包的甜品零食;Small souvenir|可爱小纪念品
        Main event for a wedding reception?|婚宴 · 重头戏？;Dancing|跳舞;Games|游戏;Speeches|致辞
        Best decoration for a wedding reception?|婚宴 · 装饰？;Flowers|鲜花;Lights|灯串;Balloons|气球
        Best food style for a wedding reception?|婚宴 · 供餐方式？;Buffet|自助;Shared plates|合餐;Set menu|套餐
        Best venue for a wedding reception?|婚宴 · 地点？;Garden|花园;Roof terrace|天台;Ballroom|宴会厅
        Main event for a birthday bash?|生日派对 · 重头戏？;Games|游戏;Speeches|致辞;Dancing|跳舞
        Best decoration for a birthday bash?|生日派对 · 装饰？;Lights|灯串;Balloons|气球;Flowers|鲜花
        Best food style for a birthday bash?|生日派对 · 供餐方式？;Shared plates|合餐;Set menu|套餐;Buffet|自助
        Best venue for a birthday bash?|生日派对 · 地点？;Roof terrace|天台;Ballroom|宴会厅;Garden|花园
        Main event for a graduation party?|毕业派对 · 重头戏？;Speeches|致辞;Dancing|跳舞;Games|游戏
        Best decoration for a graduation party?|毕业派对 · 装饰？;Balloons|气球;Flowers|鲜花;Lights|灯串
        Best food style for a graduation party?|毕业派对 · 供餐方式？;Set menu|套餐;Buffet|自助;Shared plates|合餐
        Best venue for a graduation party?|毕业派对 · 地点？;Ballroom|宴会厅;Garden|花园;Roof terrace|天台
        Main event for a surprise reunion?|惊喜聚会 · 重头戏？;Dancing|跳舞;Games|游戏;Speeches|致辞
        Best decoration for a surprise reunion?|惊喜聚会 · 装饰？;Flowers|鲜花;Lights|灯串;Balloons|气球
        Best food style for a surprise reunion?|惊喜聚会 · 供餐方式？;Buffet|自助;Shared plates|合餐;Set menu|套餐
        Best venue for a surprise reunion?|惊喜聚会 · 地点？;Garden|花园;Roof terrace|天台;Ballroom|宴会厅
        Main event for a New Year party?|跨年派对 · 重头戏？;Games|游戏;Speeches|致辞;Dancing|跳舞
        Best decoration for a New Year party?|跨年派对 · 装饰？;Lights|灯串;Balloons|气球;Flowers|鲜花
        Best food style for a New Year party?|跨年派对 · 供餐方式？;Shared plates|合餐;Set menu|套餐;Buffet|自助
        Best venue for a New Year party?|跨年派对 · 地点？;Roof terrace|天台;Ballroom|宴会厅;Garden|花园
        """,
        """
        Pick a tiny superpower.|选一个小超能力。;Always find a seat|总能找到座位;Never lose a sock|袜子永远不丢;Know when rain will start|提前知道何时下雨
        What lives in a secret garden?|秘密花园里住着谁？;Talking fox|会说话的狐狸;Tiny dragon|小龙;Dancing mushrooms|跳舞的蘑菇
        Pick a holiday spot in a fairy tale.|在童话里选个度假地。;Cloud city|云中城;Underwater café|水下咖啡馆;Moving castle|会移动的城堡
        Choose a magical household item.|选一样魔法家居用品。;A bottomless fridge|永远吃不完的冰箱;A self-cleaning room|自动变整洁的房间;A floating rug|会漂浮的地毯
        If you had a pet dragon, what would you use it for?|如果你养了一只龙，最想让它干嘛？;Fly to skip traffic|载你飞避开堵车;Grill your BBQ|帮你喷火烤肉;Keep you warm in winter|冬天当巨型暖炉
        If you could teleport anywhere for lunch?|如果午饭能瞬移去任何地方吃？;Tokyo|东京;Paris|巴黎;Chengdu|成都
        Pick a fantasy pet.|选一只奇幻宠物。;Baby dragon|小火龙;Phoenix|小凤凰;Flying cat|长翅膀的猫
        Best superpower for daily convenience?|日常生活最实用的超能力？;Teleportation|瞬间移动;Pause time|时间暂停;Speak all languages|精通所有语言
        Where would you build a secret base?|你会把秘密基地建在哪里？;Inside a waterfall|瀑布后面;Up in the clouds|云端之上;Under the ocean|深海玻璃穹顶
        Pick a magical mode of transport.|选一种魔法交通工具。;Flying broomstick|飞天扫帚;Flying carpet|魔法飞毯;Giant cloud|筋斗云
        If toys came alive at night, what would they do?|如果玩具半夜会活过来，它们在干嘛？;Raid the fridge|偷翻冰箱;Throw a party|开秘密派对;Play video games|偷打游戏机
        Pick a fantasy class in an RPG.|进入奇幻冒险世界你选什么职业？;Mage|魔法师;Rogue|游侠/盗贼;Healer|治愈牧师
        Best magical potion to own one bottle of?|只有一瓶魔法药水你选哪种？;Liquid luck|福灵剂（好运）;Invisibility|隐身药水;Unlimited energy|永不疲惫药水
        What would a talking mirror tell you?|如果镜子会说话，你最想问它什么？;Today's luck|今天运气如何;Where my keys are|我丢的东西在哪;Who misses me|谁现在正想我
        Pick a time travel destination.|如果能坐一次时光机，去哪？;100 years in the future|100 年后的未来;Ancient Rome or Tang Dynasty|古代盛世;Your own childhood|回到自己童年
        Best fairy tale home?|最想住进哪种童话屋？;Treehouse village|精灵树屋;Gingerbread house|糖果屋;Glass tower|星空玻璃塔
        If you found a genie, what's wish #1?|捡到神灯，第一个愿望是什么？;Endless wealth|花不完的钱;Perfect health|永远健康;Master any skill instantly|瞬间学会任何技能
        Best superhero gadget?|最想拥有的超级英雄装备？;Iron suit|钢铁战衣;Web shooters|蛛丝发射器;Portal ring|传送门戒指
        If animals built a city, who's the mayor?|如果动物们建了座城市，谁当市长？;Owl|猫头鹰;Lion|狮子;Capybara|水豚
        Pick a magical weather event.|选一种奇幻天气。;Cotton candy clouds|棉花糖云;Glowing raindrops|发光雨滴;Floating bubbles|满天彩虹泡泡
        Best ruler for a wizard school?|魔法学校 · 统治者？;A child|小孩;A dragon|龙;A council|议会
        Best transport for a wizard school?|魔法学校 · 交通工具？;Portal|传送门;Flying horse|飞马;Airship|飞艇
        Biggest threat for a wizard school?|魔法学校 · 最大威胁？;Curse|诅咒;Storm|风暴;Invaders|入侵者
        Best companion for a wizard school?|魔法学校 · 最佳伙伴？;A fairy|精灵;A robot|机器人;A talking cat|会说话的猫
        Best ruler for a floating city?|浮空城 · 统治者？;A dragon|龙;A council|议会;A child|小孩
        Best transport for a floating city?|浮空城 · 交通工具？;Flying horse|飞马;Airship|飞艇;Portal|传送门
        Biggest threat for a floating city?|浮空城 · 最大威胁？;Storm|风暴;Invaders|入侵者;Curse|诅咒
        Best companion for a floating city?|浮空城 · 最佳伙伴？;A robot|机器人;A talking cat|会说话的猫;A fairy|精灵
        Best ruler for a secret kingdom?|秘密王国 · 统治者？;A council|议会;A child|小孩;A dragon|龙
        Best transport for a secret kingdom?|秘密王国 · 交通工具？;Airship|飞艇;Portal|传送门;Flying horse|飞马
        Biggest threat for a secret kingdom?|秘密王国 · 最大威胁？;Invaders|入侵者;Curse|诅咒;Storm|风暴
        Best companion for a secret kingdom?|秘密王国 · 最佳伙伴？;A talking cat|会说话的猫;A fairy|精灵;A robot|机器人
        Best ruler for a magic forest?|魔法森林 · 统治者？;A child|小孩;A dragon|龙;A council|议会
        Best transport for a magic forest?|魔法森林 · 交通工具？;Portal|传送门;Flying horse|飞马;Airship|飞艇
        Biggest threat for a magic forest?|魔法森林 · 最大威胁？;Curse|诅咒;Storm|风暴;Invaders|入侵者
        Best companion for a magic forest?|魔法森林 · 最佳伙伴？;A fairy|精灵;A robot|机器人;A talking cat|会说话的猫
        Best ruler for a moon colony?|月球基地 · 统治者？;A dragon|龙;A council|议会;A child|小孩
        Best transport for a moon colony?|月球基地 · 交通工具？;Flying horse|飞马;Airship|飞艇;Portal|传送门
        Biggest threat for a moon colony?|月球基地 · 最大威胁？;Storm|风暴;Invaders|入侵者;Curse|诅咒
        Best companion for a moon colony?|月球基地 · 最佳伙伴？;A robot|机器人;A talking cat|会说话的猫;A fairy|精灵
        """
    ]

    static let facts = [
        """
        Which color is at the top of a standard vertical traffic light?|标准竖排红绿灯最上面是什么颜色？;Red|红色;Green|绿色;Yellow|黄色
        On a standard six-sided die, what do any two opposite faces always add up to?|标准六面骰子相对的两面点数加起来一定是几？;7|7;6|6;8|8
        How many cards are in a standard deck of playing cards, excluding the jokers?|一副标准扑克牌去掉大小王一共有多少张？;52|52;54|54;48|48
        On a standard phone dial pad, which number is directly below 5?|在手机拨号键盘上，数字 5 正下方是哪个数字？;8|8;2|2;0|0
        Which of these months has exactly 30 days?|以下哪个月正好有 30 天？;June|六月;July|七月;February|二月
        How many degrees are in a right angle?|一个直角是多少度？;90°|90°;180°|180°;45°|45°
        Which direction does the Sun rise from?|太阳通常从哪个方向升起？;East|东方;West|西方;North|北方
        How many sides does a standard stop sign have?|标准停车让行标志（STOP）有几条边？;8|8 条;6|6 条;4|4 条
        Which month is the shortest month of the year?|一年中天数最少的是哪个月？;February|二月;April|四月;November|十一月
        What color do you get when you mix blue and yellow paint?|蓝色和黄色颜料混合在一起会变成什么颜色？;Green|绿色;Purple|紫色;Orange|橙色
        How many minutes are in a quarter of an hour?|一刻钟等于多少分钟？;15|15 分钟;25|25 分钟;20|20 分钟
        Which hand on an analog clock is shorter?|传统指针时钟上，哪根指针更短？;Hour hand|时针;Minute hand|分针;Second hand|秒针
        How many dots are on a single standard six-sided die in total?|一颗标准六面骰子的六个面加起来总共有多少个点？;21|21 个;24|24 个;18|18 个
        What is the boiling point of pure water at standard sea-level pressure?|标准大气压下，纯水的沸点是多少摄氏度？;100°C|100°C;90°C|90°C;120°C|120°C
        How many weeks are in one calendar year (rounded down)?|一年完整包含多少周？;52|52 周;48|48 周;56|56 周
        Which finger is traditionally used for a wedding ring in most Western cultures?|西方传统中，结婚戒指通常戴在左手的哪根手指上？;Ring finger|无名指;Middle finger|中指;Index finger|食指
        How many letters are in the modern English alphabet?|现代英语字母表一共有多少个字母？;26|26 个;24|24 个;28|28 个
        Which primary color is NOT in the RGB screen color model?|以下哪种颜色不属于屏幕显示的 RGB 三原色？;Yellow|黄色;Green|绿色;Blue|蓝色
        What shape is a standard honeycomb cell built by bees?|蜜蜂筑造的蜂巢单个格子是什么形状？;Hexagon|六边形;Pentagon|五边形;Octagon|八边形
        What does 'AM' stand for in 12-hour clock time?|12 小时制时间里的「AM」在拉丁语中原指什么？;Before noon|午夜至正午（上午）;After midnight only|仅限凌晨;After noon|正午之后
        Which room usually has an oven?|烤箱，哪个房间通常有？;Kitchen|厨房;Bathroom|浴室;Bedroom|卧室
        Which sense detects Thunder?|雷声，感知这些靠什么感官？;Hearing|听觉;Smell|嗅觉;Touch|触觉
        Which room usually has a Shower?|喷淋，哪个房间通常有？;Bathroom|浴室;Bedroom|卧室;Kitchen|厨房
        Which sense detects Perfume scent?|香水味，感知这些靠什么感官？;Smell|嗅觉;Touch|触觉;Hearing|听觉
        Which room usually has a Bedside table?|床头柜，哪个房间通常有？;Bedroom|卧室;Kitchen|厨房;Bathroom|浴室
        Which sense detects Roughness?|粗糙感，感知这些靠什么感官？;Touch|触觉;Hearing|听觉;Smell|嗅觉
        Which room usually has a Stove?|灶台，哪个房间通常有？;Kitchen|厨房;Bathroom|浴室;Bedroom|卧室
        Which sense detects A whisper?|耳语，感知这些靠什么感官？;Hearing|听觉;Smell|嗅觉;Touch|触觉
        Which room usually has a Bathtub?|浴缸，哪个房间通常有？;Bathroom|浴室;Bedroom|卧室;Kitchen|厨房
        Which sense detects Smoke odor?|烟味，感知这些靠什么感官？;Smell|嗅觉;Touch|触觉;Hearing|听觉
        Which room usually has a Pillowcase?|枕套，哪个房间通常有？;Bedroom|卧室;Kitchen|厨房;Bathroom|浴室
        Which sense detects Warmth?|温热，感知这些靠什么感官？;Touch|触觉;Hearing|听觉;Smell|嗅觉
        Which room usually has a Pantry cupboard?|食品柜，哪个房间通常有？;Kitchen|厨房;Bathroom|浴室;Bedroom|卧室
        Which sense detects A melody?|旋律，感知这些靠什么感官？;Hearing|听觉;Smell|嗅觉;Touch|触觉
        Which room usually has a Bath mat?|浴室防滑垫，哪个房间通常有？;Bathroom|浴室;Bedroom|卧室;Kitchen|厨房
        Which sense detects Coffee aroma?|咖啡香，感知这些靠什么感官？;Smell|嗅觉;Touch|触觉;Hearing|听觉
        Which room usually has a Bed frame?|床架，哪个房间通常有？;Bedroom|卧室;Kitchen|厨房;Bathroom|浴室
        Which sense detects A pinch?|被捏的感觉，感知这些靠什么感官？;Touch|触觉;Hearing|听觉;Smell|嗅觉
        Which room usually has a Range hood?|抽油烟机，哪个房间通常有？;Kitchen|厨房;Bathroom|浴室;Bedroom|卧室
        Which sense detects An echo?|回声，感知这些靠什么感官？;Hearing|听觉;Smell|嗅觉;Touch|触觉
        """,
        """
        Which spice is the world's most expensive by weight?|按重量算，世界上最贵的香料是哪种？;Saffron|藏红花;Vanilla|香草;Cinnamon|肉桂
        What usually makes bread dough rise?|通常什么会让面团发起来？;Yeast|酵母;Salt|盐;Olive oil|橄榄油
        Which of these is botanically classified as a berry?|从植物学上讲，以下哪种其实属于浆果？;Banana|香蕉;Strawberry|草莓;Raspberry|覆盆子
        What is the main ingredient used to ferment traditional Japanese miso?|传统日式味噌主要是由什么发酵制成的？;Soybeans|大豆;Seaweed|海带;Rice vinegar|米醋
        Which country is the world's largest producer of coffee beans?|世界上咖啡豆产量最高的国家是哪个？;Brazil|巴西;Colombia|哥伦比亚;Ethiopia|埃塞俄比亚
        Which fruit is dried to make raisins?|葡萄干是用哪种水果晒干制成的？;Grapes|葡萄;Plums|李子;Dates|枣子
        Which country is the birthplace of pizza Margherita?|玛格丽特披萨起源于哪个国家？;Italy|意大利;Greece|希腊;Spain|西班牙
        What is the main ingredient in traditional guacamole?|传统墨西哥鳄梨酱（Guacamole）的主要原料是什么？;Avocado|牛油果;Cucumber|黄瓜;Green peas|青豆
        Which vitamin are oranges and lemons most famous for providing?|橙子和柠檬最著名的营养素是哪种维生素？;Vitamin C|维生素 C;Vitamin D|维生素 D;Vitamin B12|维生素 B12
        Which grain is traditional sake brewed from?|日本传统清酒主要是由哪种谷物酿造的？;Rice|大米;Barley|大麦;Wheat|小麦
        Which nut is used to make classic Italian pesto sauce?|传统意式青酱（Pesto）里经典搭配的坚果是哪种？;Pine nuts|松子;Peanuts|花生;Cashews|腰果
        What gives chili peppers their spicy heat?|辣椒吃起来觉得辣，主要来自哪种化学物质？;Capsaicin|辣椒素;Caffeine|咖啡因;Citric acid|柠檬酸
        Which tea is made from the exact same plant (Camellia sinensis) as black tea?|绿茶和红茶其实来自同一种茶树吗？以下哪种和红茶同源？;Green tea|绿茶;Chamomile tea|洋甘菊茶;Peppermint tea|薄荷茶
        What is tofu made from?|豆腐主要是用什么原料制成的？;Soybeans|大豆;Chickpeas|鹰嘴豆;Rice flour|糯米粉
        Which part of the plant is a potato?|我们吃的土豆属于植物的哪一部分？;Underground stem (tuber)|地下块茎;Fruit|果实;Flower bud|花蕾
        What dairy product is traditionally used to make tiramisu?|正宗提拉米苏里使用的核心奶酪是哪种？;Mascarpone|马斯卡彭奶酪;Cheddar|切达奶酪;Feta|菲达奶酪
        Which fruit has its seeds on the outside?|以下哪种常见水果的“小籽”长在果实表面？;Strawberry|草莓;Kiwi|猕猴桃;Apple|苹果
        Which country is famous for inventing croissants in their modern French bakery form?|现代酥皮可颂面包（Croissant）以哪个国家的烘焙闻名世界？;France|法国;Belgium|比利时;Portugal|葡萄牙
        What is the main ingredient in hummus?|中东鹰嘴豆泥（Hummus）的主要原料是什么？;Chickpeas|鹰嘴豆;Black beans|黑豆;Lentils|扁豆
        Which popular drink gets its natural caffeine from roasted seeds inside red cherries?|哪种热门饮品是从红色果实的烘焙种子中提取风味与咖啡因的？;Coffee|咖啡;Matcha|抹茶;Cocoa|可可
        Which plant gives us Semolina?|粗粒小麦粉，哪种植物能制成？;Wheat|小麦;Soybean|大豆;Corn|玉米
        Which part of the plant is a Carrot?|胡萝卜，吃的主要是植物的哪个部位？;Root|根;Leaf|叶;Fruit|果实
        Which plant gives us Tofu?|豆腐，哪种植物能制成？;Soybean|大豆;Corn|玉米;Wheat|小麦
        Which part of the plant is a Spinach leaf?|菠菜，吃的主要是植物的哪个部位？;Leaf|叶;Fruit|果实;Root|根
        Which plant gives us Polenta?|意式玉米糊，哪种植物能制成？;Corn|玉米;Wheat|小麦;Soybean|大豆
        Which part of the plant is a Tomato?|番茄，吃的主要是植物的哪个部位？;Fruit|果实;Root|根;Leaf|叶
        Which grain is traditionally used for couscous?|传统古斯米由哪种谷物制成？;Wheat|小麦;Soybean|大豆;Corn|玉米
        Which part of the plant is a Beetroot?|甜菜根，吃的主要是植物的哪个部位？;Root|根;Leaf|叶;Fruit|果实
        Which plant gives us Tempeh?|天贝，哪种植物能制成？;Soybean|大豆;Corn|玉米;Wheat|小麦
        Which part of the plant is a Kale leaf?|羽衣甘蓝，吃的主要是植物的哪个部位？;Leaf|叶;Fruit|果实;Root|根
        Which plant gives us Popcorn?|爆米花，哪种植物能制成？;Corn|玉米;Wheat|小麦;Soybean|大豆
        Which part of the plant is a Cucumber?|黄瓜，吃的主要是植物的哪个部位？;Fruit|果实;Root|根;Leaf|叶
        Which plant gives us Durum pasta?|传统硬质意面，哪种植物能制成？;Wheat|小麦;Soybean|大豆;Corn|玉米
        Which part of the plant is a Radish?|萝卜，吃的主要是植物的哪个部位？;Root|根;Leaf|叶;Fruit|果实
        Which plant gives us Soy milk?|豆浆，哪种植物能制成？;Soybean|大豆;Corn|玉米;Wheat|小麦
        Which part of the plant is a Lettuce leaf?|生菜叶，吃的主要是植物的哪个部位？;Leaf|叶;Fruit|果实;Root|根
        Which plant gives us Cornmeal?|玉米面，哪种植物能制成？;Corn|玉米;Wheat|小麦;Soybean|大豆
        Which part of the plant is a Bell pepper?|甜椒，吃的主要是植物的哪个部位？;Fruit|果实;Root|根;Leaf|叶
        Which plant is traditionally used to make bulgur pilaf?|传统布格麦饭的主料来自哪种植物？;Wheat|小麦;Soybean|大豆;Corn|玉米
        Which part of the plant is a Parsnip?|欧防风根，吃的主要是植物的哪个部位？;Root|根;Leaf|叶;Fruit|果实
        """,
        """
        Which mammal is capable of true sustained flight?|以下哪种哺乳动物能真正持续飞行？;Bat|蝙蝠;Flying squirrel|鼯鼠;Penguin|企鹅
        Which animal is famous for building dams?|哪种动物以筑坝闻名？;Beaver|河狸;Squirrel|松鼠;Otter|水獭
        Which is a mammal?|哪个是哺乳动物？;Dolphin|海豚;Clownfish|小丑鱼;Seahorse|海马
        What color is a polar bear's skin underneath its white fur?|北极熊白色毛发下面的皮肤是什么颜色？;Black|黑色;Pink|粉色;White|白色
        Which bird is the only one that can fly backward?|哪种鸟是唯一能真正倒着飞的鸟？;Hummingbird|蜂鸟;Eagle|老鹰;Swallow|燕子
        What is the largest living mammal on Earth?|地球上现存体型最大的哺乳动物是什么？;Blue whale|蓝鲸;African elephant|非洲象;Giraffe|长颈鹿
        What is a group of lions called?|一群狮子在英文和动物学中通常称为什么？;Pride|狮群（Pride）;Pack|狼群式（Pack）;Flock|鸟群式（Flock）
        Which land animal is the fastest sprinter?|陆地上短跑速度最快的动物是？;Cheetah|猎豹;Lion|狮子;Gazelle|瞪羚
        How many legs does a spider have?|一只蜘蛛有几条腿？;8|8 条;6|6 条;10|10 条
        Which animal is known for carrying its baby in a pouch?|哪种动物以把宝宝装在育儿袋里闻名？;Kangaroo|袋鼠;Panda|熊猫;Otter|水獭
        What do giant pandas eat for over 95% of their diet?|大熊猫日常饮食中超过 95% 是什么？;Bamboo|竹子;Eucalyptus|桉树叶;Berries|浆果
        Which bird is the largest living bird by height and weight?|世界上现存最高、最重的鸟是什么？;Ostrich|鸵鸟;Albatross|信天翁;Emperor penguin|帝企鹅
        What is a baby frog called?|青蛙刚孵化出来的幼体叫什么？;Tadpole|蝌蚪;Caterpillar|毛毛虫;Larva|蝇蛆
        Which animal can change its skin color to communicate and blend in?|哪种爬行动物以改变体色而闻名？;Chameleon|变色龙;Iguana|鬣蜥;Gecko|壁虎
        Where do penguins naturally live in the wild?|野生企鹅主要分布在地球的哪一半球？;Southern Hemisphere|南半球;Arctic Circle|北极圈;Sahara coast|撒哈拉沿岸
        Which animal has the longest neck in the animal kingdom?|动物界中脖子最长的动物是？;Giraffe|长颈鹿;Camel|骆驼;Flamingo|火烈鸟
        What is the only continent with no native wild snakes?|以下哪个大洲没有野生原住民蛇类？;Antarctica|南极洲;Europe|欧洲;Australia|澳大利亚
        Which marine animal has eight arms and three hearts?|哪种海洋动物有八条腕足和三颗心脏？;Octopus|章鱼;Starfish|海星;Jellyfish|水母
        What do bees collect from flowers to make honey?|蜜蜂从花朵中采集什么来酿造蜂蜜？;Nectar|花蜜;Sap|树汁;Dew|露水
        Which animal is famous for sleeping up to 18–20 hours a day in eucalyptus trees?|哪种动物以每天在桉树上睡 18～20 小时闻名？;Koala|考拉;Raccoon|浣熊;Squirrel|松鼠
        Which animal group includes the Bat?|蝙蝠，这种动物属于哪一类？;Mammals|哺乳类;Reptiles|爬行类;Birds|鸟类
        Which animal builds dams?|哪种动物会筑坝？;Beaver|河狸;Mole|鼹鼠;Hedgehog|刺猬
        Which animal group includes the Gecko?|壁虎，这种动物属于哪一类？;Reptiles|爬行类;Birds|鸟类;Mammals|哺乳类
        Which bird can fly backward while feeding?|哪种鸟能在采蜜时倒飞？;Hummingbird|蜂鸟;Ostrich|鸵鸟;Penguin|企鹅
        Which animal group includes the Ostrich?|鸵鸟，这种动物属于哪一类？;Birds|鸟类;Mammals|哺乳类;Reptiles|爬行类
        What does a caterpillar use to chew leaves?|毛毛虫用什么咀嚼树叶？;Mandibles|上颚;Wings|翅膀;Antennae|触角
        Which animal group includes the Dolphin?|海豚，这种动物属于哪一类？;Mammals|哺乳类;Reptiles|爬行类;Birds|鸟类
        Which animal has fingerprints much like ours?|哪种动物的指纹与人类非常相似？;Koala|考拉;Salmon|三文鱼;Eagle|鹰
        Which animal group includes the Alligator?|短吻鳄，这种动物属于哪一类？;Reptiles|爬行类;Birds|鸟类;Mammals|哺乳类
        Which of these carries its young in a pouch?|哪种动物用育儿袋带幼崽？;Kangaroo|袋鼠;Otter|水獭;Tiger|老虎
        Which animal group includes the Penguin?|企鹅，这种动物属于哪一类？;Birds|鸟类;Mammals|哺乳类;Reptiles|爬行类
        What covers the body of a pangolin?|穿山甲身体表面覆盖着什么？;Scales|鳞片;Feathers|羽毛;Wool|羊毛
        Which animal group includes the Seal?|海豹，这种动物属于哪一类？;Mammals|哺乳类;Reptiles|爬行类;Birds|鸟类
        Which animal uses its long tongue to catch ants?|哪种动物靠长舌头捕捉蚂蚁？;Anteater|食蚁兽;Panda|熊猫;Koala|考拉
        Which animal group includes the Tortoise?|陆龟，这种动物属于哪一类？;Reptiles|爬行类;Birds|鸟类;Mammals|哺乳类
        Which creature has a hard external skeleton?|哪种动物拥有硬质外骨骼？;Crab|螃蟹;Seal|海豹;Shark|鲨鱼
        Which animal group includes the Kiwi bird?|几维鸟，这种动物属于哪一类？;Birds|鸟类;Mammals|哺乳类;Reptiles|爬行类
        Which mammal can glide between trees?|哪种哺乳动物能在树间滑翔？;Flying squirrel|鼯鼠;Hamster|仓鼠;Badger|獾
        Which animal group includes the Platypus?|鸭嘴兽，这种动物属于哪一类？;Mammals|哺乳类;Reptiles|爬行类;Birds|鸟类
        Which animal often sleeps hanging upside down?|哪种动物经常倒挂着睡觉？;Bat|蝙蝠;Otter|水獭;Moose|驼鹿
        """,
        """
        Which country spans the most time zones, including its overseas territories?|算上海外领地，世界上跨越时区最多的国家是哪个？;France|法国;Russia|俄罗斯;United States|美国
        What is the capital city of Australia?|澳大利亚的首都是哪座城市？;Canberra|堪培拉;Sydney|悉尼;Melbourne|墨尔本
        Which continent contains the Sahara Desert?|撒哈拉沙漠在哪个大洲？;Africa|非洲;Asia|亚洲;Europe|欧洲
        Which ocean lies between California and Japan?|加利福尼亚和日本之间是哪一片大洋？;Pacific Ocean|太平洋;Atlantic Ocean|大西洋;Indian Ocean|印度洋
        Which city is home to the Colosseum?|斗兽场在哪座城市？;Rome|罗马;Athens|雅典;Lisbon|里斯本
        Which country is home to Mount Fuji?|富士山位于哪个国家？;Japan|日本;South Korea|韩国;New Zealand|新西兰
        What is the capital city of Canada?|加拿大的首都是哪座城市？;Ottawa|渥太华;Toronto|多伦多;Vancouver|温哥华
        Which river flows through Cairo, Egypt?|流经埃及开罗的是哪条著名河流？;Nile River|尼罗河;Amazon River|亚马逊河;Danube River|多瑙河
        In which country would you find the Leaning Tower of Pisa?|比萨斜塔位于哪个国家？;Italy|意大利;France|法国;Spain|西班牙
        Which continent is Brazil located on?|巴西位于哪个大洲？;South America|南美洲;North America|北美洲;Africa|非洲
        What is the largest country in the world by land area?|世界上陆地面积最大的国家是？;Russia|俄罗斯;Canada|加拿大;China|中国
        Which city is famous for its canals and gondolas?|以纵横水道和贡多拉小船闻名的城市是？;Venice|威尼斯;Milan|米兰;Florence|佛罗伦萨
        What is the smallest independent country in the world by area?|世界上面积最小的独立国家是？;Vatican City|梵蒂冈;Monaco|摩纳哥;Singapore|新加坡
        Which famous ancient wall stretches across northern China?|横跨中国北方的世界文化遗产古代防御工程是？;Great Wall|万里长城;Hadrian's Wall|哈德良长城;Berlin Wall|柏林墙
        In which country is the ancient Incan city of Machu Picchu located?|古印加遗址马丘比丘位于哪个国家？;Peru|秘鲁;Mexico|墨西哥;Chile|智利
        What is the capital city of South Korea?|韩国的首都是哪座城市？;Seoul|首尔;Busan|釜山;Incheon|仁川
        Which European city is famous for the Eiffel Tower?|埃菲尔铁塔位于哪座欧洲城市？;Paris|巴黎;Brussels|布鲁塞尔;Vienna|维也纳
        Which ocean is the largest and deepest on Earth?|地球上面积最大、最深的大洋是？;Pacific Ocean|太平洋;Indian Ocean|印度洋;Arctic Ocean|北冰洋
        Which country is known as the Land of the Rising Sun?|哪个国家素有「日出之国」之称？;Japan|日本;Thailand|泰国;Norway|挪威
        In which US state is the Grand Canyon located?|美国大峡谷位于哪个州？;Arizona|亚利桑那州;California|加利福尼亚州;Texas|得克萨斯州
        Which country is home to Milan?|米兰，这座城市在哪个国家？;Italy|意大利;Japan|日本;France|法国
        Which continent is Kenya in?|肯尼亚，这个国家在哪个洲？;Africa|非洲;South America|南美洲;Europe|欧洲
        Which country is home to Osaka?|大阪，这座城市在哪个国家？;Japan|日本;France|法国;Italy|意大利
        Which continent is Peru in?|秘鲁，这个国家在哪个洲？;South America|南美洲;Europe|欧洲;Africa|非洲
        Which country is home to Lyon?|里昂，这座城市在哪个国家？;France|法国;Italy|意大利;Japan|日本
        Which continent is Portugal in?|葡萄牙，这个国家在哪个洲？;Europe|欧洲;Africa|非洲;South America|南美洲
        Which country is home to Venice?|威尼斯，这座城市在哪个国家？;Italy|意大利;Japan|日本;France|法国
        Which continent is Ghana in?|加纳，这个国家在哪个洲？;Africa|非洲;South America|南美洲;Europe|欧洲
        Which country is home to Kyoto?|京都，这座城市在哪个国家？;Japan|日本;France|法国;Italy|意大利
        Which continent is Chile in?|智利，这个国家在哪个洲？;South America|南美洲;Europe|欧洲;Africa|非洲
        Which country is home to Marseille?|马赛，这座城市在哪个国家？;France|法国;Italy|意大利;Japan|日本
        Which continent is Norway in?|挪威，这个国家在哪个洲？;Europe|欧洲;Africa|非洲;South America|南美洲
        Which country is home to Florence?|佛罗伦萨，这座城市在哪个国家？;Italy|意大利;Japan|日本;France|法国
        Which continent is Morocco in?|摩洛哥，这个国家在哪个洲？;Africa|非洲;South America|南美洲;Europe|欧洲
        Which country is home to Nagoya?|名古屋，这座城市在哪个国家？;Japan|日本;France|法国;Italy|意大利
        Which continent is Bolivia in?|玻利维亚，这个国家在哪个洲？;South America|南美洲;Europe|欧洲;Africa|非洲
        Which country is home to Nice?|尼斯，这座城市在哪个国家？;France|法国;Italy|意大利;Japan|日本
        Which continent is Poland in?|波兰，这个国家在哪个洲？;Europe|欧洲;Africa|非洲;South America|南美洲
        Which country is home to Naples?|那不勒斯，这座城市在哪个国家？;Italy|意大利;Japan|日本;France|法国
        Which continent is Senegal in?|塞内加尔，这个国家在哪个洲？;Africa|非洲;South America|南美洲;Europe|欧洲
        """,
        """
        Which instrument has a slide?|哪种乐器的典型特征是滑管？;Trombone|长号;Clarinet|单簧管;Harp|竖琴
        Which instrument family does the saxophone belong to?|在乐器分类中，萨克斯属于哪一类乐器？;Woodwind|木管乐器;Brass|铜管乐器;String|弦乐器
        What tool helps musicians keep tempo?|什么工具可以帮助乐手保持节奏？;Metronome|节拍器;Tuning fork|音叉;Music stand|乐谱架
        Someone who guides an orchestra is called what?|领导管弦乐团的人叫什么？;Conductor|指挥;Composer|作曲家;Producer|制作人
        Which composer wrote the famous Moonlight Sonata?|著名的《月光奏鸣曲》是哪位作曲家的作品？;Beethoven|贝多芬;Mozart|莫扎特;Chopin|肖邦
        How many strings does a standard violin have?|一把标准小提琴有几根弦？;4|4 根;6|6 根;5|5 根
        Which musical symbol raises a note by one half-step (semitone)?|乐谱中哪个记号表示把音高升高半音？;Sharp (#)|升号（#）;Flat (b)|降号（b）;Natural|还原号
        In an orchestra, which instrument is the largest member of the string family?|交响乐团中体型最大的弓弦乐器是？;Double bass|低音提琴;Cello|大提琴;Viola|中提琴
        What is the highest female singing voice type in classical music?|古典声乐中音域最高的女声声部叫什么？;Soprano|女高音;Alto|女低音;Tenor|男高音
        Which Austrian prodigy composed 'The Magic Flute' and 'Eine kleine Nachtmusik'?|创作《魔笛》与《G 大调弦乐小夜曲》的奥地利音乐神童是？;Mozart|莫扎特;Bach|巴赫;Vivaldi|维瓦尔第
        Which British band released the album 'Abbey Road'?|发行经典专辑《Abbey Road》的英国传奇乐队是？;The Beatles|披头士乐队;Queen|皇后乐队;Pink Floyd|平克·弗洛伊德
        What do the Italian musical markings 'p' (piano) and 'f' (forte) mean?|乐谱中的「p」和「f」分别表示什么？;Soft and loud|弱和强;Slow and fast|慢和快;High and low|高和低
        Which instrument is traditionally associated with Scotland?|哪种乐器是苏格兰最具代表性的传统乐器？;Bagpipes|风笛;Banjo|班卓琴;Sitar|西塔琴
        What is the Japanese word 'karaoke' literally translated as?|日语「卡拉 OK（Karaoke）」的字面原意是什么？;Empty orchestra|无人乐队;Happy singing|开心唱歌;Night club|夜场舞台
        Which composer wrote 'The Four Seasons'?|著名小提琴协奏曲《四季》的作曲家是谁？;Vivaldi|维瓦尔第;Handel|亨德尔;Schubert|舒伯特
        Which classic ballet is performed at Christmas and features the Sugar Plum Fairy?|哪部在圣诞季演出的经典芭蕾舞剧里有「糖梅仙子」这个角色？;The Nutcracker|胡桃夹子;Swan Lake|天鹅湖;Giselle|吉赛尔
        Which small four-stringed instrument originated in Hawaii?|起源于夏威夷的四弦小拨弦乐器叫什么？;Ukulele|尤克里里;Mandolin|曼陀林;Lute|鲁特琴
        How many lines are on a standard musical staff?|标准五线谱一共有几条横线？;5|5 条;4|4 条;6|6 条
        What is a song sung by two people together called?|由两个人共同演唱的歌曲形式叫什么？;Duet|二重唱 / 对唱;Solo|独唱;Trio|三重唱
        Which country is home to the famous Sydney Opera House?|著名的悉尼歌剧院位于哪个国家？;Australia|澳大利亚;United Kingdom|英国;Austria|奥地利
        Which family does the Trombone belong to?|长号，乐器属于哪个家族？;Brass|铜管;Woodwinds|木管;Strings|弦乐
        How is a Harmonica normally played?|口琴，这种乐器通常怎么演奏？;Blowing|吹奏;Striking|敲击;Plucking|弹拨
        Which family does the Clarinet belong to?|单簧管，乐器属于哪个家族？;Woodwinds|木管;Strings|弦乐;Brass|铜管
        How is a Gong normally played?|锣，这种乐器通常怎么演奏？;Striking|敲击;Plucking|弹拨;Blowing|吹奏
        Which family does the Violin belong to?|小提琴，乐器属于哪个家族？;Strings|弦乐;Brass|铜管;Woodwinds|木管
        How is a Banjo normally played?|班卓琴，这种乐器通常怎么演奏？;Plucking|弹拨;Blowing|吹奏;Striking|敲击
        Which family does the Trumpet belong to?|小号，乐器属于哪个家族？;Brass|铜管;Woodwinds|木管;Strings|弦乐
        How is a Recorder normally played?|竖笛，这种乐器通常怎么演奏？;Blowing|吹奏;Striking|敲击;Plucking|弹拨
        Which family does the Flute belong to?|长笛，乐器属于哪个家族？;Woodwinds|木管;Strings|弦乐;Brass|铜管
        How is a Xylophone normally played?|木琴，这种乐器通常怎么演奏？;Striking|敲击;Plucking|弹拨;Blowing|吹奏
        Which family does the Cello belong to?|大提琴，乐器属于哪个家族？;Strings|弦乐;Brass|铜管;Woodwinds|木管
        How is a Mandolin normally played?|曼陀林，这种乐器通常怎么演奏？;Plucking|弹拨;Blowing|吹奏;Striking|敲击
        Which family does the Tuba belong to?|大号，乐器属于哪个家族？;Brass|铜管;Woodwinds|木管;Strings|弦乐
        How is a Piccolo normally played?|短笛，这种乐器通常怎么演奏？;Blowing|吹奏;Striking|敲击;Plucking|弹拨
        Which family does the Oboe belong to?|双簧管，乐器属于哪个家族？;Woodwinds|木管;Strings|弦乐;Brass|铜管
        How is a Snare drum normally played?|小军鼓，这种乐器通常怎么演奏？;Striking|敲击;Plucking|弹拨;Blowing|吹奏
        Which family does the Viola belong to?|中提琴，乐器属于哪个家族？;Strings|弦乐;Brass|铜管;Woodwinds|木管
        How is a Ukulele normally played?|尤克里里，这种乐器通常怎么演奏？;Plucking|弹拨;Blowing|吹奏;Striking|敲击
        Which family does the French horn belong to?|圆号，乐器属于哪个家族？;Brass|铜管;Woodwinds|木管;Strings|弦乐
        How is a Saxophone normally played?|萨克斯，这种乐器通常怎么演奏？;Blowing|吹奏;Striking|敲击;Plucking|弹拨
        """,
        """
        In which sport does the term 'love' mean a score of zero?|哪项运动里用「love」来表示零分？;Tennis|网球;Golf|高尔夫;Badminton|羽毛球
        In basketball, how many points is a free throw worth?|篮球中，罚球命中得几分？;1|1;2|2;3|3
        Which piece moves in an L shape in chess?|国际象棋里哪个棋子走 L 形？;Knight|马;Rook|车;Bishop|象
        In bowling, what is it called when you knock down all ten pins on your first roll?|保龄球里，第一球就把十个球瓶全击倒叫什么？;Strike|全中;Spare|补中;Split|分瓶
        Which country has won the most FIFA Men's World Cup titles?|哪个国家赢得过最多届男足世界杯冠军？;Brazil|巴西;Germany|德国;Argentina|阿根廷
        How many rings are on the Olympic flag?|奥林匹克五环旗上一共有几个圆环？;5|5 个;6|6 个;4|4 个
        Which sport uses a shuttlecock?|哪项运动使用的是羽毛球（Shuttlecock）？;Badminton|羽毛球;Squash|壁球;Lacrosse|长曲棍球
        In soccer, which player on each team is allowed to handle the ball inside their penalty area?|足球比赛中，每队唯一能在禁区内用手触球的位置是？;Goalkeeper|守门员;Captain|队长;Striker|前锋
        How many players from one basketball team are on the court at the same time?|标准篮球比赛中，每队同时在场上有几名球员？;5|5 人;6|6 人;7|7 人
        In which sport is the Wimbledon Championship played on grass courts?|著名的温布尔登锦标赛属于哪项运动？;Tennis|网球;Cricket|板球;Polo|马球
        How many points is a touchdown worth in American football (before the extra point)?|美式橄榄球中一次达阵（不含附加分）得几分？;6|6 分;7|7 分;3|3 分
        Which martial art from Japan literally means 'empty hand'?|源自日本的哪种武术字面意思是「空手」？;Karate|空手道;Judo|柔道;Kendo|剑道
        In golf, what is a score of one stroke under par on a hole called?|高尔夫球中，低于标准杆 1 杆叫什么？;Birdie|小鸟球（Birdie）;Bogey|柏忌（Bogey）;Eagle|老鹰球（Eagle）
        Which color card in soccer means a player is sent off immediately?|足球比赛中裁判出示什么颜色的牌表示直接罚下？;Red card|红牌;Yellow card|黄牌;Blue card|蓝牌
        How many periods are in a regulation ice hockey game?|标准冰球比赛常规时间分为几节？;3|3 节;2|2 节;4|4 节
        Which famous cycling race is held every summer in France?|每年夏天在法国举办的世界最著名公路自行车赛是？;Tour de France|环法自行车赛;Giro d'Italia|环意自行车赛;Vuelta a España|环西自行车赛
        In chess, which piece can only move diagonally?|国际象棋中只能走斜线的棋子是？;Bishop|象;Rook|车;Queen|后
        What sport is played in the NBA?|NBA 是哪项运动的职业联赛？;Basketball|篮球;Baseball|棒球;Hockey|冰球
        How many players are on a standard indoor volleyball team on court?|标准室内排球每队场上同时有几名球员？;6|6 人;5|5 人;7|7 人
        In baseball, how many strikes make an out?|棒球比赛中，几记好球（Strike）会被判三振出局？;3|3 记;4|4 记;2|2 记
        Which sport uses the term Love-forty?|零比四十，这个术语来自哪项运动？;Tennis|网球;Golf|高尔夫;Baseball|棒球
        Where is Speed skating normally contested?|速度滑冰，这项比赛通常在哪里进行？;On ice|冰面;In water|水中;On snow|雪地
        Which sport uses the term Birdie?|小鸟球，这个术语来自哪项运动？;Golf|高尔夫;Baseball|棒球;Tennis|网球
        Where is Water polo normally contested?|水球，这项比赛通常在哪里进行？;In water|水中;On snow|雪地;On ice|冰面
        Which sport uses the term Home run?|本垒打，这个术语来自哪项运动？;Baseball|棒球;Tennis|网球;Golf|高尔夫
        Where is Downhill skiing normally contested?|高山滑降，这项比赛通常在哪里进行？;On snow|雪地;On ice|冰面;In water|水中
        Which sport uses the term Double fault on serve?|发球双误，这个术语来自哪项运动？;Tennis|网球;Golf|高尔夫;Baseball|棒球
        Where is Curling normally contested?|冰壶，这项比赛通常在哪里进行？;On ice|冰面;In water|水中;On snow|雪地
        Which sport uses the term Bogey?|柏忌，这个术语来自哪项运动？;Golf|高尔夫;Baseball|棒球;Tennis|网球
        Where is Freestyle swimming normally contested?|自由泳，这项比赛通常在哪里进行？;In water|水中;On snow|雪地;On ice|冰面
        Which sport uses the term Strikeout?|三振出局，这个术语来自哪项运动？;Baseball|棒球;Tennis|网球;Golf|高尔夫
        Where is Ski jumping normally contested?|跳台滑雪，这项比赛通常在哪里进行？;On snow|雪地;On ice|冰面;In water|水中
        Which sport uses the term Advantage server?|发球方占先，这个术语来自哪项运动？;Tennis|网球;Golf|高尔夫;Baseball|棒球
        Where is Figure skating normally contested?|花样滑冰，这项比赛通常在哪里进行？;On ice|冰面;In water|水中;On snow|雪地
        Which sport uses the term Eagle on a par five?|五杆洞老鹰球，这个术语来自哪项运动？;Golf|高尔夫;Baseball|棒球;Tennis|网球
        Where is Artistic swimming normally contested?|花样游泳，这项比赛通常在哪里进行？;In water|水中;On snow|雪地;On ice|冰面
        Which sport uses the term Stolen base?|盗垒，这个术语来自哪项运动？;Baseball|棒球;Tennis|网球;Golf|高尔夫
        Where is Snowboard cross normally contested?|单板滑雪障碍追逐，这项比赛通常在哪里进行？;On snow|雪地;On ice|冰面;In water|水中
        Which sport uses the term Fifteen-love?|十五比零，这个术语来自哪项运动？;Tennis|网球;Golf|高尔夫;Baseball|棒球
        Where is Ice hockey normally contested?|冰球，这项比赛通常在哪里进行？;On ice|冰面;In water|水中;On snow|雪地
        """,
        """
        Which planet is closest to the Sun?|哪颗行星离太阳最近？;Mercury|水星;Venus|金星;Mars|火星
        What is the change from liquid water to vapor at its surface called?|液态水从表面变成水蒸气的过程叫什么？;Evaporation|蒸发;Freezing|凝固;Melting|融化
        Which gas makes up the largest share of Earth's atmosphere?|地球大气层中占比最高的气体是哪种？;Nitrogen|氮气;Oxygen|氧气;Carbon dioxide|二氧化碳
        Which is the longest river in Asia?|亚洲最长的河流是哪一条？;Yangtze River|长江;Yellow River|黄河;Mekong River|湄公河
        Which mineral can scratch ordinary glass?|哪种矿物能划伤普通玻璃？;Quartz|石英;Talc|滑石;Gypsum|石膏
        What is the hardest naturally occurring mineral on the Mohs scale?|莫氏硬度表中最硬的天然矿物是什么？;Diamond|钻石（金刚石）;Ruby|红宝石;Granite|花岗岩
        What process do green plants use to convert sunlight into food?|绿色植物利用阳光制造养分的过程叫什么？;Photosynthesis|光合作用;Respiration|呼吸作用;Fermentation|发酵作用
        What is the chemical symbol for water?|水的化学式是什么？;H2O|H₂O;CO2|CO₂;O2|O₂
        Which planet in our solar system is known as the Red Planet?|太阳系中被称为「红色星球」的是哪颗行星？;Mars|火星;Jupiter|木星;Mercury|水星
        Which force keeps planets in orbit around the Sun?|是什么力让行星围绕太阳运行？;Gravity|万有引力;Magnetism|磁力;Friction|摩擦力
        What type of rock is formed from cooled magma or lava?|由岩浆或熔岩冷却凝固形成的岩石叫什么岩？;Igneous rock|火成岩（岩浆岩）;Sedimentary rock|沉积岩;Metamorphic rock|变质岩
        Which planet is famous for its prominent ring system?|太阳系中以壮观行星环著称的是哪颗行星？;Saturn|土星;Neptune|海王星;Venus|金星
        What causes ocean tides on Earth most strongly?|地球海洋潮汐主要受哪个天体的引力影响？;The Moon|月球;Mars|火星;Jupiter|木星
        Which layer of the atmosphere contains the ozone layer that blocks UV rays?|保护地球抵挡紫外线的臭氧层主要位于大气的哪一层？;Stratosphere|平流层;Troposphere|对流层;Exosphere|外逸层
        What is the largest desert in the world (including polar deserts)?|算上极地荒漠，地球上面积最大的荒漠是？;Antarctica|南极荒漠;Sahara|撒哈拉沙漠;Gobi|戈壁沙漠
        Which metal is liquid at standard room temperature?|哪种金属在常温下呈液态？;Mercury|汞（水银）;Aluminum|铝;Copper|铜
        How many moons does Earth have naturally?|地球有几颗天然卫星？;1|1 颗;2|2 颗;0|0 颗
        What is the study of earthquakes called?|专门研究地震的学科叫什么？;Seismology|地震学;Meteorology|气象学;Botany|植物学
        Which rainforest produces the largest share of Earth's river discharge and biodiversity?|地球上面积最大的热带雨林位于哪个流域？;Amazon|亚马逊雨林;Congo|刚果雨林;Daintree|丹翠雨林
        What is molten rock called while it is still underground?|还没喷出地面、仍在地下时的熔融岩石叫什么？;Magma|岩浆（Magma）;Lava|熔岩（Lava）;Ash|火山灰
        Which state of matter best describes Hail?|冰雹，属于什么物态？;Solid|固态;Liquid|液态;Gas|气态
        Which habitat best fits a wild Blue whale?|蓝鲸，野生状态主要生活在哪里？;Ocean|海洋;Desert|沙漠;Rainforest|热带雨林
        Which state of matter best describes Dew?|露水，属于什么物态？;Liquid|液态;Gas|气态;Solid|固态
        Which habitat best fits a wild Fennec fox?|耳廓狐，野生状态主要生活在哪里？;Desert|沙漠;Rainforest|热带雨林;Ocean|海洋
        Which state of matter best describes Water vapor?|水蒸气，属于什么物态？;Gas|气态;Solid|固态;Liquid|液态
        Which habitat best fits a wild Orangutan?|猩猩，野生状态主要生活在哪里？;Rainforest|热带雨林;Ocean|海洋;Desert|沙漠
        Which state of matter best describes Frost?|霜，属于什么物态？;Solid|固态;Liquid|液态;Gas|气态
        Which habitat best fits a wild Clownfish?|小丑鱼，野生状态主要生活在哪里？;Ocean|海洋;Desert|沙漠;Rainforest|热带雨林
        Which state of matter best describes A raindrop?|雨滴，属于什么物态？;Liquid|液态;Gas|气态;Solid|固态
        Which habitat best fits a wild Desert horned viper?|沙漠角蝰，野生状态主要生活在哪里？;Desert|沙漠;Rainforest|热带雨林;Ocean|海洋
        Which state of matter best describes Oxygen in air?|空气中的氧气，属于什么物态？;Gas|气态;Solid|固态;Liquid|液态
        Which habitat best fits a wild Three-toed sloth?|三趾树懒，野生状态主要生活在哪里？;Rainforest|热带雨林;Ocean|海洋;Desert|沙漠
        Which state of matter best describes An icicle?|冰柱，属于什么物态？;Solid|固态;Liquid|液态;Gas|气态
        Which habitat best fits a wild Manta ray?|蝠鲼，野生状态主要生活在哪里？;Ocean|海洋;Desert|沙漠;Rainforest|热带雨林
        Which state of matter best describes River water?|河水，属于什么物态？;Liquid|液态;Gas|气态;Solid|固态
        Which habitat best fits a wild Sand cat?|沙猫，野生状态主要生活在哪里？;Desert|沙漠;Rainforest|热带雨林;Ocean|海洋
        Which state of matter best describes Atmospheric nitrogen?|大气中的氮气，属于什么物态？;Gas|气态;Solid|固态;Liquid|液态
        Which habitat best fits a wild Poison dart frog?|箭毒蛙，野生状态主要生活在哪里？;Rainforest|热带雨林;Ocean|海洋;Desert|沙漠
        Which state of matter best describes A snowflake?|雪花，属于什么物态？;Solid|固态;Liquid|液态;Gas|气态
        Which habitat best fits a wild Orca?|虎鲸，野生状态主要生活在哪里？;Ocean|海洋;Desert|沙漠;Rainforest|热带雨林
        """,
        """
        In the common tech acronym USB, what does the U stand for?|常见接口 USB 的「U」代表什么意思？;Universal|通用;Ultra|超级;Unified|统一
        What does Wi-Fi use to transmit data wirelessly?|Wi-Fi 是通过什么来无线传输数据的？;Radio waves|无线电波;Sound waves|声波;X-rays|X 射线
        On Windows computers, which shortcut usually undoes your last action?|在 Windows 电脑上，哪个快捷键通常用来「撤销」上一步操作？;Ctrl + Z|Ctrl + Z;Ctrl + C|Ctrl + C;Ctrl + V|Ctrl + V
        Which programming language was named after a British comedy group rather than a snake?|哪种编程语言的名字其实来自一个英国喜剧团体，而不是蛇？;Python|Python;Java|Java;Ruby|Ruby
        Which is a short-range wireless technology?|哪种是短距离无线技术？;Bluetooth|蓝牙;HDMI|HDMI;Ethernet cable|网线
        What does 'HTTP' stand for at the start of web addresses?|网址开头的「HTTP」代表什么协议？;Hypertext Transfer Protocol|超文本传输协议;High Tech Transfer Process|高科技传输流程;Home Terminal Text Program|家用终端文本程序
        What does 'CPU' stand for in a computer?|电脑硬件里的「CPU」中文叫什么？;Central Processing Unit|中央处理器;Core Power Unit|核心电源模块;Cloud Processing Utility|云端处理工具
        Which company develops and maintains the Android operating system today?|Android 移动操作系统目前主要由哪家公司开发维护？;Google|谷歌;Apple|苹果;Microsoft|微软
        What does 'PDF' stand for?|常见文档格式「PDF」代表什么？;Portable Document Format|便携式文档格式;Personal Data File|个人数据文件;Printed Digital Form|打印数字表单
        In binary code, which two digits are used?|计算机二进制代码只使用哪两个数字？;0 and 1|0 和 1;1 and 2|1 和 2;0 and 9|0 和 9
        What does 'GPS' stand for?|手机导航用的「GPS」代表什么？;Global Positioning System|全球定位系统;General Path Scanner|通用路径扫描器;Geo Phone Signal|地理手机信号
        Which shortcut usually copies selected text on Windows?|Windows 电脑上用来「复制」的常见快捷键是？;Ctrl + C|Ctrl + C;Ctrl + X|Ctrl + X;Ctrl + P|Ctrl + P
        What is the main purpose of a computer's RAM?|电脑内存（RAM）主要用来做什么？;Temporary working memory|临时运行内存;Permanent photo backup|永久备份照片;Cooling the screen|给屏幕散热
        What does 'URL' stand for?|网址的英文缩写「URL」代表什么？;Uniform Resource Locator|统一资源定位符;Universal Radio Link|通用无线电链接;User Remote Login|用户远程登录
        Which symbol is required in every standard email address?|每个标准电子邮箱地址中都必须包含哪个符号？;@|@ 符号;#|# 符号;&|& 符号
        What does 'AI' stand for in modern computing?|科技领域常说的「AI」代表什么？;Artificial Intelligence|人工智能;Automated Internet|自动互联网;Advanced Interface|高级界面
        Which unit measures screen resolution in tiny dots?|衡量屏幕清晰度的最小发光点单位叫什么？;Pixels|像素（Pixels）;Hertz|赫兹（Hz）;Watts|瓦特（W）
        What does 'QR' in QR code stand for?|二维码（QR Code）里的「QR」是什么意思？;Quick Response|快速响应;Quality Reader|品质读取;Quantum Route|量子路径
        Which key on a keyboard is usually the longest one at the bottom?|电脑键盘最下方通常最长的是哪个键？;Spacebar|空格键;Enter|回车键;Shift|上档键
        What does 'VPN' stand for?|网络术语「VPN」代表什么？;Virtual Private Network|虚拟专用网络;Verified Public Node|认证公共节点;Video Protocol Network|视频协议网络
        Which type of file usually ends in .jpg?|.jpg，这种扩展名通常代表什么文件？;Image|图像;Audio|音频;Video|视频
        What is the main role of a Keyboard in computing?|键盘，这个设备的主要作用是什么？;Input|输入;Output|输出;Storage|存储
        Which type of file usually ends in .mp3?|.mp3，这种扩展名通常代表什么文件？;Audio|音频;Video|视频;Image|图像
        What is the main role of a Monitor in computing?|显示器，这个设备的主要作用是什么？;Output|输出;Storage|存储;Input|输入
        Which type of file usually ends in .mp4?|.mp4，这种扩展名通常代表什么文件？;Video|视频;Image|图像;Audio|音频
        What is the main role of a Hard drive in computing?|硬盘，这个设备的主要作用是什么？;Storage|存储;Input|输入;Output|输出
        Which type of file usually ends in .png?|.png，这种扩展名通常代表什么文件？;Image|图像;Audio|音频;Video|视频
        What is the main role of a Mouse in computing?|鼠标，这个设备的主要作用是什么？;Input|输入;Output|输出;Storage|存储
        Which type of file usually ends in .wav?|.wav，这种扩展名通常代表什么文件？;Audio|音频;Video|视频;Image|图像
        What is the main role of a Printer in computing?|打印机，这个设备的主要作用是什么？;Output|输出;Storage|存储;Input|输入
        Which type of file usually ends in .mov?|.mov，这种扩展名通常代表什么文件？;Video|视频;Image|图像;Audio|音频
        What is the main role of a USB flash drive in computing?|优盘，这个设备的主要作用是什么？;Storage|存储;Input|输入;Output|输出
        Which type of file usually ends in .gif?|.gif，这种扩展名通常代表什么文件？;Image|图像;Audio|音频;Video|视频
        What is the main role of a Scanner in computing?|扫描仪，这个设备的主要作用是什么？;Input|输入;Output|输出;Storage|存储
        Which type of file usually ends in .flac?|.flac，这种扩展名通常代表什么文件？;Audio|音频;Video|视频;Image|图像
        What is the main role of a Speaker in computing?|音箱，这个设备的主要作用是什么？;Output|输出;Storage|存储;Input|输入
        Which type of file usually ends in .avi?|.avi，这种扩展名通常代表什么文件？;Video|视频;Image|图像;Audio|音频
        What is the main role of a Memory card in computing?|存储卡，这个设备的主要作用是什么？;Storage|存储;Input|输入;Output|输出
        Which type of file usually ends in .bmp?|.bmp，这种扩展名通常代表什么文件？;Image|图像;Audio|音频;Video|视频
        What is the main role of a Microphone in computing?|麦克风，这个设备的主要作用是什么？;Input|输入;Output|输出;Storage|存储
        """,
        """
        Which traditional festival is celebrated by eating mooncakes and admiring the full moon?|哪个传统节日有吃月饼、赏月的习俗？;Mid-Autumn Festival|中秋节;Dragon Boat Festival|端午节;Lantern Festival|元宵节
        Which animal comes first in the 12-year Chinese zodiac cycle?|中国十二生肖中排在第一位的是哪种动物？;Rat|鼠;Dragon|龙;Tiger|虎
        Which flower is most traditionally given on Mother's Day?|母亲节最传统、最具代表性的花是哪种？;Carnation|康乃馨;Sunflower|向日葵;Tulip|郁金香
        Which holiday is commonly associated with carved pumpkins?|哪个节日常见雕刻南瓜？;Halloween|万圣节;New Year's Day|元旦;Valentine's Day|情人节
        Which city is famous for dropping a glowing crystal ball at midnight on New Year's Eve?|哪座城市以跨年夜零点降落水晶球而闻名？;New York|纽约;London|伦敦;Tokyo|东京
        On which date is Valentine's Day celebrated each year?|西方情人节是每年的几月几日？;February 14|2 月 14 日;March 14|3 月 14 日;January 14|1 月 14 日
        Which traditional Chinese festival involves dragon boat races and eating zongzi?|赛龙舟、吃粽子是哪个中国传统节日的习俗？;Dragon Boat Festival|端午节;Mid-Autumn Festival|中秋节;Qingming Festival|清明节
        What color envelopes are traditionally gifted with lucky money during Lunar New Year?|春节发压岁钱传统上使用什么颜色的信封？;Red|红色;Blue|蓝色;White|白色
        Which holiday is celebrated on April 1 with playful pranks?|每年 4 月 1 日以善意恶作剧闻名的节日是？;April Fools' Day|愚人节;Labor Day|劳动节;May Day|五一节
        In the United States, Thanksgiving is celebrated on which day of November?|美国感恩节在每年 11 月的哪一天？;Fourth Thursday|第四个星期四;First Monday|第一个星期一;Last Sunday|最后一个星期日
        Which plant is traditionally hung in doorways at Christmas for kisses?|圣诞节传统上挂在门框上、站在下面要亲吻的植物是？;Mistletoe|槲寄生;Cactus|仙人掌;Bamboo|竹子
        What is Diwali, widely celebrated in India, also known as?|印度最盛大的传统节日排灯节（Diwali）又称为什么节？;Festival of Lights|灯节（光明节）;Festival of Snow|冰雪节;Festival of Winds|风之节
        Which traditional wedding milestone is known as a 'golden anniversary'?|结婚满多少周年被称为「金婚」？;50 years|50 周年;25 years|25 周年;40 years|40 周年
        Which flower is traditionally worn on Remembrance Day in Commonwealth countries?|英联邦国家纪念日传统佩戴的花朵是？;Red poppy|红罂粟花;White lily|白百合;Yellow rose|黄玫瑰
        On which date is Earth Day celebrated globally every year?|每年的「世界地球日」是哪一天？;April 22|4 月 22 日;June 5|6 月 5 日;March 22|3 月 22 日
        What traditional cake with a hidden trinket is eaten during Epiphany in France?|法国主显节传统吃、里面藏有小瓷偶的酥皮派叫什么？;Galette des Rois (King Cake)|国王饼;Black Forest cake|黑森林蛋糕;Cheesecake|芝士蛋糕
        Which traditional Chinese festival marks the 15th day of the first lunar month with riddles and tangyuan?|正月十五猜灯谜、吃汤圆/元宵的是哪个节日？;Lantern Festival|元宵节;Double Ninth Festival|重阳节;Qixi Festival|七夕节
        How many candles are on a standard Hanukkah menorah (hanukkiah), including the helper candle?|光明节烛台（包含引火蜡烛）一共有多少根蜡烛位？;9|9 根;7|7 根;12|12 根
        Which Irish holiday is famous for wearing green and shamrocks on March 17?|3 月 17 日以穿绿色和三叶草闻名的爱尔兰节日是？;St. Patrick's Day|圣帕特里克节;Boxing Day|节礼日;Bastille Day|巴士底日
        What does a 'silver wedding anniversary' celebrate?|结婚满多少周年被称为「银婚」？;25 years|25 周年;10 years|10 周年;30 years|30 周年
        Which quarter includes January?|一月，这个月份在第几季度？;First|第一季度;Second|第二季度;Fourth|第四季度
        Which occasion best matches Trick-or-treating?|不给糖就捣蛋，这个习俗最符合什么节日？;Halloween|万圣节;Christmas|圣诞节;Easter|复活节
        Which quarter includes April?|四月，这个月份在第几季度？;Second|第二季度;Fourth|第四季度;First|第一季度
        Which occasion best matches Hanging stockings?|挂圣诞袜，这个习俗最符合什么节日？;Christmas|圣诞节;Easter|复活节;Halloween|万圣节
        Which quarter includes October?|十月，这个月份在第几季度？;Fourth|第四季度;First|第一季度;Second|第二季度
        Which occasion best matches Egg hunts?|找彩蛋，这个习俗最符合什么节日？;Easter|复活节;Halloween|万圣节;Christmas|圣诞节
        Which quarter includes February?|二月，这个月份在第几季度？;First|第一季度;Second|第二季度;Fourth|第四季度
        Which occasion best matches Jack-o'-lanterns?|南瓜灯，这个习俗最符合什么节日？;Halloween|万圣节;Christmas|圣诞节;Easter|复活节
        Which quarter includes May?|五月，这个月份在第几季度？;Second|第二季度;Fourth|第四季度;First|第一季度
        Which occasion best matches Decorating a fir tree?|装饰冷杉树，这个习俗最符合什么节日？;Christmas|圣诞节;Easter|复活节;Halloween|万圣节
        Which quarter includes November?|十一月，这个月份在第几季度？;Fourth|第四季度;First|第一季度;Second|第二季度
        Which occasion best matches Chocolate bunnies?|巧克力兔，这个习俗最符合什么节日？;Easter|复活节;Halloween|万圣节;Christmas|圣诞节
        Which quarter includes March?|三月，这个月份在第几季度？;First|第一季度;Second|第二季度;Fourth|第四季度
        Which occasion best matches Haunted house parties?|鬼屋派对，这个习俗最符合什么节日？;Halloween|万圣节;Christmas|圣诞节;Easter|复活节
        Which quarter includes June?|六月，这个月份在第几季度？;Second|第二季度;Fourth|第四季度;First|第一季度
        Which occasion best matches Santa's sleigh?|圣诞老人的雪橇，这个习俗最符合什么节日？;Christmas|圣诞节;Easter|复活节;Halloween|万圣节
        Which quarter includes December?|十二月，这个月份在第几季度？;Fourth|第四季度;First|第一季度;Second|第二季度
        Which occasion best matches Easter baskets?|复活节篮子，这个习俗最符合什么节日？;Easter|复活节;Halloween|万圣节;Christmas|圣诞节
        Which quarter includes New Year's Day?|元旦，这个月份在第几季度？;First|第一季度;Second|第二季度;Fourth|第四季度
        Which occasion best matches Costume trick-or-treating?|扮装讨糖，这个习俗最符合什么节日？;Halloween|万圣节;Christmas|圣诞节;Easter|复活节
        """,
        """
        What does Cinderella lose after the royal ball?|灰姑娘参加舞会后遗落了什么？;A glass slipper|一只水晶鞋;A crown|一顶皇冠;A necklace|一条项链
        In The Wonderful Wizard of Oz, what is the name of Dorothy’s dog?|《绿野仙踪》里，多萝西的狗叫什么？;Toto|托托;Nana|娜娜;Spot|斑点
        Where does Peter Pan take Wendy and her brothers?|彼得·潘把温迪和她的两个弟弟带到了哪里？;Neverland|梦幻岛;Wonderland|仙境;Emerald City|翡翠城
        In Journey to the West, how many transformations can the Monkey King Sun Wukong perform?|《西游记》里，孙悟空会多少变？;72|72 变;36|36 变;108|108 变
        In Harry Potter, what is the name of the magical school Harry attends?|《哈利·波特》里，哈利就读的魔法学校叫什么？;Hogwarts|霍格沃茨;Narnia|纳尼亚;Asgard|阿斯加德
        In Greek mythology, who is the king of the Olympian gods?|希腊神话中，奥林匹斯众神之王是谁？;Zeus|宙斯;Poseidon|波塞冬;Apollo|阿波罗
        In Alice's Adventures in Wonderland, which creature leads Alice down the hole?|《爱丽丝梦游仙境》里，带爱丽丝掉进洞里的是什么动物？;White Rabbit|白兔;Cheshire Cat|柴郡猫;Dormouse|睡鼠
        In Norse mythology, what is the name of Thor's famous hammer?|北欧神话中，雷神托尔的战锤叫什么名字？;Mjölnir|妙尔尼尔（雷神之锤）;Excalibur|王者之剑;Gungnir|昆古尼尔
        What is the name of King Arthur's legendary sword?|亚瑟王传说中那把著名的神剑叫什么？;Excalibur|王者之剑（Excalibur）;Sting|刺叮;Andúril|安督利尔
        In Snow White, how many dwarfs live in the cottage in the woods?|《白雪公主》里，森林小屋里住着几个小矮人？;7|7 个;5|5 个;9|9 个
        In Pinocchio, what happens when Pinocchio tells a lie?|《木偶奇遇记》里，匹诺曹说谎时会发生什么？;His nose grows longer|鼻子会变长;His ears turn blue|耳朵会变蓝;He shrinks|身体会变小
        Which mythical bird is reborn from its own ashes?|哪种传说中的神鸟能从自己的灰烬中浴火重生？;Phoenix|凤凰（不死鸟）;Griffin|狮鹫;Pegasus|天马
        In The Lord of the Rings, where must the One Ring be destroyed?|《指环王》中，至尊魔戒必须被丢进哪里才能销毁？;Mount Doom|末日火山;Rivendell|瑞文戴尔;The Shire|夏尔
        What kind of creature is Pegasus in Greek mythology?|希腊神话中的珀伽索斯（Pegasus）是什么神兽？;Winged horse|长翅膀的天马;Three-headed dog|三头犬;Sea serpent|海蛇
        In Aladdin, how many wishes does the Genie traditionally grant?|《阿拉丁》故事中，神灯精灵通常实现几个愿望？;3|3 个;1|1 个;5|5 个
        Who wrote the classic fairy tales 'The Little Mermaid' and 'The Ugly Duckling'?|创作《海的女儿》和《丑小鸭》的丹麦童话作家是谁？;Hans Christian Andersen|安徒生;Brothers Grimm|格林兄弟;Charles Perrault|夏尔·佩罗
        In Harry Potter, what sport is played on flying broomsticks?|《哈利·波特》中骑着飞天扫帚打的魔法运动叫什么？;Quidditch|魁地奇;Gobstones|高布石;Wizard Chess|巫师棋
        In Greek mythology, whose gaze could turn people into stone?|希腊神话中，直视谁的眼睛会把人变成石头？;Medusa|美杜莎;Athena|雅典娜;Sirens|塞壬
        In Chinese folklore, which goddess lives on the Moon with the Jade Rabbit?|中国神话传说中，与玉兔一起住在广寒宫月亮上的仙女是？;Chang'e|嫦娥;Nuwa|女娲;Mulan|花木兰
        What magical item did Jack trade his family's cow for in the fairy tale?|童话《杰克与魔豆》中，杰克用家里的奶牛换来了什么？;Magic beans|魔豆;A golden goose|金鹅;A magic flute|魔笛
        What rises again from ashes?|哪种神兽会浴火重生？;Phoenix|凤凰;Griffin|狮鹫;Unicorn|独角兽
        Which story features A glass slipper?|水晶鞋，哪个故事里有？;Cinderella|灰姑娘;Jack and the Beanstalk|杰克与魔豆;Little Red Riding Hood|小红帽
        Which creature traditionally turns people to stone with a glance?|哪位神话人物的目光能让人石化？;Medusa|美杜莎;Pegasus|飞马珀伽索斯;Cupid|丘比特
        Which story features Magic beans?|魔豆，哪个故事里有？;Jack and the Beanstalk|杰克与魔豆;Little Red Riding Hood|小红帽;Cinderella|灰姑娘
        What does a centaur have below the waist?|半人马的下半身像什么？;Horse|马;Lion|狮子;Fish|鱼
        Which story features A wolf in Grandma's bed?|外婆床上的狼，哪个故事里有？;Little Red Riding Hood|小红帽;Cinderella|灰姑娘;Jack and the Beanstalk|杰克与魔豆
        Which mythical being guards a maze in Greek myth?|希腊神话的迷宫里住着哪种怪物？;Minotaur|牛头怪;Mermaid|美人鱼;Elf|精灵
        Which story features A pumpkin carriage?|南瓜马车，哪个故事里有？;Cinderella|灰姑娘;Jack and the Beanstalk|杰克与魔豆;Little Red Riding Hood|小红帽
        Which creature is part eagle and part lion?|哪种神兽兼有鹰和狮子的特征？;Griffin|狮鹫;Dragon|龙;Troll|巨魔
        Which story features A giant above the clouds?|云上的巨人，哪个故事里有？;Jack and the Beanstalk|杰克与魔豆;Little Red Riding Hood|小红帽;Cinderella|灰姑娘
        What do werewolves traditionally turn into?|传说中狼人变身后像哪种动物？;Wolves|狼;Bears|熊;Bats|蝙蝠
        Which story features A red hood?|红斗篷，哪个故事里有？;Little Red Riding Hood|小红帽;Cinderella|灰姑娘;Jack and the Beanstalk|杰克与魔豆
        Where is a genie often trapped in a folktale?|民间故事里的精灵常被困在哪里？;A lamp|灯;A clock|钟;A shoe|鞋
        Which story features A midnight deadline?|午夜时限，哪个故事里有？;Cinderella|灰姑娘;Jack and the Beanstalk|杰克与魔豆;Little Red Riding Hood|小红帽
        Which giant has just one eye?|哪种巨人只有一只眼睛？;Cyclops|独眼巨人;Ogre|食人魔;Titan|泰坦
        Which story features A sky-high beanstalk?|通天豆蔓，哪个故事里有？;Jack and the Beanstalk|杰克与魔豆;Little Red Riding Hood|小红帽;Cinderella|灰姑娘
        What does a witch traditionally ride through the sky?|传说中女巫骑什么飞行？;A broom|扫帚;A fork|叉子;A ladder|梯子
        Which story features A basket for Grandma?|给外婆的篮子，哪个故事里有？;Little Red Riding Hood|小红帽;Cinderella|灰姑娘;Jack and the Beanstalk|杰克与魔豆
        Which creature is said to guard a pot of gold at the end of a rainbow?|传说中谁守着彩虹尽头的金罐？;Leprechaun|爱尔兰小妖精;Mermaid|美人鱼;Centaur|半人马
        Which story features A lost shoe at a ball?|舞会遗落的鞋，哪个故事里有？;Cinderella|灰姑娘;Jack and the Beanstalk|杰克与魔豆;Little Red Riding Hood|小红帽
        """
    ]
}

private extension ExpansionQuestionBank {
    static let ordering: [(PartyText, [String])] = [
        (.init("From the shortest time to the longest.", "按耗时从短到长排列。"), [
            "One blink of an eye|眨一下眼;Brushing your teeth|刷一次牙;Watching a feature movie|看一部电影",
            "45 seconds|45 秒;1 minute|1 分钟;100 seconds|100 秒",
            "A 100-meter sprint|百米短跑;A soccer match half|足球上半场;A full night's sleep|睡一整晚觉",
            "A lunar month|一个农历月;One season|一个季节;A leap year|一个闰年",
            "40 minutes|40 分钟;1 hour|1 小时;75 minutes|75 分钟",
            "A 30-second ad|一条 30 秒广告;A pop song|一首流行歌;A live concert|一场演唱会",
            "A sneeze|打一个喷嚏;Washing your hands|洗一次手;Cooking a full dinner|做一顿晚饭",
            "15 seconds|15 秒;Half a minute|半分钟;50 seconds|50 秒",
            "Taking a selfie|拍一张自拍;Drinking a cup of coffee|喝完一杯咖啡;A 90-minute soccer match|一场 90 分钟足球赛",
            "10 minutes|10 分钟;Quarter of an hour|一刻钟;25 minutes|25 分钟",
            "One workday (8 hours)|一个工作日（8 小时）;One weekend (48 hours)|一个周末（48 小时）;One week (7 days)|完整一周（7 天）",
            "2 hours|2 小时;150 minutes|150 分钟;3 hours|3 小时",
            "Boiling a kettle of water|烧开一壶水;Taking a 20-minute nap|午睡 20 分钟;Flying across the ocean|坐跨洋航班",
            "3 days|3 天;1 week|1 周;10 days|10 天",
            "Tying your shoelaces|系鞋带;Taking a hot shower|洗个热水澡;A full school day|完整上学一天",
            "90 seconds|90 秒;2 minutes|2 分钟;150 seconds|150 秒",
            "Signing your name|签个名字;Reading a picture book|读完一本绘本;Reading a 500-page novel|读完一本 500 页小说",
            "3 weeks|3 周;1 month (30 days)|一个月（30 天）;6 weeks|6 周",
            "Microwave popcorn (3 min)|微波炉爆米花（3 分钟）;A sitcom episode (22 min)|一集情景喜剧（22 分钟）;A marathon run (4 hours)|跑完一场马拉松（4 小时）",
            "6 months|半年;10 months|10 个月;1 year|一整年",
            "105 seconds|105 秒;2 minutes|2 分钟;145 seconds|145 秒",
            "165 seconds|165 秒;3 minutes|3 分钟;205 seconds|205 秒",
            "225 seconds|225 秒;4 minutes|4 分钟;265 seconds|265 秒",
            "285 seconds|285 秒;5 minutes|5 分钟;325 seconds|325 秒",
            "345 seconds|345 秒;6 minutes|6 分钟;385 seconds|385 秒",
            "405 seconds|405 秒;7 minutes|7 分钟;445 seconds|445 秒",
            "465 seconds|465 秒;8 minutes|8 分钟;505 seconds|505 秒",
            "525 seconds|525 秒;9 minutes|9 分钟;565 seconds|565 秒",
            "585 seconds|585 秒;10 minutes|10 分钟;625 seconds|625 秒",
            "645 seconds|645 秒;11 minutes|11 分钟;685 seconds|685 秒",
            "705 seconds|705 秒;12 minutes|12 分钟;745 seconds|745 秒",
            "765 seconds|765 秒;13 minutes|13 分钟;805 seconds|805 秒",
            "825 seconds|825 秒;14 minutes|14 分钟;865 seconds|865 秒",
            "885 seconds|885 秒;15 minutes|15 分钟;925 seconds|925 秒",
            "945 seconds|945 秒;16 minutes|16 分钟;985 seconds|985 秒",
            "1005 seconds|1005 秒;17 minutes|17 分钟;1045 seconds|1045 秒",
            "1065 seconds|1065 秒;18 minutes|18 分钟;1105 seconds|1105 秒",
            "1125 seconds|1125 秒;19 minutes|19 分钟;1165 seconds|1165 秒",
            "1185 seconds|1185 秒;20 minutes|20 分钟;1225 seconds|1225 秒",
            "1245 seconds|1245 秒;21 minutes|21 分钟;1285 seconds|1285 秒"
        ]),
        (.init("From the lightest amount to the heaviest.", "按重量从轻到重排列。"), [
            "A single grape|一颗葡萄;A whole apple|一个苹果;A whole watermelon|一个大西瓜",
            "350 g of carrots|350 克胡萝卜;Half a kilo of sugar|半公斤糖;900 g of pears|900 克梨",
            "A grain of rice|一粒米;A chicken egg|一个鸡蛋;A 1-liter bottle of milk|一升装牛奶",
            "A sugar cube|一块方糖;A can of soda|一罐汽水;A 5 kg bag of rice|一袋 5 公斤大米",
            "A potato chip|一片薯片;A banana|一根香蕉;A whole pineapple|一个整菠萝",
            "1,450 g of flour|1,450 克面粉;1.5 kg of pasta|1.5 公斤意面;1,600 g of oranges|1,600 克橙子",
            "A single peanut|一颗花生;A peach|一个桃子;A pumpkin|一个大南瓜",
            "100 g of berries|100 克浆果;250 g of butter|250 克黄油;Half a kilo of beef|半公斤牛肉",
            "A tea bag|一个茶包;A cup of yogurt|一杯酸奶;A 2-liter bottle of cola|一瓶 2 升装可乐",
            "A sesame seed|一粒芝麻;A strawberry|一颗草莓;A loaf of bread|一整条吐司面包",
            "200 g of cheese|200 克奶酪;0.5 kg of tomatoes|0.5 公斤西红柿;800 g of potatoes|800 克土豆",
            "A mint leaf|一片薄荷叶;A lemon|一个柠檬;A whole turkey|一整只火鸡",
            "A raisin|一颗葡萄干;A dumpling|一个饺子;A birthday cake|一个大生日蛋糕",
            "750 g of grapes|750 克葡萄;1 kg of apples|1 公斤苹果;1,250 g of bananas|1,250 克香蕉",
            "A coffee bean|一粒咖啡豆;A croissant|一个可颂;A 6-pack of soda cans|一整提 6 罐汽水",
            "A pinch of salt|一小撮盐;A chocolate bar|一整块巧克力;A 10 kg sack of flour|一袋 10 公斤面粉",
            "400 g of pasta|400 克意面;0.6 kg of onions|0.6 公斤洋葱;1 kg of rice|1 公斤大米",
            "A cherry|一颗樱桃;A mango|一个大芒果;A whole jackfruit|一个大菠萝蜜",
            "A sunflower seed|一颗瓜子;A burger|一个汉堡;A full pot of soup|一整锅汤",
            "1.1 kg of melons|1.1 公斤甜瓜;1,300 g of peaches|1,300 克桃子;2 kg of oranges|2 公斤橙子",
            "170 g|170 克;0.2 kg|0.2 千克;215 g|215 克",
            "270 g|270 克;0.3 kg|0.3 千克;315 g|315 克",
            "370 g|370 克;0.4 kg|0.4 千克;415 g|415 克",
            "470 g|470 克;0.5 kg|0.5 千克;515 g|515 克",
            "570 g|570 克;0.6 kg|0.6 千克;615 g|615 克",
            "670 g|670 克;0.7 kg|0.7 千克;715 g|715 克",
            "770 g|770 克;0.8 kg|0.8 千克;815 g|815 克",
            "870 g|870 克;0.9 kg|0.9 千克;915 g|915 克",
            "970 g|970 克;1 kg|1 千克;1015 g|1015 克",
            "1070 g|1070 克;1.1 kg|1.1 千克;1115 g|1115 克",
            "1170 g|1170 克;1.2 kg|1.2 千克;1215 g|1215 克",
            "1270 g|1270 克;1.3 kg|1.3 千克;1315 g|1315 克",
            "1370 g|1370 克;1.4 kg|1.4 千克;1415 g|1415 克",
            "1470 g|1470 克;1.5 kg|1.5 千克;1515 g|1515 克",
            "1570 g|1570 克;1.6 kg|1.6 千克;1615 g|1615 克",
            "1670 g|1670 克;1.7 kg|1.7 千克;1715 g|1715 克",
            "1770 g|1770 克;1.8 kg|1.8 千克;1815 g|1815 克",
            "1870 g|1870 克;1.9 kg|1.9 千克;1915 g|1915 克",
            "1970 g|1970 克;2 kg|2 千克;2015 g|2015 克",
            "2070 g|2070 克;2.1 kg|2.1 千克;2115 g|2115 克"
        ]),
        (.init("From the fewest legs to the most.", "按腿的数量从少到多排列。"), [
            "A penguin|一只企鹅;A horse|一匹马;A spider|一只蜘蛛",
            "A snake|一条蛇;A goose|一只鹅;A dog|一只狗",
            "A cat|一只猫;A ladybug|一只瓢虫;A tarantula|一只捕鸟蛛",
            "A goldfish|一条金鱼;A chicken|一只鸡;A tiger|一只老虎",
            "A sparrow|一只麻雀;A squirrel|一只松鼠;An ant|一只蚂蚁",
            "A dolphin|一只海豚;A cow|一头牛;A grasshopper|一只蚱蜢",
            "A worm|一条蚯蚓;A duck|一只鸭子;A rabbit|一只兔子",
            "A whale|一条鲸鱼;A flamingo|一只火烈鸟;A bee|一只蜜蜂",
            "A shark|一条鲨鱼;A parrot|一只鹦鹉;A wolf|一匹狼",
            "An eel|一条鳗鱼;An owl|一只猫头鹰;A butterfly|一只蝴蝶",
            "A crow|一只乌鸦;A deer|一只鹿;A scorpion|一只蝎子",
            "A seal|一只海豹;A kangaroo|一只袋鼠;A beetle|一只甲虫",
            "A snail|一只蜗牛;An ostrich|一只鸵鸟;A zebra|一匹斑马",
            "A bear|一只熊;A dragonfly|一只蜻蜓;A crab|一只螃蟹",
            "A pigeon|一只鸽子;A fox|一只狐狸;A mosquito|一只蚊子",
            "A jellyfish|一只水母;A swan|一只天鹅;A giraffe|一只长颈鹿",
            "A frog|一只青蛙;A firefly|一只萤火虫;A lobster|一只龙虾",
            "A carp|一条鲤鱼;A monkey|一只猴子;A black widow spider|一只黑寡妇蜘蛛",
            "An eagle|一只老鹰;A lion|一头狮子;A cockroach|一只蟑螂",
            "A python|一条蟒蛇;A peacock|一只孔雀;A camel|一峰骆驼",
            "Owl|猫头鹰;Beetle|甲虫;Scorpion|蝎子",
            "Eel|鳗鱼;Panda|熊猫;Scorpion|蝎子",
            "Cat|猫;Bee|蜜蜂;Tick|成年蜱虫",
            "Eel|鳗鱼;Owl|猫头鹰;Cat|猫",
            "Goose|鹅;Ant|蚂蚁;Spider|蜘蛛",
            "Cat|猫;Beetle|甲虫;Spider|蜘蛛",
            "Eel|鳗鱼;Owl|猫头鹰;Ant|蚂蚁",
            "Owl|猫头鹰;Ant|蚂蚁;Spider|蜘蛛",
            "Eel|鳗鱼;Swan|天鹅;Cat|猫",
            "Worm|蚯蚓;Panda|熊猫;Scorpion|蝎子",
            "Worm|蚯蚓;Bee|蜜蜂;Tick|成年蜱虫",
            "Snail|蜗牛;Rabbit|兔子;Scorpion|蝎子",
            "Worm|蚯蚓;Rabbit|兔子;Bee|蜜蜂",
            "Rabbit|兔子;Ant|蚂蚁;Spider|蜘蛛",
            "Worm|蚯蚓;Swan|天鹅;Panda|熊猫",
            "Worm|蚯蚓;Swan|天鹅;Cat|猫",
            "Swan|天鹅;Ant|蚂蚁;Spider|蜘蛛",
            "Goose|鹅;Cat|猫;Ant|蚂蚁",
            "Worm|蚯蚓;Rabbit|兔子;Scorpion|蝎子",
            "Worm|蚯蚓;Swan|天鹅;Ant|蚂蚁"
        ]),
        (.init("From the shortest distance to the longest.", "按距离从短到长排列。"), [
            "A 400 m running track|400 米标准跑道;A full marathon|全程马拉松;Beijing to Shanghai|北京到上海",
            "Length of a city bus|一辆公交车的长度;Height of the Eiffel Tower|埃菲尔铁塔的高度;Height of Mount Everest|珠穆朗玛峰的高度",
            "1.5 km to the museum|离博物馆 1.5 公里;2,000 m to the trailhead|离登山口 2,000 米;2.2 km to the square|离广场 2.2 公里",
            "Crossing a crosswalk|过一条斑马线;Walking around a soccer field|绕足球场走一圈;Driving from Paris to Rome|从巴黎开车到罗马",
            "Length of an Olympic pool|标准泳池的长度;Length of the Golden Gate Bridge|金门大桥的长度;Length of the Great Wall|万里长城的总长度",
            "2.3 km to the cabin|离小屋 2.3 公里;2,500 m to the bridge|离桥 2,500 米;3 km to the lake|离湖 3 公里",
            "Width of a classroom|一间教室的宽度;Length of a football field|一个足球场的长度;Width of the English Channel|英吉利海峡的宽度",
            "500 m to the bakery|离面包店 500 米;1 km to the park|离公园 1 公里;1,400 m to the station|离车站 1,400 米",
            "Length of a sedan car|一辆轿车的长度;Length of a passenger train|一列客运火车的长度;Length of the Nile River|尼罗河的总长度",
            "300 m to the bus stop|离公交站 300 米;0.8 km to the library|离图书馆 0.8 公里;1.2 km to the mall|离商场 1.2 公里",
            "Height of a two-story house|一栋两层楼的高度;Height of the Burj Khalifa|迪拜哈利法塔的高度;Distance to the Moon|地球到月球的距离",
            "4.5 km hike|4.5 公里徒步;5,000 m bike ride|5,000 米骑行;6.2 km coastal trail|6.2 公里海岸步道",
            "Length of a basketball court|标准篮球场长度;Length of an airport runway|机场跑道长度;Circumference of Earth|地球赤道周长",
            "800 m to the cafe|离咖啡馆 800 米;1.1 km to the beach|离海滩 1.1 公里;1,500 m to the pier|离码头 1,500 米",
            "Height of a giraffe|长颈鹿的身高;Height of the Statue of Liberty|自由女神像的高度;Height of Mount Fuji|富士山的海拔高度",
            "3.2 km city loop|3.2 公里环城路;4,000 m river walk|4,000 米沿江步道;4.8 km mountain road|4.8 公里山路",
            "Length of a bowling lane|保龄球球道长度;Length of a cruise ship|大型邮轮长度;Tokyo to New York flight|东京飞纽约航线距离",
            "600 m to the gym|离健身房 600 米;0.9 km to the cinema|离电影院 0.9 公里;1,100 m to the plaza|离广场 1,100 米",
            "Length of a school bus|一辆校车的长度;Length of a blue whale|一条蓝鲸的长度;Length of the Panama Canal|巴拿马运河的长度",
            "7 km to the village|离村子 7 公里;7,500 m to the waterfall|离瀑布 7,500 米;8.5 km to the summit|离山顶 8.5 公里",
            "188 m|188 米;0.2 km|0.2 公里;242 m|242 米",
            "288 m|288 米;0.3 km|0.3 公里;342 m|342 米",
            "388 m|388 米;0.4 km|0.4 公里;442 m|442 米",
            "488 m|488 米;0.5 km|0.5 公里;542 m|542 米",
            "588 m|588 米;0.6 km|0.6 公里;642 m|642 米",
            "688 m|688 米;0.7 km|0.7 公里;742 m|742 米",
            "788 m|788 米;0.8 km|0.8 公里;842 m|842 米",
            "888 m|888 米;0.9 km|0.9 公里;942 m|942 米",
            "988 m|988 米;1 km|1 公里;1042 m|1042 米",
            "1088 m|1088 米;1.1 km|1.1 公里;1142 m|1142 米",
            "1188 m|1188 米;1.2 km|1.2 公里;1242 m|1242 米",
            "1288 m|1288 米;1.3 km|1.3 公里;1342 m|1342 米",
            "1388 m|1388 米;1.4 km|1.4 公里;1442 m|1442 米",
            "1488 m|1488 米;1.5 km|1.5 公里;1542 m|1542 米",
            "1588 m|1588 米;1.6 km|1.6 公里;1642 m|1642 米",
            "1688 m|1688 米;1.7 km|1.7 公里;1742 m|1742 米",
            "1788 m|1788 米;1.8 km|1.8 公里;1842 m|1842 米",
            "1888 m|1888 米;1.9 km|1.9 公里;1942 m|1942 米",
            "1988 m|1988 米;2 km|2 公里;2042 m|2042 米",
            "2088 m|2088 米;2.1 km|2.1 公里;2142 m|2142 米"
        ]),
        (.init("From the fewest beats to the most.", "按总拍数从少到多排列。"), [
            "2 bars of 3 beats|2 小节，每小节 3 拍;3 bars of 3 beats|3 小节，每小节 3 拍;3 bars of 4 beats|3 小节，每小节 4 拍",
            "4 bars of 2 beats|4 小节，每小节 2 拍;3 bars of 4 beats|3 小节，每小节 4 拍;5 bars of 3 beats|5 小节，每小节 3 拍",
            "1 bar of 4 beats|1 小节，每小节 4 拍;2 bars of 3 beats|2 小节，每小节 3 拍;3 bars of 3 beats|3 小节，每小节 3 拍",
            "5 bars of 2 beats|5 小节，每小节 2 拍;4 bars of 3 beats|4 小节，每小节 3 拍;4 bars of 4 beats|4 小节，每小节 4 拍",
            "7 bars of 2 beats|7 小节，每小节 2 拍;5 bars of 3 beats|5 小节，每小节 3 拍;6 bars of 3 beats|6 小节，每小节 3 拍",
            "5 bars of 3 beats|5 小节，每小节 3 拍;4 bars of 4 beats|4 小节，每小节 4 拍;5 bars of 4 beats|5 小节，每小节 4 拍",
            "1 bar of 2 beats|1 小节，每小节 2 拍;1 bar of 3 beats|1 小节，每小节 3 拍;2 bars of 2 beats|2 小节，每小节 2 拍",
            "2 bars of 2 beats|2 小节，每小节 2 拍;2 bars of 4 beats|2 小节，每小节 4 拍;3 bars of 3 beats|3 小节，每小节 3 拍",
            "3 bars of 2 beats|3 小节，每小节 2 拍;2 bars of 4 beats|2 小节，每小节 4 拍;3 bars of 4 beats|3 小节，每小节 4 拍",
            "1 bar of 3 beats|1 小节，每小节 3 拍;3 bars of 2 beats|3 小节，每小节 2 拍;4 bars of 2 beats|4 小节，每小节 2 拍",
            "2 bars of 3 beats|2 小节，每小节 3 拍;5 bars of 2 beats|5 小节，每小节 2 拍;3 bars of 4 beats|3 小节，每小节 4 拍",
            "3 bars of 3 beats|3 小节，每小节 3 拍;6 bars of 2 beats|6 小节，每小节 2 拍;5 bars of 3 beats|5 小节，每小节 3 拍",
            "4 bars of 2 beats|4 小节，每小节 2 拍;3 bars of 3 beats|3 小节，每小节 3 拍;5 bars of 2 beats|5 小节，每小节 2 拍",
            "2 bars of 4 beats|2 小节，每小节 4 拍;4 bars of 3 beats|4 小节，每小节 3 拍;4 bars of 4 beats|4 小节，每小节 4 拍",
            "6 bars of 2 beats|6 小节，每小节 2 拍;5 bars of 3 beats|5 小节，每小节 3 拍;5 bars of 4 beats|5 小节，每小节 4 拍",
            "4 bars of 3 beats|4 小节，每小节 3 拍;7 bars of 2 beats|7 小节，每小节 2 拍;4 bars of 4 beats|4 小节，每小节 4 拍",
            "3 bars of 4 beats|3 小节，每小节 4 拍;6 bars of 3 beats|6 小节，每小节 3 拍;6 bars of 4 beats|6 小节，每小节 4 拍",
            "8 bars of 2 beats|8 小节，每小节 2 拍;6 bars of 3 beats|6 小节，每小节 3 拍;5 bars of 4 beats|5 小节，每小节 4 拍",
            "5 bars of 4 beats|5 小节，每小节 4 拍;7 bars of 3 beats|7 小节，每小节 3 拍;6 bars of 4 beats|6 小节，每小节 4 拍",
            "6 bars of 3 beats|6 小节，每小节 3 拍;7 bars of 3 beats|7 小节，每小节 3 拍;8 bars of 3 beats|8 小节，每小节 3 拍",
            "7 bars of 2 beats|7 小节，每小节 2 拍;8 bars of 4 beats|8 小节，每小节 4 拍;11 bars of 4 beats|11 小节，每小节 4 拍",
            "3 bars of 2 beats|3 小节，每小节 2 拍;10 bars of 2 beats|10 小节，每小节 2 拍;10 bars of 3 beats|10 小节，每小节 3 拍",
            "10 bars of 3 beats|10 小节，每小节 3 拍;11 bars of 3 beats|11 小节，每小节 3 拍;10 bars of 4 beats|10 小节，每小节 4 拍",
            "5 bars of 3 beats|5 小节，每小节 3 拍;8 bars of 4 beats|8 小节，每小节 4 拍;11 bars of 3 beats|11 小节，每小节 3 拍",
            "4 bars of 2 beats|4 小节，每小节 2 拍;9 bars of 3 beats|9 小节，每小节 3 拍;11 bars of 3 beats|11 小节，每小节 3 拍",
            "3 bars of 3 beats|3 小节，每小节 3 拍;9 bars of 2 beats|9 小节，每小节 2 拍;7 bars of 3 beats|7 小节，每小节 3 拍",
            "10 bars of 2 beats|10 小节，每小节 2 拍;12 bars of 2 beats|12 小节，每小节 2 拍;11 bars of 4 beats|11 小节，每小节 4 拍",
            "3 bars of 3 beats|3 小节，每小节 3 拍;6 bars of 2 beats|6 小节，每小节 2 拍;8 bars of 4 beats|8 小节，每小节 4 拍",
            "5 bars of 2 beats|5 小节，每小节 2 拍;10 bars of 2 beats|10 小节，每小节 2 拍;10 bars of 4 beats|10 小节，每小节 4 拍",
            "11 bars of 2 beats|11 小节，每小节 2 拍;12 bars of 2 beats|12 小节，每小节 2 拍;10 bars of 3 beats|10 小节，每小节 3 拍",
            "4 bars of 2 beats|4 小节，每小节 2 拍;12 bars of 2 beats|12 小节，每小节 2 拍;10 bars of 4 beats|10 小节，每小节 4 拍",
            "11 bars of 2 beats|11 小节，每小节 2 拍;10 bars of 3 beats|10 小节，每小节 3 拍;12 bars of 3 beats|12 小节，每小节 3 拍",
            "4 bars of 2 beats|4 小节，每小节 2 拍;8 bars of 4 beats|8 小节，每小节 4 拍;12 bars of 3 beats|12 小节，每小节 3 拍",
            "5 bars of 2 beats|5 小节，每小节 2 拍;11 bars of 3 beats|11 小节，每小节 3 拍;12 bars of 3 beats|12 小节，每小节 3 拍",
            "7 bars of 4 beats|7 小节，每小节 4 拍;8 bars of 4 beats|8 小节，每小节 4 拍;10 bars of 4 beats|10 小节，每小节 4 拍",
            "4 bars of 2 beats|4 小节，每小节 2 拍;3 bars of 3 beats|3 小节，每小节 3 拍;10 bars of 2 beats|10 小节，每小节 2 拍",
            "5 bars of 3 beats|5 小节，每小节 3 拍;10 bars of 3 beats|10 小节，每小节 3 拍;12 bars of 3 beats|12 小节，每小节 3 拍",
            "4 bars of 2 beats|4 小节，每小节 2 拍;11 bars of 4 beats|11 小节，每小节 4 拍;12 bars of 4 beats|12 小节，每小节 4 拍",
            "5 bars of 2 beats|5 小节，每小节 2 拍;7 bars of 3 beats|7 小节，每小节 3 拍;10 bars of 3 beats|10 小节，每小节 3 拍",
            "7 bars of 4 beats|7 小节，每小节 4 拍;11 bars of 3 beats|11 小节，每小节 3 拍;10 bars of 4 beats|10 小节，每小节 4 拍"
        ]),
        (.init("From the fewest points to the most.", "按总得分从少到多排列。"), [
            "Two 2-pointers|两个 2 分球;Two 3-pointers|两个 3 分球;Four 2-pointers|四个 2 分球",
            "One 3-pointer + one made free throw|一个 3 分球加一次罚球命中;Three 2-pointers|三个 2 分球;Three 3-pointers|三个 3 分球",
            "Five free throws|五次罚球命中;Two 3-pointers + one made free throw|两个 3 分球加一次罚球命中;Four 2-pointers + one made free throw|四个 2 分球加一次罚球命中",
            "Six free throws|六次罚球命中;Four 2-pointers|四个 2 分球;One 3-pointer + four 2-pointers|一个 3 分球加四个 2 分球",
            "Three free throws|三次罚球命中;One 3-pointer + one 2-pointer|一个 3 分球加一个 2 分球;Four 2-pointers|四个 2 分球",
            "One 2-pointer + three made free throws|一个 2 分球加三次罚球命中;Two 3-pointers + one made free throw|两个 3 分球加一次罚球命中;Five 2-pointers|五个 2 分球",
            "Two free throws|两次罚球命中;One 3-pointer|一个 3 分球;Two 2-pointers|两个 2 分球",
            "One 2-pointer|一个 2 分球;Three free throws|三次罚球命中;Two 2-pointers|两个 2 分球",
            "One 3-pointer|一个 3 分球;Five free throws|五次罚球命中;Three 2-pointers|三个 2 分球",
            "Four free throws|四次罚球命中;One 3-pointer + one 2-pointer|一个 3 分球加一个 2 分球;Two 3-pointers|两个 3 分球",
            "One 2-pointer + one free throw|一个 2 分球加一次罚球命中;Two 2-pointers|两个 2 分球;Two 3-pointers|两个 3 分球",
            "Two 2-pointers|两个 2 分球;One 3-pointer + two free throws|一个 3 分球加两次罚球命中;Three 2-pointers|三个 2 分球",
            "Two 3-pointers|两个 3 分球;Three 2-pointers + one free throw|三个 2 分球加一次罚球命中;Three 3-pointers|三个 3 分球",
            "Three 2-pointers|三个 2 分球;Four 2-pointers|四个 2 分球;Three 3-pointers|三个 3 分球",
            "Two 2-pointers + one free throw|两个 2 分球加一次罚球命中;Two 3-pointers|两个 3 分球;Two 3-pointers + two free throws|两个 3 分球加两次罚球命中",
            "Seven free throws|七次罚球命中;Three 3-pointers|三个 3 分球;Five 2-pointers|五个 2 分球",
            "Three 3-pointers|三个 3 分球;Five 2-pointers|五个 2 分球;Four 3-pointers|四个 3 分球",
            "Four 2-pointers|四个 2 分球;Three 3-pointers|三个 3 分球;Three 3-pointers + one 2-pointer|三个 3 分球加一个 2 分球",
            "Five 2-pointers|五个 2 分球;Four 3-pointers|四个 3 分球;Four 3-pointers + one 2-pointer|四个 3 分球加一个 2 分球",
            "Four 3-pointers|四个 3 分球;Six 2-pointers + one free throw|六个 2 分球加一次罚球命中;Five 3-pointers|五个 3 分球",
            "3 made 2-pointers|投中 3 个 2 分球;5 made 3-pointers|投中 5 个 3 分球;10 made 3-pointers|投中 10 个 3 分球",
            "7 made 2-pointers|投中 7 个 2 分球;11 made 2-pointers|投中 11 个 2 分球;10 made 3-pointers|投中 10 个 3 分球",
            "5 made 2-pointers|投中 5 个 2 分球;12 made 2-pointers|投中 12 个 2 分球;11 made 3-pointers|投中 11 个 3 分球",
            "10 made 3-pointers|投中 10 个 3 分球;11 made 3-pointers|投中 11 个 3 分球;12 made 3-pointers|投中 12 个 3 分球",
            "10 made 2-pointers|投中 10 个 2 分球;11 made 2-pointers|投中 11 个 2 分球;12 made 3-pointers|投中 12 个 3 分球",
            "4 made 2-pointers|投中 4 个 2 分球;7 made 2-pointers|投中 7 个 2 分球;10 made 2-pointers|投中 10 个 2 分球",
            "7 made 2-pointers|投中 7 个 2 分球;9 made 3-pointers|投中 9 个 3 分球;11 made 3-pointers|投中 11 个 3 分球",
            "3 made 3-pointers|投中 3 个 3 分球;6 made 2-pointers|投中 6 个 2 分球;8 made 2-pointers|投中 8 个 2 分球",
            "3 made 2-pointers|投中 3 个 2 分球;8 made 2-pointers|投中 8 个 2 分球;11 made 3-pointers|投中 11 个 3 分球",
            "5 made 2-pointers|投中 5 个 2 分球;7 made 2-pointers|投中 7 个 2 分球;11 made 3-pointers|投中 11 个 3 分球",
            "7 made 3-pointers|投中 7 个 3 分球;12 made 2-pointers|投中 12 个 2 分球;10 made 3-pointers|投中 10 个 3 分球",
            "10 made 2-pointers|投中 10 个 2 分球;12 made 2-pointers|投中 12 个 2 分球;10 made 3-pointers|投中 10 个 3 分球",
            "3 made 2-pointers|投中 3 个 2 分球;7 made 3-pointers|投中 7 个 3 分球;12 made 2-pointers|投中 12 个 2 分球",
            "3 made 2-pointers|投中 3 个 2 分球;7 made 2-pointers|投中 7 个 2 分球;10 made 2-pointers|投中 10 个 2 分球",
            "9 made 2-pointers|投中 9 个 2 分球;10 made 3-pointers|投中 10 个 3 分球;11 made 3-pointers|投中 11 个 3 分球",
            "3 made 2-pointers|投中 3 个 2 分球;8 made 2-pointers|投中 8 个 2 分球;9 made 3-pointers|投中 9 个 3 分球",
            "10 made 2-pointers|投中 10 个 2 分球;11 made 2-pointers|投中 11 个 2 分球;12 made 2-pointers|投中 12 个 2 分球",
            "4 made 2-pointers|投中 4 个 2 分球;5 made 2-pointers|投中 5 个 2 分球;11 made 2-pointers|投中 11 个 2 分球",
            "4 made 2-pointers|投中 4 个 2 分球;5 made 3-pointers|投中 5 个 3 分球;9 made 2-pointers|投中 9 个 2 分球",
            "3 made 2-pointers|投中 3 个 2 分球;11 made 2-pointers|投中 11 个 2 分球;9 made 3-pointers|投中 9 个 3 分球"
        ]),
        (.init("From the coldest temperature to the warmest.", "按摄氏温度从低到高排列。"), [
            "Antarctic winter|南极的冬天;A spring breeze|春日微风;The Sahara at noon|正午的撒哈拉沙漠",
            "A home freezer|家用冰箱冷冻室;Normal human body temperature|正常人体体温;Boiling water|沸腾的开水",
            "A snowy hill at −18°C|−18°C 的雪坡;An icy pond at −6°C|−6°C 的冰塘;A forest clearing at 2°C|2°C 的林间空地",
            "Ice cubes|冰块;A warm bath|温暖的泡澡水;Volcanic lava|喷发的火山岩浆",
            "A polar night at −28°C|−28°C 的极夜;An early frost at −2°C|−2°C 的初霜;A foggy trail at 7°C|7°C 的雾中小径",
            "Dry ice|干冰;Fresh snow|刚落下的雪;A natural hot spring|天然温泉",
            "A glacier at −20°C|−20°C 的冰川;Cold tap water at 10°C|10°C 的自来水;A summer beach at 32°C|32°C 的夏日海滩",
            "Liquid nitrogen|液氮;Ice cream in a freezer|冷冻室里的冰淇淋;Freshly brewed hot tea|刚泡好的热茶",
            "A ski slope at −12°C|−12°C 的滑雪道;An autumn morning at 8°C|8°C 的秋日清晨;A greenhouse at 28°C|28°C 的温室",
            "Arctic sea ice|北极海冰;A cool mountain stream|清凉的山涧溪水;A sauna room|桑拿房",
            "A blizzard at −15°C|−15°C 的暴风雪;A rainy day at 12°C|12°C 的雨天;A hot noon at 36°C|36°C 的正午",
            "Freezing point of water (0°C)|水的冰点（0°C）;Room temperature (22°C)|舒适室温（22°C）;Hot oven baking bread (200°C)|烤面包的烤箱（200°C）",
            "A frosted window at −8°C|−8°C 的冰花窗;A brisk breeze at 14°C|14°C 的凉风;A warm soup at 65°C|65°C 的热汤",
            "Mountain summit at −10°C|−10°C 的山顶;Cool cave at 15°C|15°C 的山洞;Desert rock at 50°C|50°C 的沙漠岩石",
            "Winter hailstone|冬日冰雹;Spring puddle|春日水洼;Summer asphalt road|夏日暴晒的柏油路",
            "A chilled fridge (4°C)|冰箱冷藏室（4°C）;A swimming pool (26°C)|泳池水温（26°C）;A hot tub (40°C)|温泉泡池（40°C）",
            "Siberian night at −35°C|−35°C 的西伯利亚之夜;Snowy park at −4°C|−4°C 的雪地公园;Sunny valley at 18°C|18°C 的晴朗山谷",
            "Iced coffee|冰美式;Lukewarm water|温开水;Campfire flames|篝火火焰",
            "Deep sea floor (2°C)|深海海底（2°C）;Tropical reef (27°C)|热带珊瑚礁（27°C）;Hot spring vent (85°C)|温泉泉眼（85°C）",
            "Frosty grass at −3°C|−3°C 的霜草;Mild evening at 19°C|19°C 的舒适傍晚;Steaming kettle at 98°C|98°C 冒热气的水壶",
            "0 °C|0 摄氏度;18 °C|18 摄氏度;27 °C|27 摄氏度",
            "-21 °C|-21 摄氏度;-18 °C|-18 摄氏度;-4 °C|-4 摄氏度",
            "-29 °C|-29 摄氏度;-12 °C|-12 摄氏度;28 °C|28 摄氏度",
            "7 °C|7 摄氏度;43 °C|43 摄氏度;44 °C|44 摄氏度",
            "-9 °C|-9 摄氏度;-8 °C|-8 摄氏度;45 °C|45 摄氏度",
            "20 °C|20 摄氏度;25 °C|25 摄氏度;30 °C|30 摄氏度",
            "-14 °C|-14 摄氏度;20 °C|20 摄氏度;31 °C|31 摄氏度",
            "15 °C|15 摄氏度;32 °C|32 摄氏度;38 °C|38 摄氏度",
            "-3 °C|-3 摄氏度;21 °C|21 摄氏度;39 °C|39 摄氏度",
            "17 °C|17 摄氏度;29 °C|29 摄氏度;42 °C|42 摄氏度",
            "-11 °C|-11 摄氏度;26 °C|26 摄氏度;32 °C|32 摄氏度",
            "-13 °C|-13 摄氏度;-6 °C|-6 摄氏度;17 °C|17 摄氏度",
            "-35 °C|-35 摄氏度;-28 °C|-28 摄氏度;-6 °C|-6 摄氏度",
            "9 °C|9 摄氏度;12 °C|12 摄氏度;40 °C|40 摄氏度",
            "-39 °C|-39 摄氏度;14 °C|14 摄氏度;31 °C|31 摄氏度",
            "-28 °C|-28 摄氏度;-5 °C|-5 摄氏度;11 °C|11 摄氏度",
            "-34 °C|-34 摄氏度;-1 °C|-1 摄氏度;7 °C|7 摄氏度",
            "-34 °C|-34 摄氏度;-30 °C|-30 摄氏度;-22 °C|-22 摄氏度",
            "-8 °C|-8 摄氏度;23 °C|23 摄氏度;38 °C|38 摄氏度",
            "-29 °C|-29 摄氏度;-28 °C|-28 摄氏度;17 °C|17 摄氏度"
        ]),
        (.init("From the least storage to the most. Use 1 GB = 1,000 MB.", "按存储量从小到大排列。按 1 GB = 1,000 MB 计算。"), [
            "A plain text note (5 KB)|一份纯文本文档 (5 KB);A phone photo (3 MB)|一张手机照片 (3 MB);An HD movie (4 GB)|一部高清电影 (4 GB)",
            "900 MB|900 MB;1 GB|1 GB;1,200 MB|1,200 MB",
            "1.2 GB|1.2 GB;1,500 MB|1,500 MB;1.8 GB|1.8 GB",
            "A 3-minute MP3 song (4 MB)|一首 MP3 歌曲 (4 MB);A mobile app (200 MB)|一个手机 App (200 MB);A console game (50 GB)|一款大型主机游戏 (50 GB)",
            "2,150 MB|2,150 MB;2.2 GB|2.2 GB;2,310 MB|2,310 MB",
            "0.6 GB|0.6 GB;700 MB|700 MB;0.85 GB|0.85 GB",
            "A short email (10 KB)|一封纯文本邮件（10 KB）;A PDF menu (2 MB)|一份 PDF 菜单（2 MB）;A software update (3 GB)|一次系统更新包（3 GB）",
            "450 MB|450 MB;0.5 GB|0.5 GB;650 MB|650 MB",
            "1.4 GB|1.4 GB;1,600 MB|1,600 MB;2 GB|2 GB",
            "A phone icon (20 KB)|一个图标文件（20 KB）;A 1-minute video (60 MB)|一段 1 分钟视频（60 MB）;A 4K movie (15 GB)|一部 4K 电影（15 GB）",
            "750 MB|750 MB;0.8 GB|0.8 GB;950 MB|950 MB",
            "2.5 GB|2.5 GB;2,800 MB|2,800 MB;3.1 GB|3.1 GB",
            "A ringtone (500 KB)|一段手机铃声（500 KB）;A podcast episode (50 MB)|一期播客音频（50 MB）;A photo library backup (20 GB)|相册完整备份（20 GB）",
            "150 MB|150 MB;0.2 GB|0.2 GB;350 MB|350 MB",
            "3.8 GB|3.8 GB;4,000 MB|4,000 MB;4.5 GB|4.5 GB",
            "A spreadsheet (100 KB)|一份表格文件（100 KB）;An e-book with images (15 MB)|一本带图电子书（15 MB）;An entire TV season (12 GB)|一整季高清剧集（12 GB）",
            "0.25 GB|0.25 GB;300 MB|300 MB;0.4 GB|0.4 GB",
            "4,800 MB|4,800 MB;5 GB|5 GB;5,500 MB|5,500 MB",
            "A voice note (1 MB)|一条语音消息（1 MB）;A music album (120 MB)|一张音乐专辑（120 MB）;A laptop hard drive (500 GB)|一块笔记本硬盘（500 GB）",
            "0.9 GB|0.9 GB;1,050 MB|1,050 MB;1.2 GB|1.2 GB",
            "160 MB|160 兆字节;0.2 GB|0.2 吉字节;230 MB|230 兆字节",
            "260 MB|260 兆字节;0.3 GB|0.3 吉字节;330 MB|330 兆字节",
            "360 MB|360 兆字节;0.4 GB|0.4 吉字节;430 MB|430 兆字节",
            "460 MB|460 兆字节;0.5 GB|0.5 吉字节;530 MB|530 兆字节",
            "560 MB|560 兆字节;0.6 GB|0.6 吉字节;630 MB|630 兆字节",
            "660 MB|660 兆字节;0.7 GB|0.7 吉字节;730 MB|730 兆字节",
            "760 MB|760 兆字节;0.8 GB|0.8 吉字节;830 MB|830 兆字节",
            "860 MB|860 兆字节;0.9 GB|0.9 吉字节;930 MB|930 兆字节",
            "960 MB|960 兆字节;1 GB|1 吉字节;1030 MB|1030 兆字节",
            "1060 MB|1060 兆字节;1.1 GB|1.1 吉字节;1130 MB|1130 兆字节",
            "1160 MB|1160 兆字节;1.2 GB|1.2 吉字节;1230 MB|1230 兆字节",
            "1260 MB|1260 兆字节;1.3 GB|1.3 吉字节;1330 MB|1330 兆字节",
            "1360 MB|1360 兆字节;1.4 GB|1.4 吉字节;1430 MB|1430 兆字节",
            "1460 MB|1460 兆字节;1.5 GB|1.5 吉字节;1530 MB|1530 兆字节",
            "1560 MB|1560 兆字节;1.6 GB|1.6 吉字节;1630 MB|1630 兆字节",
            "1660 MB|1660 兆字节;1.7 GB|1.7 吉字节;1730 MB|1730 兆字节",
            "1760 MB|1760 兆字节;1.8 GB|1.8 吉字节;1830 MB|1830 兆字节",
            "1860 MB|1860 兆字节;1.9 GB|1.9 吉字节;1930 MB|1930 兆字节",
            "1960 MB|1960 兆字节;2 GB|2 吉字节;2030 MB|2030 兆字节",
            "2060 MB|2060 兆字节;2.1 GB|2.1 吉字节;2130 MB|2130 兆字节"
        ]),
        (.init("From the first event to the last, starting in the morning.", "从当天早上开始，按活动发生的先后排列。"), [
            "Sunrise breakfast|清晨吃早饭;Afternoon tea|下午喝下午茶;Midnight countdown|午夜倒计时",
            "Decorate the room in the morning|早上布置房间;Light birthday candles after dinner|晚饭后点亮生日蜡烛;See everyone off at night|深夜送朋友们回家",
            "Banners at 10:00 a.m.|10:00 挂横幅;Snacks at noon|中午 12:00 准备零食;Music at 12:30 p.m.|12:30 播放音乐",
            "Doors at 6:15 p.m.|18:15 开门;Dinner at 7:00 p.m.|19:00 晚餐;Karaoke at 8:20 p.m.|20:20 唱卡拉 OK",
            "Hair at 8:45 a.m.|08:45 做发型;Photos at 9:20 a.m.|09:20 拍照;Lunch at 12:15 p.m.|12:15 午餐",
            "Wake up and get dressed|早上起床换衣服;Eat lunch with friends|中午和朋友聚餐;Watch fireworks at night|晚上看烟花",
            "Morning coffee at 8:00 a.m.|08:00 喝早咖啡;Picnic at 1:00 p.m.|13:00 野餐;Stargazing at 10:00 p.m.|22:00 看星星",
            "Bake the cake in the morning|早上烤蛋糕;Frost the cake in the afternoon|下午抹奶油;Cut the cake after dinner|晚饭后切蛋糕",
            "Buy flowers at 9:30 a.m.|09:30 买花;Set the table at 5:00 p.m.|17:00 摆餐桌;Toast at 7:30 p.m.|19:30 举杯祝酒",
            "Check in at 2:00 p.m.|14:00 办理入住;Sunset photos at 6:00 p.m.|18:00 拍日落合照;Night market at 9:00 p.m.|21:00 逛夜市",
            "Open curtains at 7:30 a.m.|07:30 拉开窗帘;Brunch at 11:00 a.m.|11:00 吃早午餐;Movie night at 8:30 p.m.|20:30 晚上看电影",
            "Hang lanterns at 10:30 a.m.|10:30 挂灯笼;Family lunch at 12:30 p.m.|12:30 家庭午餐;Lantern walk at 8:00 p.m.|20:00 提灯夜游",
            "Soundcheck at 3:00 p.m.|15:00 试音;Opening act at 7:00 p.m.|19:00 暖场演出;Encore at 10:15 p.m.|22:15 返场安可",
            "Wrap gifts at 9:00 a.m.|09:00 包礼物;Guests arrive at 4:00 p.m.|16:00 客人陆续到场;Group photo at 6:30 p.m.|18:30 拍大合照",
            "Blow up balloons at 11:00 a.m.|11:00 吹气球;Serve snacks at 3:30 p.m.|15:30 上茶歇零食;Board games at 8:00 p.m.|20:00 玩桌游",
            "Shop for groceries at 8:30 a.m.|08:30 去买菜;Marinate BBQ at 1:30 p.m.|13:30 腌制烤串;Light the grill at 6:00 p.m.|18:00 点火烧烤",
            "Morning jog at 7:00 a.m.|07:00 晨跑;Coffee meetup at 10:30 a.m.|10:30 约咖啡;Dinner party at 7:00 p.m.|19:00 晚宴派对",
            "Pick up cake at 11:30 a.m.|11:30 取蛋糕;Tea break at 3:00 p.m.|15:00 下午茶;Make a wish at 8:30 p.m.|20:30 许愿吹蜡烛",
            "Clean living room at 9:15 a.m.|09:15 收拾客厅;Chill drinks at 2:30 p.m.|14:30 冰镇饮料;Dance party at 9:30 p.m.|21:30 派对热舞",
            "Send reminders at 10:00 a.m.|10:00 发聚会提醒;Order pizza at 6:00 p.m.|18:00 点披萨;Say goodnight at 11:00 p.m.|23:00 道晚安散场",
            "Book the hall at 11:30|11:30 订场地;Test music at 12:45|12:45 试音响;Sing at 18:30|18:30 唱歌",
            "Book the hall at 11:30|11:30 订场地;Serve lunch at 16:45|16:45 上午餐;Clean up at 21:00|21:00 清理场地",
            "Hang lights at 07:15|07:15 挂灯串;Take photos at 14:00|14:00 拍合照;Clean up at 21:00|21:00 清理场地",
            "Set tables at 08:30|08:30 摆餐桌;Unpack gifts at 16:15|16:15 拆礼物;Cut cake at 19:45|19:45 切蛋糕",
            "Prepare drinks at 11:00|11:00 备饮料;Test music at 14:30|14:30 试音响;Clean up at 17:00|17:00 清理场地",
            "Prepare drinks at 08:00|08:00 备饮料;Test music at 13:15|13:15 试音响;Dance at 18:30|18:30 跳舞",
            "Prepare drinks at 07:45|07:45 备饮料;Start games at 14:30|14:30 开始游戏;Dance at 19:45|19:45 跳舞",
            "Set tables at 10:00|10:00 摆餐桌;Test music at 15:15|15:15 试音响;Clean up at 18:45|18:45 清理场地",
            "Set tables at 07:00|07:00 摆餐桌;Take photos at 12:30|12:30 拍合照;Award prizes at 17:00|17:00 颁奖",
            "Bake cookies at 07:00|07:00 烤饼干;Unpack gifts at 12:30|12:30 拆礼物;Cut cake at 21:00|21:00 切蛋糕",
            "Bake cookies at 09:15|09:15 烤饼干;Test music at 13:15|13:15 试音响;Sing at 21:00|21:00 唱歌",
            "Prepare drinks at 09:00|09:00 备饮料;Take photos at 15:30|15:30 拍合照;Dance at 18:15|18:15 跳舞",
            "Set tables at 08:45|08:45 摆餐桌;Take photos at 13:30|13:30 拍合照;Clean up at 17:15|17:15 清理场地",
            "Set tables at 09:30|09:30 摆餐桌;Serve lunch at 12:00|12:00 上午餐;Clean up at 20:00|20:00 清理场地",
            "Book the hall at 09:45|09:45 订场地;Start games at 13:15|13:15 开始游戏;Sing at 18:15|18:15 唱歌",
            "Prepare drinks at 10:15|10:15 备饮料;Take photos at 13:00|13:00 拍合照;Cut cake at 20:30|20:30 切蛋糕",
            "Hang lights at 07:45|07:45 挂灯串;Take photos at 12:00|12:00 拍合照;Award prizes at 21:00|21:00 颁奖",
            "Prepare drinks at 10:45|10:45 备饮料;Take photos at 14:30|14:30 拍合照;Clean up at 18:00|18:00 清理场地",
            "Hang lights at 09:45|09:45 挂灯串;Take photos at 14:45|14:45 拍合照;Sing at 18:30|18:30 唱歌",
            "Hang lights at 09:45|09:45 挂灯串;Test music at 12:45|12:45 试音响;Sing at 21:15|21:15 唱歌"
        ]),
        (.init("Put these everyday steps in order.", "把这件日常小事按先后顺序排列。"), [
            "Boil water|烧开水;Pour it over a tea bag|用开水冲茶包;Take the tea bag out|取出茶包",
            "Write a short note|写一张便条;Put it inside an envelope|放进信封里;Seal the envelope|封好信封",
            "Unlock your phone|解锁手机;Take a photo|拍一张照片;Send the photo|发出这张照片",
            "Open the pizza box|打开披萨盒;Take a slice out|取出一片披萨;Eat the slice|吃掉这片披萨",
            "Fill the watering can|给浇水壶装水;Carry it over to the plant|把它提到植物旁边;Water the plant|给植物浇水",
            "Choose a gift|挑选礼物;Wrap the gift|包好礼物;Give it to your friend|把它送给朋友",
            "Put toothpaste on the brush|挤牙膏到牙刷上;Brush your teeth|刷牙;Rinse your mouth|漱口",
            "Wash the apple|洗干净苹果;Slice the apple|把苹果切块;Eat a slice|吃掉一块",
            "Put on socks|先穿袜子;Put on shoes|再穿鞋子;Tie the shoelaces|系好鞋带",
            "Crack the egg into a bowl|把鸡蛋打进碗里;Whisk the egg|把蛋液打散;Cook it in the pan|下锅炒熟",
            "Open the washing machine|打开洗衣机;Put dirty clothes inside|放进脏衣服;Press the start button|按下启动键",
            "Peel the banana|剥开香蕉皮;Take a bite|咬一口香蕉;Throw the peel away|把香蕉皮扔进垃圾桶",
            "Put bread in the toaster|把面包放进烤面包机;Push the lever down|按下加热杆;Spread butter on warm toast|给烤好的吐司抹黄油",
            "Search for a song|搜索一首歌;Press play|点击播放;Turn up the volume|调大音量",
            "Plant a seed in soil|把种子埋进土里;Water the soil|给土壤浇水;Watch the sprout grow|看着嫩芽长出来",
            "Pack your suitcase|把行李装箱;Zip the suitcase shut|拉上行李箱拉链;Roll it out the door|拉着箱子出门",
            "Pick up a menu|拿起菜单;Order your meal|向服务员点菜;Pay the bill after eating|吃完结账",
            "Walk to the elevator|走到电梯口;Press the up button|按上行按钮;Step inside when doors open|门开后走进电梯",
            "Unfold the umbrella|撑开雨伞;Walk through the rain|在雨里行走;Shake off water indoors|进门甩掉雨水",
            "Buy a movie ticket|买电影票;Find your seat|找到对应座位;Watch the movie start|等电影开场",
            "Open the freezer|打开冰箱冷冻室;Take out ice|取出冰块;Drop it in a glass|把冰放进杯子",
            "Draw a circle|画圆;Cut it out|剪下圆形;Glue it onto a card|把圆片粘上卡片",
            "Plant a bulb|种下球茎;Watch it sprout|等它发芽;Pick its flower|摘下开出的花",
            "Crack an egg|打鸡蛋;Whisk it|打散蛋液;Fry the mixture|煎蛋液",
            "Write a script|写剧本;Film the scenes|拍摄场景;Edit the footage|剪辑素材",
            "Find a book|找一本书;Borrow it|借走这本书;Return it|归还这本书",
            "Take a picture|拍照;Print the photo|打印照片;Frame the print|给照片装框",
            "Put a coin in a machine|往机器投币;Select a snack|按键选择零食;Collect it from the slot|从出货口取零食",
            "Thread a needle|穿针;Sew on a button|缝上纽扣;Cut off the spare thread|剪去多余的线",
            "Mix paint|调颜料;Paint the wall|刷墙;Wait for it to dry|等墙面干透",
            "Make dough|和面;Shape the rolls|整形成面包卷;Bake the rolls|烤面包卷",
            "Buy a ticket|买票;Board the train|上火车;Get off at your stop|到站下车",
            "Open a new account|注册新账号;Sign in for the first time|首次登录;Sign out|退出登录",
            "Download a file|下载文件;Open the downloaded file|打开下载的文件;Close the file|关闭文件",
            "Inflate a balloon|吹气球;Tie its neck|扎紧气球口;Pop the tied balloon|戳破扎好的气球",
            "Pick a shirt|挑选衬衣;Try it on|试穿;Take it off|脱下衬衣",
            "Open a jar|打开罐子;Take out a pickle|取出腌黄瓜;Screw the lid back on|重新拧上盖子",
            "Peel a banana|剥香蕉;Slice the peeled banana|把剥好的香蕉切片;Freeze the slices|冷冻香蕉片",
            "Dial a number|拨号;Wait for an answer|等待接听;Say hello to the caller|接通后问好",
            "Fill an ice tray|装水进冰格;Freeze the water|把水冻成冰;Pop the ice out|取出冰块"
        ])
    ]

    // Measurements: NIST SP 430 and Handbook 44.
    // Landmarks: Eiffel Tower, UK Parliament, and US National Park Service.
    // Science: NASA Planetary Fact Sheet, NOAA Ocean Service, Smithsonian.
    // Rules and dates: IFAB, FIBA, IIHF, World Athletics, World Aquatics, FIDE and USNO.
    static let estimatePacks: [(title: PartyText, entries: [Entry])] = [
        (.init("Everyday Measures", "生活度量"), numericEntries("""
        86400|How many seconds are in one full day?|一天一共有多少秒？
        1440|How many minutes are in one day?|一天有多少分钟？
        168|How many hours are in one week?|一周有多少小时？
        206|How many bones are in a typical adult human body?|正常成年人全身有多少块骨头？
        210|How wide is a standard A4 sheet of paper, in millimeters?|一张标准 A4 纸的宽度是多少毫米？
        343|About how fast does sound travel in dry air at 20°C, in meters per second?|声音在 20°C 空气中的传播速度大约是每秒多少米？
        8760|How many hours are in a standard 365-day year?|一个平年（365 天）一共有多少小时？
        104|How many keys are on a standard full-size desktop keyboard?|标准全尺寸台式机键盘通常有多少个按键？
        60|How many minutes are in one hour?|一小时有多少分钟？
        3600|How many seconds are in one hour?|一小时一共有多少秒？
        365|How many days are in a standard non-leap year?|一个平年有多少天？
        297|How tall (long) is a standard A4 sheet of paper, in millimeters?|一张标准 A4 纸的长度是多少毫米？
        32|How many permanent teeth does a typical adult human have (including wisdom teeth)?|正常成年人（含智齿）最多有多少颗恒牙？
        12|How many inches are in one foot?|1 英尺等于多少英寸？
        1000|How many millimeters are in one meter?|1 米等于多少毫米？
        180|What is the sum of the interior angles of any triangle, in degrees?|任意三角形的三个内角之和是多少度？
        360|How many degrees are in a full circle?|一个完整圆周是多少度？
        52|How many cards are in a standard deck of playing cards without jokers?|一副不含大小王的标准扑克牌有几张？
        24|How many hours are in one full day?|一天有多少小时？
        70|Roughly how many beats per minute is an average resting adult heart rate?|健康成年人安静时的平均心率大约是每分钟多少次？
        4320|What is 3 times the minutes in a day?|一天的分钟数的 3 倍是多少？
        525600|How many minutes pass in a non-leap year?|平年一共过了多少分钟？
        1176|What is 7 times the hours in a week?|一周的小时数的 7 倍是多少？
        10080|How many steps in a week at one step per minute around the clock?|假如每分钟走一步，七天不停能走几步？
        43200|What is 12 times the seconds in an hour?|一小时的秒数的 12 倍是多少？
        1825|How many minutes a year are spent doing a five-minute chore daily in a non-leap year?|平年每天花五分钟做家务，全年共多少分钟？
        5000|What is 5 times the millimeters in a meter?|一米的毫米数的 5 倍是多少？
        720|How many hours are in a thirty-day rental?|租期三十天共多少小时？
        3285|What is 9 times the days in a non-leap year?|平年的天数的 9 倍是多少？
        21600|How many seconds does a six-hour flight last?|六小时航班一共多少秒？
        40320|What is 4 times the minutes in a week?|一周的分钟数的 4 倍是多少？
        336|How many hours are in a two-week holiday?|两周假期共有多少小时？
        800|What is 8 times the centimeters in a meter?|一米的厘米数的 8 倍是多少？
        750|How many centimeters of ribbon are used for thirty bows at 25 cm each?|每个蝴蝶结用二十五厘米丝带，三十个要多少厘米？
        144|What is 6 times the hours in a day?|一天的小时数的 6 倍是多少？
        240|How many sheets are in ten packs of two dozen?|每包两打纸，十包共多少张？
        1320|What is 11 times the months in a decade?|十年的月数的 11 倍是多少？
        1120|How many minutes do you spend walking in four weeks at forty minutes a day?|每天步行四十分钟，四周共多少分钟？
        120|What is 2 times the seconds in a minute?|一分钟的秒数的 2 倍是多少？
        165|How many minutes long is a film that lasts two hours and 45 minutes?|一部两小时四十五分钟的电影一共多少分钟？
        """)),
        (.init("Kitchen Measures", "厨房度量"), numericEntries("""
        750|How many milliliters are in a standard bottle of wine?|一瓶标准装葡萄酒的容量是多少毫升？
        139|About how many calories (kcal) are in a 330 ml can of regular Coca-Cola?|一罐 330 毫升普通可乐大约含有多少千卡（大卡）热量？
        35|About how many grams of sugar are in a 330 ml can of regular Coca-Cola?|一罐 330 毫升普通可乐大约含有多少克糖？
        92|About what percent of fresh watermelon is water?|新鲜西瓜的含水量大约是百分之多少？
        250|How many milliliters are in one standard metric measuring cup?|一个标准公制量杯（1 杯）的容量是多少毫升？
        15|How many milliliters are in one standard metric tablespoon?|标准公制的一汤匙（大勺）等于多少毫升？
        74|To what minimum internal Celsius temperature should chicken be cooked for food safety?|按食品安全标准，鸡肉中心温度至少要煮到多少摄氏度才算安全熟透？
        4|At about what Celsius temperature should a home refrigerator's fresh-food section be kept?|家用冰箱的冷藏室通常建议保持在大约多少摄氏度？
        100|At what Celsius temperature does pure water boil at sea level?|标准大气压下，纯水在多少摄氏度沸腾？
        0|At what Celsius temperature does pure water freeze at sea level?|标准大气压下，纯水在多少摄氏度结冰？
        5|How many milliliters are in one standard metric teaspoon?|标准公制的一茶匙（小勺）等于多少毫升？
        500|How many grams are in half a kilogram (1 Chinese jin)?|半公斤（一斤）等于多少克？
        330|How many milliliters are in a standard slim/regular can of soda in China and Europe?|国内常见标准易拉罐可乐的容量是多少毫升？
        50|About how many grams does a standard medium chicken egg weigh?|一个普通中等大小的鸡蛋大约重多少克？
        1000|How many milliliters are in one liter?|1 升等于多少毫升？
        63|At what Celsius temperature does egg white begin to set and turn opaque?|鸡蛋蛋清大约在多少摄氏度开始凝固变白？
        180|What common Celsius oven temperature is used to bake a classic sponge cake or cookies?|家用烤箱烤常见曲奇或海绵蛋糕最常用的温度大约是多少摄氏度？
        3|How many minutes is the classic recommended steeping time for a cup of instant ramen?|泡一碗经典方便面，包装上通常建议焖几分钟？
        18|About how many degrees Celsius below zero should a home freezer be kept (enter positive number)?|家用冰箱冷冻室通常建议保持在零下多少摄氏度？（填正整数）
        95|About what percent of a fresh cucumber is water?|一根新鲜黄瓜的含水量大约是百分之多少？
        3000|What is 3 times the grams in a kilogram?|一千克的克数的 3 倍是多少？
        3750|How many grams of flour for fifteen loaves using 250 g each?|每个面包用二百五十克面粉，十五个要多少克？
        7000|What is 7 times the milliliters in a liter?|一升的毫升数的 7 倍是多少？
        4500|How many milliliters of soup fill eighteen 250 mL bowls?|十八碗汤，每碗二百五十毫升，共几毫升？
        144|What is 12 times the eggs in a dozen?|一打鸡蛋的个数的 12 倍是多少？
        84|How many eggs come in seven cartons of a dozen?|每盒一打鸡蛋，七盒多少个？
        15|What is 5 times the teaspoons in a US tablespoon?|一美制汤匙的茶匙数的 5 倍是多少？
        96|How many US teaspoons equal two US cups?|两美制杯相当于多少美制茶匙？
        144|What is 9 times the US tablespoons in a US cup?|一美制杯的美制汤匙数的 9 倍是多少？
        75|How many 20 g cookies can you make from 1.5 kg of dough?|一点五千克面团能分成多少块二十克的饼干？
        2000|What is 4 times the grams in half a kilo?|半公斤的克数的 4 倍是多少？
        144|How many dumplings in nine trays of sixteen?|每盘十六个饺子，九盘共几个？
        2000|What is 8 times the milliliters in a metric cup?|一个公制杯的毫升数的 8 倍是多少？
        2250|How many milliliters in a punch bowl filled with three 750 mL bottles?|把三瓶七百五十毫升的饮料倒进碗里共有几毫升？
        96|What is 6 times the slices in two eight-slice pies?|两个各切八块的派的总块数的 6 倍是多少？
        180|How many minutes would three batches of bread take at an hour each, baked separately?|三批面包分别烤，每批一小时，共多少分钟？
        11000|What is 11 times the milligrams in a gram?|一克的毫克数的 11 倍是多少？
        125|How many grams per serving if two kilos of rice are split sixteen ways?|两千克米分十六份，每份多少克？
        32|What is 2 times the ounces in a pound?|一磅的盎司数的 2 倍是多少？
        640|How many grams of cheese for eight pizzas using 80 g each?|每张披萨用八十克奶酪，八张共几克？
        """)),
        (.init("Animal Numbers", "动物数字"), numericEntries("""
        7|How many neck vertebrae does a giraffe have?|长颈鹿的脖子里有多少块颈椎骨？
        3|How many hearts does an octopus have?|章鱼有几颗心脏？
        6|How many legs does an adult ant have?|一只成年蚂蚁有几条腿？
        270|About how many degrees can an owl turn its head without moving its body?|猫头鹰在身体不动的情况下，头最多大约能转动多少度？
        10|How many arms and feeding tentacles does a giant squid have altogether?|大王乌贼的短腕和摄食长触腕一共有几条？
        5|How many eyes does a honeybee have in total?|一只蜜蜂一共有几只眼睛？
        42|How many permanent teeth does a typical adult dog have?|一只成年狗通常有多少颗牙齿？
        22|About how many months does an African elephant's pregnancy last?|非洲象的怀孕期大约有多少个月？
        48|How many legs do six healthy adult spiders have altogether?|六只健全的成年蜘蛛一共有几条腿？
        2|How many humps does a Bactrian camel have?|双峰骆驼背上有几个驼峰？
        4|How many stomachs (chambers) does a cow's digestive system have?|一头牛的胃一共有几个胃室？
        30|About how many teeth does an adult domestic cat have?|一只成年家猫通常有多少颗牙齿？
        120|About how many kilometers per hour can a cheetah reach at top sprint speed?|猎豹全力冲刺的最高时速大约能达到每小时多少公里？
        9|About how many months is a human pregnancy?|人类怀孕期大约是几个月？
        32|About how many brains does a leech have?|一条水蛭体内一共有多少个神经节「脑」？
        500|About how many kilograms can an adult male polar bear weigh on average?|一头成年雄性北极熊平均体重大约是多少公斤？
        100|About how many years can a giant Galápagos tortoise live in the wild?|加拉帕戈斯象龟在野外通常能活大约多少年？
        300|About how many teeth does a great white shark have in its mouth at one time?|一条大白鲨嘴里同时大约排着多少颗牙齿？
        18|About how many hours a day does a koala typically sleep?|一只考拉每天大约要睡多少小时？
        60|About how many kilometers per hour can a kangaroo hop at top speed?|一只红袋鼠最高跳跃时速大约能达到每小时多少公里？
        24|What is 3 times the legs on an adult spider?|成年蜘蛛的腿数的 3 倍是多少？
        68|How many legs do five dogs and eight ants have in total?|五只狗和八只蚂蚁共有几条腿？
        56|What is 7 times the arms on an octopus?|章鱼的腕数的 7 倍是多少？
        56|How many arms do seven octopuses have altogether?|七只章鱼共有多少条腕？
        72|What is 12 times the legs on an adult ant?|成蚁的腿数的 12 倍是多少？
        90|How many legs on a line of fifteen adult beetles?|十五只成年甲虫共有几条腿？
        15|What is 5 times the hearts in an octopus?|章鱼的心脏数的 5 倍是多少？
        36|How many hearts would twelve octopuses have altogether?|十二只章鱼共有几颗心脏？
        36|What is 9 times the legs on a horse?|马的腿数的 9 倍是多少？
        128|How many hooves in a parade of thirty-two horses?|三十二匹马列队共有几只蹄？
        16|What is 4 times the wings on a butterfly?|蝴蝶的翅膀数的 4 倍是多少？
        72|How many wings do eighteen butterflies have?|十八只蝴蝶共有几片翅膀？
        80|What is 8 times the legs on a lobster?|龙虾含螯的步足数的 8 倍是多少？
        100|How many legs on ten lobsters, counting claws as legs?|十只龙虾连螯算在内一共几条步足？
        108|What is 6 times the toes on a typical house cat?|普通家猫的脚趾总数的 6 倍是多少？
        54|How many toes on three typical house cats, including dewclaws?|三只普通家猫连狼爪趾在内共有几根脚趾？
        88|What is 11 times the legs on a scorpion?|蝎子的腿数的 11 倍是多少？
        42|How many eyes do twenty-one healthy owls have?|二十一只健康猫头鹰共有几只眼睛？
        8|What is 2 times the wings on a honeybee?|蜜蜂的翅膀数的 2 倍是多少？
        96|How many wings on two dozen adult worker honeybees?|两打成年工蜂共有几片翅膀？
        """)),
        (.init("Famous Landmarks", "著名地标"), numericEntries("""
        330|About how tall is the Eiffel Tower in meters, including its antenna?|连同天线，埃菲尔铁塔大约有多少米高？
        1889|In what year did the Eiffel Tower open to the public?|埃菲尔铁塔在哪一年向公众开放？
        96|About how tall is London's Elizabeth Tower, home of Big Ben, in meters?|大本钟所在的伊丽莎白塔大约有多少米高？
        8849|How tall is Mount Everest, rounded to the nearest meter?|珠穆朗玛峰的海拔高度大约是多少米？四舍五入到整数。
        21196|What is the official total length of the Great Wall of China across all dynasties, in kilometers?|按官方普查数据，中国历代长城总长度大约是多少公里？
        828|How tall is the Burj Khalifa in Dubai, the world's tallest building, in meters?|世界最高建筑迪拜哈利法塔有多高（米）？
        93|Rounded to the nearest meter, how tall is the Statue of Liberty from ground level to the torch tip?|从地面到火炬尖端，自由女神像大约有多少米高？四舍五入到整数。
        632|How tall is the Shanghai Tower, China's tallest skyscraper, in meters?|中国第一高楼上海中心大厦有多高（米）？
        1937|In what year did San Francisco's Golden Gate Bridge open?|旧金山金门大桥是在哪一年通车的？
        443|About how tall is the Empire State Building in New York, including its antenna, in meters?|连同天线，纽约帝国大厦大约有多高（米）？
        3776|How tall is Mount Fuji in Japan, in meters?|日本富士山的海拔高度是多少米？
        138|About how tall is the Great Pyramid of Giza today, in meters?|埃及胡夫大金字塔现存高度大约是多少米？
        555|How tall is Lotte World Tower in Seoul, in meters?|韩国首尔乐天世界塔有多高（米）？
        634|How tall is Tokyo Skytree, the world's tallest tower, in meters?|世界第一高塔东京晴空塔有多高（米）？
        508|How tall is Taipei 101, in meters?|台北 101 大楼的高度是多少米？
        1973|In what year did the Sydney Opera House officially open?|悉尼歌剧院是在哪一年正式落成开放的？
        56|About how tall is the Leaning Tower of Pisa, in meters?|意大利比萨斜塔的高度大约是多少米？
        2737|About how long is San Francisco's Golden Gate Bridge, in meters?|旧金山金门大桥全长大约是多少米？
        192|How tall is the Gateway Arch in St. Louis, in meters?|美国圣路易斯大拱门的高度是多少米？
        468|How tall is the Oriental Pearl Tower in Shanghai, in meters?|上海东方明珠广播电视塔有多高（米）？
        990|What is 3 times the height of the Eiffel Tower in meters?|埃菲尔铁塔含天线高度米数的 3 倍是多少？
        178|How many meters apart are the heights of the Eiffel Tower and Taipei 101?|埃菲尔铁塔含天线和台北一零一高度相差约多少米？
        5796|What is 7 times the height of Burj Khalifa in meters?|哈利法塔高度米数的 7 倍是多少？
        194|How many meters apart are the heights of Burj Khalifa and Tokyo Skytree?|哈利法塔和东京晴空塔高度相差约多少米？
        7584|What is 12 times the height of Shanghai Tower in meters?|上海中心高度米数的 12 倍是多少？
        536|How many meters apart are the heights of Shanghai Tower and Elizabeth Tower?|上海中心和伦敦伊丽莎白塔高度相差约多少米？
        2540|What is 5 times the height of Taipei 101 in meters?|台北一零一高度米数的 5 倍是多少？
        47|How many meters apart are the heights of Taipei 101 and Lotte World Tower?|台北一零一和乐天世界塔高度相差约多少米？
        5706|What is 9 times the height of Tokyo Skytree in meters?|东京晴空塔高度米数的 9 倍是多少？
        442|How many meters apart are the heights of Tokyo Skytree and the Gateway Arch?|东京晴空塔和圣路易斯大拱门高度相差约多少米？
        384|What is 4 times the height of Elizabeth Tower in meters?|伦敦伊丽莎白塔高度米数的 4 倍是多少？
        372|How many meters apart are the heights of Elizabeth Tower and the Oriental Pearl Tower?|伦敦伊丽莎白塔和东方明珠塔高度相差约多少米？
        4440|What is 8 times the height of Lotte World Tower in meters?|乐天世界塔高度米数的 8 倍是多少？
        363|How many meters taller is Lotte World Tower than the Gateway Arch?|乐天世界塔比圣路易斯大拱门约高多少米？
        1152|What is 6 times the height of the Gateway Arch in meters?|圣路易斯大拱门高度米数的 6 倍是多少？
        138|How many meters apart are the heights of the Gateway Arch and the Eiffel Tower?|圣路易斯大拱门和埃菲尔铁塔含天线高度相差约多少米？
        5148|What is 11 times the height of the Oriental Pearl Tower in meters?|东方明珠塔高度米数的 11 倍是多少？
        360|How many meters apart are the heights of the Oriental Pearl Tower and Burj Khalifa?|东方明珠塔和哈利法塔高度相差约多少米？
        5474|What is 2 times the length of the Golden Gate Bridge in meters?|金门大桥长度米数的 2 倍是多少？
        5474|How many meters to walk the full Golden Gate Bridge and back?|走完金门大桥全长再原路返回，约多少米？
        """)),
        (.init("Music & Instruments", "音乐与乐器"), numericEntries("""
        88|How many keys are on a standard modern piano?|标准现代钢琴有多少个琴键？
        52|How many white keys are on a standard 88-key piano?|一架标准 88 键钢琴有多少个白键？
        440|In Hz, what frequency is standard concert pitch A above middle C tuned to?|国际标准音高（中央 C 上方的 A 音）的频率是多少赫兹（Hz）？
        6|How many strings are on a standard acoustic guitar?|常见的标准原声吉他有几根弦？
        21|How many strings does a standard modern Chinese guzheng have?|现代标准古筝通常有多少根弦？
        3|How many valves does a standard modern trumpet have?|标准现代小号有几个活塞阀？
        12|How many semitones make one octave in Western music?|在常见西方乐理里，一个八度包含多少个半音？
        47|How many strings does a standard modern concert grand harp typically have?|标准现代音乐会大型竖琴通常有多少根弦？
        36|How many black keys are on a standard 88-key piano?|一架标准 88 键钢琴有多少个黑键？
        40|How many strings are on the ten standard violins in a school orchestra altogether?|学校乐团的十把标准小提琴一共有多少根弦？
        4|How many strings does a standard ukulele have?|一把标准尤克里里有几根弦？
        5|How many horizontal lines make up a standard musical staff?|标准五线谱上有几条横线？
        7|How many natural notes (do-re-mi-fa-sol-la-ti) are in a major scale?|一个大调音阶里有几个基本自然音级（do re mi fa sol la ti）？
        120|In BPM, what is the classic tempo of a standard march (beats per minute)?|经典进行曲的标准节拍速度通常是每分钟多少拍（BPM）？
        1960|In what year was the legendary British band The Beatles formed in Liverpool?|传奇乐队披头士（The Beatles）是在哪一年在利物浦组建的？
        1982|In what year was Michael Jackson's best-selling album 'Thriller' released?|迈克尔·杰克逊的经典专辑《Thriller》是在哪一年发行的？
        8|How many notes span one full octave counting both start and end notes?|把首尾都算上，一个八度跨过多少个音级？
        4|How many strings does a standard cello have?|一把标准大提琴有几根弦？
        33|At about how many RPM (rotations per minute) does a standard 12-inch LP vinyl record spin?|标准 12 寸黑胶唱片播放时的转速大约是每分钟多少转（RPM）？
        74|Originally, how many minutes of audio was the standard audio CD designed to hold?|最初设计标准音乐 CD 光盘时，容量定为大约多少分钟？
        264|What is 3 times the keys on a standard piano?|标准钢琴琴键数的 3 倍是多少？
        360|How many beats in three minutes at 120 BPM?|每分钟一百二十拍，三分钟共多少拍？
        28|What is 7 times the strings on a standard violin?|标准小提琴弦数的 7 倍是多少？
        240|How many strings on forty standard six-string guitars?|四十把六弦吉他共有多少根弦？
        72|What is 12 times the strings on a standard classical guitar?|标准古典吉他弦数的 12 倍是多少？
        176|How many keys in a duet played on two standard full-sized pianos, counting every key once?|两架标准全尺寸钢琴合奏，所有琴键合计多少个？
        60|What is 5 times the semitones in an octave?|十二平均律八度内的半音数的 5 倍是多少？
        48|How many semitones span four octaves in equal temperament?|十二平均律四个八度有几个半音？
        144|What is 9 times the beats in four bars of common time?|四小节四四拍的拍数的 9 倍是多少？
        128|How many beats in 32 bars of four-four time?|三十二小节四四拍共有多少拍？
        144|What is 4 times the black keys on a standard piano?|标准钢琴黑键数的 4 倍是多少？
        108|How many black keys are on three standard pianos?|三架标准钢琴共有多少黑键？
        416|What is 8 times the white keys on a standard piano?|标准钢琴白键数的 8 倍是多少？
        104|How many white keys on a pair of standard pianos?|两架标准钢琴共有多少白键？
        24|What is 6 times the strings on a standard cello?|标准大提琴弦数的 6 倍是多少？
        40|How many fingers, thumbs included, do four pianists with ten each have?|四位钢琴家每人十指，合计几根手指？
        990|What is 11 times the beats in a minute at a tempo of ninety?|每分钟九十拍时一分钟的拍数的 11 倍是多少？
        270|How many beats in a minute and a half at 180 BPM?|每分钟一百八十拍，一分半钟多少拍？
        6|What is 2 times the valves on a standard modern trumpet?|常见现代小号的活塞数的 2 倍是多少？
        420|How many seconds in two tracks lasting three and four minutes?|三分钟和四分钟的两首歌合计多少秒？
        """)),
        (.init("Sports & Games", "运动与棋类"), numericEntries("""
        11|In standard association football, how many players can one team have on the field, including the goalkeeper?|标准足球比赛中，一队场上最多有几人？包括守门员。
        45|How many regulation minutes are in one half of a standard football match?|标准足球比赛的一个半场常规时间是多少分钟？
        42195|How many meters are in a full marathon?|全程马拉松是多少米？
        50|How long is a long-course swimming pool, in meters?|长池游泳比赛的泳池有多长？用米回答。
        10|Under FIBA rules, how many minutes are in one basketball quarter?|按国际篮联规则，篮球一节有几分钟？
        20|Under IIHF rules, how many minutes are in one regulation ice hockey period?|按国际冰球联合会规则，冰球比赛每节的常规时间是多少分钟？
        64|How many squares are on a standard chessboard?|标准国际象棋棋盘上共有多少个方格？
        305|How high is a standard basketball rim above the floor, in centimeters?|标准篮球筐距离地面的高度是多少厘米？
        5|How many players from one basketball team are on the court at once?|标准篮球比赛中，每队同时在场上有几人？
        90|How many regulation minutes are in a full standard soccer match?|一场标准足球比赛常规时间一共是多少分钟？
        18|How many holes are in a standard full round of golf?|一场标准高尔夫球赛一共要打多少个洞？
        10|How many pins are set up at the start of a bowling frame?|标准十瓶保龄球开局摆多少个球瓶？
        300|What is the maximum possible perfect score in a single game of ten-pin bowling?|标准十瓶保龄球单局最高满分是多少分？
        21|How many points win a standard badminton game (under rally scoring)?|现代羽毛球比赛单局先得多少分获胜？
        11|How many points win a standard modern table tennis game?|现代乒乓球比赛单局先得多少分获胜？
        9|How many innings are in a standard regulation baseball game?|一场标准棒球比赛常规有多少局？
        400|How many meters is one lap around a standard outdoor athletics track?|标准室外田径场最内道一圈是多少米？
        32|How many chess pieces are on the board at the start of a game (both sides combined)?|国际象棋开局时，棋盘上黑白双方一共有多少枚棋子？
        1930|In what year was the very first FIFA World Cup held in Uruguay?|第一届足球世界杯是在哪一年举办的？
        2008|In what year were the Summer Olympic Games held in Beijing?|北京夏季奥运会是在哪一年举办的？
        192|What is 3 times the squares on a chessboard?|国际象棋棋盘格数的 3 倍是多少？
        256|How many playing squares on four chessboards?|四副国际象棋棋盘共有几格？
        224|What is 7 times the starting pieces in chess?|国际象棋双方初始棋子数的 7 倍是多少？
        80|How many pawns start on five chessboards?|五副国际象棋开局共有几个兵？
        132|What is 12 times the players on a full soccer team on the field?|足球一队满员上场人数的 12 倍是多少？
        66|How many starting players in three full soccer matches including both sides?|三场满员足球赛，所有队首发合计几人？
        90|What is 5 times the holes in a full round of golf?|标准高尔夫一轮洞数的 5 倍是多少？
        72|How many holes are played over four 18-hole rounds?|每轮十八洞，四轮共打几洞？
        468|What is 9 times the cards in a standard deck without jokers?|去掉大小王的扑克牌张数的 9 倍是多少？
        208|How many cards in four standard decks without jokers?|四副扑克去掉大小王共几张？
        360|What is 4 times the minutes in regulation soccer?|常规足球比赛分钟数的 4 倍是多少？
        5400|How many seconds in 90 minutes of regulation soccer?|足球常规九十分钟共多少秒？
        8|What is 8 times the points for a basketball free throw?|篮球罚中一球得分的 8 倍是多少？
        150|How many points for fifty successful three-pointers?|投进五十记三分球得多少分？
        30|What is 6 times the rings in the Olympic symbol?|奥运标志的环数的 6 倍是多少？
        45|How many Olympic rings appear on nine Olympic flags?|九面奥运旗上共有几个奥运环？
        110|What is 11 times the pins in tenpin bowling?|十瓶保龄球的瓶数的 11 倍是多少？
        120|How many pins fall in twelve tenpin bowling strikes?|十瓶保龄球连续十二次全中共击倒几瓶？
        12|What is 2 times the faces of a normal die?|普通骰子的面数的 2 倍是多少？
        126|How many pips in total on six ordinary six-sided dice?|六颗普通六面骰子所有面共有几点？
        """)),
        (.init("Earth & Oceans", "地球与海洋"), numericEntries("""
        71|About what percent of Earth's surface is covered by ocean?|地球表面大约百分之多少被海洋覆盖？填整数。
        3682|About how deep is the ocean on average, in meters, using NOAA's figure?|按 NOAA 的资料，海洋平均深度约为多少米？
        10935|About how deep is Challenger Deep, in meters, using NOAA's cited estimate?|按 NOAA 引用的估计，挑战者深渊大约有多少米深？
        40075|About how long is Earth's equator, in kilometers?|地球赤道的周长大约是多少公里？
        6371|About how many kilometers is Earth's mean radius from surface to center?|地球从表面到地心的平均半径大约是多少公里？
        12756|About how wide is Earth at its equator, in kilometers, using NASA's fact sheet?|按 NASA 的资料，地球的赤道直径约为多少公里？
        6300|About how long is the Yangtze River, Asia's longest river, in kilometers?|亚洲第一长河长江的长度大约是多少公里？
        78|About what percent of Earth's atmosphere is nitrogen?|地球大气层中氮气大约占百分之多少？
        21|About what percent of Earth's atmosphere is oxygen?|地球大气层中氧气大约占百分之多少？
        7|How many continents are traditionally counted on Earth?|地球上通常划分成几个大洲？
        5|How many major oceans are recognized on Earth?|地球上通常划分为几个大洋？
        29|About what percent of Earth's surface is land?|地球表面大约百分之多少是陆地？
        6650|About how long is the Nile River, in kilometers?|尼罗河全长大约是多少公里？
        6400|About how long is the Amazon River, in kilometers?|亚马逊河全长大约是多少公里？
        195|About how many sovereign countries are there in the world today (UN members + observers)?|目前全世界大约有多少个主权国家？
        24|How many standard hourly time zones divide the globe?|全球理论上共划分为多少个标准时区？
        23|Rounded to a whole degree, about how many degrees is Earth's axial tilt?|地球自转轴的倾角大约是多少度（取整数）？
        5500|About how hot is the surface of the Sun, in degrees Celsius?|太阳表面的温度大约是多少摄氏度？
        15|About how many degrees Celsius is Earth's global average surface temperature?|地球全球平均地表温度大约是多少摄氏度？
        4500|About how many million years old is Earth (4.5 billion years)?|地球的年龄大约是多少百万年（45 亿年 = 填 4500）？
        11046|What is 3 times the average ocean depth in meters?|海洋平均深度米数的 3 倍是多少？
        20038|About how many kilometers is halfway around Earth's equator, using 40,075 km for a full loop and rounding halves up?|地球赤道全长按四万零七十五公里算，半圈约几公里？四舍五入。
        44597|What is 7 times the approximate Earth radius in kilometers?|地球平均半径公里数的 7 倍是多少？
        12742|How many kilometers is Earth's mean diameter using a radius of 6,371 km?|地球平均半径按六千三百七十一公里算，平均直径几公里？
        480900|What is 12 times the approximate equatorial circumference in kilometers?|地球赤道周长公里数的 12 倍是多少？
        80150|How many kilometers for two laps of a 40,075 km equator?|赤道一圈四万零七十五公里，绕两圈多少公里？
        44245|What is 5 times the height of Mount Everest in meters?|珠峰高度米数的 5 倍是多少？
        9849|From one kilometer below sea level to Everest at 8,849 m, what is the vertical rise in meters?|从海平面下一千米到海拔八千八百四十九米的珠峰，垂直上升多少米？
        639|What is 9 times the approximate ocean coverage percentage?|地表海洋覆盖百分比的 9 倍是多少？
        710|If a map has 1,000 equal-area tiles and 71% are ocean, how many are ocean tiles?|地图分成一千个等面积方格，海洋占百分之七十一，有几个海洋格？
        116|What is 4 times the approximate land coverage percentage?|地表陆地覆盖百分比的 4 倍是多少？
        145|If land covers 29% of a 500-square-kilometer island region, how many square kilometers are land?|五百平方公里的群岛区域有百分之二十九是陆地，陆地多少平方公里？
        8000|What is 8 times the meters in a kilometer?|一公里的米数的 8 倍是多少？
        12500|How many meters of shoreline make up 12.5 km?|十二点五公里海岸线是多少米？
        600|What is 6 times the centimeters in a meter of rainfall?|一米降雨的厘米数的 6 倍是多少？
        350|How many millimeters of rain is 35 centimeters?|三十五厘米降雨量等于几毫米？
        20372|What is 11 times the meters in a nautical mile?|一海里的米数的 11 倍是多少？
        9260|How many meters are in five nautical miles?|五海里是多少米？
        48|What is 2 times the hours in a solar day?|平均太阳日小时数的 2 倍是多少？
        216|How many hours are there in nine mean solar days?|九个平均太阳日共多少小时？
        """)),
        (.init("Digital Storage", "数字存储"), numericEntries("""
        8|How many bits make one byte?|一个字节等于多少比特？
        256|How many distinct values can a single 8-bit byte represent?|1 个字节（8 比特）一共能表示多少种不同的数值？
        700|How many megabytes of data does a standard 80-minute CD-R disc hold?|一张标准 80 分钟 CD 光盘的存储容量是多少 MB？
        1440|How many kilobytes of data could a classic 3.5-inch high-density floppy disk hold?|经典的 3.5 英寸高密度软盘容量是多少 KB？
        1024|Using binary units, how many bytes are in one kibibyte (KiB)?|按二进制单位，1 KiB 等于多少字节？
        2007|In what year was the very first iPhone released?|第一代 iPhone 是在哪一年发布的？
        1989|In what year did Tim Berners-Lee invent the World Wide Web?|万维网（WWW）是在哪一年发明的？
        65536|How many distinct values can a 16-bit unsigned number represent?|一个 16 位二进制数一共能表示多少种不同的数值？
        16|How many bits are in 2 bytes?|2 个字节等于多少比特？
        64|How many bits is a modern 64-bit smartphone processor architecture?|现代 64 位手机处理器一次处理的字长是多少比特？
        1998|In what year was Google founded?|谷歌（Google）公司是在哪一年成立的？
        1976|In what year was Apple Computer founded?|苹果（Apple）公司是在哪一年成立的？
        1975|In what year was Microsoft founded?|微软（Microsoft）公司是在哪一年成立的？
        2004|In what year was Facebook launched?|Facebook 是在哪一年上线的？
        2005|In what year was YouTube launched?|YouTube 是在哪一年上线的？
        2010|In what year was Instagram launched?|Instagram 是在哪一年上线的？
        2011|In what year was WeChat (Weixin) first released?|微信（WeChat）最早是在哪一年发布的？
        1080|How many vertical pixels are in standard Full HD (1080p) video?|标准全高清（1080p）视频的纵向像素高度是多少？
        2160|How many vertical pixels are in standard 4K UHD video?|标准 4K 超高清视频的纵向像素高度是多少？
        60|How many frames per second is standard smooth 60fps video or screen refresh?|常见流畅视频或标准屏幕刷新率 60fps 是每秒多少帧？
        24|What is 3 times the bits in a byte?|一字节的比特数的 3 倍是多少？
        256|How many bits are in a 32-byte key?|三十二字节密钥共有几比特？
        7168|What is 7 times the bytes in a kibibyte?|一二进制千字节的字节数的 7 倍是多少？
        4096|How many bytes in four kibibytes?|四个二进制千字节有几字节？
        12000|What is 12 times the megabytes in a decimal gigabyte?|一十进制吉字节的兆字节数的 12 倍是多少？
        2500|How many MB in a 2.5 GB movie using decimal units?|按十进制，二点五吉字节电影有多少兆字节？
        5000|What is 5 times the gigabytes in a decimal terabyte?|一十进制太字节的吉字节数的 5 倍是多少？
        8000|How many GB on four 2 TB disks using decimal units?|四块两太字节硬盘按十进制有多少吉字节？
        36|What is 9 times the bits in a nibble?|半字节的比特数的 9 倍是多少？
        32|How many nibbles in sixteen bytes?|十六字节包含几个半字节？
        4000|What is 4 times the bytes in a decimal kilobyte?|一十进制千字节的字节数的 4 倍是多少？
        750|How many 4 MB photos fit in 3 GB using decimal units?|按十进制，三吉字节能放几张四兆字节的照片？
        16|What is 8 times the colors in one bit of color depth?|一位色深的颜色数的 8 倍是多少？
        16|How many distinct colors are possible at four bits per pixel?|每像素四比特最多能表示几种颜色？
        1536|What is 6 times the values in an unsigned byte?|无符号字节可表示的数值个数的 6 倍是多少？
        65536|How many distinct values can two bytes hold?|两字节能表示多少种不同数值？
        352|What is 11 times the bits in four bytes?|四字节的比特数的 11 倍是多少？
        128|How many bytes are needed for 1,024 bits?|一千零二十四比特需要多少字节？
        2048|What is 2 times the mebibytes in a gibibyte?|一二进制吉字节的二进制兆字节数的 2 倍是多少？
        3072|How many MiB are in three GiB?|三个二进制吉字节有几个二进制兆字节？
        """)),
        (.init("Holidays & Calendar", "节日与日历"), numericEntries("""
        1461|How many days are in a 4-year span that includes one leap year?|包含一个闰年的连续 4 年一共有多少天？
        97|How many leap years occur in a full 400-year Gregorian calendar cycle?|在公历完整的 400 年周期里，一共有多少个闰年？
        1582|In what year was the Gregorian calendar first introduced?|我们现在使用的公历（格里高利历）最早是在哪一年启用的？
        354|About how many days are in a regular 12-month lunar year?|一个不含闰月的普通农历年大约有多少天？
        384|About how many days are in a 13-month lunar leap year?|一个包含闰月（13 个月）的农历年大约有多少天？
        1970|In what year was the first Earth Day celebrated?|世界上第一个「世界地球日」是在哪一年举办的？
        1896|In what year were the first modern Olympic Games held?|第一届现代奥林匹克运动会是在哪一年举办的？
        31|What date in October is Halloween? Enter the day of the month.|万圣节前夜是 10 月几日？
        366|How many days are in a leap year?|一个闰年一共有多少天？
        12|How many months are in one calendar year?|一年有几个月？
        7|How many days are in one week?|一周有几天？
        29|How many days does February have in a leap year?|闰年的二月有多少天？
        25|What date in December is Christmas Day?|圣诞节是 12 月几日？
        14|What date in February is Valentine's Day?|情人节是 2 月几日？
        12|How many animals are in the Chinese zodiac cycle?|中国十二生肖一共有几种动物？
        24|How many traditional solar terms (Jieqi) are in the Chinese calendar?|中国传统历法中一共有多少个节气？
        60|How many years make one full Sexagenary cycle (Jiazi) in the traditional Chinese calendar?|中国传统干支纪年中，一个完整「甲子」循环是多少年？
        100|How many years are in one century?|一个世纪有多少年？
        1000|How many years are in one millennium?|一个千年（Millennium）有多少年？
        31|How many days are in the month of December?|十二月一共有多少天？
        1098|What is 3 times the days in a leap year?|闰年天数的 3 倍是多少？
        8784|How many hours are there in a leap year?|闰年有多少小时？
        210|What is 7 times the days in April?|四月天数的 7 倍是多少？
        720|How many hours does April have using 24-hour days?|每天按二十四小时算，四月有多少小时？
        372|What is 12 times the days in December?|十二月天数的 12 倍是多少？
        744|How many hours are in December using 24-hour days?|每天按二十四小时算，十二月有多少小时？
        60|What is 5 times the months in a year?|一年月数的 5 倍是多少？
        180|How many months pass between a fifth and a twentieth birthday?|五岁生日到二十岁生日相隔多少个月？
        126|What is 9 times the days in a fortnight?|两周天数的 9 倍是多少？
        42|How many days are in three fortnights?|三个两周一共几天？
        400|What is 4 times the years in a century?|一世纪年数的 4 倍是多少？
        1200|How many months are in one century?|一个世纪多少个月？
        96|What is 8 times the animals in the Chinese zodiac?|生肖数量的 8 倍是多少？
        60|How many years do five Chinese zodiac cycles take?|五轮生肖共几年？
        144|What is 6 times the traditional Chinese solar terms?|中国传统节气数的 6 倍是多少？
        96|How many traditional solar terms occur in four full cycles?|四轮二十四节气共有多少个节气？
        308|What is 11 times the days in February in a common year?|平年二月天数的 11 倍是多少？
        59|How many days in January and February together in a common year?|平年的一月和二月共有多少天？
        2000|What is 2 times the years in a millennium?|一千纪的年数的 2 倍是多少？
        3650|How many days in ten years if all are counted as common years?|十年全按平年算有多少天？
        """)),
        (.init("Space by the Numbers", "太空数字"), numericEntries("""
        1969|In what year did humans first land on the Moon?|人类首次登上月球是在哪一年？
        88|About how many Earth days does Mercury take to go around the Sun?|水星绕太阳一圈大约要多少个地球日？
        225|About how many Earth days does Venus take to go around the Sun, rounded to a whole day?|金星绕太阳一圈大约要多少个地球日？四舍五入到整数。
        687|About how many Earth days are in one Martian year?|火星上的一年大约有多少个地球日？
        384400|About how many kilometers is the average distance from Earth to the Moon?|地球到月球的平均距离大约是多少公里？
        499|About how many seconds does sunlight take to travel from the Sun to Earth?|太阳光从太阳表面到达地球大约需要多少秒？
        3475|About how wide is the Moon in kilometers, using NASA's fact sheet?|按 NASA 的资料，月球直径大约是多少公里？
        10|Rounded to a whole hour, approximately how long is one rotation of Jupiter?|木星自转一圈大约要多少小时？四舍五入到整数。
        8|How many planets are officially recognized in our solar system?|太阳系目前官方确认有几颗行星？
        1957|In what year was Sputnik 1, the first artificial satellite, launched?|人类第一颗人造卫星斯普特尼克 1 号是在哪一年发射的？
        1961|In what year did Yuri Gagarin become the first human in space?|尤里·加加林在哪一年成为首位进入太空的人类？
        1990|In what year was the Hubble Space Telescope launched?|哈勃太空望远镜是在哪一年发射升空的？
        2021|In what year was the James Webb Space Telescope launched?|詹姆斯·韦伯太空望远镜是在哪一年发射的？
        2|How many moons orbit Mars?|火星有几颗天然卫星？
        0|How many moons orbit Venus?|金星有几颗天然卫星？
        150|About how many million kilometers is Earth from the Sun?|地球到太阳的平均距离大约是多少百万公里？
        300000|About how many kilometers per second does light travel in a vacuum?|真空中光速大约是每秒多少公里？
        27|About how many Earth days does the Moon take to orbit Earth once (sidereal month)?|月球绕地球公转一圈（恒星月）大约需要多少个地球日？
        165|About how many Earth years does Neptune take to orbit the Sun once?|海王星绕太阳公转一圈大约需要多少个地球年？
        12|How many humans have walked on the surface of the Moon so far?|迄今为止人类历史上共有多少人踏上过月球表面？
        264|What is 3 times the Earth days in a Mercury year?|水星一年的地球日数的 3 倍是多少？
        440|Using 88 days per orbit, how many Earth days do five Mercury orbits take?|水星一圈按八十八天算，五圈共几个地球日？
        1575|What is 7 times the Earth days in a Venus year?|金星一年的地球日数的 7 倍是多少？
        675|Using 225 days per year on Venus, how many Earth days are three Venus years?|金星一年按二百二十五天算，三年共几个地球日？
        8244|What is 12 times the Earth days in a Mars year?|火星一年的地球日数的 12 倍是多少？
        1374|How many Earth days in two Mars years at 687 days each?|火星一年按六百八十七天算，两年共几个地球日？
        17375|What is 5 times the diameter of the Moon in kilometers?|月球直径公里数的 5 倍是多少？
        6950|Two moons each 3,475 km across touch side by side. How far across in km together?|两颗直径三千四百七十五公里的卫星并排相切，总宽几公里？
        4491|What is 9 times the light travel time from Sun to Earth in seconds?|日光到达地球的秒数的 9 倍是多少？
        998|How many seconds for a light signal to make a round trip at 499 seconds each way?|光信号单程四百九十九秒，往返多少秒？
        8|What is 4 times the moons of Mars?|火星卫星数的 4 倍是多少？
        24|How many moons would twelve planets have if each had as many as Mars?|十二颗行星每颗的卫星数都和火星一样，共几颗卫星？
        64|What is 8 times the planets in our solar system?|太阳系行星数的 8 倍是多少？
        40|How many planets would five copies of our solar system contain in total?|五个与太阳系相同的系统合计有几颗行星？
        162|What is 6 times the days in a lunar sidereal orbit?|月球恒星公转周期天数的 6 倍是多少？
        108|At 27 days per orbit, how many days would four lunar orbits take?|月球公转一圈按二十七天算，四圈共几天？
        1815|What is 11 times the Earth years in a Neptune year?|海王星一年的地球年数的 11 倍是多少？
        330|At 165 Earth years per orbit, how many Earth years do two Neptune orbits take?|海王星一圈按一百六十五个地球年算，两圈共几个地球年？
        768800|What is 2 times the average distance to the Moon in kilometers?|平均地月距离公里数的 2 倍是多少？
        768800|What is the round-trip distance to the Moon in kilometers at 384,400 km each way?|地月单程按三十八万四千四百公里算，往返几公里？
        """)),
    ]

    static func numericEntries(_ block: String) -> [Entry] {
        block.split(separator: "\n").compactMap { line in
            let fields = line.split(separator: "|", maxSplits: 2)
            guard fields.count == 3, let answer = Int(fields[0]) else { return nil }
            return (PartyText(String(fields[1]), String(fields[2])), [], answer)
        }
    }
}
