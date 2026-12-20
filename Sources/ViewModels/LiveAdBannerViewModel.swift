import Foundation
import Observation

@MainActor
@Observable
final class LiveAdBannerViewModel {
    static let demoAdUnitID = "ca-app-pub-3940256099942544/2934735716"

    struct Request: Hashable {
        let id = UUID()
        let adUnitID: String
        let width: CGFloat
    }

    enum LoadResult {
        case loaded
        case failed
    }

    var adUnitInput = ""
    private(set) var request: Request?
    private(set) var width: CGFloat = 0

    private let publisher: Substring?
    private let comparisonEnabled: Bool
    private var mayLoadBanner = false
    private var selectedAdUnitID: String?
    private var loadResult: LoadResult?

    // Keep the TestFlight comparison closed until a separate test-mode gate is in place.
    init(applicationID: String?, comparisonEnabled: Bool = false) {
        publisher = applicationID?.split(separator: "~").first
        self.comparisonEnabled = comparisonEnabled
    }

    var showsInvalidAdUnit: Bool {
        !adUnitInput.isEmpty && validatedAdUnitID == nil
    }

    var canLoad: Bool {
        guard comparisonEnabled, mayLoadBanner, width > 0, let adUnitID = validatedAdUnitID else { return false }
        return adUnitID != selectedAdUnitID || loadResult == .failed
    }

    func load() {
        guard canLoad, let adUnitID = validatedAdUnitID else { return }
        selectedAdUnitID = adUnitID
        refreshRequest()
    }

    func updateAvailability(width: CGFloat, mayLoadBanner: Bool) {
        guard self.width != width || self.mayLoadBanner != mayLoadBanner else { return }
        self.width = width
        self.mayLoadBanner = mayLoadBanner
        refreshRequest()
    }

    func receiveLoadResult(_ result: LoadResult, for request: Request) {
        guard request == self.request else { return }
        loadResult = result
    }

    private var validatedAdUnitID: String? {
        let value = adUnitInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let publisher,
            value.hasPrefix("\(publisher)/"),
            value.range(of: #"^ca-app-pub-[0-9]+/[0-9]+$"#, options: .regularExpression) != nil,
            value != Self.demoAdUnitID
        else { return nil }
        return value
    }

    private func refreshRequest() {
        loadResult = nil
        guard mayLoadBanner, width > 0, let selectedAdUnitID else {
            request = nil
            return
        }
        request = Request(adUnitID: selectedAdUnitID, width: width)
    }
}
