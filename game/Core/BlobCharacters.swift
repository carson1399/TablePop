import SwiftUI

struct CharacterArt: View {
    private let assetName: String

    init(_ assetName: String) {
        self.assetName = assetName
    }

    var body: some View {
        Image(decorative: assetName)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

struct PlayerAvatarView: View {
    let avatar: PlayerAvatar
    var size: CGFloat = 56
    var isCaught = false

    var body: some View {
        CharacterArt(avatar.assetName)
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.24))
            .overlay(alignment: .topTrailing) {
                if isCaught {
                    Image(systemName: "drop.fill")
                        .font(.system(size: size * 0.28, weight: .bold))
                        .foregroundStyle(Color(hex: "58BAEF"))
                        .accessibilityHidden(true)
                }
            }
            .frame(width: size * 1.15, height: size * 1.2)
    }
}

struct SparkleBurst: View {
    var color: Color = PCColor.brightYellow
    var size: CGFloat = 24

    var body: some View {
        HStack(spacing: 4) {
            Capsule()
                .fill(color)
                .frame(width: size * 0.18, height: size * 0.65)
                .rotationEffect(.degrees(-25))
            Capsule()
                .fill(color)
                .frame(width: size * 0.18, height: size * 0.90)
            Capsule()
                .fill(color)
                .frame(width: size * 0.18, height: size * 0.65)
                .rotationEffect(.degrees(25))
        }
    }
}

struct HeroBlobTrioView: View {
    var artwork: String = "party-trio"
    var maxWidth: CGFloat = 232

    var body: some View {
        CharacterArt(artwork)
            .frame(maxWidth: maxWidth)
            .overlay(alignment: .topTrailing) {
                SparkleBurst(size: maxWidth * 0.065)
                    .rotationEffect(.degrees(32))
                    .padding(.trailing, maxWidth * 0.09)
                    .padding(.top, maxWidth * 0.055)
                    .accessibilityHidden(true)
            }
    }
}

struct PotatoMascotView: View {
    var isPanicking = false
    var size: CGFloat = 80

    var body: some View {
        CharacterArt(isPanicking ? "potato-panicking" : GameType.hotPotato.menuArtwork)
            .frame(width: size * 1.6, height: size)
    }
}
