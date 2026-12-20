"""Cross-entry consistency checks across Home, Onboarding, Settings, Library, Paywall & LAN."""
import json
import os
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2] / "game"
ASSETS = ROOT / "Assets.xcassets"


def read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def main() -> None:
    night = read("Games/OneNightLANGameView.swift")
    assert "role.assetName" not in night
    assert night.count("OneNightRoleBadge(roleID: role.id, size: 24)") == 2
    identity = read("Games/UniversalLANRoomView.swift").split("struct LANPlayIdentity: View")[1].split("private struct LANMemoryStudy")[0]
    assert "PlayerAvatarView(" not in identity and "GamePlayerAvatarHero(" not in identity
    secret = read("Games/ImposterGameView.swift").split("struct ImposterRoleCard: View")[1].split("\n}")[0]
    assert ".detective" not in secret and "GamePlayerAvatarHero(" not in secret

    for name in ("ui_translations", "ui_templates", "content_translations"):
        table = json.loads(read(f"Data/{name}.json"))
        for source, translations in table.items():
            for lang in ("fr", "de", "ru", "es", "ja", "ko"):
                value = translations.get(lang, "")
                assert value.strip(), (name, source, lang)
                assert sorted(re.findall(r"{\d+}", source)) == sorted(re.findall(r"{\d+}", value)), (name, source, lang)

    imagesets = {
        d[:-len(".imageset")]
        for _, dirs, _ in os.walk(ASSETS)
        for d in dirs
        if d.endswith(".imageset")
    }

    # 1. GameType vs HomeView.catalogItems & GameFilter coverage
    models = read("Core/Models.swift")
    gt_block = re.search(r"enum GameType:.*?\{(.*?)\n\s*var id:", models, re.S)
    assert gt_block, "GameType enum not found"
    game_types = re.findall(r"case\s+(\w+)", gt_block.group(1))
    assert len(game_types) >= 21

    home = read("Views/HomeView.swift")
    cat_block = re.search(r"catalogItems:\s*\[HomeCatalogItem\]\s*=\s*\[(.*?)\]", home, re.S)
    assert cat_block, "HomeView.catalogItems not found"
    cat_games = re.findall(r"\.game\(\.(\w+)\)", cat_block.group(1))
    assert ".oneNightMafia" in cat_block.group(1), "One-Night Mafia missing from HomeView.catalogItems"
    assert set(cat_games) == set(game_types), f"Home catalog mismatch: missing={set(game_types)-set(cat_games)}, extra={set(cat_games)-set(game_types)}"
    assert len(cat_games) == len(set(cat_games)), "Duplicate games in HomeView.catalogItems"

    filter_block = re.search(r"func includes\(_ item: HomeCatalogItem\) -> Bool \{(.*?)\n        \}", home, re.S)
    assert filter_block, "HomeView.GameFilter.includes not found"
    covered_in_filters = set(re.findall(r"\.(\w+)", filter_block.group(1)))
    uncovered = [g for g in game_types if g not in covered_in_filters]
    assert not uncovered, f"Games unreachable from category filters: {uncovered}"

    # 2. Cover & Title assets for all 22 games (+ oneNightMafia)
    for g in game_types + ["oneNightMafia"]:
        for asset in (f"cover-{g}", f"title-zh-{g}", f"title-en-{g}"):
            assert asset in imagesets, f"Missing artwork asset {asset} for {g}"

    # 3. Every static Image("...") / Image(decorative: "...") exists in Assets.xcassets
    for sf in sorted(ROOT.rglob("*.swift")):
        txt = sf.read_text(encoding="utf-8")
        for m in re.finditer(r'Image\(\s*(?:decorative:\s*)?"([^"]+)"\s*\)', txt):
            asset = m.group(1)
            if "\\(" in asset:
                continue
            assert asset in imagesets, f"Missing static asset '{asset}' in {sf.relative_to(ROOT)}"

    # 4. GameArtwork fallback handles non-expansion cover-backed games
    shared = read("Views/SharedGameComponents.swift")
    artwork_block = re.search(r"struct GameArtwork: View \{(.*?)\n\}", shared, re.S)
    assert artwork_block and "game.coverAssetName" in artwork_block.group(1), \
        "GameArtwork missing fallback for cover-backed games"

    # 5. Onboarding game count is dynamic (no stale hardcoded 17 / 18)
    onboarding = read("Views/OnboardingView.swift")
    assert "totalGameCount" in onboarding, "OnboardingView should compute totalGameCount dynamically"
    assert not re.search(r"1[78]\s*(?:Party Games|款聚会游戏)", onboarding), "Stale game count in OnboardingView"

    # 6. AppStore pack counts stay synced with isPackVisible
    app_store = read("Core/AppStore.swift")
    assert "isPackVisible($0) && $0.isPremium" in app_store, "totalProPacksCount must filter by isPackVisible"
    assert "isPackVisible($0) && !$0.isPremium" in app_store, "totalFreePacksCount must filter by isPackVisible"

    # 7. RootTabView passes uniform initialDeviceMode to ExpansionGameView
    root_tab = read("Views/RootTabView.swift")
    assert "ExpansionGameView(mode: expansion, pack: pack, initialDeviceMode: mode)" in root_tab, \
        "RootTabView must pass uniform initialDeviceMode to ExpansionGameView"

    # 8. SettingsView reuses canonical OneNightRulesSheet & hides 18+ toggle & uses official email
    settings = read("Views/SettingsView.swift")
    assert "OneNightRulesSheet(lang: lang)" in settings, "SettingsView must reuse canonical OneNightRulesSheet"
    assert "OneNightRulesQuickSheet" not in settings, "Stale OneNightRulesQuickSheet should not exist"
    assert "allowSpicyContent" not in settings, "Hidden 18+ toggle should not appear in SettingsView"

    storekit = read("Core/StoreKitManager.swift")
    assert 'supportEmail = "carsonstudio.apps@gmail.com"' in storekit, "Official support email mismatch"
    for sf in sorted(ROOT.rglob("*.swift")):
        txt = sf.read_text(encoding="utf-8")
        assert "support@" not in txt and "hello@" not in txt, f"Stale email reference in {sf.relative_to(ROOT)}"

    # 9. LAN picker uses localizedPlayerRange instead of misleading '+ players'
    lan_view = read("Games/UniversalLANRoomView.swift")
    assert 'game?.localizedPlayerRange(lang, deviceMode: .multiPhoneLAN)' in lan_view, \
        "LANGameFilter should use localizedPlayerRange"

    # 10. LibraryView Pro button reflects unlocked status
    library = read("Views/LibraryView.swift")
    assert 'store.isProUnlocked ? "checkmark.seal.fill" : "crown.fill"' in library, \
        "LibraryView toolbar button should reflect Pro unlocked state"

    # 11. PrivacyInfo.xcprivacy declares all Required-Reason APIs used by the app
    privacy = read("PrivacyInfo.xcprivacy")
    assert "NSPrivacyAccessedAPICategoryUserDefaults" in privacy and "CA92.1" in privacy, \
        "PrivacyInfo missing UserDefaults CA92.1"
    assert "NSPrivacyAccessedAPICategorySystemBootTime" in privacy and "35F9.1" in privacy, \
        "PrivacyInfo missing SystemBootTime 35F9.1 (required for ProcessInfo.systemUptime)"

    print(f"PASS App global consistency · {len(game_types) + 1} games, filters, assets, rules, counts, LAN, Privacy & Pro parity")


if __name__ == "__main__":
    main()
