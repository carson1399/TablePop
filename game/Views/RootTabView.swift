import SwiftUI

struct RootTabView: View {
    private enum HomeSheet: Hashable, Identifiable {
        case settings
        case players

        var id: Self { self }
    }

    private enum GameDestination: Hashable {
        case game(GamePack, preferLAN: Bool)
        case oneNightMafia
        case crownDrop
        case crocBite
        case balloonPop
        case goldRush(preferLAN: Bool)
    }

    private struct LANLaunchTicket: Identifiable {
        let id = UUID()
        let intent: LANRoomLaunchIntent
    }

    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject var store: AppStore
    @StateObject private var homeRadar = LANRoomBrowser()
    @State private var gamePath: [GameDestination] = []
    @State private var activeLANLaunch: LANLaunchTicket?
    @State private var activeSheet: HomeSheet?
    @State private var showPaywall = false
    #if DEBUG
    @State private var didOpenDebugPaywall = false
    #endif
    @State private var librarySelection = LibrarySelection()
    @State private var isReplayingOnboarding = false

    private var shouldBypassOnboardingForDebugShortcut: Bool {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-openOnboarding") { return false }
        let shortcuts = ["-openUniversalHost", "-openOneNightHost", "-openOneNight", "-openGoldRushHost", "-openGoldRush", "-openImposter", "-openPaywall", "-openSettings"]
        return shortcuts.contains { args.contains($0) }
        #else
        return false
        #endif
    }

    private var isShowingOnboarding: Bool {
        if isReplayingOnboarding { return true }
        if shouldBypassOnboardingForDebugShortcut { return false }
        return !store.settings.hasCompletedOnboarding
    }

    private var isHomeForeground: Bool {
        !isShowingOnboarding && gamePath.isEmpty && activeLANLaunch == nil && activeSheet == nil && !showPaywall
    }

