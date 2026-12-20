import SwiftUI

enum LibraryFilter: CaseIterable {
    case all, free, premium, unlocked

    func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .all:      return L10n.t("All packs", "全部题包", lang: lang)
        case .free:     return L10n.t("Free", "免费", lang: lang)
        case .premium:  return L10n.t("Pro", "专业版", lang: lang)
        case .unlocked: return L10n.t("Full access", "可看全部", lang: lang)
        }
    }
}

struct LibrarySelection: Equatable {
    var game: GameType?
    var filter: LibraryFilter = .all
    var query = ""
}

struct LibraryView: View {
    @EnvironmentObject var store: AppStore
    @Binding var selection: LibrarySelection
    let onOpenPaywall: () -> Void

    @FocusState private var isSearching: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSize
    @ScaledMetric(relativeTo: .headline) private var titleSize = 18.0
    @ScaledMetric(relativeTo: .subheadline) private var controlSize = 14.0
    @ScaledMetric(relativeTo: .caption) private var captionSize = 12.0
    private var lang: AppLanguage { store.settings.language }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: typeSize.isAccessibilitySize ? 1 : 2)
    }

    private var filteredPacks: [GamePack] {
        let term = selection.query.trimmingCharacters(in: .whitespacesAndNewlines)
        return QuestionBank.allPacks.filter { pack in
            guard store.isPackVisible(pack), selection.game == nil || pack.game == selection.game else { return false }
            switch selection.filter {
            case .free where pack.isPremium, .premium where !pack.isPremium: return false
            case .unlocked where !store.isPackPlayable(pack): return false
            default: break
            }
            guard !term.isEmpty else { return true }
            return [pack.localizedTitle(lang), pack.game.localizedTitle(lang), pack.localizedSubtitle(lang), pack.title, pack.game.title]
                .contains { $0.localizedCaseInsensitiveContains(term) }
        }
    }

    var body: some View {
        catalog
            .navigationTitle(L10n.t("Library", "题库", lang: lang))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onOpenPaywall) {
                        Image(systemName: store.isProUnlocked ? "checkmark.seal.fill" : "crown.fill")
                            .foregroundStyle(store.isProUnlocked ? Color(hex: "34C759") : GameSetupPalette.text)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel(L10n.t("About TablePop Pro", "关于 TablePop 专业版", lang: lang))
                }
            }
            .navigationDestination(for: GamePack.self) { pack in
                LibraryPackDetail(pack: pack)
            }
    }

    private var catalog: some View {
        let packs = filteredPacks
        let pinFilters = !typeSize.isAccessibilitySize && verticalSize != .compact
        return ScrollViewReader { scroll in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: pinFilters ? [.sectionHeaders] : []) {
                    Section {
                        results(packs)
                    } header: {
                        filters
                            .id("library-filters")
                    }
                }
                .frame(maxWidth: 660)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: selection.game) { _ in isSearching = false }
            .onChange(of: selection.filter) { _ in isSearching = false }
            .onChange(of: selection) { _ in
                scroll.scrollTo("library-filters", anchor: .top)
            }
        }
        .background(GameSetupPalette.canvas.ignoresSafeArea())
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(GameSetupPalette.secondaryText)
                    .accessibilityHidden(true)
                TextField(
                    "",
                    text: $selection.query,
                    prompt: Text(L10n.t("Search games or packs", "搜索游戏或题包", lang: lang))
                        .foregroundColor(GameSetupPalette.secondaryText)
                )
                .foregroundStyle(GameSetupPalette.text)
                .tint(GameSetupPalette.text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($isSearching)
                .onSubmit { isSearching = false }
                .accessibilityIdentifier("library-search")
                if !selection.query.isEmpty {
                    Button { selection.query = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(GameSetupPalette.secondaryText)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(L10n.t("Clear search", "清除搜索", lang: lang))
                }
            }
            .font(PCFont.body(controlSize))
            .padding(.leading, 14)
            .padding(.trailing, 4)
            .frame(minHeight: 46)
            .background(GameSetupPalette.panel, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(GameSetupPalette.divider, lineWidth: 1)
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { filterMenus }.fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading, spacing: 0) { filterMenus }
            }
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GameSetupPalette.canvas)
    }

    @ViewBuilder private var filterMenus: some View {
        let allGames = L10n.t("All games", "全部游戏", lang: lang)
        Menu {
            Picker(allGames, selection: $selection.game) {
                Text(allGames).tag(nil as GameType?)
                ForEach(GameType.allCases.filter { !QuestionBank.packs(for: $0).isEmpty }) {
                    Text($0.localizedTitle(lang)).tag(Optional($0))
                }
            }
            .pickerStyle(.inline)
        } label: {
            filterLabel(selection.game?.localizedTitle(lang) ?? allGames, active: selection.game != nil)
        }
        .accessibilityIdentifier("library-game-filter")

        Menu {
            Picker(L10n.t("Pack access", "题包类型", lang: lang), selection: $selection.filter) {
                ForEach(LibraryFilter.allCases, id: \.self) { Text($0.localizedTitle(lang)).tag($0) }
            }
            .pickerStyle(.inline)
        } label: {
            filterLabel(selection.filter.localizedTitle(lang), active: selection.filter != .all)
        }
        .accessibilityIdentifier("library-access-filter")
    }

    private func filterLabel(_ text: String, active: Bool) -> some View {
        HStack(spacing: 6) {
            Text(text)
            Image(systemName: "chevron.down")
                .font(.system(size: 11, weight: .bold))
        }
        .font(PCFont.title(controlSize))
        .foregroundStyle(active ? GameSetupPalette.canvas : GameSetupPalette.text)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(active ? GameSetupPalette.text : GameSetupPalette.panel, in: Capsule())
        .overlay {
            Capsule().strokeBorder(GameSetupPalette.divider.opacity(active ? 0 : 1), lineWidth: 1)
        }
        .frame(minHeight: 40)
        .contentShape(Rectangle())
    }

    private func results(_ packs: [GamePack]) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text(L10n.t("\(packs.count) \(packs.count == 1 ? "pack" : "packs")", "\(packs.count) 个题包", lang: lang))
                    .font(PCFont.title(captionSize))
                    .foregroundStyle(GameSetupPalette.secondaryText)
                Spacer()
                if selection != LibrarySelection() {
                    Button(L10n.t("Reset filters", "重置筛选", lang: lang)) {
                        isSearching = false
                        selection = LibrarySelection()
                    }
                    .font(PCFont.title(controlSize))
                    .foregroundStyle(HomePalette.play)
                    .frame(minHeight: 40)
                    .accessibilityIdentifier("library-reset")
                }
            }
            .padding(.top, 2)

            if packs.isEmpty {
                Text(L10n.t("No matching packs. Try another search or reset your filters.", "没有匹配的题包，试试其他关键词或重置筛选。", lang: lang))
                    .font(PCFont.body(controlSize))
                    .foregroundStyle(GameSetupPalette.secondaryText)
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(GameSetupPalette.panel, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(GameSetupPalette.divider, lineWidth: 1)
                    }
            }

            ForEach(GameType.allCases) { game in
                let rawGroup = packs.filter { $0.game == game }
                let group = rawGroup.filter(store.isPackPlayable) + rawGroup.filter { !store.isPackPlayable($0) }
                if !group.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            GameArtwork(game: game)
                                .frame(width: 28, height: 28)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            Text(game.localizedTitle(lang))
                                .font(PCFont.display(titleSize))
                                .foregroundStyle(GameSetupPalette.text)
                                .accessibilityAddTraits(.isHeader)
                            Spacer()
                            Text("\(group.count)")
                                .font(PCFont.caption(12).monospacedDigit())
                                .foregroundStyle(GameSetupPalette.secondaryText)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3)
                                .background(GameSetupPalette.panel, in: Capsule())
                        }

                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(group) { pack in
                                libraryPackCard(pack)
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func libraryPackCard(_ pack: GamePack) -> some View {
        let locked = !store.isPackPlayable(pack)
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        let countLabel = pack.game == .imposter
            ? L10n.t("\(pack.count) words", "\(pack.count) 个词", lang: lang)
            : L10n.t("\(pack.count) cards", "\(pack.count) 题", lang: lang)

        return NavigationLink(value: pack) {
            VStack(spacing: 6) {
                Image(decorative: pack.illustrationAssetName)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(maxWidth: 124, maxHeight: 102)
                    .frame(maxWidth: .infinity)
                    .frame(height: 102)
                    .padding(.top, 24)

                Text(pack.localizedTitle(lang))
                    .font(PCFont.heading(16))
                    .foregroundStyle(.white)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                    .multilineTextAlignment(.center)
                    .frame(minHeight: 36)

                Text(countLabel)
                    .font(PCFont.title(12))
                    .foregroundStyle(Color(hex: "E1E4EB"))
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 14)
            .frame(maxWidth: .infinity)
            .background(Color(hex: "3A3A3B"), in: shape)
            .overlay(alignment: .topTrailing) {
                if locked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 12, weight: .black))
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .background(Color.black.opacity(0.32), in: Circle())
                        .padding(9)
                        .accessibilityHidden(true)
                }
            }
            .overlay {
                shape.strokeBorder(Color(hex: "77777D"), lineWidth: 1)
            }
            .contentShape(shape)
        }
        .buttonStyle(PCPressButtonStyle())
        .accessibilityLabel(pack.localizedTitle(lang))
        .accessibilityValue(countLabel)
        .accessibilityHint(locked ? L10n.t("Read a sample card", "查看一道预览题", lang: lang)
                                  : L10n.t("Read all cards in this pack", "查看这个题包的全部题目", lang: lang))
        .accessibilityIdentifier("library-pack-\(pack.id)")
    }
}

