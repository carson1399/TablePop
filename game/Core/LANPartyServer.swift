import Foundation
import Network
import UIKit

struct LANLeaveRequestDTO: Encodable, Decodable {
    let token: String
}

protocol LANProfileSeat {
    var id: String { get }
    var name: String { get set }
    var avatar: PlayerAvatar { get set }
    var lastSeen: TimeInterval { get set }
}

enum LANProfiles {
    static let nicknamesZH = ["机智狐狸", "派对达人", "卧底克星", "夜猫侦探", "气氛组长", "脑洞玩家", "笑点担当", "桌游锦鲤", "快乐小熊", "推理王", "灵感画家", "幸运星"]
    static let nicknamesEN = ["PartyFox", "WildCard", "BluffAce", "NightOwl", "CluePro", "VibeMaker", "PlotTwist", "LuckyDice", "SharpMind", "StarGuest", "SketchBee", "LuckyStar"]

    static func availableName(_ name: String, among names: [String]) -> String {
        var candidate = name
        var suffix = 2
        while names.contains(where: { $0.caseInsensitiveCompare(candidate) == .orderedSame }) {
            let tail = " \(suffix)"
            candidate = String(name.prefix(18 - tail.count)) + tail
            suffix += 1
        }
        return candidate
    }

    static func edit<Seat: LANProfileSeat>(_ body: Data, inLobby: Bool, tokens: [String: String],
                                           players: inout [Seat], lang: AppLanguage) -> LANPartyServer.HTTPResponse {
        guard inLobby else {
            return .badRequest(L10n.t("Edit your player in the lobby.", "请回到大厅后再编辑玩家。", lang: lang))
        }
        guard let dto = try? JSONDecoder().decode(JoinRequestDTO.self, from: body),
              let token = dto.token, let id = tokens[token], let avatar = dto.avatar,
              let index = players.firstIndex(where: { $0.id == id }) else {
            return .badRequest(L10n.t("Please rejoin the room.", "请重新加入房间。", lang: lang))
        }
        let name = dto.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...18).contains(name.count) else {
            return .badRequest(L10n.t("Use 1–18 characters.", "昵称请使用 1–18 个字符。", lang: lang))
        }
        guard !players.contains(where: { $0.id != id && $0.name.caseInsensitiveCompare(name) == .orderedSame }) else {
            return .badRequest(L10n.t("That name is already in use.", "这个昵称已被使用。", lang: lang))
        }
        players[index].name = name
        players[index].avatar = avatar
        players[index].lastSeen = Date().timeIntervalSince1970
        return .json(JoinResponseDTO(token: token, playerId: id, name: name))
    }
}

// Restore only the last seat, scoped to the same room, server and game engine.
struct LANSeat: Codable {
    let address: String
    let roomCode: String
    let oneNight: Bool
    let token: String
    let savedAt: Date

    private static var file: URL { URL.cachesDirectory.appendingPathComponent("tablepop-last-seat.json") }
    @MainActor private static var last: LANSeat? = {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(LANSeat.self, from: data)
    }()

    @MainActor static func resume(address: String, code: String?, oneNight: Bool) -> String? {
        guard let seat = last else { return nil }
        guard Date().timeIntervalSince(seat.savedAt) < 4 * 3600 else {
            forget(token: seat.token)
            return nil
        }
        guard seat.address == address, seat.roomCode == code, seat.oneNight == oneNight else { return nil }
        return seat.token
    }

    @MainActor func save() {
        Self.last = self
        try? JSONEncoder().encode(self).write(to: Self.file, options: [.atomic, .completeFileProtection])
    }

    @MainActor static func forget(token: String) {
        guard last?.token == token else { return }
        last = nil
        try? FileManager.default.removeItem(at: file)
    }
}

