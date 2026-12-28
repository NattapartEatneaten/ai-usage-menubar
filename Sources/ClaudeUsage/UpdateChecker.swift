import Foundation

struct AppUpdateInfo: Equatable, Sendable {
    let latestVersion: String
    let releaseURL: URL
    let dmgURL: URL?
    let releaseNotes: String
}

enum UpdateCheckState: Equatable, Sendable {
    case idle
    case checking
    case upToDate(current: String)
    case updateAvailable(AppUpdateInfo)
    case failed(String)
}

enum UpdateChecker {
    private static let latestReleaseEndpoint = "https://api.github.com/repos/NattapartEatneaten/ai-usage-menubar/releases/latest"

    static var currentVersion: String {
        if let raw = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
           !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return raw.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return "2.10.0"
    }

    static func isNewer(_ remote: String, than current: String) -> Bool {
        let parse: (String) -> [Int] = { ver in
            let cleaned = ver.trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
                .split(separator: "-").first.map(String.init) ?? ""
            return cleaned.split(separator: ".").map { Int($0) ?? 0 }
        }
        let rParts = parse(remote)
        let cParts = parse(current)
        let count = max(rParts.count, cParts.count)
        guard count > 0 else { return false }
        for idx in 0..<count {
            let r = idx < rParts.count ? rParts[idx] : 0
            let c = idx < cParts.count ? cParts[idx] : 0
            if r != c {
                return r > c
            }
        }
        return false
    }

    static func checkLatestRelease() async -> UpdateCheckState {
        guard let url = URL(string: latestReleaseEndpoint) else {
            return .failed("Invalid update URL")
        }

        var request = URLRequest(url: url, timeoutInterval: 10)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("AIUsage-macOS/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                return .failed("No HTTP response")
            }
            guard (200...299).contains(http.statusCode) else {
                return .failed("HTTP \(http.statusCode)")
            }

            let decoded = try JSONDecoder().decode(GitHubReleasePayload.self, from: data)
            let remoteClean = decoded.tagName
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
            let current = currentVersion

            guard isNewer(remoteClean, than: current),
                  let htmlURL = URL(string: decoded.htmlURL) else {
                return .upToDate(current: current)
            }

            let dmgURL = decoded.assets
                .first(where: { $0.name.lowercased().hasSuffix(".dmg") })
                .flatMap { URL(string: $0.browserDownloadURL) }

            return .updateAvailable(
                AppUpdateInfo(
                    latestVersion: remoteClean,
                    releaseURL: htmlURL,
                    dmgURL: dmgURL,
                    releaseNotes: decoded.body ?? ""
                )
            )
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}

private struct GitHubReleasePayload: Decodable {
    struct Asset: Decodable {
        let name: String
        let browserDownloadURL: String

        enum CodingKeys: String, CodingKey {
            case name
            case browserDownloadURL = "browser_download_url"
        }
    }

    let tagName: String
    let htmlURL: String
    let body: String?
    let assets: [Asset]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case htmlURL = "html_url"
        case body
        case assets
    }
}