    var body: some View {
        NavigationStack(path: $gamePath) {
            homeContent
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: GameDestination.self) { destination in
                    detailView(for: destination)
                        .toolbar(.hidden, for: .navigationBar)
                }
        }
        .fullScreenCover(item: $activeLANLaunch) { ticket in
            UniversalLANRoomView(launchIntent: ticket.intent)
                .environmentObject(store)
        }
        .fullScreenCover(isPresented: $showPaywall) {
            PremiumPaywallView()
                .environmentObject(store)
        }
        .sheet(item: $activeSheet) { sheet in
            Group {
                switch sheet {
                case .settings:
                    SettingsView(librarySelection: $librarySelection) {
                        activeSheet = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                isReplayingOnboarding = true
                            }
                        }
                    }
                case .players:
                    QuickPlayersSheet()
                }
            }
            .environmentObject(store)
            .preferredColorScheme(store.settings.appearance.colorScheme)
        }
        .onAppear {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-openOnboarding") {
                isReplayingOnboarding = true
            } else if ProcessInfo.processInfo.arguments.contains("-openUniversalHost"), activeLANLaunch == nil {
                activeLANLaunch = LANLaunchTicket(intent: .directHostUniversal)
            } else if ProcessInfo.processInfo.arguments.contains("-openOneNightHost"), activeLANLaunch == nil {
                activeLANLaunch = LANLaunchTicket(intent: .directHostOneNight)
            } else if ProcessInfo.processInfo.arguments.contains("-openOneNight"), activeLANLaunch == nil {
                activeLANLaunch = LANLaunchTicket(intent: .hub)
            } else if ProcessInfo.processInfo.arguments.contains("-openGoldRushHost"), activeLANLaunch == nil {
                activeLANLaunch = LANLaunchTicket(intent: .directHostGoldRush)
            } else if ProcessInfo.processInfo.arguments.contains("-openGoldRush"), gamePath.isEmpty {
                openGame(.goldRush, preferLAN: false)
            } else if ProcessInfo.processInfo.arguments.contains("-openImposter"), gamePath.isEmpty {
                openGame(.imposter, preferLAN: false)
            } else if ProcessInfo.processInfo.arguments.contains("-openPaywall"), !didOpenDebugPaywall {
                didOpenDebugPaywall = true
                showPaywall = true
            } else if ProcessInfo.processInfo.arguments.contains("-openSettings"), activeSheet == nil {
                activeSheet = .settings
            }
            #endif
        }
        .task(id: isHomeForeground && scenePhase == .active) {
            guard isHomeForeground, scenePhase == .active else {
                homeRadar.stopSearching()
                return
            }
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            homeRadar.startSearching()
        }
        .onDisappear {
            homeRadar.stopSearching()
        }
    }

    private var homeContent: some View {
        ZStack {
            if !isShowingOnboarding || isReplayingOnboarding {
                HomeView(
                    nearbyRooms: homeRadar.rooms,
                    isForeground: isHomeForeground,
                    onSelectGame: { game, preferLAN in
                        SoundHapticsManager.shared.tap()
                        openGame(game, preferLAN: preferLAN)
                    },
                    onOpenLANHub: {
                        SoundHapticsManager.shared.tap()
                        activeLANLaunch = LANLaunchTicket(intent: .hub)
                    },
                    onFindRooms: {
                        SoundHapticsManager.shared.tap()
                        activeLANLaunch = LANLaunchTicket(intent: .finder)
                    },
                    onSelectOneNight: {
                        SoundHapticsManager.shared.tap()
                        gamePath = [.oneNightMafia]
                    },
                    onQuickJoinRoom: { room in
                        SoundHapticsManager.shared.tap()
                        activeLANLaunch = LANLaunchTicket(intent: .directJoin(room))
                    },
                    onOpenPaywall: {
                        SoundHapticsManager.shared.tap()
                        showPaywall = true
                    },
                    onOpenSettings: {
                        SoundHapticsManager.shared.tap()
                        activeSheet = .settings
                    },
                    onOpenPlayers: {
                        SoundHapticsManager.shared.tap()
                        activeSheet = .players
                    }
                )
                .accessibilityHidden(!isHomeForeground)
            }

            if isShowingOnboarding {
                OnboardingView {
                    withAnimation(.easeOut(duration: 0.28)) {
                        isReplayingOnboarding = false
                    }
                }
                .environmentObject(store)
                .transition(.opacity)
                .zIndex(10)
            }
        }
    }

    private func openGame(_ game: GameType, preferLAN: Bool) {
        switch game {
        case .crownDrop: gamePath = [.crownDrop]
        case .crocBite: gamePath = [.crocBite]
        case .balloonPop: gamePath = [.balloonPop]
        case .goldRush: gamePath = [.goldRush(preferLAN: preferLAN)]
        default:
            if let pack = QuestionBank.packs(for: game).first(where: store.isPackPlayable) {
                gamePath = [.game(pack, preferLAN: preferLAN)]
            }
        }
    }

    @ViewBuilder
    private func detailView(for destination: GameDestination) -> some View {
        switch destination {
        case .game(let pack, let preferLAN):
            gameDestinationView(for: pack, preferLAN: preferLAN)
        case .crownDrop:
            CrownDropGameView()
        case .crocBite:
            CrocBiteGameView()
        case .balloonPop:
            BalloonPopGameView()
        case .goldRush(let preferLAN):
            GoldRushGameView(initialDeviceMode: preferLAN ? .multiPhoneLAN : .singlePhone)
        case .oneNightMafia:
            OneNightGameDetailView { intent in
                activeLANLaunch = LANLaunchTicket(intent: intent)
            }
        }
    }

    @ViewBuilder
    private func gameDestinationView(for pack: GamePack, preferLAN: Bool) -> some View {
        let mode: GameDeviceMode = preferLAN && pack.game.supportsLAN ? .multiPhoneLAN : .singlePhone
        switch pack.game {
        case .imposter:            ImposterGameView(selectedPackId: pack.id, initialDeviceMode: mode)
        case .mostLikelyTo:        MostLikelyToGameView(selectedPackId: pack.id, initialDeviceMode: mode)
        case .charades:            CharadesGameView(selectedPackId: pack.id)
        case .neverHaveIEver:      NeverHaveIEverGameView(selectedPackId: pack.id, initialDeviceMode: mode)
        case .truthOrDare:         TruthOrDareGameView(selectedPackId: pack.id)
        case .wouldYouRather:      WouldYouRatherGameView(selectedPackId: pack.id, initialDeviceMode: mode)
        case .fiveSecondChallenge: FiveSecondChallengeGameView(selectedPackId: pack.id)
        case .hotPotato:           HotPotatoGameView(selectedPackId: pack.id)
        default:
            if let expansion = pack.game.expansion {
                ExpansionGameView(mode: expansion, pack: pack, initialDeviceMode: mode)
            }
        }
    }
}