enum LANWebConnection {
    private static let profileCatalog: String = {
        let options = PlayerAvatar.allCases.map { [$0.rawValue, $0.localizedName(.english), $0.localizedName(.chinese)] }
        let catalog = ["avatars": options, "names": [LANProfiles.nicknamesEN, LANProfiles.nicknamesZH]]
        return String(decoding: try! JSONEncoder().encode(catalog), as: UTF8.self)
    }()

    static let profileStyle = """
    :root { --bg:#000; --card:#18181c; --sub:#ffffffad; --stroke:#ffffff1a; }
    body { background:var(--bg); }
    .wrap { max-width:600px; }
    .in-play .brand { display:none; }
    .in-play .sub { display:flex; align-items:center; text-align:left; gap:10px; font-size:15px; }
    .in-play .sub b { color:white; font-size:16px; flex:1; white-space:nowrap; overflow:hidden; text-overflow:ellipsis; }
    .in-play .sub span { max-width:50%; text-align:right; font-size:14px; }
    .in-play.voting .sub { display:none; }
    .card { background:var(--card); border:0; box-shadow:none; border-radius:24px; padding:18px; }
    .list-row { border-radius:0; background:transparent; border-bottom:1px solid var(--stroke); margin:0; padding:10px 0; }
    .list-row:last-child { border:0; }
    .btn,.btn-ghost { min-height:54px; border-radius:99px; font-size:17px; box-shadow:none; }
    .btn-ghost { color:white; border:1px solid var(--stroke); background:#ffffff12; }
    .profile-pic { object-fit:contain; vertical-align:middle; border-radius:24%; flex-shrink:0; }
    .profile-open,.profile-edit { font:inherit; color:var(--gold1); background:none; border:0; cursor:pointer; }
    .profile-open { display:flex; flex-direction:column; align-items:center; gap:12px; width:100%; padding:16px 0 22px; }
    .profile-open strong { font-size:24px; color:white; overflow-wrap:anywhere; max-width:100%; }
    .profile-edit { font-size:14px; font-weight:700; min-height:44px; padding:0 8px; white-space:nowrap; }
    .profile-label { display:flex; gap:8px; align-items:center; min-width:0; overflow-wrap:anywhere; }
    .profile-open span { padding:7px 14px; border-radius:20px; font-size:14px; font-weight:700; background:#ffd35e19; }
    #profileEditor { color:white; background:var(--card); width:min(94vw,410px); max-width:94vw; max-height:92vh;
      max-height:92dvh; border:1px solid var(--stroke); border-radius:24px; padding:16px; text-align:center; overflow:auto; }
    #profileEditor::backdrop { background:rgba(5,6,18,0.76); }
    #profileEditor .profile-grid { display:grid; grid-template-columns:repeat(4,minmax(0,1fr)); gap:8px; }
    #profileEditor .profile-option { background:#ffffff0a; border:2px solid transparent; padding:5px 2px;
      color:white; font:inherit; font-size:11px; border-radius:15px; display:flex; flex-direction:column;
      align-items:center; gap:3px; cursor:pointer; overflow-wrap:anywhere; }
    #profileEditor .profile-option img { width:100%; height:auto; max-width:62px; }
    #profileEditor .profile-option[aria-pressed=true] { border-color:var(--gold1); background:#ffd35e22; color:var(--gold1); }
    #profileEditor .profile-actions { display:grid; grid-template-columns:1fr 2fr; gap:10px; position:sticky;
      bottom:-16px; background:var(--card); padding:8px 0 12px; margin:0 0 -12px; }
    #profileEditor .profile-actions button { margin:0; padding:13px 6px; }
    .profile-error { color:#ff96a7; margin:8px 0; font-size:14px; }
    .profile-error:empty { display:none; }
    """

    static let markup = """
    <dialog id="profileEditor" aria-labelledby="profileHeading"></dialog>
    <div id="connectionNotice" class="card" role="status" hidden></div>
    """

