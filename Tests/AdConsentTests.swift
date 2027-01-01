import GoogleMobileAds
import XCTest

@testable import KASANE

@MainActor
final class AdConsentTests: XCTestCase {
    func testSDKStartAcceptsReadyStatus() async throws {
        let client = GoogleAdConsentClient { ["GADMobileAds": SDKAdapterStatus(.ready)] }
        let diagnostics = try await client.startAds()
        XCTAssertEqual(diagnostics, ["GMA adapter GADMobileAds: ready; Ready"])
    }

    func testSDKStartAcceptsNotReadyStatus() async throws {
        let client = GoogleAdConsentClient { ["GADMobileAds": SDKAdapterStatus(.notReady)] }
        let diagnostics = try await client.startAds()
        XCTAssertEqual(diagnostics, ["GMA adapter GADMobileAds: notReady; SDK description omitted"])
    }

    func testSDKStartAcceptsMissingAdapterStatus() async throws {
        let client = GoogleAdConsentClient { [:] }
        let diagnostics = try await client.startAds()
        XCTAssertEqual(diagnostics, ["GMA adapter status: unavailable"])
    }

    func testConsentRevokedWhileSDKStartsBlocksBanner() async {
        let client = Client()
        let paused = expectation(description: "SDK start is pending")
        client.startPausedExpectation = paused
        let manager = AdConsentManager(client: client)
        let preparation = Task { await manager.prepare() }
        await fulfillment(of: [paused], timeout: 2)
        client.canRequestAds = false
        client.pendingStart?.resume()
        await preparation.value
        XCTAssertFalse(manager.mayLoadBanner)
    }

    func testCancellationWhileSDKStartsBlocksBannerUntilConsentIsRechecked() async {
        let client = Client()
        let paused = expectation(description: "SDK start is pending")
        client.startPausedExpectation = paused
        let manager = AdConsentManager(client: client)
        let preparation = Task { await manager.prepare() }
        await fulfillment(of: [paused], timeout: 2)
        preparation.cancel()
        client.pendingStart?.resume()
        await preparation.value
        XCTAssertFalse(manager.mayLoadBanner)
        await manager.prepare()
        XCTAssertTrue(manager.mayLoadBanner)
        XCTAssertEqual(client.calls, ["update", "required", "start", "update", "required"])
    }

    private final class SDKAdapterStatus: AdapterStatus {
        private let reportedState: AdapterInitializationState

        init(_ state: AdapterInitializationState) {
            reportedState = state
            super.init()
        }

        override var state: AdapterInitializationState { reportedState }
        override var description: String { state == .ready ? "Ready" : "Unreviewed SDK text" }
    }

    func testInitializationFailureBlocksAdsAndAllowsRetry() async {
        let client = Client()
        client.startFails = true
        let manager = AdConsentManager(client: client)
        await manager.prepare()
        XCTAssertFalse(manager.mayLoadBanner)
        XCTAssertFalse(manager.sdkStartReturned)
        XCTAssertNotNil(manager.diagnosticError)
        client.startFails = false
        await manager.prepare()
        XCTAssertTrue(manager.mayLoadBanner)
        XCTAssertEqual(client.calls, ["update", "required", "start", "update", "required", "start"])
    }

    func testInitializationFailureAfterOptionsDoesNotReportFormFailure() async {
        let client = Client()
        client.canRequestAds = false
        let manager = AdConsentManager(client: client)
        await manager.prepare()
        client.canRequestAds = true
        client.startFails = true
        await manager.showPrivacyOptions()
        XCTAssertFalse(manager.mayLoadBanner)
        XCTAssertFalse(manager.optionsFailed)
        XCTAssertFalse(manager.sdkStartReturned)
        XCTAssertEqual(manager.diagnosticStage, "GMA: initialization failed")
        XCTAssertNotNil(manager.diagnosticError)
    }

    func testUpdateFailureBlocksCachedConsent() async {
        let client = Client()
        client.updateFails = true
        let manager = AdConsentManager(client: client)
        await manager.prepare()
        XCTAssertEqual(client.calls, ["update"])
        XCTAssertFalse(manager.mayLoadBanner)
    }

