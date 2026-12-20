import SwiftUI

struct PlayersView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var newPlayerName: String = ""
    @State private var editingPlayer: Player?
    @State private var confirmReset = false
    @FocusState private var isEditingName: Bool

    private var lang: AppLanguage { store.settings.language }
    private var isFull: Bool { store.players.count >= GameType.maxPlayers }
    private var canAddPlayer: Bool { !isFull && store.canUsePlayerName(newPlayerName) }

    var body: some View {
        ZStack {
            GameSetupPalette.canvas.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 10) {
                        TextField(L10n.t("Add a friend's name...", "输入朋友昵称...", lang: lang), text: $newPlayerName)
                            .font(PCFont.body(16))
                            .foregroundStyle(GameSetupPalette.text)
                            .submitLabel(.done)
                            .focused($isEditingName)
                            .disabled(isFull)
                            .accessibilityLabel(L10n.t("New player name", "新玩家昵称", lang: lang))
                            .onSubmit(submitNewPlayer)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 14)
                            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(GameSetupPalette.panel))
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(GameSetupPalette.divider, lineWidth: 1))

                        Button {
                            submitNewPlayer()
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 20, weight: .black))
                                .foregroundStyle(HomePalette.playIcon)
                                .frame(width: 50, height: 50)
                                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(HomePalette.playGradient))
                                .opacity(canAddPlayer ? 1 : 0.45)
                        }
                        .buttonStyle(PCPressButtonStyle())
                        .accessibilityLabel(L10n.t("Add Player", "添加玩家", lang: lang))
                        .disabled(!canAddPlayer)
                    }

                    if isFull {
                        Text(L10n.t("The player list is full. Remove a player to add someone else.", "玩家列表已满，移除一位后可添加新人。", lang: lang))
                            .font(PCFont.caption())
                            .foregroundStyle(GameSetupPalette.secondaryText)
                    } else if !newPlayerName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !canAddPlayer {
                        PlayerNameFeedback(name: newPlayerName, lang: lang)
                    }

                    VStack(spacing: 10) {
                        ForEach(store.players) { player in
                            HStack(spacing: 12) {
                                Button {
                                    editingPlayer = player
                                } label: {
                                    HStack(spacing: 12) {
                                        PlayerAvatarView(
                                            avatar: player.avatar,
                                            size: 48
                                        )

                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(player.name)
                                                .font(PCFont.heading(17))
                                                .foregroundStyle(GameSetupPalette.text)
                                            Text(player.avatar.localizedName(lang))
                                                .font(PCFont.caption(12))
                                                .foregroundStyle(GameSetupPalette.secondaryText)
                                        }

                                        Spacer(minLength: 0)

                                        Image(systemName: "pencil")
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundStyle(GameSetupPalette.text)
                                            .frame(width: 44, height: 44)
                                            .background(Circle().fill(GameSetupPalette.control))
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(PCPressButtonStyle())
                                .accessibilityLabel(L10n.t("Edit \(player.name)", "编辑 \(player.name)", lang: lang))

                                Button {
                                    store.removePlayer(player)
                                } label: {
                                    Image(systemName: "trash.fill")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(PCColor.errorInk)
                                        .frame(width: 44, height: 44)
                                        .background(Circle().fill(PCColor.errorInk.opacity(0.12)))
                                }
                                .buttonStyle(PCPressButtonStyle())
                                .accessibilityLabel(L10n.t("Remove \(player.name)", "移除 \(player.name)", lang: lang))
                                .disabled(store.players.count <= 2)
                                .opacity(store.players.count <= 2 ? 0.35 : 1.0)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(GameSetupPalette.panel, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        }
                    }

                    Button {
                        confirmReset = true
                    } label: {
                        HStack {
                            Image(systemName: "arrow.counterclockwise")
                            Text(L10n.t("Reset to Sample Squad", "恢复默认示例玩家", lang: lang))
                        }
                        .font(PCFont.body(14))
                        .foregroundStyle(GameSetupPalette.secondaryText)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 18)
                .frame(maxWidth: 660)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack(spacing: 10) {
                Text(L10n.t("Players", "玩家列表", lang: lang))
                    .font(PCFont.display(26))
                    .foregroundStyle(GameSetupPalette.text)
                    .accessibilityAddTraits(.isHeader)
                Text("\(store.players.count)/\(GameType.maxPlayers)")
                    .font(PCFont.caption(14))
                    .monospacedDigit()
                    .foregroundStyle(GameSetupPalette.secondaryText)
                Spacer(minLength: 0)
                Button(L10n.t("Done", "完成", lang: lang)) { dismiss() }
                    .font(PCFont.heading(16))
                    .foregroundStyle(GameSetupPalette.text)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 4)
            .frame(maxWidth: 660)
            .frame(maxWidth: .infinity)
            .background(GameSetupPalette.canvas)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button {
                isEditingName = false
                store.addRandomPlayer()
            } label: {
                Label(L10n.t("Add Random Player", "随机加人", lang: lang), systemImage: "dice.fill")
            }
            .buttonStyle(GameSetupActionStyle())
            .disabled(isFull)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(GameSetupPalette.canvas)
        }
        .sheet(item: $editingPlayer) { player in
            PlayerAvatarEditorSheet(player: player, lang: lang) { updated in
                store.updatePlayer(updated)
            }
        }
        .confirmationDialog(L10n.t("Replace the current players with sample names?", "用示例玩家替换当前列表？", lang: lang), isPresented: $confirmReset, titleVisibility: .visible) {
            Button(L10n.t("Reset Players", "重置玩家", lang: lang), role: .destructive) {
                store.resetDefaultPlayers()
            }
            Button(L10n.t("Cancel", "取消", lang: lang), role: .cancel) {}
        }
    }

    private func submitNewPlayer() {
        guard canAddPlayer else { return }
        store.addPlayer(name: newPlayerName)
        newPlayerName = ""
        isEditingName = false
    }
}