    static let script = """
    const catalog = \(profileCatalog);
    const profileKey = 'tablepop_player_v1';
    let profile = null;
    let customNickname = false;
    let editingPlayer = null;
    let pendingProfile = false;
    let joining = false;
    function currentProfile() {
      if (profile) return profile;
      let saved;
      try { saved = JSON.parse(localStorage.getItem(profileKey)); } catch {}
      const choose = list => list[Math.floor(Math.random() * list.length)];
      const names = catalog.names[state.lang === 'zh' ? 1 : 0];
      const available = names.filter(n => !state.players.some(p => p.name === n));
      const free = catalog.avatars.filter(a => !state.players.some(p => p.avatar === a[0]));
      const avatar = catalog.avatars.find(a => a[0] === saved?.avatar) || choose(free.length ? free : catalog.avatars);
      const previous = saved?.name || localStorage.getItem(NAME_KEY);
      customNickname = saved?.customNickname === true;
      const other = catalog.names[state.lang === 'zh' ? 0 : 1];
      const index = customNickname ? -1 : other.indexOf(previous);
      const name = names[index] || previous || choose(available.length ? available : names);
      profile = {name, avatar: avatar[0]};
      return profile;
    }
    function rememberProfile(player) {
      profile = {name: player.name, avatar: player.avatar};
      try { localStorage.setItem(profileKey, JSON.stringify({...profile, customNickname})); } catch {}
    }
    function portrait(avatar, size = 34) {
      const id = encodeURIComponent(avatar || 'king');
      return `<img class="profile-pic" src="/player-avatar.png?id=${id}" alt="" width="${size}" height="${size}">`;
    }
    function joinCard() {
      const player = currentProfile();
      return `<section class="card" style="text-align:center">
        <button class="profile-open" onclick="editPlayer()">
          ${portrait(player.avatar,110)}<strong>${esc(player.name)}</strong>
          <span>✎ ${t('Edit player','编辑玩家')}</span>
        </button>
        <button class="btn" id="joinButton" onclick="joinRoom()">${t('Join Room','加入房间')}</button>
        <div class="profile-error" role="alert" id="joinErr"></div>
      </section>`;
    }
    function playerRow(p) {
      const mine = p.id === state.playerId;
      return `<div class="list-row"><strong class="profile-label">${portrait(p.avatar)}<span>${esc(p.name)}${mine ? t(' (You)','（我）') : ''}</span></strong>
        ${mine ? `<button class="profile-edit" onclick="editPlayer()">✎ ${t('Edit','编辑')}</button>`
               : `<span class="badge" ${!p.isHost && p.isOnline ? 'hidden' : ''}>${p.isHost ? t('Host','房主') : p.isOnline ? '' : t('Offline','已离线')}</span>`}
        </div>`;
    }
    function editPlayer() {
      if (state.phase !== 'lobby' || pendingProfile || joining) return;
      const player = state.players.find(p => p.id === state.playerId) || currentProfile();
      editingPlayer = {id: state.playerId, name: player.name, avatar: player.avatar};
      const dialog = document.getElementById('profileEditor');
      dialog.innerHTML = `<div id="profileHeading" class="title">${t('Edit Player','编辑玩家')}</div>
        <div id="profilePreview">${portrait(player.avatar,82)}</div>
        <input id="profileName" type="text" autocomplete="nickname" maxlength="18" aria-label="${t('Nickname','昵称')}" value="${esc(player.name)}">
        <div class="profile-grid">${catalog.avatars.map(([id,en,zh]) =>
          `<button class="profile-option" data-avatar="${id}" aria-pressed="${id===player.avatar}" onclick="chooseAvatar(this)">${portrait(id,60)}${esc(t(en,zh))}</button>`).join('')}</div>
        <div class="profile-error" role="alert" id="profileErr"></div>
        <div class="profile-actions">
          <button class="btn-ghost" onclick="closeEditor()">${t('Cancel','取消')}</button>
          <button class="btn" id="saveProfile" onclick="savePlayer()">${t('Save Player','保存玩家')}</button>
        </div>`;
      dialog.oncancel = event => { event.preventDefault(); if (!pendingProfile) closeEditor(); };
      dialog.showModal();
      dialog.querySelector('[aria-pressed=true]').focus({preventScroll:true});
      dialog.scrollTop = 0;
    }
    function closeEditor() {
      editingPlayer = null;
      document.getElementById('profileEditor').close();
    }
    function chooseAvatar(button) {
      editingPlayer.avatar = button.dataset.avatar;
      document.getElementById('profilePreview').innerHTML = portrait(editingPlayer.avatar,82);
      document.querySelectorAll('#profileEditor .profile-option').forEach(b => b.setAttribute('aria-pressed', String(b === button)));
    }
    async function savePlayer() {
      if (pendingProfile || !editingPlayer || state.phase !== 'lobby') return;
      const name = document.getElementById('profileName').value.trim();
      const error = document.getElementById('profileErr');
      if (!name) { error.textContent = t('Enter a nickname.', '请填写昵称。'); return; }
      const player = {name, avatar:editingPlayer.avatar};
      const dialog = document.getElementById('profileEditor');
      pendingProfile = true;
      dialog.querySelectorAll('button,input').forEach(b => b.disabled = true);
      try {
        if (editingPlayer.id) {
          await api('/api/profile', {...player,token,clientType:'web'});
          const me = state.players.find(p => p.id === state.playerId);
          if (me) Object.assign(me,player);
        }
        if (name !== editingPlayer.name) customNickname = true;
        rememberProfile(player);
        closeEditor();
        render(true);
      } catch (e) {
        error.textContent = e.message;
        error.scrollIntoView({block:'nearest'});
      } finally {
        dialog.querySelectorAll('button,input').forEach(b => b.disabled = false);
        pendingProfile = false;
      }
    }
    async function joinRoom() {
      if (joining) return;
      joining = true;
      const button = document.getElementById('joinButton');
      button.disabled = true;
      try {
        const player = currentProfile();
        const res = await api('/api/join', {...player, token: token || null, clientType:'web'});
        token = res.token;
        localStorage.setItem(TOKEN_KEY, token);
        rememberProfile({name:res.name,avatar:player.avatar});
        lastRenderSig = '';
        await poll();
      } catch (e) {
        const error = document.getElementById('joinErr');
        if (error) error.textContent = e.message;
      } finally {
        joining = false;
        button.disabled = false;
      }
    }

    let failedRoomChecks = 0;
    function reportRoomConnection(connected) {
      failedRoomChecks = connected ? 0 : failedRoomChecks + 1;
      const notice = document.getElementById('connectionNotice');
      const showNotice = failedRoomChecks >= 2;
      if (notice.hidden === !showNotice) return;
      notice.textContent = showNotice ? t(
        'Reconnecting… Keep this page open. If the room has closed, ask the host for a new invite.',
        '正在重连… 请保持网页打开。如果房间已关闭，请向房主索取新邀请。'
      ) : '';
      notice.hidden = !showNotice;
      document.getElementById('app').inert = showNotice;
    }

    async function api(path, body) {
      const controller = new AbortController();
      const deadline = setTimeout(() => controller.abort(), 6000);
      try {
        const res = await fetch(path, {
          method: 'POST', headers: {'Content-Type':'application/json'},
          body: JSON.stringify(body), signal: controller.signal
        });
        const json = await res.json();
        if (!res.ok) throw new Error(json.error || 'Request failed');
        return json;
      } catch (error) {
        if (!controller.signal.aborted) throw error;
        throw new Error(t('Request timed out. Checking the room…', '请求超时，正在重新获取房间状态…'));
      } finally {
        clearTimeout(deadline);
      }
    }

    async function fetchRoomState(path) {
      const controller = new AbortController();
      const deadline = setTimeout(() => controller.abort(), 3000);
      try {
        const res = await fetch(path, { signal: controller.signal, cache: 'no-store' });
        if (!res.ok) return null;
        return await res.json();
      } catch (error) {
        return null;
      } finally {
        clearTimeout(deadline);
      }
    }
    """
}

