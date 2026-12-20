"""Run from macOS with python3 Tests/LAN/run.py. Requires Xcode and Node.

Builds a temporary copy of the Swift rules, HTTP handlers and clients. Replaces
iOS artwork, sound and Bonjour transport only in the copy. Web checks execute
the scripts served by both engines against a small DOM stub.
"""
from pathlib import Path
import sys

LAN_ONLY = "--lan" in sys.argv
from Offline import offline
from subprocess import run
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "game"


def source(name):
    return (GAME / (name + ".swift")).read_text().replace("import UIKit", "").replace("import SwiftUI", "")


def omit(text, start, end, replacement=""):
    first = text.index(start)
    last = text.index(end, first)
    return text[:first] + replacement + text[last:]


def engine(name):
    text = source("Games/" + name)
    text = omit(text, "    private var server:", "    private var tokenTo")
    text = omit(text, "    private func launchServer()", "    func updateHostProfile",
                "    private func publishBonjourMetadata() {}\n    private func launchServer() {}\n")
    if name == "OneNightWerewolfEngine":
        text = omit(text, "    private func preloadRoleArtCache()", "    // MARK: - Embedded",
                    "    private func preloadRoleArtCache() {}\n")
    for method in ("route", "fetchStateOnce", "handleTimerExpired"):
        text = text.replace("private func " + method + "(", "func " + method + "(")
    return text.replace("let cfg = URLSessionConfiguration.ephemeral",
                        "let cfg = URLSessionConfiguration.ephemeral\n        cfg.protocolClasses = [FakeHTTP.self]")


def gold_engine():
    text = source("Games/GoldRushEngine")
    text = text.replace("private var server: LANPartyServer?", "")
    text = omit(text, "        server?.stop()", "        serverRunning = false")
    text = omit(text, "    func ensureServerHealthy()", "    func updateLanguage")
    text = omit(text, "    private func launchServer()", "    private func route(",
                "    private func launchServer() {}\n    private func startHeartbeat() {}\n"
                "    private func publishBonjourMetadata() {}\n    private func preloadAvatarCache() {}\n")
    text = omit(text, "        let gen = UIImpactFeedbackGenerator", "        Task {")
    for method in ("route", "advance", "fetchStateOnce"):
        text = text.replace("private func " + method + "(", "func " + method + "(")
    return text.replace("URLSession.shared.data", "goldSession.data") + """
private let goldSession: URLSession = {
    let cfg = URLSessionConfiguration.ephemeral
    cfg.protocolClasses = [FakeHTTP.self]
    return URLSession(configuration: cfg)
}()
"""


def sources():
    if LAN_ONLY:
        limit = next(line for line in source("Games/GoldRushEngine").splitlines() if "static let maxPlayers:" in line)
        yield "enum GoldRushEngine { " + limit + " }"
    models = omit(source("Core/Models"), "    var colorScheme: ColorScheme", "    func localizedTitle(_ lang: AppLanguage)")
    models = omit(models, "    var cardFill: Color", "    var howToPlay:")
    yield omit(models, "    var cardColor: Color", "    init(from decoder:")
    yield omit(source("Data/ExpansionQuestionBank"), "    var fill: Color", "    var isGroupRound:")
    bank = source("Data/QuestionBank").split("extension GamePack")[0]
    yield bank
    yield from offline(source)
    yield (HERE / "SoloChecks.swift").read_text()
    yield (HERE / "QuestionChecks.swift").read_text()
    yield source("Core/Localization")
    yield source("Games/UniversalPartyRounds")
    server = source("Core/LANPartyServer")
    prefix = server[server.index("struct LANLeaveRequestDTO"):server.index("final class LANPartyServer:")]
    yield prefix.replace("URL.cachesDirectory", 'URL(fileURLWithPath: FileManager.default.currentDirectoryPath)')
    transport = server[server.index("final class LANPartyServer:"):server.index("// MARK: - Native iOS Bonjour")]
    transport = transport.replace("UIApplication.shared.isIdleTimerDisabled = true", "")
    transport = transport.replace("UIApplication.shared.isIdleTimerDisabled = false", "")
    transport = transport.replace("self.publishBonjour(port: actualPort, metadata: initialMetadata)", "")
    yield transport.replace("let params = NWParameters.tcp",
                            "let params = NWParameters.tcp\n            params.requiredInterfaceType = .loopback")
    yield (HERE / "Loopback.swift").read_text()
    yield engine("UniversalLANEngine")
    yield engine("OneNightWerewolfEngine")
    if not LAN_ONLY:
        # Run the real quota code without SwiftUI, StoreKit or the user's defaults.
        store = source("Core/AppStore")
        fields = store[store.index("    private let lanHostUsageDayKey"):store.index("    static let defaultPlayers")]
        quota = store[store.index("    var freeLANMatchesRemainingToday"):store.index("    var totalProPacksCount")]
        restore = store[store.index("        let today = Self.currentLocalDayStamp()"):store.index("        SoundHapticsManager.shared.soundEnabled = settings.soundEnabled", store.index("        let today = Self.currentLocalDayStamp()"))]
        yield ("""@MainActor final class TestHostStore {
            var isProUnlocked = false
            let defaults = UserDefaults(suiteName: UUID().uuidString)!
        """ + fields + "func reload() {\n" + restore + "}\n" + quota + """
            func simulateNewDay() { lanHostUsageDay = "yesterday" }
        }""").replace("@Published ", "").replace("UserDefaults.standard", "defaults")
        yield gold_engine()
        yield source("Games/GoldRushClassicCourse")
        yield (HERE / "GoldChecks.swift").read_text()
    yield (HERE / "Checks.swift").read_text()


def check():
    with TemporaryDirectory(prefix="tablepop-lan-") as directory:
        work = Path(directory)
        (work / "states").mkdir()
        (work / "Checks.swift").write_text("\n".join(sources()))
        run(["xcrun", "swiftc", "-parse-as-library", "-D", "DEBUG", *(["-D", "LAN_ONLY"] if LAN_ONLY else []), "-module-cache-path",
             "modules", "Checks.swift", "-o", "checks"], cwd=work, check=True)
        if not LAN_ONLY:
            (work / "GoldMinerClassic.html").write_text((GAME / "Games/GoldMinerClassic.html").read_text())
        for table in ("ui_translations.json", "ui_templates.json", "content_translations.json"):
            (work / table).write_bytes((GAME / "Data" / table).read_bytes())
        run(["./checks"], cwd=work, check=True)
        if not LAN_ONLY:
            run(["node", str(HERE / "GoldWebChecks.js")], cwd=work, check=True)
        for variant in ("night", "universal"):
            html = (work / (variant + ".html")).read_text()
            js = html.split("<script>")[1].rsplit("\npoll();", 1)[0]
            script = (HERE / "WebChecks.js").read_text().replace("// ROOM_SCRIPT", js)
            run(["node", "-", variant], input=script, text=True, cwd=work, check=True)
    if not LAN_ONLY:
        run(["python3", str(HERE / "AppConsistencyChecks.py")], check=True)


if __name__ == "__main__":
    check()