struct PlayerAvatarEditorSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @State var player: Player
    let lang: AppLanguage
    var roomNames: [String]? = nil
    let onSave: (Player) -> Void
    @Environment(\.dismiss) private var dismiss
    private var nameLimit: Int { roomNames == nil ? AppStore.maxPlayerNameLength : 18 }
    private var canSave: Bool {
        guard let roomNames else { return store.canUsePlayerName(player.name, excluding: player.id) }
        let name = player.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return !name.isEmpty && name.count <= nameLimit &&
            !roomNames.contains { $0.caseInsensitiveCompare(name) == .orderedSame }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    PlayerAvatarView(avatar: player.avatar, size: 100)
                        .padding(.top, 12)

                    TextField(L10n.t("Player Name", "玩家名称", lang: lang), text: $player.name)
                        .font(PCFont.heading(20))
                        .multilineTextAlignment(.center)
                        .padding(.vertical, 12)
                        .padding(.horizontal, 16)
                        .background(RoundedRectangle(cornerRadius: 16).fill(GameSetupPalette.panel))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(GameSetupPalette.divider, lineWidth: 1))

                    if !canSave {
                        PlayerNameFeedback(name: player.name, lang: lang, limit: nameLimit)
                    }

                    avatarPicker
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .gameActionFooter {
                Button(L10n.t("Save Player", "保存玩家", lang: lang)) {
                    SoundHapticsManager.shared.success()
                    onSave(player)
                    dismiss()
                }
                .buttonStyle(GameSetupActionStyle())
                .disabled(!canSave)
            }
            .background(GameSetupPalette.canvas.ignoresSafeArea())
            .toolbarBackground(GameSetupPalette.canvas, for: .navigationBar)
            .navigationTitle(L10n.t("Edit Player", "编辑玩家", lang: lang))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.t("Cancel", "取消", lang: lang)) { dismiss() }
                        .foregroundStyle(GameSetupPalette.text)
                }
            }
        }
        .presentationDetents([.large])
    }

    private var avatarPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.t("Character", "角色", lang: lang))
                .font(PCFont.title(15))
                .foregroundStyle(GameSetupPalette.secondaryText)
                .accessibilityAddTraits(.isHeader)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 124 : 74), spacing: 10)], spacing: 10) {
                ForEach(PlayerAvatar.allCases) { avatar in
                    let selected = player.avatar == avatar
                    let shape = RoundedRectangle(cornerRadius: 16)

                    Button {
                        SoundHapticsManager.shared.tap()
                        player.avatar = avatar
                    } label: {
                        VStack(spacing: 7) {
                            CharacterArt(avatar.assetName)
                                .aspectRatio(1, contentMode: .fit)
                                .clipShape(RoundedRectangle(cornerRadius: 11))
                                .overlay(alignment: .topTrailing) {
                                    if selected {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundStyle(HomePalette.playIcon)
                                            .frame(width: 20, height: 20)
                                            .background(HomePalette.play, in: Circle())
                                            .padding(3)
                                            .accessibilityHidden(true)
                                    }
                                }

                            Text(avatar.localizedName(lang))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(GameSetupPalette.text)
                                .lineLimit(2, reservesSpace: !lang.usesChineseArtwork)
                                .multilineTextAlignment(.center)
                        }
                        .padding(5)
                        .frame(maxWidth: .infinity)
                        .background(GameSetupPalette.panel, in: shape)
                        .overlay {
                            shape.strokeBorder(selected ? HomePalette.play : GameSetupPalette.divider, lineWidth: selected ? 2 : 1)
                        }
                    }
                    .buttonStyle(PCPressButtonStyle())
                    .accessibilityIdentifier("player-avatar-\(avatar.rawValue)")
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }
}

private struct PlayerNameFeedback: View {
    let name: String
    let lang: AppLanguage
    var limit: Int = AppStore.maxPlayerNameLength

    var body: some View {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let message = if trimmed.isEmpty {
            L10n.t("Enter a name for this player.", "请填写玩家昵称。", lang: lang)
        } else if trimmed.count > limit {
            L10n.t("Use \(limit) characters or fewer.", "昵称最多 \(limit) 个字符。", lang: lang)
        } else {
            L10n.t("That name is already in use.", "这个昵称已被使用。", lang: lang)
        }
        Text(message)
            .font(PCFont.caption())
            .foregroundStyle(PCColor.errorInk)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