/// Reusable zero-login, zero-cloud local HTTP server (Network.framework) + decoupled Bonjour advertiser (NetService).
/// Decoupling Bonjour from the TCP NWListener guarantees the HTTP server on port 8088 stays rock-solid
/// even on networks with restrictive mDNS policies, while iPhones on Wi-Fi / Hotspot still auto-discover rooms in <1s.
final class LANPartyServer: NSObject, NetServiceDelegate {
    static let bonjourServiceType = "_partyclub._tcp"
    static let netServiceType = "_partyclub._tcp."

    struct HTTPRequest {
        let method: String
        let path: String
        let query: [String: String]
        let body: Data
    }

    struct HTTPResponse {
        let status: Int
        let statusText: String
        let contentType: String
        let body: Data
        var cachePolicy = "no-store, no-cache, must-revalidate"

        static func html(_ text: String) -> HTTPResponse {
            HTTPResponse(status: 200, statusText: "OK", contentType: "text/html; charset=utf-8", body: Data(text.utf8))
        }

        static func json<T: Encodable>(_ value: T, status: Int = 200) -> HTTPResponse {
            let data = (try? JSONEncoder().encode(value)) ?? Data("{}".utf8)
            return HTTPResponse(status: status, statusText: status == 200 ? "OK" : "Bad Request", contentType: "application/json; charset=utf-8", body: data)
        }

