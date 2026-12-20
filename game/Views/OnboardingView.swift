import SwiftUI

struct OnboardingView: View {
    private struct Page: Identifiable {
        let id: Int
        let posterAsset: String
        let canvasHex: String
        let maxHeightRatio: CGFloat
        let topInsetRatio: CGFloat
        let bottomFadeHeight: CGFloat
        let titleEN: String
        let titleZH: String
        let subtitleEN: String
        let subtitleZH: String
        let ctaEN: String
        let ctaZH: String
    }

    private static var totalGameCount: Int { GameType.allCases.count + 1 }

    private static let pages: [Page] = [
        Page(
            id: 0,
            posterAsset: "onboarding-poster-games",
            canvasHex: "0D0E1B",
            maxHeightRatio: 1.31,
            topInsetRatio: 0.0,
            bottomFadeHeight: 36,
            titleEN: "\(totalGameCount) Party Games,\nZero Dead Air",
            titleZH: "\(totalGameCount) 款聚会游戏，\n今晚不冷场",
            subtitleEN: "Bluff, draw, sync, and break the ice — ready for any crowd.",
            subtitleZH: "推理、画画、默契、破冰，什么局都能接住",
            ctaEN: "Continue",
            ctaZH: "继续"
        ),
        Page(
            id: 1,
            posterAsset: "onboarding-poster-scan",
            canvasHex: "101326",
            maxHeightRatio: 1.22,
            topInsetRatio: 0.02,
            bottomFadeHeight: 42,
            titleEN: "One App, Whole Table Scans",
            titleZH: "一人装 App，全桌扫码玩",
            subtitleEN: "iPhones auto-discover rooms. Android friends scan in browser — no download.",
            subtitleZH: "iPhone 自动搜房，安卓扫码即进，朋友免下载",
            ctaEN: "Continue",
            ctaZH: "继续"
        ),
        Page(
            id: 2,
            posterAsset: "onboarding-poster-multi",
            canvasHex: "151932",
            maxHeightRatio: 1.21,
            topInsetRatio: 0.02,
            bottomFadeHeight: 42,
            titleEN: "Own Phone, All Play Together",
            titleZH: "各拿手机，同时开飙",
            subtitleEN: "Private screens for everyone — draw, guess, and bluff with zero waiting.",
            subtitleZH: "每人一块私密屏，画画、推理零等待",
            ctaEN: "Continue",
            ctaZH: "继续"
        ),
        Page(
            id: 3,
            posterAsset: "onboarding-poster-pass",
            canvasHex: "0D112A",
            maxHeightRatio: 1.15,
            topInsetRatio: 0.03,
            bottomFadeHeight: 42,
            titleEN: "One Phone, Pass & Play",
            titleZH: "一台手机，轮流开玩",
            subtitleEN: "No Wi-Fi needed — just pass the phone to keep the party rolling.",
            subtitleZH: "没网也能嗨，递给下一位继续上场",
            ctaEN: "Start Playing",
            ctaZH: "开始玩"
        )
    ]

    @EnvironmentObject private var store: AppStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let onFinish: () -> Void

    @State private var currentPage: Int = 0

    private let buttonInk = Color(hex: "16121F")

    private var lang: AppLanguage { store.settings.language }
    private var activePage: Page { Self.pages[min(max(currentPage, 0), Self.pages.count - 1)] }
    private var activeCanvas: Color { Color(hex: activePage.canvasHex) }

    var body: some View {
        ZStack {
            activeCanvas
                .ignoresSafeArea()
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.32), value: currentPage)

