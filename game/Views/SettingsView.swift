import SwiftUI

private enum SettingsPalette {
    static let canvas        = PCColor.adaptive("F4F4F6", "000000")
    static let card          = PCColor.adaptive("FFFFFF", "1C1C1E")
    static let cardBorder    = PCColor.adaptive("E5E5EA", "2C2C2E")
    static let divider       = PCColor.adaptive("E8E8ED", "2C2C2E")
    static let text          = PCColor.adaptive("111114", "FAFAFC")
    static let secondaryText = PCColor.adaptive("6C6C72", "9E9EA6")
    static let iconFill      = PCColor.adaptive("F0F0F4", "2C2C2E")
    static let proFill = LinearGradient(colors: HomePalette.proGold, startPoint: .topLeading, endPoint: .bottomTrailing)
    static let proText = HomePalette.proInk
    static let proSubText = proText.opacity(0.78)
    static let proBadgeFill = proText.opacity(0.09)
    static let toggleGreen   = Color(hex: "34C759")
}

private struct SettingsCardModifier: ViewModifier {
    var fill: Color = SettingsPalette.card
    var cornerRadius: CGFloat = 20

    func body(content: Content) -> some View {
        content
            .background(fill, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(SettingsPalette.cardBorder, lineWidth: 1)
            }
    }
}

private extension View {
    func settingsCard(fill: Color = SettingsPalette.card, cornerRadius: CGFloat = 20) -> some View {
        modifier(SettingsCardModifier(fill: fill, cornerRadius: cornerRadius))
    }
}

private struct SettingsRowTitle: View {
    let title: String
    let systemImage: String