        static func png(_ data: Data) -> HTTPResponse {
            HTTPResponse(status: 200, statusText: "OK", contentType: "image/png", body: data)
        }

        static func notFound() -> HTTPResponse {
            HTTPResponse(status: 404, statusText: "Not Found", contentType: "text/plain; charset=utf-8", body: Data("Not Found".utf8))
        }

        static func badRequest(_ message: String) -> HTTPResponse {
            let payload = (try? JSONEncoder().encode(["error": message])) ?? Data("{\"error\":\"Bad Request\"}".utf8)
            return HTTPResponse(status: 400, statusText: "Bad Request", contentType: "application/json; charset=utf-8", body: payload)
        }
    }

    typealias RequestHandler = (HTTPRequest, @escaping (HTTPResponse) -> Void) -> Void

    private var listener: NWListener?
    private var bonjourService: NetService?
    private let queue = DispatchQueue(label: "com.partyclub.lan.server", qos: .userInitiated)
    private let handler: RequestHandler

    private(set) var port: UInt16 = 0
    private(set) var isRunning = false
    private var serviceName: String = "PartyClub"

    init(handler: @escaping RequestHandler) {
        self.handler = handler
        super.init()
    }

    func start(
        preferredPort: UInt16 = 8088,
        bonjourName: String = "PartyClub",
        initialMetadata: [String: String] = [:],
        onStateChange: @escaping (Result<UInt16, Error>) -> Void
    ) {
        stop()
        self.serviceName = bonjourName

        do {
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            let nwPort = NWEndpoint.Port(rawValue: preferredPort) ?? .any
            let listener = try NWListener(using: params, on: nwPort)

            listener.stateUpdateHandler = { [weak self] state in
                guard let self else { return }
                switch state {
                case .ready:
                    let actualPort = listener.port?.rawValue ?? preferredPort
                    self.port = actualPort
                    self.isRunning = true
                    DispatchQueue.main.async {
                        UIApplication.shared.isIdleTimerDisabled = true
                        self.publishBonjour(port: actualPort, metadata: initialMetadata)
                        onStateChange(.success(actualPort))
                    }
                case .failed(let error):
                    self.isRunning = false
                    if preferredPort != 0 {
                        self.start(preferredPort: 0, bonjourName: bonjourName, initialMetadata: initialMetadata, onStateChange: onStateChange)
                    } else {
                        DispatchQueue.main.async { onStateChange(.failure(error)) }
                    }
                default:
                    break
                }
            }

            listener.newConnectionHandler = { [weak self] connection in
                self?.handle(connection: connection)
            }

            self.listener = listener
            listener.start(queue: queue)
        } catch {
            if preferredPort != 0 {
                start(preferredPort: 0, bonjourName: bonjourName, initialMetadata: initialMetadata, onStateChange: onStateChange)
            } else {
                DispatchQueue.main.async { onStateChange(.failure(error)) }
            }
        }
    }

