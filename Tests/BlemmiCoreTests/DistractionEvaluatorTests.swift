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
        let config = SessionConfig(
            task: "Write",
            blockingMode: .allowApps,
            allowedApps: [AllowedApp(bundleID: "com.apple.dt.Xcode", name: "Xcode")]
        )
        for exempt in [
            ("com.blemmi.app", "Blemmi"),
            ("com.apple.finder", "Finder"),
            ("com.apple.Spotlight", "Spotlight"),
            ("com.apple.systempreferences", "System Settings"),
            ("com.apple.ActivityMonitor", "Activity Monitor"),
            ("com.apple.CoreServices.SomeHelper", "CoreServices Helper")
        ] {
            XCTAssertTrue(DistractionEvaluator.isSystemExempt(bundleID: exempt.0))
            XCTAssertEqual(
                evaluator.evaluate(context: ActiveContext(bundleID: exempt.0, appName: exempt.1), config: config),
                .allowed,
                "Expected \(exempt.0) to always be allowed"
            )
        }

        // User-facing Apple apps remain controllable (not system-exempt)
        XCTAssertFalse(DistractionEvaluator.isSystemExempt(bundleID: "com.apple.MobileSMS"))
        XCTAssertFalse(DistractionEvaluator.isSystemExempt(bundleID: "com.apple.Music"))
        XCTAssertFalse(DistractionEvaluator.isSystemExempt(bundleID: "com.apple.Safari"))
    }

    func testPrimaryBlockSitesModeAllowsAllAppsAndBlocksListedWebsites() {
        let config = SessionConfig(
            task: "Deep work",
            blockingMode: .blockSites,
            blockedDomains: ["youtube.com", "reddit.com", "x.com"]
        )

        XCTAssertTrue(config.needsBrowserURLInspection)

        // All non-browser apps are allowed
        XCTAssertEqual(
            evaluator.evaluate(context: ActiveContext(bundleID: "com.tinyspeck.slackmacgap", appName: "Slack"), config: config),
            .allowed
        )
        XCTAssertEqual(
            evaluator.evaluate(context: ActiveContext(bundleID: "com.apple.dt.Xcode", appName: "Xcode"), config: config),
            .allowed
        )

        // Browsers on non-blocked sites and new tabs are allowed
        XCTAssertEqual(
            evaluator.evaluate(
                context: ActiveContext(bundleID: "com.google.Chrome", appName: "Google Chrome", browserURL: "https://github.com/mshenfield/blemmi"),
                config: config
            ),
            .allowed
        )
        XCTAssertEqual(
            evaluator.evaluate(
                context: ActiveContext(bundleID: "com.google.Chrome", appName: "Google Chrome", browserURL: "chrome://newtab"),
                config: config
            ),
            .allowed
        )

        // Blocked domains and their subdomains trigger distraction
        XCTAssertEqual(
            evaluator.evaluate(
                context: ActiveContext(bundleID: "com.apple.Safari", appName: "Safari", browserURL: "https://www.youtube.com/watch?v=123"),
                config: config
            ),
            .distracted(reason: .disallowedSite(appName: "Safari", domain: "youtube.com"))
        )
        XCTAssertEqual(
            evaluator.evaluate(
                context: ActiveContext(bundleID: "com.google.Chrome", appName: "Google Chrome", browserURL: "https://old.reddit.com/r/swift"),
                config: config
            ),
            .distracted(reason: .disallowedSite(appName: "Google Chrome", domain: "old.reddit.com"))
        )
    }

    func testNonBrowserAllowedAndBlockedAppsInAllowAppsMode() {
        let config = SessionConfig(
            task: "Code",
            blockingMode: .allowApps,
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

    func testAllowAppsModeAlsoRespectsBlockedDomainsInAllowedBrowsers() {
        let config = SessionConfig(
            task: "Research",
            blockingMode: .allowApps,
            blockedDomains: ["youtube.com"],
            allowedApps: [AllowedApp(bundleID: "com.google.Chrome", name: "Google Chrome")]
        )

        XCTAssertTrue(config.needsBrowserURLInspection)
        XCTAssertEqual(
            evaluator.evaluate(
                context: ActiveContext(bundleID: "com.google.Chrome", appName: "Google Chrome", browserURL: "https://developer.apple.com"),
                config: config
            ),
            .allowed
        )
        XCTAssertEqual(
            evaluator.evaluate(
                context: ActiveContext(bundleID: "com.google.Chrome", appName: "Google Chrome", browserURL: "https://m.youtube.com/shorts/1"),
                config: config
            ),
            .distracted(reason: .disallowedSite(appName: "Google Chrome", domain: "m.youtube.com"))
        )
    }

    func testBrowserWithSiteAllowlistBlocksUnlistedDomains() {
        let config = SessionConfig(
            task: "Research",
            blockingMode: .allowApps,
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
            blockingMode: .allowApps,
            allowedApps: [AllowedApp(bundleID: "com.apple.Safari", name: "Safari")],
            allowedDomains: ["github.com"],
            allowAllSitesInAllowedBrowsers: true
        )
        let ytCtx = ActiveContext(bundleID: "com.apple.Safari", appName: "Safari", browserURL: "https://youtube.com")
        XCTAssertEqual(evaluator.evaluate(context: ytCtx, config: configAll), .allowed)

        let configEmpty = SessionConfig(
            task: "Browse",
            blockingMode: .allowApps,
            allowedApps: [AllowedApp(bundleID: "com.apple.Safari", name: "Safari")],
            allowedDomains: [],
            allowAllSitesInAllowedBrowsers: false
        )
        XCTAssertEqual(evaluator.evaluate(context: ytCtx, config: configEmpty), .allowed)
    }
}
