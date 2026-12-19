import Foundation

/// Parses GitHub Releases redirect URLs (e.g. from `HEAD /<owner>/<repo>/releases/latest`)
/// without calling the rate-limited GitHub REST API.
public enum GitHubReleaseURLParser {
    /// Extracts the release tag name from a URL of the form `.../releases/tag/<tag>`.
    public static func extractTag(from url: URL) -> String? {
        let components = normalizedPathComponents(from: url)
        guard components.count >= 3 else { return nil }

        for index in 0..<(components.count - 2) {
            if components[index] == "releases" && components[index + 1] == "tag" {
                let rawTag = components[index + 2]
                let decoded = (rawTag.removingPercentEncoding ?? rawTag)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                return decoded.isEmpty ? nil : decoded
            }
        }
        return nil
    }

    /// Returns `true` when the URL points to the `.../releases` index page
    /// (which GitHub redirects to when a repository has no published releases yet).
    public static func isReleasesIndexURL(_ url: URL) -> Bool {
        let components = normalizedPathComponents(from: url)
        return components.last == "releases"
    }

    private static func normalizedPathComponents(from url: URL) -> [String] {
        url.pathComponents.filter { $0 != "/" && !$0.isEmpty }
    }
}