    private func publishBonjour(port: UInt16, metadata: [String: String]) {
        bonjourService?.stop()
        let service = NetService(domain: "local.", type: Self.netServiceType, name: serviceName, port: Int32(port))
        service.delegate = self
        var full = metadata
        let addr = Self.localIPv4Addresses()
        full["ip"] = addr.primary
        full["port"] = String(port)
        service.setTXTRecord(Self.makeTXTRecordData(full))
        service.publish()
        self.bonjourService = service
    }

    func updateBonjourMetadata(_ metadata: [String: String]) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isRunning, self.port > 0 else { return }
            var full = metadata
            let addr = Self.localIPv4Addresses()
            full["ip"] = addr.primary
            full["port"] = String(self.port)
            if let service = self.bonjourService {
                service.setTXTRecord(Self.makeTXTRecordData(full))
            } else {
                self.publishBonjour(port: self.port, metadata: full)
            }
        }
    }

    private static func makeTXTRecordData(_ dict: [String: String]) -> Data {
        var encoded: [String: Data] = [:]
        for (k, v) in dict {
            encoded[k] = Data(v.utf8)
        }
        return NetService.data(fromTXTRecord: encoded)
    }

    func stop() {
        listener?.cancel()
        listener = nil
        isRunning = false
        port = 0
        DispatchQueue.main.async { [weak self] in
            self?.bonjourService?.stop()
            self?.bonjourService = nil
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    deinit {
        listener?.cancel()
        bonjourService?.stop()
    }

    // MARK: - Local IP Detection (Wi-Fi en0 + Personal Hotspot bridge100/ap1)

    static func localIPv4Addresses() -> (primary: String, sourceLabel: String) {
        var wifiIP: String?
        var hotspotIP: String?
        var fallbackIP: String?

        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else {
            return ("127.0.0.1", "Localhost")
        }
        defer { freeifaddrs(ifaddr) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = ptr {
            let interface = current.pointee
            let flags = Int32(interface.ifa_flags)
            let isUp = (flags & (IFF_UP | IFF_RUNNING)) == (IFF_UP | IFF_RUNNING)
            let isLoopback = (flags & IFF_LOOPBACK) != 0

            if isUp && !isLoopback, let addr = interface.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) {
                var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST) == 0 {
                    let ip = String(cString: hostname)
                    let name = String(cString: interface.ifa_name)
                    if name == "en0" {
                        wifiIP = ip
                    } else if name.hasPrefix("bridge") || name.hasPrefix("ap") {
                        hotspotIP = ip
                    } else if !ip.hasPrefix("169.254.") && fallbackIP == nil {
                        fallbackIP = ip
                    }
                }
            }
            ptr = interface.ifa_next
        }

        if let wifiIP { return (wifiIP, "Wi-Fi") }
        if let hotspotIP { return (hotspotIP, "Hotspot") }
        if let fallbackIP { return (fallbackIP, "LAN") }
        return ("127.0.0.1", "Localhost")
    }

    // MARK: - HTTP/1.1 Connection Handling

    private func handle(connection: NWConnection) {
        connection.start(queue: queue)
        receiveBuffer(on: connection, accumulated: Data())
    }

    private func receiveBuffer(on connection: NWConnection, accumulated: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] data, _, isComplete, error in
            guard let self else {
                connection.cancel()
                return
            }
            if error != nil {
                connection.cancel()
                return
            }

            var buffer = accumulated
            if let data { buffer.append(data) }

            let headerSep = Data("\r\n\r\n".utf8)
            if let range = buffer.range(of: headerSep) {
                let headerData = buffer.subdata(in: 0..<range.lowerBound)
                let bodyStart = range.upperBound
                let headerString = String(data: headerData, encoding: .utf8) ?? ""
                let contentLength = self.parseContentLength(from: headerString)

                if buffer.count - bodyStart >= contentLength {
                    let bodyData = buffer.subdata(in: bodyStart..<(bodyStart + contentLength))
                    let request = self.parseRequest(header: headerString, body: bodyData)
                    self.handler(request) { response in
                        self.send(response: response, on: connection)
                    }
                    return
                }
            }

            if isComplete || buffer.count > 262_144 {
                connection.cancel()
            } else {
                self.receiveBuffer(on: connection, accumulated: buffer)
            }
        }
    }

    private func parseContentLength(from header: String) -> Int {
        for line in header.components(separatedBy: "\r\n") {
            let lower = line.lowercased()
            if lower.hasPrefix("content-length:") {
                let value = line.dropFirst("content-length:".count).trimmingCharacters(in: .whitespaces)
                return Int(value) ?? 0
            }
        }
        return 0
    }

    private func parseRequest(header: String, body: Data) -> HTTPRequest {
        let lines = header.components(separatedBy: "\r\n")
        let requestLine = lines.first ?? "GET / HTTP/1.1"
        let parts = requestLine.split(separator: " ")
        let method = parts.count > 0 ? String(parts[0]) : "GET"
        let rawTarget = parts.count > 1 ? String(parts[1]) : "/"

        var path = rawTarget
        var query: [String: String] = [:]
        if let qIdx = rawTarget.firstIndex(of: "?") {
            path = String(rawTarget[..<qIdx])
            let queryStr = String(rawTarget[rawTarget.index(after: qIdx)...])
            for pair in queryStr.split(separator: "&") {
                let kv = pair.split(separator: "=", maxSplits: 1)
                if kv.count == 2 {
                    let key = String(kv[0]).removingPercentEncoding ?? String(kv[0])
                    let val = String(kv[1]).removingPercentEncoding ?? String(kv[1])
                    query[key] = val
                }
            }
        }
        return HTTPRequest(method: method, path: path, query: query, body: body)
    }

    private func send(response: HTTPResponse, on connection: NWConnection) {
        let header = """
        HTTP/1.1 \(response.status) \(response.statusText)\r
        Content-Type: \(response.contentType)\r
        Content-Length: \(response.body.count)\r
        Cache-Control: \(response.cachePolicy)\r
        Access-Control-Allow-Origin: *\r
        Connection: close\r
        \r\n
        """
        var payload = Data(header.utf8)
        payload.append(response.body)
        connection.send(content: payload, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }
}

