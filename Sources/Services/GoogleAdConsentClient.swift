import Foundation
import GoogleMobileAds
@preconcurrency import UserMessagingPlatform

@MainActor
struct GoogleAdConsentClient: AdConsentClient {
    var needsPrivacyOptions: Bool { ConsentInformation.shared.privacyOptionsRequirementStatus == .required }
    var canRequestAds: Bool { ConsentInformation.shared.canRequestAds }

    func update() async throws {
        try await ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters())
    }

    func presentRequiredForm() async throws {
        guard ConsentInformation.shared.consentStatus == .required else { return }
        let form = try await ConsentForm.load()
        try Task.checkCancellation()
        try await form.present(from: nil)
    }

    func presentOptions() async throws { try await ConsentForm.presentPrivacyOptionsForm(from: nil) }

    func startAds() async throws {
        let configuration = MobileAds.shared.requestConfiguration
        configuration.coarseLocationCollectionEnabled = false
        configuration.publisherPrivacyPersonalizationState = .disabled
        configuration.setPublisherFirstPartyIDEnabled(false)
        configuration.maxAdContentRating = .general
        let initialized = await withCheckedContinuation { continuation in
            MobileAds.shared.start { status in
                // This integration uses Google ads only; another adapter cannot authorize requests.
                continuation.resume(returning: status.adapterStatusesByClassName["GADMobileAds"]?.state == .ready)
            }
        }
        guard initialized else { throw InitializationError.notReady }
    }

    private enum InitializationError: Error {
        case notReady
    }
}
