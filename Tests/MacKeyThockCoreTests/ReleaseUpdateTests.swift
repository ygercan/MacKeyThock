import Foundation
import XCTest
@testable import MacKeyThockCore

final class ReleaseUpdateTests: XCTestCase {
    func testSemanticVersionParsingAndComparison() {
        XCTAssertEqual(SemanticVersion(string: "v1.2.3")?.description, "1.2.3")
        XCTAssertEqual(SemanticVersion(string: "1.2")?.description, "1.2.0")
        XCTAssertEqual(SemanticVersion(string: "V2.0.1-beta.1")?.description, "2.0.1")
        XCTAssertNil(SemanticVersion(string: ""))
        XCTAssertNil(SemanticVersion(string: "invalid"))
        XCTAssertNil(SemanticVersion(string: "1.2.3.4"))

        XCTAssertLessThan(SemanticVersion(major: 1, minor: 0, patch: 0), SemanticVersion(major: 1, minor: 0, patch: 1))
        XCTAssertLessThan(SemanticVersion(major: 1, minor: 0, patch: 9), SemanticVersion(major: 1, minor: 1, patch: 0))
        XCTAssertLessThan(SemanticVersion(major: 1, minor: 9, patch: 9), SemanticVersion(major: 2, minor: 0, patch: 0))
    }

    func testGitHubReleaseURLParser() {
        let tagURL = URL(string: "https://github.com/ygercan/MacKeyThock/releases/tag/v1.0.0")!
        XCTAssertEqual(GitHubReleaseURLParser.extractTag(from: tagURL), "v1.0.0")
        XCTAssertFalse(GitHubReleaseURLParser.isReleasesIndexURL(tagURL))

        let indexURL = URL(string: "https://github.com/ygercan/MacKeyThock/releases")!
        XCTAssertNil(GitHubReleaseURLParser.extractTag(from: indexURL))
        XCTAssertTrue(GitHubReleaseURLParser.isReleasesIndexURL(indexURL))

        let repoURL = URL(string: "https://github.com/ygercan/MacKeyThock")!
        XCTAssertNil(GitHubReleaseURLParser.extractTag(from: repoURL))
        XCTAssertFalse(GitHubReleaseURLParser.isReleasesIndexURL(repoURL))
    }

    func testUpdateCheckSchedulerWeeklyPolicy() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)

        XCTAssertFalse(UpdateCheckScheduler.shouldRunAutomaticCheck(isEnabled: false, lastCheckedAt: nil, now: now))
        XCTAssertTrue(UpdateCheckScheduler.shouldRunAutomaticCheck(isEnabled: true, lastCheckedAt: nil, now: now))

        let sixDaysAgo = now.addingTimeInterval(-6 * 24 * 60 * 60)
        XCTAssertFalse(UpdateCheckScheduler.shouldRunAutomaticCheck(isEnabled: true, lastCheckedAt: sixDaysAgo, now: now))

        let sevenDaysAgo = now.addingTimeInterval(-7 * 24 * 60 * 60)
        XCTAssertTrue(UpdateCheckScheduler.shouldRunAutomaticCheck(isEnabled: true, lastCheckedAt: sevenDaysAgo, now: now))
    }
}
