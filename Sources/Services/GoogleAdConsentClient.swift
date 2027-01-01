import Foundation
import GoogleMobileAds
@preconcurrency import UserMessagingPlatform

@MainActor
struct GoogleAdConsentClient: AdConsentClient {
    private let startSDK: @MainActor () async -> [String: AdapterStatus]

    init(startSDK: @escaping @MainActor () async -> [String: AdapterStatus] = Self.startGoogleSDK) {
        self.startSDK = startSDK
    }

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

    func startAds() async throws -> [String] {
        // Returning from start includes the SDK timeout. Adapter states are diagnostic only.
        let statuses = await startSDK()
        guard !statuses.isEmpty else { return ["GMA adapter status: unavailable"] }
        return statuses.sorted { $0.key < $1.key }.map { name, status in
            let state: String
            switch status.state {
            case .ready: state = "ready"
            case .notReady: state = "notReady"
            @unknown default: state = "unknown"
            }
            // Only known static SDK messages are safe to copy into a diagnostic report.
            let description: String
            switch status.description {
            case "Ready", "Not Ready", "Could not retrieve application configuration data.":
                description = status.description
            default:
                description = "SDK description omitted"
            }
            return "GMA adapter \(name): \(state); \(description)"
        }
    }

    private static func startGoogleSDK() async -> [String: AdapterStatus] {
        let configuration = MobileAds.shared.requestConfiguration
        configuration.coarseLocationCollectionEnabled = false
        configuration.publisherPrivacyPersonalizationState = .disabled
        configuration.setPublisherFirstPartyIDEnabled(false)
        configuration.maxAdContentRating = .general
        let status = await MobileAds.shared.start()
        return status.adapterStatusesByClassName
    }

}
