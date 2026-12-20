"""Single-phone rule observations. Run python3 -B Tests/Rules/audit.py.
Ignores the tower and mine. Reuses the temporary Swift test harness, but runs
only card checks and local game handlers. Observations describe current behavior,
including known design problems. They are not assertions of intended rules.
"""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'LAN'))
sys.argv.append('--lan')
import run
s='\n'.join(run.sources())
s=run.omit(s,'        let tower = LocalCrownDrop()', '        let croc = LocalCrocBite()')
s=s[:s.index('@main struct Test {')]+r'''
@main struct Audit {
 @MainActor static func main() {
    checkBank()
    checkSolo()
    func team(_ n:Int) -> [Player] { (0..<n).map { Player(name:"P\($0)",avatar:.king) } }
    for m in [GameType.factDash,.orderUp,.flashMemory,.clueLimit,.soundOff,.drawAndGuess] {
       print("PACK SIZES",m,QuestionBank.packs(for:m).map{ $0.count })
    }
    let players = team(4)
    func game(_ mode:ExpansionGame,_ n:Int) -> LocalExpansion {
       let g=LocalExpansion()
       g.store.players=team(n)
       g.mode=mode
       g.packID=QuestionBank.packs(for:mode.game).first!.id
       g.roundsPerPlayer=1
       g.startMatch()
       return g
    }
    for choices in [[0,1,2],[0,0,1,1],[0,0,1,1,2],[0,0,1],[0,0,0]] {
      let g=game(.roomSync,choices.count)
      for pick in choices { g.reveal(); g.submitGroupAnswer(pick) }
      print("MATCH",choices,g.roster.map{g.scores[$0.id,default:0]})
    }
    for first in 0...3 {
       let g=LocalNeverHaveIEver()
       g.mode = .fingers
       let seats=Array(players[first...])+Array(players.prefix(first))
       g.store.players=seats
       g.selectedPackId=QuestionBank.packs(for:.neverHaveIEver).first!.id
       g.totalRounds=7
       g.startGame()
       for _ in 0..<20 where g.phase != .summary { g.recordAnswer(hasDoneIt:true) }
       print("SAME 20 YES, first seat",first,"counted",g.iHaveCount,"scores by identity",players.map{g.fingersLeft[$0.id,default:5]})
    }
    for i in 0...3 {
       let g=LocalNeverHaveIEver()
       g.mode = .fingers
       g.store.players=players
       g.selectedPackId=QuestionBank.packs(for:.neverHaveIEver).first!.id
       g.totalRounds=7
       g.startGame()
       for _ in 0..<16 {g.recordAnswer(hasDoneIt:true)}
       for j in 0...i {g.recordAnswer(hasDoneIt:j==i)}
       print("FINGERS first zero",i,"summary",g.phase == .summary,"responses",g.iHaveCount+g.neverCount,"scores",players.map{g.fingersLeft[$0.id,default:5]})
    }
    for n in [2,3,4,6,12] {
       let g=game(.drawAndGuess,n)
       for i in 0..<n {
          g.reveal()
          g.startPlay(timed:true)
          let end=g.deadline
          for _ in 0..<i+1 {
             g.continueDrawing(scored:true)
             g.reveal()
             g.startPlay(timed:g.deadline == nil)
             precondition(end == g.deadline)
          }
          g.finishDrawingTurn()
          g.advance()
       }
       if n == 2 {
          precondition(g.teamDrawingsSolved == 3 && g.scores.isEmpty)
          print("DRAW duo total",g.teamDrawingsSolved)
       } else { print("DRAW n",n,"scores",g.roster.map{g.scores[$0.id,default:0]}) }
    }
    for m in [ExpansionGame.factDash,.orderUp,.flashMemory,.closestCall,.clueLimit,.soundOff] {
       let g=game(m,12)
       print("12 players",m,"turns",g.deck.count,"unique",Set(g.deck.map(\.id)).count)
    }
    for m in [ExpansionGame.factDash,.orderUp,.flashMemory,.clueLimit,.soundOff] {
       let g=LocalExpansion()
       g.mode=m
       g.store.isProUnlocked=false
       g.store.settings.allowSpicyContent=false
       g.store.players=team(12)
       let playable=QuestionBank.packs(for:m.game).filter { g.store.isPackPlayable(id:$0.id) }
       let permitted=Set(playable.flatMap { ExpansionQuestionBank.cards(in:$0.id).map(\.id) })
       for pack in playable {
          for turns in 1...3 {
             g.packID=pack.id
             g.roundsPerPlayer=turns
             g.startMatch()
             let actual=Set(g.deck.map(\.id))
             precondition(g.deck.count == 12*turns && actual.isSubset(of:permitted))
             precondition(actual.count == min(permitted.count,12*turns))
          }
       }
       print("FREE",m,"distinct available",permitted.count,"12 seats x 1...3 verified")
    }
    for m in [ExpansionGame.factDash,.flashMemory,.orderUp,.clueLimit,.soundOff] {
       var count = 0
       for pack in QuestionBank.packs(for:m.game) {
          for c in ExpansionQuestionBank.cards(in:pack.id) {
            let g=game(m,3)
            g.deck[0]=c
            g.prepareTurn()
            g.reveal()
            switch m {
            case .flashMemory:
               g.deadline=0;g.updateClock()
               precondition(g.memorySet.count==4 && Set(g.memorySet).intersection(g.options)==[g.correctOption])
               g.choose(g.correctOption)
            case .factDash: g.choose(0)
            case .orderUp:
               g.choose(2);g.choose(2)
               for item in 0...2 {g.choose(item)}
               precondition(g.order == Array(c.options.indices))
               g.finish(success:g.order==Array(c.options.indices),points:2)
            default:
               g.startPlay(timed:true);g.deadline=0;g.updateClock()
            }
            precondition(g.phase == .result && g.scores[g.player.id,default:0] == (m == .orderUp ? 2 : (m == .factDash || m == .flashMemory ? 1 : 0)))
            count+=1
          }
       }
       print("ALL SOLO",m,count)
    }
    for pack in QuestionBank.packs(for:.closestCall) {
       for c in ExpansionQuestionBank.cards(in:pack.id) {
          for exact in [true,false] {
             let g=game(.closestCall,3)
             g.deck[0]=c
             let target=c.target!
             for guess in [target-1,target+1,target+(exact ? 0:2)] {g.reveal();g.submitGroupAnswer(guess)}
             precondition(g.roster.map{g.scores[$0.id,default:0]} == (exact ? [0,0,2] : [1,1,0]))
          }
       }
    }
    print("ALL SOLO closestCall tied and exact")
 }
}
'''
with run.TemporaryDirectory(prefix="tablepop-solo-") as d:
    work=Path(d)
    (work/"Checks.swift").write_text(s)
    for table in ("ui_translations.json", "ui_templates.json", "content_translations.json"):
        (work / table).write_bytes((run.GAME / "Data" / table).read_bytes())
    run.run(["xcrun","swiftc","-parse-as-library","-D","DEBUG","-D","LAN_ONLY","-module-cache-path","modules","Checks.swift","-o","checks"],cwd=d,check=True)
    run.run(["./checks"],cwd=d,check=True)
