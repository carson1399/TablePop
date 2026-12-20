"""Compile the production turn handlers without SwiftUI presentation, sensors or animations."""
import re


def offline(source):
    def block(text, name):
        start = text.index(name)
        line = text.index('\n', start)
        if text[start:line].endswith('}'):
            return text[start:line]
        return text[start:text.index('\n    }', line)+6]

    store = source('Core/AppStore')
    yield '''
    final class TestStore {
        var players = [Player]()
        var lastSeenPromptID:String?
        var seenPromptIDs = Set<String>()
        var isProUnlocked = true
        var settings = (allowSpicyContent:true, language:AppLanguage.english)
    '''
    for name in ['isPackVisible','isPackPlayable(_','isPackPlayable(id','drawTruthOrDare','drawPlayableDare','markSeen','drawUnseen']:
        yield block(store,'    func '+name)
    yield '}'
    yield '''
    extension SoundHapticsManager {
        func roundImpact(_ game:GameType) {}
        func toothClick(tension:Double) {}
        func balloonPump(pressure:Double) {}
        func balloonPop() {}
    }
    enum CrownDropBoard {
    '''+block(source('Games/CrownDropBoard'),'    enum Status')+'\n}'
    c = source('Games/CharadesGameView')
    yield c[c.index('struct CharadesResultItem'):c.index('struct CharadesGameView')]
    methods = {
        'Imposter':'startNewRound beginRevoteForTie resolveSecondTie submitVote',
        'TruthOrDare':'pickPrompt advancePlayer',
        'MostLikelyTo':'startGame advanceQuestion',
        'WouldYouRather':'startGame',
        'NeverHaveIEver':'startGame nextCard recordAnswer',
        'FiveSecondChallenge':'startGame nextTurn',
        'Charades':'prepareWords beginPlayingRound recordAnswer finishRound',
        'HotPotato':'startRound updateTimerPause explode',
        'CrocBite':'startRound tapTooth drawRandomDare',
        'BalloonPop':'startRound pumpBalloon passTurn triggerPop drawRandomDare',
        'CrownDrop':'toggle startRound handle',
        'Expansion':'t( startMatch prepareTurn reveal startPlay choose startClock stopClock pauseClock timeIsUp updateClock continueDrawing advanceDrawingCard finishDrawingTurn finish( submitGroupAnswer finishMatchVote finishEstimate advance('
    }
    props = dict(Imposter='activePlayers maxImposters voteCandidates',NeverHaveIEver='needsPlayers currentPlayer',
        CrocBite='isChomped currentPlayer tension',BalloonPop='currentPlayer perceivedStress canPass',
        CrownDrop='roster',Expansion='player card matchRoundCount roundCount drawingPartner isFixedAnswerTurnGame singlePackCardCount totalPlayableCardCount needsMoreCards shouldMixPacks isTwoPlayerCoopDraw')
    for name, funcs in methods.items():
        text = source('Games/'+name+'GameView').split('struct '+name+'GameView: View {')[1]
        yield 'final class Local'+name+' {\n    let store = TestStore()\n    let lang = AppLanguage.english'
        header = text.split('    var body:')[0]
        for enum in re.findall(r'^    enum \w+',header,re.M):
            yield block(header,enum)
        for var in re.findall(r'^    @State private (var .*)',header,re.M):
            if 'Color' in var or 'LANRoom' in var: continue
            if var.endswith(': String'): var+=' = ""'
            yield '    '+var
        if name=='HotPotato': yield '    var shouldPauseTimer = false'
        if name=='Charades': yield '    func startMotion() {}'
        if name=='CrownDrop': yield '    let game = GameType.crownDrop'
        if name=='Expansion': yield '''    var mode = ExpansionGame.factDash
    var game:GameType {mode.game}
    var suspended = false, estimateFocused = false
    var isDrawingMode:Bool {mode == .drawAndGuess}'''
        for prop in props.get(name,'').split():
            yield block(text,'    private var '+prop+':').replace('private var','var')
        for f in funcs.split():
            fun=block(text,'    private func '+f).replace('private func','func')
            if name=='Charades':
                fun=fun.replace('motion.stop()', '').replace('        triggerFlash(Color(hex: correct ? "6CE8A7" : "FF94AE"))','')
            if name=='BalloonPop' and 'if !reduceMotion' in fun:
                fun=fun.split('if !reduceMotion')[0]+ ('}\n' if f=='pumpBalloon' else '')+'    }'
            yield fun
        yield '}'
