import Foundation
import UserNotifications

enum Updates {
    struct Commit: Decodable { let sha: String }
    static func fetch(_ url: String) async throws -> Data {
        var req = URLRequest(url: URL(string: url)!, timeoutInterval: 15)
        req.setValue("Solis-macOS", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: req)
        guard (response as? HTTPURLResponse)?.statusCode == 200, !data.isEmpty, data.count < 524288 else {
            throw URLError(.badServerResponse)
        }
        return data
    }
    static func latest() async throws -> (String, Tuning?) {
        let data = try await fetch(
            "https://api.github.com/repos/raycast/extensions/commits?path=" + XDR.path + "&per_page=1")
        guard let sha = try JSONDecoder().decode([Commit].self, from: data).first?.sha,
            sha.count == 40, sha.allSatisfy({ $0.isASCII && $0.isHexDigit })
        else { throw URLError(.cannotParseResponse) }
        var local = [String: String]()
        var remote = local
        for file in XDR.files {
            guard let url = Bundle.main.url(forResource: file, withExtension: "swift") else {
                throw URLError(.fileDoesNotExist)
            }
            local[file] = try String(contentsOf: url, encoding: .utf8)
            let raw = try await fetch(
                "https://raw.githubusercontent.com/raycast/extensions/" + sha + "/" + XDR.path + "/" + file
                    + ".swift")
            remote[file] = String(data: raw, encoding: .utf8)
        }
        return (sha, XDR.parse(remote, baseline: local))
    }
    static func check(_ notify: @escaping (String) -> Void) {
        let d = UserDefaults.standard
        let now = Date().timeIntervalSince1970
        guard now - d.double(forKey: "xdrChecked1") >= 604800 else { return }
        d.set(now, forKey: "xdrChecked1")
        Task { @MainActor in
            var msg = "XDR Boost 检查失败，下周重试"
            var alert = false
            if let (sha, tuning) = try? await latest() {
                if let tuning, let data = try? JSONEncoder().encode(tuning) {
                    alert = tuning != Tuning.current
                    d.set(data, forKey: "xdrTuning1")
                    d.removeObject(forKey: "xdrReview")
                    msg = alert ? "参数已同步，下次增亮生效" : "XDR Boost 已同步"
                } else {
                    msg = "核心变化需适配，已保留原配置"
                    alert = d.string(forKey: "xdrReview") != sha
                    d.set(sha, forKey: "xdrReview")
                }
                msg += " · " + sha.prefix(7)
            }
            d.set(msg, forKey: "xdrSummary1")
            notify(msg)
            guard alert else { return }
            let center = UNUserNotificationCenter.current()
            guard (try? await center.requestAuthorization(options: [.alert])) == true else { return }
            let c = UNMutableNotificationContent()
            c.title = "Solis · XDR Boost"
            c.body = msg
            try? await center.add(.init(identifier: UUID().uuidString, content: c, trigger: nil))
        }
    }
}
