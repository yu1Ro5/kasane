import Testing

@testable import KASANE

@MainActor
struct LiveAdBannerViewModelTests {
    private let adUnitID = "ca-app-pub-1234567890123456/9876543210"

    @Test
    func defaultConfigurationBlocksManualLoadForMatchingPublisher() {
        let model = LiveAdBannerViewModel(applicationID: "ca-app-pub-1234567890123456~1234567890")
        model.adUnitInput = adUnitID
        model.updateAvailability(width: 320, mayLoadBanner: true)
        #expect(!model.showsInvalidAdUnit)
        #expect(!model.canLoad)
        model.load()
        model.updateAvailability(width: 400, mayLoadBanner: true)
        #expect(model.request == nil)
    }

    @Test
    func validatesBannerUnitForConfiguredPublisher() {
        let model = makeModel()
        for invalid in [
            "", "ca-app-pub-1234567890123456~9876543210", "ca-app-pub-1/2", "ca-app-pub-1234567890123456/abc",
        ] {
            model.adUnitInput = invalid
            #expect(!model.canLoad)
            model.load()
            #expect(model.request == nil)
        }
        model.adUnitInput = " \(adUnitID)\n"
        model.load()
        #expect(model.request?.adUnitID == adUnitID)

        let missingAppID = LiveAdBannerViewModel(applicationID: nil, comparisonEnabled: true)
        missingAppID.updateAvailability(width: 320, mayLoadBanner: true)
        missingAppID.adUnitInput = adUnitID
        #expect(!missingAppID.canLoad)

        let demo = LiveAdBannerViewModel(
            applicationID: "ca-app-pub-3940256099942544~1458002511", comparisonEnabled: true
        )
        demo.updateAvailability(width: 320, mayLoadBanner: true)
        demo.adUnitInput = LiveAdBannerViewModel.demoAdUnitID
        #expect(!demo.canLoad)
    }

    @Test
    func preventsDuplicateLoadsWhileLoadingAndAfterSuccess() throws {
        let model = makeModel()
        model.load()
        let request = try #require(model.request)
        #expect(!model.canLoad)
        model.load()
        #expect(model.request == request)

        model.receiveLoadResult(.loaded, for: request)
        #expect(!model.canLoad)
        model.load()
        #expect(model.request == request)
    }

    @Test
    func retriesFailureAndIgnoresBothResultsFromPreviousAttempt() throws {
        let model = makeModel()
        model.load()
        let failed = try #require(model.request)
        model.receiveLoadResult(.failed, for: failed)
        #expect(model.canLoad)

        model.load()
        let retry = try #require(model.request)
        #expect(retry.adUnitID == failed.adUnitID)
        #expect(retry != failed)
        model.receiveLoadResult(.failed, for: failed)
        #expect(!model.canLoad)
        model.receiveLoadResult(.failed, for: retry)
        model.receiveLoadResult(.loaded, for: failed)
        #expect(model.canLoad)
    }

    @Test
    func replacesRequestWhenWidthOrConsentChanges() throws {
        let model = makeModel()
        model.load()
        let original = try #require(model.request)
        model.receiveLoadResult(.failed, for: original)

        model.updateAvailability(width: 400, mayLoadBanner: true)
        let resized = try #require(model.request)
        #expect(resized.width == 400)
        #expect(resized != original)
        model.receiveLoadResult(.failed, for: original)
        #expect(!model.canLoad)

        model.updateAvailability(width: 400, mayLoadBanner: false)
        #expect(model.request == nil)
        #expect(!model.canLoad)
        model.receiveLoadResult(.failed, for: resized)
        model.updateAvailability(width: 400, mayLoadBanner: true)
        let resumed = try #require(model.request)
        #expect(resumed != resized)
        model.receiveLoadResult(.failed, for: resized)
        #expect(!model.canLoad)
    }

    private func makeModel() -> LiveAdBannerViewModel {
        let model = LiveAdBannerViewModel(
            applicationID: "ca-app-pub-1234567890123456~1234567890", comparisonEnabled: true
        )
        model.updateAvailability(width: 320, mayLoadBanner: true)
        model.adUnitInput = adUnitID
        return model
    }
}