    init(_ title: String, systemImage: String) {
        self.title = title
        self.systemImage = systemImage
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .medium))
                .frame(width: 26, height: 22)
                .fixedSize()
                .accessibilityHidden(true)
            Text(title)
                .multilineTextAlignment(.leading)
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @Binding var librarySelection: LibrarySelection
    var onReplayOnboarding: (() -> Void)? = nil
    @State private var selectedRulesGame: GameType?
    @State private var showOneNightRules = false
    @State private var showProPaywall = false
    @State private var legalDoc: LegalDocumentType? = nil
    @State private var membershipFeedback: String? = nil

    private enum Destination: Hashable {
        case library
        case howToPlay
    }

    private var lang: AppLanguage { store.settings.language }

    private var membershipSubtitle: String {
        if store.isProUnlocked {
            switch store.storeKit.activePlan {
            case .weekly, .yearly:
                return L10n.t("Manage Renewal", "管理续费", lang: lang)
            case .lifetime:
                return L10n.t("Lifetime access · No renewal", "已永久解锁 · 无需续费", lang: lang)
            case nil:
                return L10n.t("All Pro packs unlocked", "已解锁全部专业版题包", lang: lang)
            }
        }
        return L10n.t("Unlock \(store.totalProPacksCount) Pro packs", "解锁 \(store.totalProPacksCount) 套专业版题包", lang: lang)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Pro Banner
                    Button {
                        showProPaywall = true
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: store.isProUnlocked ? "checkmark.seal.fill" : "crown.fill")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(SettingsPalette.proText)
                                .frame(width: 46, height: 46)
                                .background(Circle().fill(SettingsPalette.proBadgeFill))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(store.isProUnlocked
                                     ? (store.storeKit.activePlan?.activePlanName(lang) ?? L10n.t("TablePop Pro Active", "TablePop 专业版已解锁", lang: lang))
                                     : L10n.t("TablePop Pro", "TablePop 专业版", lang: lang))
                                    .font(PCFont.heading(17))
                                    .foregroundStyle(SettingsPalette.proText)
                                Text(membershipSubtitle)
                                    .font(PCFont.caption(13))
                                    .foregroundStyle(SettingsPalette.proSubText)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(SettingsPalette.proSubText)
                        }
                        .padding(16)
                        .background(SettingsPalette.proFill, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings-pro")

                    #if DEBUG
                    Toggle(isOn: $store.previewsFreeMembership) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.t("Preview Free Membership", "预览未开通会员", lang: lang))
                                .font(.headline)
                                .foregroundStyle(SettingsPalette.text)
                            Text(L10n.t("Turn off to return to your current membership.", "关闭后恢复当前会员状态。", lang: lang))
                                .font(.footnote)
                                .foregroundStyle(SettingsPalette.secondaryText)
                        }
                    }
                    .tint(SettingsPalette.toggleGreen)
                    .padding(16)
                    .settingsCard()
                    .accessibilityIdentifier("settings-preview-free-membership")
                    #endif

                    // Library & How to Play
                    VStack(spacing: 0) {
                        NavigationLink(value: Destination.library) {
                            HStack(spacing: 12) {
                                SettingsRowTitle(L10n.t("Library", "题库", lang: lang), systemImage: "rectangle.stack.fill")
                                    .font(PCFont.body(16))
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(SettingsPalette.secondaryText)
                                    .accessibilityHidden(true)
                            }
                            .foregroundStyle(SettingsPalette.text)
                            .padding(16)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("settings-library")

                        settingsDivider

                        NavigationLink(value: Destination.howToPlay) {
                            HStack(spacing: 12) {
                                SettingsRowTitle(L10n.t("How to Play", "玩法说明", lang: lang), systemImage: "book.pages.fill")
                                    .font(PCFont.body(16))
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(SettingsPalette.secondaryText)
                                    .accessibilityHidden(true)
                            }
                            .foregroundStyle(SettingsPalette.text)
                            .padding(16)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("settings-how-to-play")
                    }
                    .settingsCard()

                    // Appearance, Language, Audio & Haptics
                    VStack(spacing: 0) {
                        HStack(spacing: 12) {
                            SettingsRowTitle(L10n.t("Appearance", "外观", lang: lang), systemImage: "circle.lefthalf.filled")
                                .font(PCFont.body(16))
                                .foregroundStyle(SettingsPalette.text)
                            Spacer()
                            Picker(L10n.t("Appearance", "外观", lang: lang), selection: $store.settings.appearance) {
                                ForEach(AppAppearance.allCases) { appearance in
                                    Text(appearance.localizedTitle(lang)).tag(appearance)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 175)
                            .accessibilityIdentifier("appearance-picker")
                        }
                        .padding(16)

                        settingsDivider

                        Menu {
                            Picker(L10n.t("Language", "语言", lang: lang), selection: $store.settings.language) {
                                ForEach(AppLanguage.releasedLanguages) { option in
                                    Text(option.displayName).tag(option)
                                }
                            }
                        } label: {
                            HStack(spacing: 12) {
                                SettingsRowTitle(L10n.t("Language", "语言", lang: lang), systemImage: "globe")
                                    .font(PCFont.body(16))
                                    .foregroundStyle(SettingsPalette.text)
                                Spacer()
                                HStack(spacing: 6) {
                                    Text(store.settings.language.displayName)
                                        .font(PCFont.body(15))
                                        .foregroundStyle(SettingsPalette.secondaryText)
                                        .lineLimit(1)
                                    Image(systemName: "chevron.up.chevron.down")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(SettingsPalette.secondaryText)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(SettingsPalette.iconFill, in: Capsule())
                            }
                            .padding(16)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("language-picker")
                        .onChange(of: store.settings.language) { _ in
                            SoundHapticsManager.shared.tap()
                        }

                        settingsDivider

                        Toggle(isOn: $store.settings.soundEnabled) {
                            SettingsRowTitle(L10n.t("Sound Effects", "游戏音效", lang: lang), systemImage: "speaker.wave.2.fill")
                                .font(PCFont.body(16))
                                .foregroundStyle(SettingsPalette.text)
                        }
                        .tint(SettingsPalette.toggleGreen)
                        .padding(16)

                        settingsDivider

                        Toggle(isOn: $store.settings.hapticsEnabled) {
                            SettingsRowTitle(L10n.t("Haptics & Vibration", "触觉与震动", lang: lang), systemImage: "iphone.radiowaves.left.and.right")
                                .font(PCFont.body(16))
                                .foregroundStyle(SettingsPalette.text)
                        }
                        .tint(SettingsPalette.toggleGreen)
                        .padding(16)
                    }
                    .settingsCard()

                    // Purchases, Data & Legal
                    VStack(spacing: 0) {
                        Button {
                            SoundHapticsManager.shared.tap()
                            Task {
                                _ = await store.storeKit.restorePurchases(lang: lang)
                                membershipFeedback = store.storeKit.statusMessage ?? store.storeKit.errorMessage
                            }
                        } label: {
                            HStack {
                                SettingsRowTitle(L10n.t("Restore Purchases", "恢复购买", lang: lang), systemImage: "arrow.counterclockwise.circle")
                                    .font(PCFont.body(15))
                                    .foregroundStyle(SettingsPalette.text)
                                Spacer()
                                if store.storeKit.isRestoring {
                                    ProgressView().scaleEffect(0.85)
                                } else {
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(SettingsPalette.secondaryText)
                                }
                            }
                            .padding(16)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(store.storeKit.isRestoring || store.isPreviewingFreeMembership)

                        if store.isProUnlocked && store.storeKit.hasActiveSubscription {
                            settingsDivider

                            Button {
                                SoundHapticsManager.shared.tap()
                                Task {
                                    await store.storeKit.showManageSubscriptions(lang: lang)
                                    membershipFeedback = store.storeKit.errorMessage
                                }
                            } label: {
                                HStack {
                                    SettingsRowTitle(L10n.t("Manage Renewal", "管理续费", lang: lang), systemImage: "arrow.clockwise")
                                        .font(PCFont.body(15))
                                        .foregroundStyle(SettingsPalette.text)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(SettingsPalette.secondaryText)
                                }
                                .padding(16)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(store.storeKit.isManagingSubscriptions)
                            .accessibilityIdentifier("settings-manage-renewal")
                        }

                        settingsDivider

                        Button {
                            store.resetSeenHistory()
                        } label: {
                            HStack {
                                SettingsRowTitle(L10n.t("Reset Played Card History", "重置已玩题目记录", lang: lang), systemImage: "arrow.clockwise")
                                    .font(PCFont.body(15))
                                    .foregroundStyle(SettingsPalette.text)
                                Spacer()
                                Text(L10n.t("\(store.seenPromptIDs.count) seen", "已玩 \(store.seenPromptIDs.count) 题", lang: lang))
                                    .font(PCFont.caption(13))
                                    .foregroundStyle(SettingsPalette.secondaryText)
                            }
                            .padding(16)
                        }
                        .buttonStyle(.plain)

                        settingsDivider

                        Button {
                            legalDoc = .privacy
                        } label: {
                            HStack {
                                SettingsRowTitle(L10n.t("Privacy Policy", "隐私政策", lang: lang), systemImage: "hand.raised.fill")
                                    .font(PCFont.body(15))
                                    .foregroundStyle(SettingsPalette.text)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(SettingsPalette.secondaryText)
                            }
                            .padding(16)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        settingsDivider

                        Button {
                            legalDoc = .terms
                        } label: {
                            HStack {
                                SettingsRowTitle(L10n.t("Terms of Use", "用户协议", lang: lang), systemImage: "doc.text")
                                    .font(PCFont.body(15))
                                    .foregroundStyle(SettingsPalette.text)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(SettingsPalette.secondaryText)
                            }
                            .padding(16)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if let mailURL = URL(string: "mailto:\(LegalConfig.supportEmail)?subject=TablePop%20Support") {
                            settingsDivider

                            Link(destination: mailURL) {
                                HStack {
                                    SettingsRowTitle(L10n.t("Contact Support", "联系客服与反馈", lang: lang), systemImage: "envelope")
                                        .font(PCFont.body(15))
                                        .foregroundStyle(SettingsPalette.text)
                                    Spacer()
                                    Text(LegalConfig.supportEmail)
                                        .font(PCFont.caption(12))
                                        .foregroundStyle(SettingsPalette.secondaryText)
                                }
                                .padding(16)
                            }
                        }

                        settingsDivider

                        HStack {
                            SettingsRowTitle(L10n.t("App Version", "应用版本", lang: lang), systemImage: "info.circle")
                                .font(PCFont.body(15))
                                .foregroundStyle(SettingsPalette.text)
                            Spacer()
                            Text(appVersionDisplay)
                                .font(PCFont.caption(13))
                                .foregroundStyle(SettingsPalette.secondaryText)
                        }
                        .padding(16)
                    }
                    .settingsCard()
                }
                .padding(18)
            }
            .background(SettingsPalette.canvas.ignoresSafeArea())
            .navigationTitle(L10n.t("Settings", "设置", lang: lang))
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Destination.self) { destination in
                switch destination {
                case .library:
                    LibraryView(selection: $librarySelection, onOpenPaywall: {
                        SoundHapticsManager.shared.tap()
                        showProPaywall = true
                    })
                case .howToPlay:
                    SettingsHowToPlayView(
                        onReplayOnboarding: onReplayOnboarding,
                        onSelectOneNight: { showOneNightRules = true },
                        onSelectGame: { selectedRulesGame = $0 }
                    )
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.t("Done", "完成", lang: lang)) { dismiss() }
                        .font(PCFont.body(16))
                        .foregroundStyle(SettingsPalette.text)
                }
            }
            .sheet(item: $selectedRulesGame) { game in
                GameRulesSheet(game: game)
                    .environmentObject(store)
            }
            .sheet(isPresented: $showOneNightRules) {
                OneNightRulesSheet(lang: lang)
                    .preferredColorScheme(.dark)
            }
            .fullScreenCover(isPresented: $showProPaywall) {
                PremiumPaywallView()
                    .environmentObject(store)
            }
            .sheet(item: $legalDoc) { doc in
                LegalDocumentSheet(docType: doc)
                    .environmentObject(store)
            }
            .alert(
                "TablePop Pro",
                isPresented: Binding(
                    get: { membershipFeedback != nil },
                    set: { if !$0 { membershipFeedback = nil } }
                )
            ) {
                Button(L10n.t("OK", "好的", lang: lang), role: .cancel) {}
            } message: {
                Text(membershipFeedback ?? "")
            }
        }
        .tint(SettingsPalette.text)
    }

    private var settingsDivider: some View {
        Rectangle()
            .fill(SettingsPalette.divider)
            .frame(height: 1)
            .padding(.horizontal, 16)
    }

    private var appVersionDisplay: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }
}

private struct SettingsHowToPlayView: View {
    @EnvironmentObject var store: AppStore

    var onReplayOnboarding: (() -> Void)? = nil
    let onSelectOneNight: () -> Void
    let onSelectGame: (GameType) -> Void

    private var lang: AppLanguage { store.settings.language }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if let onReplayOnboarding {
                    Button {
                        SoundHapticsManager.shared.tap()
                        onReplayOnboarding()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(SettingsPalette.text)
                                .frame(width: 34, height: 34)
                                .background(SettingsPalette.iconFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            Text(L10n.t("Replay Welcome Guide", "重看新手引导", lang: lang))
                                .font(PCFont.body(15))
                                .foregroundStyle(SettingsPalette.text)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(SettingsPalette.secondaryText)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    rowDivider
                }

                Button {
                    SoundHapticsManager.shared.tap()
                    onSelectOneNight()
                } label: {
                    HStack(spacing: 12) {
                        Image(decorative: "cover-oneNightMafia")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 34, height: 34)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        Text(L10n.t("One-Night Mafia (LAN)", "一夜恶魔局（多手机联机）", lang: lang))
                            .font(PCFont.body(15))
                            .foregroundStyle(SettingsPalette.text)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(SettingsPalette.secondaryText)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                rowDivider

                ForEach(Array(GameType.allCases.enumerated()), id: \.element.id) { idx, game in
                    Button {
                        SoundHapticsManager.shared.tap()
                        onSelectGame(game)
                    } label: {
                        HStack(spacing: 12) {
                            GameArtwork(game: game)
                                .frame(width: 34, height: 34)
                            Text(game.localizedTitle(lang))
                                .font(PCFont.body(15))
                                .foregroundStyle(SettingsPalette.text)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(SettingsPalette.secondaryText)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if idx < GameType.allCases.count - 1 {
                        rowDivider
                    }
                }
            }
            .settingsCard()
            .padding(18)
        }
        .background(SettingsPalette.canvas.ignoresSafeArea())
        .navigationTitle(L10n.t("How to Play", "玩法说明", lang: lang))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(SettingsPalette.divider)
            .frame(height: 1)
            .padding(.horizontal, 16)
    }
}
