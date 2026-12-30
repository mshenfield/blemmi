import XCTest
@testable import BlemmiCore

final class DistractionEvaluatorTests: XCTestCase {
    let evaluator = DistractionEvaluator()

    func testNormalizeDomainHandlesSchemesWwwAndPaths() {
        XCTAssertEqual(DistractionEvaluator.normalizeDomain("https://www.GitHub.com/mshenfield/blemmi"), "github.com")
        XCTAssertEqual(DistractionEvaluator.normalizeDomain("  docs.google.com/document/d/123  "), "docs.google.com")
        XCTAssertEqual(DistractionEvaluator.normalizeDomain("http://localhost:8080/test"), "localhost")
        XCTAssertNil(DistractionEvaluator.normalizeDomain(""))
        XCTAssertNil(DistractionEvaluator.normalizeDomain("   "))
        XCTAssertNil(DistractionEvaluator.normalizeDomain("notadomain"))
    }

    func testHostMatchingHandlesExactAndSubdomainsOnly() {
        XCTAssertTrue(DistractionEvaluator.host("github.com", matchesAllowedDomain: "github.com"))
        XCTAssertTrue(DistractionEvaluator.host("gist.github.com", matchesAllowedDomain: "github.com"))
        XCTAssertTrue(DistractionEvaluator.host("www.docs.google.com", matchesAllowedDomain: "google.com"))
        XCTAssertFalse(DistractionEvaluator.host("evilgithub.com", matchesAllowedDomain: "github.com"))
        XCTAssertFalse(DistractionEvaluator.host("reddit.com", matchesAllowedDomain: "github.com"))
    }

    func testSystemExemptAppsAreAlwaysAllowed() {
        let config = SessionConfig(task: "Write", allowedApps: [AllowedApp(bundleID: "com.apple.TextEdit", name: "TextEdit")])
        XCTAssertEqual(
            evaluator.evaluate(context: ActiveContext(bundleID: "com.blemmi.app", appName: "Blemmi"), config: config),
            .allowed
        )
        XCTAssertEqual(
            evaluator.evaluate(context: ActiveContext(bundleID: "com.apple.Spotlight", appName: "Spotlight"), config: config),
            .allowed
        )
    }

    func testNonBrowserAllowedAndBlockedApps() {
        let config = SessionConfig(
            task: "Code",
            allowedApps: [AllowedApp(bundleID: "com.apple.dt.Xcode", name: "Xcode")]
        )

        XCTAssertEqual(
            evaluator.evaluate(context: ActiveContext(bundleID: "com.apple.dt.Xcode", appName: "Xcode"), config: config),
            .allowed
        )
        XCTAssertEqual(
            evaluator.evaluate(context: ActiveContext(bundleID: "com.tinyspeck.slackmacgap", appName: "Slack"), config: config),
            .distracted(reason: .disallowedApp(appName: "Slack"))
        )
    }

    func testBrowserWithSiteAllowlistBlocksUnlistedDomains() {
        let config = SessionConfig(
            task: "Research",
            allowedApps: [AllowedApp(bundleID: "com.google.Chrome", name: "Google Chrome")],
            allowedDomains: ["github.com", "developer.apple.com"],
            allowAllSitesInAllowedBrowsers: false
        )

        let okCtx = ActiveContext(
            bundleID: "com.google.Chrome",
            appName: "Google Chrome",
            browserURL: "https://gist.github.com/abc"
        )
        XCTAssertEqual(evaluator.evaluate(context: okCtx, config: config), .allowed)

        let badCtx = ActiveContext(
            bundleID: "com.google.Chrome",
            appName: "Google Chrome",
            browserURL: "https://www.youtube.com/watch?v=123"
        )
        XCTAssertEqual(
            evaluator.evaluate(context: badCtx, config: config),
            .distracted(reason: .disallowedSite(appName: "Google Chrome", domain: "youtube.com"))
        )

        // New tab / blank page should not punish transient tab opening
        let newTab = ActiveContext(
            bundleID: "com.google.Chrome",
            appName: "Google Chrome",
            browserURL: "chrome://newtab"
        )
        XCTAssertEqual(evaluator.evaluate(context: newTab, config: config), .allowed)
    }

    func testBrowserWithAllowAllSitesOrEmptyDomainsPermitsAnySite() {
        let configAll = SessionConfig(
            task: "Browse",
            allowedApps: [AllowedApp(bundleID: "com.apple.Safari", name: "Safari")],
            allowedDomains: ["github.com"],
            allowAllSitesInAllowedBrowsers: true
        )
        let ytCtx = ActiveContext(bundleID: "com.apple.Safari", appName: "Safari", browserURL: "https://youtube.com")
        XCTAssertEqual(evaluator.evaluate(context: ytCtx, config: configAll), .allowed)

        let configEmpty = SessionConfig(
            task: "Browse",
            allowedApps: [AllowedApp(bundleID: "com.apple.Safari", name: "Safari")],
            allowedDomains: [],
            allowAllSitesInAllowedBrowsers: false
        )
        XCTAssertEqual(evaluator.evaluate(context: ytCtx, config: configEmpty), .allowed)
    }
}
