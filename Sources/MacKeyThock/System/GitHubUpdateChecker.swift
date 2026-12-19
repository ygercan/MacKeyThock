import Combine
import Foundation
import MacKeyThockCore

enum UpdateCheckState: Equatable {
    case idle
    case checking
    case upToDate(current: String)
    case updateAvailable(latest: String, url: URL)
    case failed(String)
}

/// Update checker using a `HEAD` redirect check against GitHub's `/releases/latest` web URL
/// so it avoids the unauthenticated 60 req/hr REST API limit.
/// Zero background requests are sent unless the user opts in to weekly automatic checks.
@MainActor
final class GitHubUpdateChecker: ObservableObject {
    static let repositorySlug = "ygercan/MacKeyThock"
    static let releasesPageURL = URL(string: "https://github.com/\(repositorySlug)/releases/latest")!
    static let repositoryURL = URL(string: "https://github.com/\(repositorySlug)")!
    static let lastCheckStorageKey = "com.ygercan.mackeythock.lastUpdateCheck"

    @Published private(set) var state: UpdateCheckState = .idle

    private let userDefaults: UserDefaults

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    var currentVersionString: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
    }

    var lastCheckedAt: Date? {
        get { userDefaults.object(forKey: Self.lastCheckStorageKey) as? Date }
        set {
            if let newValue {
                userDefaults.set(newValue, forKey: Self.lastCheckStorageKey)
            } else {
                userDefaults.removeObject(forKey: Self.lastCheckStorageKey)
            }
        }
    }

    private final class RedirectStopperDelegate: NSObject, URLSessionTaskDelegate, Sendable {
        func urlSession(
            _ session: URLSession,
            task: URLSessionTask,
            willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest,
            completionHandler: @escaping (URLRequest?) -> Void
        ) {
            // Stop at the 302 so we read `Location` without downloading the HTML release page.
            completionHandler(nil)
        }
    }

    func performAutomaticCheckIfNeeded(isEnabled: Bool) {
        guard UpdateCheckScheduler.shouldRunAutomaticCheck(
            isEnabled: isEnabled,
            lastCheckedAt: lastCheckedAt
        ) else {
            return
        }
        checkForUpdates(isAutomatic: true)
    }

    func checkForUpdates(isAutomatic: Bool = false) {
        guard state != .checking else { return }
        if !isAutomatic {
            state = .checking
        }

        let currentString = currentVersionString
        let requestURL = Self.releasesPageURL

        Task {
            do {
                var request = URLRequest(url: requestURL)
                request.httpMethod = "HEAD"
                request.cachePolicy = .reloadIgnoringLocalCacheData
                request.setValue("MacKeyThock/\(currentString)", forHTTPHeaderField: "User-Agent")
                request.timeoutInterval = 10

                let redirectDelegate = RedirectStopperDelegate()
                let (_, response) = try await URLSession.shared.data(for: request, delegate: redirectDelegate)
                guard let httpResponse = response as? HTTPURLResponse else {
                    if !isAutomatic { state = .failed("Unexpected network response.") }
                    return
                }

                let resolvedURL: URL?
                if (300...399).contains(httpResponse.statusCode),
                   let location = httpResponse.value(forHTTPHeaderField: "Location") {
                    resolvedURL = URL(string: location, relativeTo: Self.releasesPageURL)?.absoluteURL
                } else if (200...299).contains(httpResponse.statusCode) {
                    resolvedURL = httpResponse.url
                } else if httpResponse.statusCode == 404 {
                    lastCheckedAt = Date()
                    state = isAutomatic ? .idle : .upToDate(current: currentString)
                    return
                } else if httpResponse.statusCode == 403 || httpResponse.statusCode == 429 {
                    if !isAutomatic { state = .failed("Rate limited by GitHub.") }
                    return
                } else {
                    if !isAutomatic { state = .failed("GitHub returned status \(httpResponse.statusCode).") }
                    return
                }

                guard let resolvedURL else {
                    if !isAutomatic { state = .failed("Could not determine latest release.") }
                    return
                }

                if let tag = GitHubReleaseURLParser.extractTag(from: resolvedURL) {
                    guard let latestVersion = SemanticVersion(string: tag),
                          let currentVersion = SemanticVersion(string: currentString)
                    else {
                        if !isAutomatic { state = .failed("Could not parse release version.") }
                        return
                    }

                    lastCheckedAt = Date()
                    if latestVersion > currentVersion {
                        state = .updateAvailable(latest: latestVersion.description, url: resolvedURL)
                    } else {
                        state = isAutomatic ? .idle : .upToDate(current: currentString)
                    }
                } else if GitHubReleaseURLParser.isReleasesIndexURL(resolvedURL) {
                    lastCheckedAt = Date()
                    state = isAutomatic ? .idle : .upToDate(current: currentString)
                } else {
                    if !isAutomatic { state = .failed("Could not determine latest release.") }
                }
            } catch {
                if !isAutomatic { state = .failed("Could not check for updates.") }
            }
        }
    }

    func clearStatus() {
        if state != .checking {
            state = .idle
        }
    }
}