private struct LibraryPackDetail: View {
    @EnvironmentObject private var store: AppStore
    @State private var showPro = false
    let pack: GamePack

    private var lang: AppLanguage { store.settings.language }

    var body: some View {
        let cards = QuestionBank.cards(for: pack, lang: lang)
        let locked = !store.isPackPlayable(pack)
        let visibleCards = Array(cards.prefix(locked ? 1 : cards.count))

        ScrollView {
            VStack(spacing: 16) {
                // Hero header card matching single-phone PackChoiceCard style
                HStack(spacing: 14) {
                    Image(decorative: pack.illustrationAssetName)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 86, height: 86)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(pack.localizedTitle(lang))
                            .font(PCFont.display(22))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(pack.localizedSubtitle(lang))
                            .font(PCFont.body(14))
                            .foregroundStyle(Color(hex: "E1E4EB").opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)

                        Text(locked
                             ? L10n.t("Preview · 1 of \(cards.count) cards", "预览 1 题 · 共 \(cards.count) 题", lang: lang)
                             : L10n.t("\(cards.count) cards", "共 \(cards.count) 题", lang: lang))
                            .font(PCFont.title(12))
                            .foregroundStyle(HomePalette.play)
                            .padding(.top, 2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(18)
                .background(Color(hex: "3A3A3B"), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(Color(hex: "77777D"), lineWidth: 1)
                }

                // Clean monochrome card list matching Settings cards
                VStack(spacing: 0) {
                    ForEach(Array(visibleCards.enumerated()), id: \.element.id) { index, card in
                        if index > 0 {
                            Rectangle()
                                .fill(GameSetupPalette.divider)
                                .frame(height: 1)
                                .padding(.horizontal, 16)
                        }
                        HStack(alignment: .firstTextBaseline, spacing: 14) {
                            Text("\(index + 1)")
                                .font(.subheadline.monospacedDigit().weight(.bold))
                                .foregroundStyle(GameSetupPalette.secondaryText)
                                .frame(minWidth: 24, alignment: .trailing)
                            VStack(alignment: .leading, spacing: 4) {
                                if let category = card.category {
                                    Text(category)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(GameSetupPalette.secondaryText)
                                }
                                Text(card.text)
                                    .font(.system(.body, design: .rounded).weight(.semibold))
                                    .foregroundStyle(GameSetupPalette.text)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("library-card-\(card.id)")
                    }
                }
                .background(GameSetupPalette.panel, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(GameSetupPalette.divider, lineWidth: 1)
                }

                if locked {
                    Button {
                        SoundHapticsManager.shared.tap()
                        showPro = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "crown.fill")
                            Text(L10n.t("Unlock Full Pack with Pro", "开通专业版解锁全部题目", lang: lang))
                        }
                        .font(PCFont.heading(16))
                        .foregroundStyle(HomePalette.proInk)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(
                            LinearGradient(colors: HomePalette.proGold, startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: Capsule()
                        )
                    }
                    .buttonStyle(PCPressButtonStyle())
                    .accessibilityIdentifier("library-pro-details")
                    .padding(.top, 4)
                }
            }
            .padding(16)
            .frame(maxWidth: 660)
            .frame(maxWidth: .infinity)
        }
        .background(GameSetupPalette.canvas.ignoresSafeArea())
        .navigationTitle(pack.game.localizedTitle(lang))
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showPro) {
            PremiumPaywallView(featuredPack: pack)
                .environmentObject(store)
        }
    }
}