// MARK: - Native iOS Bonjour Room Discovery (Same Wi-Fi / Hotspot)

struct DiscoveredLANRoom: Identifiable, Equatable {
    let id: String
    let serviceName: String
    let roomCode: String
    let hostName: String
    let gameKey: String
    let playerCount: Int
    let maxPlayers: Int
    let phase: String
    let baseURL: String

    @MainActor var canResume: Bool {
        LANSeat.resume(address: baseURL, code: roomCode, oneNight: gameKey == "onenight") != nil
    }

    @MainActor var isJoinable: Bool {
        canResume || (phase == "lobby" && playerCount < maxPlayers)
    }
}

@MainActor
final class LANRoomBrowser: ObservableObject {
    @Published var rooms: [DiscoveredLANRoom] = []
    @Published var isSearching: Bool = false
    @Published var browserError: String?

    private var browser: NWBrowser?
    private var searchID: UUID?
    private let queue = DispatchQueue(label: "com.partyclub.lan.browser", qos: .userInitiated)

    func startSearching() {
        stopSearching()

        let descriptor = NWBrowser.Descriptor.bonjourWithTXTRecord(
            type: LANPartyServer.bonjourServiceType,
            domain: nil
        )
        let params = NWParameters()

        let browser = NWBrowser(for: descriptor, using: params)
        let searchID = UUID()
        self.searchID = searchID
        browserError = nil
        browser.stateUpdateHandler = { [weak self] state in
            Task { @MainActor [weak self] in
                guard let self, self.searchID == searchID else { return }
                switch state {
                case .ready:
                    self.isSearching = true
                    self.browserError = nil
                case .failed(let err), .waiting(let err):
                    self.isSearching = false
                    self.browserError = err.localizedDescription
                case .cancelled:
                    self.isSearching = false
                default:
                    break
                }
            }
        }

        browser.browseResultsChangedHandler = { [weak self] results, _ in
            let parsed = results.compactMap { Self.parseRoom(from: $0) }
            Task { @MainActor [weak self] in
                guard let self, self.searchID == searchID else { return }
                self.rooms = parsed.sorted { lhs, rhs in
                    if lhs.isJoinable != rhs.isJoinable {
                        return lhs.isJoinable && !rhs.isJoinable
                    }
                    return lhs.roomCode < rhs.roomCode
                }
            }
        }

        self.browser = browser
        self.isSearching = true
        browser.start(queue: queue)
    }

