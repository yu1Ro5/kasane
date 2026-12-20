import Testing

@testable import KASANE

@MainActor
struct LiveAdBannerViewModelTests {
    @Test
    func requiresAvailabilityConsoleConfirmationAndSDKIdentifier() {
        let model = LiveAdBannerViewModel()
        model.load()
        #expect(model.request == nil)
        model.updateAvailability(true)
        model.consoleSettingsConfirmed = true
        model.deviceIdentifier = "00000000-0000-0000-0000-000000000000"
        model.load()
        #expect(model.request == nil)

        model.deviceIdentifier = String(repeating: "a", count: 32)
        model.consoleSettingsConfirmed = false
        model.load()
        #expect(model.request == nil)
        model.consoleSettingsConfirmed = true
        model.load()
        #expect(model.request != nil)
    }

    @Test
    func issuesExactlyOneLoadAuthorizationPerManualAttempt() throws {
        let model = makeModel()
        model.load()
        let request = try #require(model.request)
        #expect(model.consume(request) == model.deviceIdentifier)
        #expect(model.consume(request) == nil)
        model.updateAvailability(true)
        model.load()
        #expect(model.request == request)
        #expect(model.consume(request) == nil)
        model.record(["loaded"], result: .loaded, for: request)
        model.confirmLabel()
        #expect(model.labelConfirmed)
        #expect(!model.canLoad)
    }

    @Test
    func allowsManualRetryAfterFailureAndIgnoresStaleResults() throws {
        let model = makeModel()
        model.load()
        let failed = try #require(model.request)
        model.record(["error"], result: .failed, for: failed)
        #expect(model.diagnostics == ["error"])
        #expect(model.canLoad)
        model.load()
        let retry = try #require(model.request)
        #expect(retry != failed)
        model.record(["stale success"], result: .loaded, for: failed)
        #expect(model.loadResult == nil)
        #expect(model.consume(failed) == nil)
        #expect(model.consume(retry) != nil)
    }

    @Test
    func availabilityRecoveryAndNavigationNeverRestoreAnAttempt() throws {
        let model = makeModel()
        model.load()
        let request = try #require(model.request)

        model.updateAvailability(false)
        #expect(model.request == nil)
        #expect(model.consume(request) == nil)
        model.updateAvailability(true)
        #expect(model.request == nil)
        #expect(model.canLoad)

        model.load()
        let next = try #require(model.request)
        model.discardBanner()
        #expect(model.consume(next) == nil)
        #expect(model.request == nil)
    }

    @Test
    func stoppingClearsPendingLoadButPreservesReport() throws {
        let model = makeModel()
        model.load()
        let request = try #require(model.request)
        model.record(["response"], result: .loaded, for: request)
        model.stop()
        model.deviceIdentifier = String(repeating: "a", count: 32)
        model.consoleSettingsConfirmed = true
        model.updateAvailability(true)
        model.load()
        #expect(model.consume(request) == nil)
        #expect(model.request == nil)
        #expect(model.diagnostics == ["response"])
        #expect(!model.canLoad)
    }

    private func makeModel() -> LiveAdBannerViewModel {
        let model = LiveAdBannerViewModel()
        model.updateAvailability(true)
        model.consoleSettingsConfirmed = true
        model.deviceIdentifier = String(repeating: "a", count: 32)
        return model
    }
}
