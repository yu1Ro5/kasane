import Foundation
import Observation

@MainActor
@Observable
final class LiveAdBannerViewModel {
    static let demoAdUnitID = "ca-app-pub-3940256099942544/2934735716"
    static let productionAdUnitID = "ca-app-pub-6618364445291146/3680895441"

    struct Request: Hashable {
        let id = UUID()
    }

    enum LoadResult: Equatable {
        case loaded
        case failed
    }

    var deviceIdentifier = ""
    var consoleSettingsConfirmed = false
    private(set) var request: Request?
    private(set) var loadResult: LoadResult?
    private(set) var stopped = false
    private(set) var labelConfirmed = false
    private(set) var diagnostics: [String] = []
    private var available = false
    @ObservationIgnored private var pendingDeviceIdentifier: String?

    private var validatedDeviceIdentifier: String? {
        let value = deviceIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.range(of: #"^[a-fA-F0-9]{32}$"#, options: .regularExpression) == nil ? nil : value
    }

    var canLoad: Bool {
        available && !stopped && consoleSettingsConfirmed && validatedDeviceIdentifier != nil
            && (request == nil || loadResult == .failed)
    }

    func load() {
        guard canLoad, let identifier = validatedDeviceIdentifier else { return }
        request = Request()
        pendingDeviceIdentifier = identifier
        loadResult = nil
        labelConfirmed = false
        diagnostics = ["Banner: awaiting manual request"]
    }

    // A UIView may be recreated with the same request. Only the first mount can send it.
    func consume(_ request: Request) -> String? {
        guard available, !stopped, consoleSettingsConfirmed, request == self.request,
            let identifier = pendingDeviceIdentifier, identifier == validatedDeviceIdentifier
        else { return nil }
        pendingDeviceIdentifier = nil
        return identifier
    }

    func updateAvailability(_ available: Bool) {
        self.available = available
        if !available { discardBanner() }
    }

    func discardBanner() {
        request = nil
        pendingDeviceIdentifier = nil
    }

    func confirmLabel() {
        guard request != nil, loadResult == .loaded else { return }
        labelConfirmed = true
    }

    func stop() {
        stopped = true
        consoleSettingsConfirmed = false
        deviceIdentifier = ""
        discardBanner()
    }

    func record(_ lines: [String], result: LoadResult?, for request: Request) {
        guard request == self.request else { return }
        diagnostics = lines
        loadResult = result
    }
}