            GeometryReader { geo in
                let isRegularWidth = geo.size.width > 520
                let contentWidth = isRegularWidth ? min(geo.size.width, 460) : geo.size.width
                let isCompactHeight = geo.size.height < 670

                VStack(spacing: 0) {
                    // Top safe-area bar keeps Skip clear of both the Dynamic Island and poster art.
                    HStack {
                        Spacer()
                        skipButton
                    }
                    .frame(maxWidth: contentWidth)

                    TabView(selection: $currentPage) {
                        ForEach(Self.pages) { page in
                            pageSlide(
                                page,
                                contentWidth: contentWidth,
                                isRegularWidth: isRegularWidth,
                                isCompactHeight: isCompactHeight
                            )
                            .tag(page.id)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .animation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.88), value: currentPage)

                    bottomControls(isCompactHeight: isCompactHeight)
                        .frame(maxWidth: contentWidth)
                }
                .frame(maxWidth: isRegularWidth ? contentWidth : .infinity, maxHeight: .infinity)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            #if DEBUG
            if let pageArg = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix("-onboardingPage=") }),
               let idx = Int(pageArg.replacingOccurrences(of: "-onboardingPage=", with: "")),
               Self.pages.indices.contains(idx) {
                currentPage = idx
            }
            #endif
        }
    }

    // MARK: - Top Skip Button

    private var skipButton: some View {
        Button {
            SoundHapticsManager.shared.tap()
            completeOnboarding()
        } label: {
            Text(L10n.t("Skip", "跳过", lang: lang))
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.88))
                .padding(.horizontal, 14)
                .frame(minWidth: 48, minHeight: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.trailing, 8)
        .accessibilityIdentifier("onboarding-skip")
    }

    // MARK: - Poster Slide (Responsive Safe-Area Layout — Zero Overlap Across All iPhones)

    private func pageSlide(
        _ page: Page,
        contentWidth: CGFloat,
        isRegularWidth: Bool,
        isCompactHeight: Bool
    ) -> some View {
        let pageBg = Color(hex: page.canvasHex)

        return VStack(spacing: 0) {
            // Flexible poster stage automatically scales to fit every screen aspect ratio
            // without ever colliding with the Dynamic Island or the copy below.
            Image(decorative: page.posterAsset)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .overlay(alignment: .top) {
                    LinearGradient(
                        colors: [pageBg, pageBg.opacity(0)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 22)
                }
                .overlay(alignment: .bottom) {
                    LinearGradient(
                        stops: [
                            .init(color: pageBg.opacity(0), location: 0.0),
                            .init(color: pageBg.opacity(0.62), location: 0.62),
                            .init(color: pageBg, location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: page.bottomFadeHeight)
                }
                .overlay {
                    if isRegularWidth {
                        HStack(spacing: 0) {
                            LinearGradient(colors: [pageBg, pageBg.opacity(0)], startPoint: .leading, endPoint: .trailing)
                                .frame(width: 28)
                            Spacer()
                            LinearGradient(colors: [pageBg.opacity(0), pageBg], startPoint: .leading, endPoint: .trailing)
                                .frame(width: 28)
                        }
                    }
                }
                .frame(maxWidth: contentWidth, maxHeight: .infinity, alignment: .center)

            // Native bilingual copy sits cleanly between the poster and bottom pagination controls.
            VStack(spacing: isCompactHeight ? 6 : 10) {
                Text(L10n.t(page.titleEN, page.titleZH, lang: lang))
                    .font(PCFont.display(isCompactHeight ? 26 : 30))
                    .foregroundStyle(Color(hex: "FAFAF7"))
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
                    .minimumScaleFactor(0.78)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("onboarding-title-\(page.id)")

                Text(L10n.t(page.subtitleEN, page.subtitleZH, lang: lang))
                    .font(.system(size: isCompactHeight ? 14 : 15, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.76))
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("onboarding-subtitle-\(page.id)")
            }
            .padding(.horizontal, 24)
            .padding(.top, isCompactHeight ? 8 : 14)
            .padding(.bottom, isCompactHeight ? 8 : 14)
            .frame(maxWidth: contentWidth)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Bottom Pagination Dots + Primary CTA

    private func bottomControls(isCompactHeight: Bool) -> some View {
        VStack(spacing: isCompactHeight ? 14 : 18) {
            // Interactive 4-dot page indicator
            HStack(spacing: 9) {
                ForEach(Self.pages) { page in
                    let isSelected = page.id == currentPage
                    Button {
                        SoundHapticsManager.shared.tap()
                        withAnimation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.84)) {
                            currentPage = page.id
                        }
                    } label: {
                        Capsule()
                            .fill(isSelected ? Color.white : Color.white.opacity(0.32))
                            .frame(width: isSelected ? 24 : 8, height: 8)
                            .frame(minWidth: 16, minHeight: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.t("Page \(page.id + 1)", "第 \(page.id + 1) 页", lang: lang))
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .accessibilityIdentifier("onboarding-dot-\(page.id)")
                }
            }

            // Primary action
            Button {
                if currentPage < Self.pages.count - 1 {
                    SoundHapticsManager.shared.tap()
                    withAnimation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.86)) {
                        currentPage += 1
                    }
                } else {
                    SoundHapticsManager.shared.success()
                    completeOnboarding()
                }
            } label: {
                Text(L10n.t(activePage.ctaEN, activePage.ctaZH, lang: lang))
                    .font(PCFont.display(20))
                    .foregroundStyle(buttonInk)
                    .frame(maxWidth: .infinity)
                    .frame(height: isCompactHeight ? 54 : 58)
                    .background(Color.white, in: Capsule())
            }
            .buttonStyle(PCPressButtonStyle())
            .accessibilityIdentifier(currentPage < Self.pages.count - 1 ? "onboarding-next" : "onboarding-finish")
        }
        .padding(.horizontal, 22)
        .padding(.top, 2)
        .padding(.bottom, isCompactHeight ? 12 : 16)
    }

    private func completeOnboarding() {
        store.settings.hasCompletedOnboarding = true
        onFinish()
    }
}