    func stopSearching() {
        searchID = nil
        browser?.cancel()
        browser = nil
        isSearching = false
        rooms.removeAll()
    }

    private nonisolated static func parseRoom(from result: NWBrowser.Result) -> DiscoveredLANRoom? {
        guard case .service(let name, _, _, _) = result.endpoint else { return nil }
        guard case .bonjour(let txt) = result.metadata else { return nil }

        let ip = txt["ip"] ?? ""
        let port = txt["port"] ?? ""
        guard !ip.isEmpty, !port.isEmpty else { return nil }

        let roomCode = txt["code"] ?? "0000"
        let hostName = txt["host"] ?? name
        let gameKey = txt["game"] ?? "onenight"
        guard GameType.acceptsRoom(gameKey) else { return nil }
        let playerCount = Int(txt["players"] ?? "1") ?? 1
        let maxPlayers = Int(txt["max"] ?? "10") ?? 10
        let phase = txt["phase"] ?? "lobby"

        return DiscoveredLANRoom(
            id: "\(name)-\(roomCode)-\(ip):\(port)",
            serviceName: name,
            roomCode: roomCode,
            hostName: hostName,
            gameKey: gameKey,
            playerCount: playerCount,
            maxPlayers: maxPlayers,
            phase: phase,
            baseURL: "http://\(ip):\(port)"
        )
    }
}

extension LANPartyServer.HTTPResponse {
    @MainActor private static var portraits: [String: Data] = [:]

    @MainActor static func detectiveArt() -> Self {
        portrait(asset: "imposter-detective-3d", pixels: 300)
    }

    @MainActor
    static func playerAvatar(_ avatar: PlayerAvatar) -> Self {
        portrait(asset: avatar.assetName, pixels: 192)
    }

    @MainActor private static func portrait(asset: String, pixels: CGFloat) -> Self {
        if let data = portraits[asset] { return cachedPortrait(data) }
        guard let image = UIImage(named: asset) else { return .notFound() }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let size = CGSize(width: pixels, height: pixels)
        let data = UIGraphicsImageRenderer(size: size, format: format).pngData { _ in
            let scale = min(size.width / image.size.width, size.height / image.size.height)
            let width = image.size.width * scale, height = image.size.height * scale
            image.draw(in: CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height))
        }
        portraits[asset] = data
        return cachedPortrait(data)
    }

    private static func cachedPortrait(_ data: Data) -> Self {
        var response = Self.png(data)
        response.cachePolicy = "private, max-age=3600"
        return response
    }
}
