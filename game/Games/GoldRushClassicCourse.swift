import Foundation

/// Authentic 2003 Classic Gold Miner course mapped cleanly to portrait:
/// - Huge $500 gold chunks (r=66), $100 medium, $50 small
/// - Heavy blocking rocks (5–8 per level) so aiming & Dynamite truly matter
/// - Rare tiny $600 diamonds (ZERO on Stages 1, 2, 4, and 7 — exact classic cadence!)
/// - Stage 11+ escalates deterministically with mirror flips, extra rocks/TNT/pigs & rising speed.
enum GoldRushClassicCourse {
    struct Placement {
        let kind: GoldRushItemKind
        let x: Double
        let y: Double
        let patrol: ClosedRange<Double>?
        let direction: Double

        init(_ kind: GoldRushItemKind, _ x: Double, _ y: Double,
             patrol: ClosedRange<Double>? = nil, direction: Double = 1) {
            self.kind = kind
            self.x = x
            self.y = y
            self.patrol = patrol
            self.direction = direction
        }
    }

    private struct Board {
        let placements: [Placement]
        let coOpLoot: [Placement]

        init(_ placements: [Placement], coOpLoot: [Placement]) {
            self.placements = placements
            self.coOpLoot = coOpLoot
        }
    }

    private struct SeededRNG {
        var state: UInt64

        init(seed: UInt64) {
            self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
        }

        mutating func nextUInt64() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }

        mutating func nextDouble(_ range: ClosedRange<Double>) -> Double {
            let unit = Double(nextUInt64() >> 11) / Double(1 << 53)
            return range.lowerBound + unit * (range.upperBound - range.lowerBound)
        }