    func testCancelledPreparationRetriesAfterReturningWhileUpdateIsInFlight() async {
        let client = Client()
        client.pauseNextUpdate = true
        let updatePaused = expectation(description: "First consent update is pending")
        client.updatePausedExpectation = updatePaused
        let manager = AdConsentManager(client: client)

        let first = Task { await manager.prepare() }
        await fulfillment(of: [updatePaused], timeout: 2)
        XCTAssertTrue(manager.isBusy)

        // The second visit to Overview happens while the first update is still busy.
        let finishFirst = Task {
            first.cancel()
            client.resumePausedUpdate()
        }
        await manager.prepare()
        await finishFirst.value
        await first.value

        XCTAssertEqual(client.calls, ["update", "update", "required", "start"])
        XCTAssertTrue(manager.mayLoadBanner)
        XCTAssertFalse(manager.isBusy)
    }

    func testPermissionIsCheckedAfterBothForms() async {
        let client = Client()
        client.canRequestAds = false
        let manager = AdConsentManager(client: client)
        await manager.prepare()
        XCTAssertEqual(client.calls, ["update", "required"])
        XCTAssertFalse(manager.mayLoadBanner)
        XCTAssertTrue(manager.needsPrivacyOptions)

        client.canRequestAds = true
        await manager.showPrivacyOptions()
        await manager.prepare()
        XCTAssertTrue(manager.mayLoadBanner)
        XCTAssertEqual(client.calls, ["update", "required", "options", "start"])

        client.canRequestAds = false
        await manager.showPrivacyOptions()
        XCTAssertFalse(manager.mayLoadBanner)
    }

    func testFormFailureBlocksAdsAndOptionsFailureRemovesBanner() async {
        let client = Client()
        client.formFails = true
        let manager = AdConsentManager(client: client)
        await manager.prepare()
        XCTAssertFalse(manager.mayLoadBanner)
        XCTAssertEqual(client.calls, ["update", "required"])
        client.formFails = false
        await manager.prepare()
        XCTAssertTrue(manager.mayLoadBanner)
        client.formFails = true
        await manager.showPrivacyOptions()
        XCTAssertFalse(manager.mayLoadBanner)
        XCTAssertTrue(manager.optionsFailed)
    }

    func testBannerWaitsForSDKInitializationCallback() async {
        let client = Client()
        let startPaused = expectation(description: "SDK initialization is pending")
        client.startPausedExpectation = startPaused
        let manager = AdConsentManager(client: client)
        let preparation = Task { await manager.prepare() }
        await fulfillment(of: [startPaused], timeout: 2)
        XCTAssertFalse(manager.mayLoadBanner)
        XCTAssertFalse(manager.sdkStartReturned)
        client.pendingStart?.resume()
        await preparation.value
        XCTAssertTrue(manager.mayLoadBanner)
        XCTAssertTrue(manager.diagnosticLines.contains("GMA start returned: true"))
        XCTAssertTrue(manager.diagnosticLines.contains("Test adapter status"))
    }

    func testPrivacyOptionsCannotBypassFailedSessionPreparation() async {
        let client = Client()
        client.formFails = true
        let manager = AdConsentManager(client: client)
        await manager.prepare()
        client.formFails = false
        await manager.showPrivacyOptions()
        XCTAssertEqual(client.calls, ["update", "required", "options"])
        XCTAssertFalse(manager.mayLoadBanner)
    }

    private final class Client: AdConsentClient {
        var needsPrivacyOptions = true
        var canRequestAds = true
        var calls: [String] = []
        var startPausedExpectation: XCTestExpectation?
        var pendingStart: CheckedContinuation<Void, Never>?
        var startFails = false
        var updateFails = false
        var formFails = false
        var pauseNextUpdate = false
        var updatePausedExpectation: XCTestExpectation?
        private var pausedUpdateContinuation: CheckedContinuation<Void, Never>?

        func update() async throws {
            calls.append("update")
            if pauseNextUpdate {
                pauseNextUpdate = false
                await withCheckedContinuation { continuation in
                    pausedUpdateContinuation = continuation
                    updatePausedExpectation?.fulfill()
                }
            }
            if updateFails { throw URLError(.notConnectedToInternet) }
        }

        func resumePausedUpdate() {
            pausedUpdateContinuation?.resume()
            pausedUpdateContinuation = nil
        }

        func presentRequiredForm() async throws {
            calls.append("required")
            if formFails { throw URLError(.notConnectedToInternet) }
        }
        func presentOptions() async throws {
            calls.append("options")
            if formFails { throw URLError(.notConnectedToInternet) }
        }
        func startAds() async throws -> [String] {
            calls.append("start")
            if startFails { throw URLError(.cannotConnectToHost) }
            if let startPausedExpectation {
                await withCheckedContinuation { continuation in
                    pendingStart = continuation
                    startPausedExpectation.fulfill()
                }
            }
            return ["Test adapter status"]
        }
    }
}
