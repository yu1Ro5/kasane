import Foundation
import Observation

@MainActor
protocol AdConsentClient {
    var needsPrivacyOptions: Bool { get }
    var canRequestAds: Bool { get }
    func update() async throws
    func presentRequiredForm() async throws
    func presentOptions() async throws
    func startAds() async throws -> [String]
}

@MainActor
@Observable
final class AdConsentManager {
    private(set) var mayLoadBanner = false
    private(set) var needsPrivacyOptions = false
    private(set) var isBusy = false
    private(set) var optionsFailed = false
    private(set) var diagnosticStage = "UMP: not started"
    private(set) var diagnosticError: String?
    private(set) var diagnosticCanRequestAds: Bool?
    private var sdkAdapterDiagnostics: [String]?
    var sdkStartReturned: Bool { sdkAdapterDiagnostics != nil }

    var diagnosticLines: [String] {
        [
            diagnosticStage,
            "UMP canRequestAds: \(diagnosticCanRequestAds.map(String.init) ?? "unknown")",
            "GMA start returned: \(sdkStartReturned)",
        ] + (sdkAdapterDiagnostics ?? []) + (diagnosticError.map { [$0] } ?? [])
    }
    private var didPrepare = false

    private let client: any AdConsentClient

    init(client: any AdConsentClient) {
        self.client = client
    }

    func prepare() async {
        // Wait for a previous preparation to finish, so a cancelled attempt can be retried.
        while isBusy {
            do {
                try await Task.sleep(for: .milliseconds(100))
            } catch {
                return
            }
        }
        guard !didPrepare, !Task.isCancelled else { return }
        isBusy = true
        diagnosticStage = "UMP: updating consent information"
        diagnosticError = nil
        defer { isBusy = false }
        do {
            try await client.update()
            diagnosticStage = "UMP: update succeeded; checking consent form"
            diagnosticCanRequestAds = client.canRequestAds
            needsPrivacyOptions = client.needsPrivacyOptions
            guard !Task.isCancelled else {
                diagnosticStage = "UMP: task cancelled"
                return
            }
            try await client.presentRequiredForm()
            try Task.checkCancellation()
            try await applyConsent()
            didPrepare = !Task.isCancelled
        } catch {
            // Require a successful update and form flow in this session, even with cached consent.
            mayLoadBanner = false
            diagnosticStage =
                diagnosticStage == "GMA: initializing"
                ? "GMA: initialization failed" : "UMP: consent preparation failed"
            diagnosticCanRequestAds = client.canRequestAds
            let nsError = error as NSError
            diagnosticError = "\(nsError.domain) (\(nsError.code)): \(nsError.localizedDescription)"
        }
    }

    func showPrivacyOptions() async {
        guard needsPrivacyOptions, !isBusy else { return }
        isBusy = true
        mayLoadBanner = false
        optionsFailed = false
        diagnosticError = nil
        diagnosticStage = "UMP: presenting privacy options"
        defer { isBusy = false }
        do {
            try await client.presentOptions()
        } catch {
            optionsFailed = true
            diagnosticStage = "UMP: privacy options failed"
            let nsError = error as NSError
            diagnosticError = "\(nsError.domain) (\(nsError.code)): \(nsError.localizedDescription)"
            return
        }
        guard didPrepare else {
            diagnosticStage = "UMP: session consent preparation has not succeeded"
            return
        }
        do {
            try await applyConsent()
        } catch {
            // The form succeeded; do not tell the user that opening privacy settings failed.
            diagnosticStage = "GMA: initialization failed"
            let nsError = error as NSError
            diagnosticError = "\(nsError.domain) (\(nsError.code)): \(nsError.localizedDescription)"
        }
    }

    private func applyConsent() async throws {
        needsPrivacyOptions = client.needsPrivacyOptions
        diagnosticCanRequestAds = client.canRequestAds
        guard !Task.isCancelled else {
            diagnosticStage = "GMA: request preparation cancelled"
            return
        }
        guard client.canRequestAds else {
            diagnosticStage = "UMP: ad requests blocked by consent state"
            return
        }
        if !sdkStartReturned {
            diagnosticStage = "GMA: initializing"
            sdkAdapterDiagnostics = try await client.startAds()
        }
        let consentPermitsAds = client.canRequestAds
        diagnosticCanRequestAds = consentPermitsAds
        if Task.isCancelled {
            diagnosticStage = "GMA: request preparation cancelled"
            return
        }
        mayLoadBanner = consentPermitsAds
        diagnosticStage = mayLoadBanner ? "GMA: banner request permitted" : "UMP: consent no longer permits ads"
    }
}