        mutating func nextBool() -> Bool {
            (nextUInt64() & 1) == 1
        }
    }

    static func placements(for stage: Int, sharedScreen: Bool) -> [Placement] {
        let clampedStage = max(1, stage)
        if clampedStage <= boards.count {
            let board = boards[clampedStage - 1]
            return sharedScreen ? board.placements + board.coOpLoot : board.placements
        }

        // Stage 21+: randomized escalating endless stages — picks from late templates with random mirror,
        // extra blocking rocks, TNT traps, scurrying mice/diamond pigs, decoy coins & rising quota value.
        let lateTemplatesStart = 6
        let lateCount = boards.count - lateTemplatesStart
        let offset = clampedStage - boards.count - 1
        let tier = offset / lateCount + 1
        var rng = SeededRNG(seed: UInt64(clampedStage) &* 0xD1B54A32D192ED03 ^ (sharedScreen ? 0xA5A5A5A5 : 0x5A5A5A5A))
        let templateIndex = lateTemplatesStart + Int(rng.nextUInt64() % UInt64(lateCount))
        let baseBoard = boards[templateIndex]
        let base = sharedScreen ? baseBoard.placements + baseBoard.coOpLoot : baseBoard.placements
        let mirror = rng.nextBool()

        var list: [Placement] = base.map { p in
            guard mirror else { return p }
            let mx = 1000.0 - p.x
            let mPatrol = p.patrol.map { (1000.0 - $0.upperBound)...(1000.0 - $0.lowerBound) }
            return Placement(p.kind, mx, p.y, patrol: mPatrol, direction: -p.direction)
        }

        // Upgrade selected gold nuggets into tiny $600 diamonds so aim must be sharper.
        var diamondUpgrades = min(6, tier + 2)
        for i in list.indices {
            if diamondUpgrades > 0 && (list[i].kind == .goldSmall || list[i].kind == .goldMedium) {
                list[i] = Placement(.diamond, list[i].x, list[i].y)
                diamondUpgrades -= 1
            }
        }

        // Add tier-scaled blocking rocks, TNT traps & cheeky $1 coin decoys.
        let extraRocks = min(5, tier + 2)
        for rIdx in 0..<extraRocks {
            let kind: GoldRushItemKind = (rIdx % 2 == 0) ? .rockLarge : .rockSmall
            if let rock = placeSafe(kind: kind, yRange: 505...915, existing: list, sharedScreen: sharedScreen, rng: &rng) {
                list.append(rock)
            }
        }

        let extraTNT = min(3, (tier + 1) / 2 + 1)
        for _ in 0..<extraTNT {
            if let barrel = placeSafe(kind: .tnt, yRange: 540...1040, existing: list, sharedScreen: sharedScreen, rng: &rng) {
                list.append(barrel)
            }
        }

        if let decoy = placeSafe(kind: .coin, yRange: 490...860, existing: list, sharedScreen: sharedScreen, rng: &rng) {
            list.append(decoy)
        }

        let extraPigKind: GoldRushItemKind = (clampedStage % 2 == 0) ? .diamondPig : .mouse
        if let mover = placePatrolLane(kind: extraPigKind, yRange: 540...990, existing: list, sharedScreen: sharedScreen, rng: &rng) {
            list.append(mover)
        }

        // Keep deep endless stages mathematically solvable even when Diamond Polish isn't in stock.
        let seats = sharedScreen ? 2.0 : 1.0
        let expectedQuota = Double(2800 + (clampedStage - 10) * 270) * seats
        let targetPool = Int(expectedQuota * 1.50)
        var currentValue = list.reduce(0) { $0 + $1.kind.value }
        var added = 0
        while currentValue < targetPool && added < 32 {
            if let idx = list.firstIndex(where: { $0.kind == .goldSmall || $0.kind == .goldMedium }) {
                currentValue += GoldRushItemKind.diamond.value - list[idx].kind.value
                list[idx] = Placement(.diamond, list[idx].x, list[idx].y)
            } else if let gem = placeSafe(kind: .diamond, yRange: 510...1285, existing: list, sharedScreen: sharedScreen, rng: &rng) {
                list.append(gem)
                currentValue += GoldRushItemKind.diamond.value
            } else if let idx = list.firstIndex(where: { $0.kind == .goldLarge }) {
                currentValue += GoldRushItemKind.diamond.value - list[idx].kind.value
                list[idx] = Placement(.diamond, list[idx].x, list[idx].y)
            } else {
                break
            }
            added += 1
        }

        return list
    }

    private static func placeSafe(
        kind: GoldRushItemKind,
        yRange: ClosedRange<Double>,
        existing: [Placement],
        sharedScreen: Bool,
        rng: inout SeededRNG
    ) -> Placement? {
        let r = kind.radius
        let minX = 68.0 + r
        let maxX = 1000.0 - 68.0 - r
        let clampedY = max(yRange.lowerBound, 320.0 + r)...min(yRange.upperBound, 1345.0 - r)
        for _ in 0..<75 {
            let x = rng.nextDouble(minX...maxX).rounded()
            let y = rng.nextDouble(clampedY).rounded()
            if sharedScreen && y - r < 475 && (x - r < 230 || x + r > 770) { continue }
            let clear = existing.allSatisfy { other in
                if let patrol = other.patrol, abs(y - other.y) < r + other.kind.radius + 14,
                   x + r + 10 >= patrol.lowerBound && x - r - 10 <= patrol.upperBound {
                    return false
                }
                return hypot(x - other.x, y - other.y) > r + other.kind.radius + 14
            }
            if clear { return Placement(kind, x, y) }
        }
        return nil
    }

    private static func placePatrolLane(
        kind: GoldRushItemKind,
        yRange: ClosedRange<Double>,
        existing: [Placement],
        sharedScreen: Bool,
        rng: inout SeededRNG
    ) -> Placement? {
        let r = kind.radius
        for _ in 0..<50 {
            let y = rng.nextDouble(yRange).rounded()
            let laneLow = rng.nextDouble(115...340).rounded()
            let laneHigh = min(890.0, laneLow + rng.nextDouble(280...480).rounded())
            if sharedScreen && y - r < 475 && (laneLow - r < 230 || laneHigh + r > 770) { continue }
            let clear = existing.allSatisfy { other in
                if abs(y - other.y) >= r + other.kind.radius + 16 { return true }
                let otherLow = (other.patrol?.lowerBound ?? other.x) - other.kind.radius
                let otherHigh = (other.patrol?.upperBound ?? other.x) + other.kind.radius
                return laneHigh + r + 14 < otherLow || laneLow - r - 14 > otherHigh
            }
            if clear {
                let startX = rng.nextDouble((laneLow + 20)...(laneHigh - 20)).rounded()
                return Placement(kind, startX, y, patrol: laneLow...laneHigh, direction: rng.nextBool() ? 1 : -1)
            }
        }
        return nil
    }

    private static let boards: [Board] = [
        // 1. Classic Level 1 (Goal $650): Rich opening arc — 3 MASSIVE $500 gold along bottom, chunky mid gold, 4 rocks, 2 $1 coins, 1 big ? bag.
        Board([
            .init(.goldSmall, 310, 465), .init(.goldSmall, 525, 505), .init(.goldMedium, 820, 560),
            .init(.coin, 145, 620), .init(.coin, 585, 650), .init(.mysteryBag, 645, 765), .init(.rockSmall, 765, 695),
            .init(.goldMedium, 185, 765), .init(.goldMedium, 355, 795), .init(.goldSmall, 495, 725),
            .init(.goldSmall, 855, 815), .init(.rockLarge, 276, 965), .init(.rockSmall, 430, 925),
            .init(.rockSmall, 575, 965), .init(.goldSmall, 714, 945),
            .init(.goldLarge, 185, 1185), .init(.goldLarge, 505, 1175), .init(.goldLarge, 822, 1199)
        ], coOpLoot: [
            .init(.goldLarge, 863, 981), .init(.goldMedium, 129, 975),
            .init(.goldMedium, 665, 515), .init(.mysteryBag, 125, 535)
        ]),
        // 2. Classic Level 2 (Goal $1,200): Left Rock Nest + Right Huge Gold + 3 Bottom Giants + 1 tucked Diamond + Pig!
        Board([
            .init(.goldMedium, 312, 455), .init(.goldSmall, 580, 445), .init(.rockSmall, 835, 522),
            .init(.goldSmall, 115, 565), .init(.rockSmall, 310, 585), .init(.rockSmall, 405, 585),
            .init(.goldMedium, 615, 575), .init(.goldSmall, 855, 635),
            .init(.rockLarge, 285, 710), .init(.goldSmall, 105, 755), .init(.goldSmall, 555, 745),
            .init(.rockSmall, 645, 825), .init(.goldSmall, 345, 855), .init(.goldSmall, 435, 845),
            .init(.goldLarge, 863, 815),
            .init(.coin, 165, 945), .init(.coin, 745, 945), .init(.mouse, 535, 950, patrol: 310...720),
            .init(.diamond, 755, 1045),
            .init(.goldLarge, 185, 1155), .init(.goldLarge, 495, 1145), .init(.goldLarge, 742, 1220)
        ], coOpLoot: [
            .init(.goldMedium, 458, 455), .init(.goldMedium, 880, 1020),
            .init(.diamond, 345, 1275), .init(.mysteryBag, 898, 1280)
        ]),
        // 3. Classic Level 3 (Goal $2,000): Twin Big Rock Gates + Center 3-Rock Triangle + 4 Staggered Bottom Giants!
        Board([
            .init(.coin, 175, 525), .init(.goldSmall, 604, 463), .init(.goldSmall, 646, 537),
            .init(.goldSmall, 485, 595), .init(.goldSmall, 365, 625), .init(.goldMedium, 245, 635),
            .init(.rockLarge, 155, 760), .init(.rockSmall, 510, 683), .init(.rockLarge, 774, 748),
            .init(.rockSmall, 415, 790), .init(.coin, 505, 767), .init(.rockSmall, 595, 780),
            .init(.mouse, 495, 885, patrol: 330...670), .init(.goldSmall, 725, 865),
            .init(.goldMedium, 464, 990),
            .init(.goldLarge, 246, 1062), .init(.goldLarge, 726, 1062),
            .init(.diamond, 555, 1175),
            .init(.goldLarge, 374, 1242), .init(.goldLarge, 854, 1242)
        ], coOpLoot: [
            .init(.goldLarge, 863, 586), .init(.goldMedium, 125, 1245),
            .init(.diamond, 895, 885), .init(.diamond, 615, 1285)
        ]),
        // 4. Classic Level 4 (Goal $3,100): Diagonal Rock Canyon guarding Center Tiny Diamond + Cascade of 4 Huge Gold!
        Board([
            .init(.goldSmall, 105, 545), .init(.goldSmall, 685, 485), .init(.goldMedium, 830, 548),
            .init(.mouse, 245, 610, patrol: 120...415), .init(.goldSmall, 710, 580), .init(.goldSmall, 910, 631),
            .init(.coin, 465, 650), .init(.rockLarge, 605, 680),
            .init(.rockSmall, 210, 745), .init(.goldSmall, 335, 745), .init(.rockSmall, 465, 755),
            .init(.coin, 795, 775), .init(.goldMedium, 901, 785),
            .init(.rockLarge, 395, 865), .init(.diamond, 545, 825),
            .init(.rockSmall, 815, 935), .init(.rockSmall, 910, 910),
            .init(.goldLarge, 645, 1055),
            .init(.goldLarge, 137, 1205), .init(.goldLarge, 435, 1195), .init(.goldLarge, 855, 1235)
        ], coOpLoot: [
            .init(.goldMedium, 155, 945), .init(.goldMedium, 645, 1265),
            .init(.diamond, 285, 1065), .init(.mysteryBag, 515, 495)
        ]),
        // 5. Classic Level 5 · 奖励关 (Goal $4,450): Iconic Twin Gold Pyramids — tightly packed wall-to-wall + $1 coin decoys!
        Board([
            .init(.coin, 515, 455), .init(.coin, 85, 610), .init(.coin, 125, 665),
            .init(.coin, 555, 785), .init(.coin, 465, 965),
            // Left Gold Pyramid (plump small peak -> tight medium tiers -> 2 shoulder-to-shoulder MASSIVE $500 base)
            .init(.goldSmall, 287, 502),
            .init(.goldSmall, 249, 578), .init(.goldSmall, 365, 595),
            .init(.goldSmall, 246, 663), .init(.goldSmall, 335, 675),
            .init(.goldMedium, 276, 774), .init(.goldSmall, 390, 788),
            .init(.goldMedium, 223, 909), .init(.goldMedium, 376, 902),
            .init(.goldMedium, 183, 1048), .init(.goldMedium, 352, 1045),
            .init(.goldLarge, 147, 1227), .init(.goldLarge, 384, 1225),
            // Right Gold Pyramid (plump small peak -> tight medium tiers -> 2 shoulder-to-shoulder MASSIVE $500 base)
            .init(.goldSmall, 720, 540),
            .init(.goldSmall, 725, 625), .init(.goldSmall, 815, 630),
            .init(.goldSmall, 675, 710), .init(.goldSmall, 765, 710),
            .init(.goldSmall, 634, 788), .init(.goldSmall, 719, 795), .init(.goldSmall, 804, 794),
            .init(.goldMedium, 623, 902), .init(.goldMedium, 772, 904),
            .init(.goldMedium, 648, 1045), .init(.goldMedium, 815, 1043),
            .init(.goldLarge, 616, 1225), .init(.goldLarge, 851, 1222),
            // Iconic tiny gleaming $600 diamond tucked right below the twin pyramids!
            .init(.diamond, 500, 1325)
        ], coOpLoot: [
            .init(.diamond, 500, 645), .init(.diamond, 500, 885),
            .init(.goldMedium, 900, 731), .init(.mysteryBag, 104, 865)
        ]),
        // 6. Classic Level 6 · 炸药石门 (Matches Shot 9): Top center TNT + 2 diamond pigs + 4-rock mid wall + deep huge gold & diamond!
        Board([
            .init(.goldMedium, 115, 548), .init(.goldSmall, 226, 518), .init(.goldSmall, 400, 485),
            .init(.tnt, 510, 495), .init(.goldSmall, 635, 485), .init(.goldSmall, 813, 518),
            .init(.goldMedium, 720, 587), .init(.goldMedium, 860, 627), .init(.rockSmall, 915, 522),
            .init(.mouse, 295, 560, patrol: 175...415),
            .init(.rockSmall, 414, 580),
            .init(.mouse, 610, 575, patrol: 565...655, direction: -1),
            .init(.rockLarge, 126, 738), .init(.rockSmall, 244, 707),
            .init(.rockLarge, 433, 700), .init(.rockLarge, 584, 695), .init(.rockLarge, 842, 773),
            .init(.diamondPig, 495, 845, patrol: 275...745),
            .init(.mysteryBag, 175, 965), .init(.goldLarge, 715, 985),
            .init(.goldLarge, 445, 1115), .init(.goldMedium, 135, 1175),
            .init(.diamond, 732, 1175), .init(.mysteryBag, 575, 1275)
        ], coOpLoot: [
            .init(.diamond, 305, 975), .init(.goldLarge, 863, 1165),
            .init(.diamond, 895, 925), .init(.goldMedium, 295, 1275)
        ]),
        // 7. Classic Level 7 · 炸药大金阵 (Matches Shot 8): Rich upper gold + 2 big rocks + mid-left TNT + 3 huge bottom gold!
        Board([
            .init(.goldSmall, 406, 434), .init(.goldSmall, 515, 445),
            .init(.goldSmall, 200, 518), .init(.goldMedium, 315, 505),
            .init(.diamondPig, 725, 485, patrol: 585...835), .init(.rockLarge, 895, 550),
            .init(.goldSmall, 435, 575), .init(.goldSmall, 552, 573), .init(.rockSmall, 640, 558),
            .init(.goldSmall, 110, 635), .init(.mouse, 205, 635, patrol: 155...345),
            .init(.goldSmall, 388, 663), .init(.rockLarge, 505, 680),
            .init(.goldSmall, 686, 634), .init(.goldSmall, 723, 711),
            .init(.rockSmall, 155, 735), .init(.goldSmall, 245, 775),
            .init(.goldMedium, 819, 774), .init(.rockSmall, 908, 695), .init(.goldSmall, 925, 819),
            .init(.rockSmall, 135, 865), .init(.tnt, 325, 905),
            .init(.mysteryBag, 615, 885), .init(.goldSmall, 785, 901), .init(.diamond, 848, 863),
            .init(.goldLarge, 515, 1025), .init(.goldLarge, 275, 1125), .init(.goldLarge, 709, 1191),
            .init(.mysteryBag, 215, 1295)
        ], coOpLoot: [
            .init(.diamond, 455, 1275), .init(.goldLarge, 863, 1033),
            .init(.diamond, 115, 1025), .init(.goldMedium, 455, 835)
        ]),
        // 8. Classic Level 8 · 地鼠窝 (Matches Shots 3 & 7): 3 patrol lanes of scurrying $2 mice & diamond pigs + TNT + huge bottom gold!
        Board([
            .init(.goldMedium, 108, 548), .init(.goldMedium, 284, 548), .init(.goldSmall, 525, 505),
            .init(.tnt, 735, 535), .init(.goldSmall, 908, 518),
            .init(.goldSmall, 196, 622), .init(.goldMedium, 412, 617),
            .init(.rockSmall, 529, 594), .init(.rockSmall, 621, 583), .init(.goldMedium, 901, 633),
            .init(.goldSmall, 705, 635), .init(.goldSmall, 788, 654),
            // Row 1 patrol lane — scurrying mice!
            .init(.mouse, 145, 705, patrol: 95...405),
            .init(.mouse, 525, 705, patrol: 455...755, direction: -1),
            .init(.goldMedium, 145, 816), .init(.rockSmall, 264, 846), .init(.goldSmall, 334, 792),
            .init(.rockSmall, 422, 808), .init(.goldMedium, 670, 787), .init(.goldMedium, 800, 853),
            .init(.goldSmall, 501, 892), .init(.goldSmall, 105, 925),
            // Row 2 patrol lane
            .init(.mouse, 385, 975, patrol: 165...635),
            .init(.diamondPig, 865, 975, patrol: 710...915, direction: -1),
            .init(.goldLarge, 137, 1115), .init(.goldLarge, 615, 1125),
            // Row 3 bottom patrol lane
            .init(.mouse, 285, 1265, patrol: 125...505),
            .init(.diamondPig, 805, 1265, patrol: 595...915, direction: -1)
        ], coOpLoot: [
            .init(.goldLarge, 863, 1125), .init(.diamond, 365, 1115),
            .init(.mysteryBag, 524, 798), .init(.diamond, 495, 1295)
        ]),
        // 9. Classic Level 9 · 巨石宝库 (Matches Shot 6): Upper-left TNT + 7-rock ridge sealing a massive gold boulder cascade + 4 bags!
        Board([
            .init(.tnt, 98, 528), .init(.rockLarge, 223, 550), .init(.goldSmall, 495, 484),
            .init(.goldSmall, 413, 505), .init(.mouse, 605, 515, patrol: 535...665),
            .init(.rockLarge, 753, 550), .init(.rockSmall, 881, 522),
            .init(.rockLarge, 359, 610), .init(.rockSmall, 474, 571), .init(.rockSmall, 565, 590),
            .init(.rockLarge, 660, 666), .init(.goldSmall, 841, 627), .init(.rockSmall, 927, 603),
            .init(.rockSmall, 293, 739),
            // Vault of gold boulders & mystery bags below the rock wall!
            .init(.goldLarge, 447, 773), .init(.goldLarge, 654, 851),
            .init(.mysteryBag, 81, 807), .init(.goldLarge, 228, 882), .init(.goldLarge, 863, 921),
            .init(.goldLarge, 473, 992), .init(.mysteryBag, 643, 1015),
            .init(.goldMedium, 268, 1060), .init(.mysteryBag, 427, 1150), .init(.goldLarge, 863, 1142),
            .init(.mysteryBag, 146, 1161), .init(.goldLarge, 589, 1180),
            .init(.goldMedium, 99, 1280), .init(.goldLarge, 289, 1242),
            .init(.goldMedium, 742, 1280), .init(.diamond, 898, 1269)
        ], coOpLoot: [
            .init(.diamond, 515, 1315), .init(.diamond, 349, 950),
            .init(.diamond, 743, 973), .init(.goldMedium, 901, 725)
        ]),
        // 10. Classic Level 10 · 钻石深海 (Matches Shot 5): BONUS STAGE — 0 Rocks! Dense curving golden ceiling over a sea of 7 tiny $600 Diamonds!
        Board([
            // Curving upper ceiling of golden nuggets + cheeky $1 coins just like Shot 5!
            .init(.coin, 128, 518), .init(.goldSmall, 245, 518), .init(.goldSmall, 329, 504),
            .init(.coin, 405, 535), .init(.coin, 475, 545), .init(.coin, 533, 543),
            .init(.goldSmall, 615, 505), .init(.goldSmall, 729, 518),
            .init(.goldMedium, 170, 605), .init(.goldSmall, 575, 595), .init(.goldSmall, 665, 585),
            .init(.goldSmall, 775, 589), .init(.goldSmall, 844, 539),
            .init(.goldSmall, 110, 703), .init(.goldSmall, 245, 692), .init(.goldSmall, 317, 646),
            .init(.goldSmall, 405, 635), .init(.goldSmall, 493, 618),
            .init(.goldMedium, 889, 646),
            .init(.goldMedium, 186, 792), .init(.goldMedium, 329, 771), .init(.goldMedium, 469, 733),
            .init(.goldMedium, 611, 704), .init(.goldMedium, 756, 703),
            // Pure open sea of 7 tiny gleaming $600 Diamonds below!
            .init(.diamond, 765, 865),
            .init(.diamond, 565, 915),
            .init(.diamond, 365, 955),
            .init(.diamond, 875, 965),
            .init(.diamond, 165, 1005),
            .init(.diamond, 665, 1015),
            .init(.diamond, 465, 1055),
            .init(.diamond, 265, 1115)
        ], coOpLoot: [
            .init(.diamond, 748, 1134), .init(.diamond, 545, 1195),
            .init(.goldLarge, 185, 1242), .init(.goldLarge, 822, 1242)
        ]),
        // 11. Classic Level 11 · 深渊双爆 (Matches Shots 2 & 4): Layered gold & rocks + 2 chain-detonating TNT + diamond pig + deep giants!
        Board([
            .init(.goldMedium, 371, 482), .init(.rockSmall, 489, 508), .init(.goldMedium, 697, 529),
            .init(.goldMedium, 212, 548), .init(.rockSmall, 917, 526),
            .init(.goldMedium, 99, 638), .init(.rockSmall, 258, 658), .init(.rockSmall, 587, 588),
            .init(.goldMedium, 750, 664), .init(.goldSmall, 903, 614),
            .init(.goldSmall, 185, 715), .init(.goldSmall, 408, 732), .init(.goldMedium, 548, 700),
            .init(.goldSmall, 847, 727),
            .init(.diamond, 125, 835), .init(.goldLarge, 294, 834), .init(.goldLarge, 511, 879),
            .init(.mysteryBag, 705, 865), .init(.goldMedium, 856, 841),
            // Chain-detonating twin TNT barrels (< 215px apart!)
            .init(.tnt, 209, 972), .init(.tnt, 343, 999),
            .init(.diamondPig, 625, 975, patrol: 455...815, direction: -1),
            .init(.rockSmall, 825, 956),
            .init(.goldLarge, 369, 1161), .init(.goldMedium, 615, 1235), .init(.goldLarge, 805, 1215),
            .init(.diamond, 156, 1254)
        ], coOpLoot: [
            .init(.diamond, 495, 1295), .init(.diamond, 895, 1055),
            .init(.goldLarge, 146, 1123), .init(.diamond, 595, 1075)
        ]),
        // 12. Classic Level 12 · 神秘袋V阵 (Matches Shot 2): Giant V-funnel of 9 Mystery Bags + upper-right TNT + gold & diamonds!
        Board([
            .init(.goldMedium, 312, 535), .init(.goldSmall, 425, 558), .init(.goldSmall, 635, 485),
            .init(.coin, 600, 565), .init(.goldSmall, 725, 575),
            .init(.rockSmall, 833, 540), .init(.rockSmall, 927, 540),
            .init(.tnt, 605, 675), .init(.rockSmall, 295, 685), .init(.goldSmall, 385, 725),
            .init(.goldSmall, 445, 815), .init(.coin, 475, 895), .init(.goldSmall, 655, 865),
            .init(.rockSmall, 425, 1025), .init(.rockSmall, 895, 875),
            // Symmetrical Giant V-Funnel of 9 plump Mystery Bags!
            .init(.mysteryBag, 130, 753), .init(.mysteryBag, 885, 695),
            .init(.mysteryBag, 215, 845), .init(.mysteryBag, 785, 845),
            .init(.mysteryBag, 310, 995), .init(.mysteryBag, 695, 995),
            .init(.mysteryBag, 405, 1135), .init(.mysteryBag, 595, 1135),
            .init(.mysteryBag, 500, 1265),
            // High-value flanks so Stage 12's quota is fun & fair
            .init(.goldLarge, 155, 1155), .init(.goldLarge, 845, 1155),
            .init(.diamond, 155, 985), .init(.diamond, 845, 985), .init(.diamond, 500, 775)
        ], coOpLoot: [
            .init(.diamond, 285, 1275), .init(.diamond, 715, 1275),
            .init(.goldLarge, 137, 588), .init(.diamond, 500, 985)
        ]),
        // 13. Classic Level 13 · 滑坡金阵 (Matches Shot 3): Cascading gold stream cradled by outer rock ridge + huge bottom gold & diamonds!
        Board([
            .init(.goldSmall, 285, 515), .init(.goldMedium, 665, 505), .init(.goldSmall, 785, 555),
            .init(.goldMedium, 135, 583), .init(.goldMedium, 448, 584), .init(.goldSmall, 562, 606), .init(.goldSmall, 665, 625),
            .init(.goldSmall, 145, 697), .init(.goldSmall, 275, 705),
            .init(.rockSmall, 205, 795), .init(.goldMedium, 475, 775), .init(.rockSmall, 605, 795), .init(.rockSmall, 715, 755),
            .init(.rockSmall, 885, 695), .init(.rockSmall, 845, 815), .init(.rockSmall, 785, 905),
            .init(.mysteryBag, 675, 895), .init(.goldMedium, 516, 923), .init(.goldLarge, 334, 957),
            .init(.rockSmall, 125, 995), .init(.coin, 876, 1013),
            .init(.rockSmall, 415, 1105), .init(.rockSmall, 545, 1095),
            .init(.diamond, 757, 1078), .init(.diamond, 655, 1055), .init(.diamond, 225, 885),
            .init(.goldLarge, 155, 1195), .init(.goldLarge, 635, 1235), .init(.diamond, 888, 1284)
        ], coOpLoot: [
            .init(.goldLarge, 863, 1155), .init(.diamond, 395, 1275),
            .init(.diamond, 135, 815), .init(.diamond, 515, 485)
        ]),
        // 14. Classic Level 14 · 镜像双堡 (Matches Shot 4): Symmetrical mirrored left/right fortresses with a wide open center canyon!
        Board([
            // Left Fortress
            .init(.rockSmall, 155, 522), .init(.goldMedium, 286, 548), .init(.goldSmall, 380, 615),
            .init(.rockLarge, 101, 630), .init(.rockLarge, 318, 715),
            .init(.mouse, 215, 625, patrol: 155...355),
            .init(.mouse, 215, 745, patrol: 125...365, direction: -1),
            .init(.goldMedium, 112, 777), .init(.tnt, 275, 845),
            .init(.goldLarge, 146, 957), .init(.coin, 281, 960),
            .init(.rockSmall, 85, 1102), .init(.mysteryBag, 234, 1096), .init(.rockSmall, 329, 1064),
            .init(.goldLarge, 156, 1242),
            // Right Fortress (Mirrored!)
            .init(.rockSmall, 845, 522), .init(.goldMedium, 714, 548), .init(.goldSmall, 620, 615),
            .init(.rockLarge, 899, 630), .init(.rockLarge, 682, 715),
            .init(.mouse, 785, 625, patrol: 645...845, direction: -1),
            .init(.mouse, 785, 745, patrol: 635...875),
            .init(.goldMedium, 888, 777),
            .init(.goldLarge, 854, 957), .init(.coin, 719, 960),
            .init(.rockSmall, 915, 1102), .init(.mysteryBag, 766, 1096), .init(.rockSmall, 671, 1064),
            .init(.goldLarge, 844, 1242),
            // Center-canyon precision diamonds & diamond pig!
            .init(.diamond, 500, 625), .init(.diamond, 500, 865), .init(.diamond, 500, 985),
            .init(.diamondPig, 500, 1265, patrol: 345...655)
        ], coOpLoot: [
            .init(.diamond, 500, 505), .init(.diamond, 500, 745),
            .init(.diamond, 500, 944), .init(.goldLarge, 500, 1116)
        ]),
        // 15. Classic Level 15 · 奖励关 · 黄金大金字塔 (Matches Shot 5): BONUS STAGE — 0 Rocks! Giant central single Gold Pyramid!
        Board([
            .init(.coin, 285, 515), .init(.coin, 745, 565), .init(.coin, 825, 675), .init(.coin, 205, 945),
            .init(.mysteryBag, 95, 765), .init(.diamond, 886, 960),
            // Tier 1 peak (2 small)
            .init(.goldSmall, 472, 565), .init(.goldSmall, 558, 565),
            // Tier 2 (5 small)
            .init(.goldSmall, 345, 642), .init(.goldSmall, 430, 646), .init(.goldSmall, 515, 639),
            .init(.goldSmall, 602, 637), .init(.goldSmall, 687, 644),
            // Tier 3 (6 small)
            .init(.goldSmall, 306, 722), .init(.goldSmall, 391, 730), .init(.goldSmall, 475, 722),
            .init(.goldSmall, 560, 711), .init(.goldSmall, 646, 722), .init(.goldSmall, 731, 727),
            // Tier 4 (3 medium + 2 small)
            .init(.goldMedium, 300, 839), .init(.goldMedium, 445, 839), .init(.goldMedium, 589, 822),
            .init(.goldSmall, 702, 844), .init(.goldSmall, 789, 847),
            // Tier 5 (4 medium)
            .init(.goldMedium, 309, 985), .init(.goldMedium, 454, 986),
            .init(.goldMedium, 598, 967), .init(.goldMedium, 742, 952),
            // Tier 6 Base: 3 MASSIVE $500 Gold + 1 medium + hidden center diamonds!
            .init(.goldLarge, 176, 1184), .init(.goldLarge, 396, 1194),
            .init(.goldLarge, 613, 1149), .init(.goldMedium, 768, 1246),
            .init(.diamond, 325, 1315), .init(.diamond, 555, 1315), .init(.diamond, 803, 1332)
        ], coOpLoot: [
            .init(.diamond, 115, 965), .init(.diamond, 885, 815),
            .init(.diamond, 500, 465), .init(.goldLarge, 863, 1089)
        ]),
        // 16. Classic Level 16 · 奔跑军团 (Matches Shot 6): 6 staggered scurrying critters + bottom-right TNT + huge gold!
        Board([
            .init(.rockSmall, 135, 535), .init(.goldMedium, 285, 548), .init(.goldMedium, 445, 505),
            .init(.rockSmall, 565, 515), .init(.goldMedium, 715, 548), .init(.goldSmall, 856, 518),
            // 3 staggered rows of scurrying critters (mice + diamond pigs!)
            .init(.mouse, 385, 625, patrol: 165...585),
            .init(.diamondPig, 795, 625, patrol: 635...915, direction: -1),
            .init(.goldSmall, 145, 705), .init(.rockSmall, 285, 695), .init(.goldMedium, 615, 695), .init(.goldSmall, 820, 702),
            .init(.mouse, 365, 775, patrol: 145...565, direction: -1),
            .init(.diamondPig, 785, 775, patrol: 625...915),
            .init(.goldSmall, 95, 845), .init(.goldSmall, 405, 885), .init(.goldSmall, 781, 856), .init(.coin, 849, 855),
            .init(.mouse, 245, 915, patrol: 105...465),
            .init(.diamondPig, 665, 915, patrol: 525...865, direction: -1),
            .init(.coin, 362, 994), .init(.rockSmall, 708, 1007), .init(.rockSmall, 798, 983),
            .init(.goldLarge, 137, 1127), .init(.goldMedium, 313, 1077), .init(.goldLarge, 566, 1104), .init(.goldMedium, 901, 1042),
            .init(.goldLarge, 393, 1242), .init(.tnt, 689, 1222),
            .init(.diamond, 135, 1265), .init(.diamond, 917, 1332)
        ], coOpLoot: [
            .init(.diamond, 565, 1275), .init(.diamond, 255, 1265),
            .init(.diamond, 515, 785), .init(.goldLarge, 852, 1219)
        ]),
        // 17. Classic Level 17 · 巨石钻石笼 (Matches Shot 7): Twin chain-TNT above + circular Stone Cage sealing 3 vertical center Diamonds!
        Board([
            .init(.goldSmall, 87, 548), .init(.rockSmall, 173, 522), .init(.mouse, 325, 515, patrol: 225...405),
            .init(.rockSmall, 425, 515), .init(.goldSmall, 575, 535), .init(.goldSmall, 775, 535), .init(.goldSmall, 885, 545),
            .init(.goldSmall, 355, 625), .init(.rockSmall, 555, 625), .init(.rockSmall, 696, 625), .init(.mouse, 865, 625, patrol: 755...930, direction: -1),
            .init(.goldSmall, 95, 725), .init(.coin, 225, 705), .init(.goldSmall, 684, 715),
            // Twin chain-detonating TNT barrels (< 215px apart!)
            .init(.tnt, 499, 746), .init(.tnt, 671, 824),
            .init(.goldSmall, 145, 795), .init(.goldSmall, 825, 785), .init(.goldSmall, 105, 885),
            .init(.mouse, 145, 1015, patrol: 75...245), .init(.diamondPig, 785, 955, patrol: 685...915, direction: -1),
            // Iconic Circular Stone Cage sealing 3 vertical gleaming $600 Diamonds!
            .init(.rockLarge, 365, 975), .init(.rockLarge, 537, 926),
            .init(.rockLarge, 675, 981), .init(.rockLarge, 721, 1123),
            .init(.rockLarge, 290, 1109), .init(.rockLarge, 322, 1254),
            .init(.rockLarge, 469, 1278), .init(.rockLarge, 603, 1213), .init(.rockSmall, 703, 1280),
            .init(.diamond, 485, 1025), .init(.diamond, 495, 1115), .init(.diamond, 503, 1186),
            .init(.mysteryBag, 842, 1077),
            // Bonus deep treasures outside the stone cage
            .init(.diamond, 124, 1111), .init(.diamond, 734, 1220), .init(.goldLarge, 137, 1241)
        ], coOpLoot: [
            .init(.diamond, 865, 925), .init(.diamond, 265, 915),
            .init(.diamond, 757, 1319), .init(.goldLarge, 863, 1242)
        ]),
        // 18. Classic Level 18 · 炸药三巨金 (Matches Shot 8): Rich mid field + 3 scurrying mice + bottom-left TNT guarding 3 HUGE bottom gold!
        Board([
            .init(.goldSmall, 335, 515), .init(.goldSmall, 530, 511), .init(.goldSmall, 682, 538), .init(.rockLarge, 819, 550),
            .init(.rockSmall, 461, 567), .init(.coin, 525, 605),
            .init(.mouse, 155, 665, patrol: 85...265), .init(.rockSmall, 314, 669), .init(.goldSmall, 430, 651),
            .init(.rockSmall, 580, 657), .init(.diamondPig, 745, 635, patrol: 645...895, direction: -1),
            .init(.goldSmall, 95, 745), .init(.goldMedium, 243, 767), .init(.goldSmall, 369, 740),
            .init(.goldSmall, 479, 721), .init(.goldSmall, 630, 733), .init(.goldSmall, 795, 745),
            .init(.goldSmall, 346, 822), .init(.rockLarge, 462, 839), .init(.goldSmall, 570, 793),
            .init(.mouse, 895, 795, patrol: 765...930, direction: -1),
            .init(.goldLarge, 137, 945), .init(.mouse, 415, 935, patrol: 265...515),
            .init(.diamond, 575, 935), .init(.goldSmall, 675, 925), .init(.mysteryBag, 815, 895),
            .init(.coin, 265, 1045), .init(.rockSmall, 795, 1069),
            .init(.tnt, 235, 1165),
            // 3 MASSIVE bottom $500 gold boulders!
            .init(.goldLarge, 422, 1183), .init(.goldLarge, 642, 1206), .init(.goldLarge, 863, 1211),
            .init(.diamond, 125, 1265), .init(.diamond, 655, 1065)
        ], coOpLoot: [
            .init(.diamond, 455, 1035), .init(.diamond, 885, 1025),
            .init(.diamond, 285, 1295), .init(.diamond, 764, 1296)
        ]),
        // 19. Classic Level 19 · 双炸药金谷 (Matches Shot 9): Twin TNT (upper-left & lower-right) + mid 5-rock belt + 5 HUGE bottom gold!
        Board([
            .init(.mouse, 405, 535, patrol: 315...485), .init(.goldSmall, 513, 548),
            .init(.goldSmall, 602, 557), .init(.mouse, 665, 515, patrol: 585...785, direction: -1),
            .init(.tnt, 235, 605), .init(.coin, 92, 618), .init(.goldSmall, 118, 682),
            .init(.goldSmall, 435, 635), .init(.goldSmall, 535, 630), .init(.goldSmall, 695, 645),
            .init(.goldSmall, 379, 703), .init(.goldSmall, 461, 727), .init(.goldSmall, 587, 697),
            .init(.goldSmall, 855, 705), .init(.coin, 915, 735),
            // Mid 5-rock defensive belt + flanking ? bags
            .init(.mysteryBag, 135, 795), .init(.mysteryBag, 919, 842),
            .init(.rockSmall, 225, 865), .init(.rockSmall, 405, 865), .init(.rockSmall, 575, 865),
            .init(.rockSmall, 745, 865), .init(.rockSmall, 475, 935),
            .init(.tnt, 645, 985),
            .init(.diamondPig, 745, 1095, patrol: 625...865, direction: -1),
            // 5 MASSIVE $500 gold vault across the floor + tucked diamond!
            .init(.goldLarge, 234, 1041), .init(.goldLarge, 515, 1092), .init(.goldLarge, 863, 997),
            .init(.goldLarge, 142, 1242), .init(.mysteryBag, 355, 1195),
            .init(.goldMedium, 515, 1278), .init(.goldLarge, 775, 1242),
            .init(.diamond, 833, 1125), .init(.diamond, 365, 1305)
        ], coOpLoot: [
            .init(.diamond, 129, 961), .init(.diamond, 915, 1185),
            .init(.diamond, 645, 1295), .init(.diamond, 355, 985)
        ]),
        // 20. Classic Level 20 · 奖励关 · 金墙钻石双海 (Matches Shot 10): BONUS STAGE — 0 Rocks! Wall-to-wall Gold Ceiling + 2 Rows of 8 Diamonds!
        Board([
            // Top coin & gold sprinkle
            .init(.coin, 186, 513), .init(.coin, 365, 535), .init(.goldSmall, 462, 526),
            .init(.coin, 528, 514), .init(.coin, 576, 525), .init(.goldSmall, 783, 518), .init(.goldSmall, 867, 525),
            .init(.goldSmall, 164, 577), .init(.goldSmall, 635, 565),
            // Row 2: Wall-to-wall small gold line (9 pieces)
            .init(.goldSmall, 115, 655), .init(.goldSmall, 205, 653), .init(.goldSmall, 295, 653),
            .init(.goldSmall, 385, 655), .init(.goldSmall, 475, 653), .init(.goldSmall, 565, 655),
            .init(.goldSmall, 655, 655), .init(.goldSmall, 745, 652), .init(.goldSmall, 835, 655),
            // Row 3: Wall-to-wall plump medium gold ceiling (6 pieces)
            .init(.goldMedium, 171, 767), .init(.goldMedium, 316, 766), .init(.goldMedium, 461, 769),
            .init(.goldMedium, 606, 764), .init(.goldMedium, 751, 769), .init(.goldMedium, 896, 764),
            // Two crisp horizontal rows of 8 gleaming $600 Diamonds in pure open soil!
            .init(.diamond, 155, 965), .init(.diamond, 355, 965), .init(.diamond, 555, 965), .init(.diamond, 755, 965),
            .init(.diamond, 255, 1115), .init(.diamond, 455, 1115), .init(.diamond, 655, 1115), .init(.diamond, 855, 1115),
            // Deep bonus diamond row for high Stage 20 quota!
            .init(.diamond, 92, 1256), .init(.diamond, 505, 1255), .init(.diamond, 915, 1256)
        ], coOpLoot: [
            .init(.diamond, 351, 1268), .init(.diamond, 656, 1269),
            .init(.goldLarge, 222, 1241), .init(.goldLarge, 784, 1241)
        ])
    ]
}
