import GoogleMobileAds
import SwiftUI
import UIKit
import UserMessagingPlatform

struct AdBannerView: View {
    let mode: AdConfiguration
    let consent: AdConsentManager
    /// Only populated for TestFlight. Never show this in an App Store release.
    let testFlightDiagnostic: String?
    @State private var width: CGFloat = 0
    @State private var liveAdUnitInput = ""
    @State private var liveAdUnitID: String?
    @State private var liveRequestNumber = 0
    @State private var failedLiveRequest: LiveBannerIdentity?

    private var validatedLiveAdUnitID: String? {
        let value = liveAdUnitInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let appID = Bundle.main.object(forInfoDictionaryKey: "GADApplicationIdentifier") as? String,
            let publisher = appID.split(separator: "~").first,
            value.hasPrefix("\(publisher)/"),
            value.range(of: #"^ca-app-pub-[0-9]+/[0-9]+$"#, options: .regularExpression) != nil,
            value != AdaptiveBanner.demoAdUnitID
        else { return nil }
        return value
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if mode == .googleTest && consent.needsPrivacyOptions {
                Button {
                    Task { await consent.showPrivacyOptions() }
                } label: {
                    Text("広告のプライバシー設定")
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .disabled(consent.isBusy)
                if consent.optionsFailed {
                    Text("設定を開けませんでした。もう一度お試しください。")
                        .font(.footnote)
                }
            }
            if mode == .stub {
                VStack(alignment: .leading) {
                    adLabel
                    Text("テストバナー")
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(.quaternary)
                }
            } else if mode == .googleTest {
                if consent.mayLoadBanner && width > 0 {
                    if testFlightDiagnostic != nil {
                        Text("Googleのテスト広告")
                            .font(.subheadline.weight(.semibold))
                            .accessibilityAddTraits(.isHeader)
                    }
                    AdaptiveBanner(
                        width: width, testFlightDiagnostic: testFlightDiagnostic,
                        consentLines: consent.diagnosticLines
                    )
                    .id(width)
                    if let testFlightDiagnostic {
                        liveComparison(testFlightDiagnostic: testFlightDiagnostic)
                    }
                } else if let testFlightDiagnostic {
                    AdDebugPanel(
                        lines: [testFlightDiagnostic] + consent.diagnosticLines + [
                            "Banner: waiting for consent/SDK readiness or layout",
                            "Banner gate: mayLoadBanner=\(consent.mayLoadBanner), width=\(width) pt",
                        ])
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) {
            floor($0.size.width)
        } action: {
            width = $0
            liveRequestNumber += 1
            failedLiveRequest = nil
        }
        .onChange(of: consent.mayLoadBanner) { _, mayLoadBanner in
            if !mayLoadBanner {
                liveRequestNumber += 1
                failedLiveRequest = nil
            }
        }
    }

    private func liveComparison(testFlightDiagnostic: String) -> some View {
        let validatedID = validatedLiveAdUnitID
        let currentRequest = liveAdUnitID.map {
            LiveBannerIdentity(width: width, adUnitID: $0, requestNumber: liveRequestNumber)
        }
        let canRetry = currentRequest != nil && currentRequest == failedLiveRequest

        return VStack(alignment: .leading, spacing: 8) {
            Text("本番広告")
                .font(.subheadline.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            TextField("本番バナー広告ユニット ID", text: $liveAdUnitInput)
                .keyboardType(.asciiCapable)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textFieldStyle(.roundedBorder)
            Button("本番広告を読み込む") {
                guard let validatedID else { return }
                liveAdUnitID = validatedID
                liveRequestNumber += 1
                failedLiveRequest = nil
            }
            .disabled(validatedID == nil || (validatedID == liveAdUnitID && !canRetry))
            if !liveAdUnitInput.isEmpty && validatedID == nil {
                Text("この AdMob アプリと同じパブリッシャーのバナー広告ユニット ID を入力してください。")
                    .font(.footnote)
            }
            if let currentRequest {
                AdaptiveBanner(
                    width: width, testFlightDiagnostic: testFlightDiagnostic,
                    consentLines: consent.diagnosticLines, adUnitID: currentRequest.adUnitID
                ) { didFail in
                    guard currentRequest.requestNumber == liveRequestNumber, currentRequest.width == width else {
                        return
                    }
                    failedLiveRequest = didFail ? currentRequest : nil
                }
                .id(currentRequest)
            }
        }
    }

    private struct LiveBannerIdentity: Hashable {
        let width: CGFloat
        let adUnitID: String
        let requestNumber: Int
    }
}

@MainActor
private var adLabel: some View {
    Text("広告")
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityIdentifier("overview-ad-label")
}

/// This panel is shown only when the TestFlight banner is unavailable.
struct AdDebugPanel: View {
    let lines: [String]

    private var report: [String] {
        let bundle = Bundle.main
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"
        return [
            "KASANE \(version) (\(build)), bundle: \(bundle.bundleIdentifier ?? "unknown")",
            "Device: \(UIDevice.current.model), iOS \(UIDevice.current.systemVersion)",
        ] + lines
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("AdMob診断（TestFlight限定）", systemImage: "ladybug")
                .font(.subheadline.weight(.semibold))
            Button {
                UIPasteboard.general.string = report.joined(separator: "\n")
            } label: {
                Label("診断情報をコピー", systemImage: "doc.on.doc")
            }
            .font(.caption)
            .buttonStyle(.bordered)
            ForEach(Array(report.enumerated()), id: \.offset) { entry in
                Text(entry.element)
                    .font(.caption.monospaced())
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 140, alignment: .leading)
        .padding(14)
        .background(.quaternary)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .accessibilityIdentifier("admob-testflight-debug-panel")
    }
}

private struct AdaptiveBanner: View {
    static let demoAdUnitID = "ca-app-pub-3940256099942544/2435281174"

    let width: CGFloat
    let testFlightDiagnostic: String?
    let consentLines: [String]
    var adUnitID = Self.demoAdUnitID
    var onLoadResult: ((Bool) -> Void)?
    @State private var height: CGFloat = 0
    @State private var bannerDiagnostics = ["Banner: preparing ad request"]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if height > 0 { adLabel }
            GoogleBanner(
                width: width, adUnitID: adUnitID, collectsDiagnostics: testFlightDiagnostic != nil,
                height: $height, bannerDiagnostics: $bannerDiagnostics, onLoadResult: onLoadResult
            )
            .frame(width: width, height: height)
            .clipped()
            .accessibilityHidden(height == 0)
            .allowsHitTesting(height > 0)
            if height == 0, let testFlightDiagnostic {
                AdDebugPanel(lines: [testFlightDiagnostic] + consentLines + bannerDiagnostics)
            }
        }
    }
}

private struct GoogleBanner: UIViewRepresentable {
    let width: CGFloat
    let adUnitID: String
    let collectsDiagnostics: Bool
    @Binding var height: CGFloat
    @Binding var bannerDiagnostics: [String]
    let onLoadResult: ((Bool) -> Void)?

    func makeUIView(context: Context) -> BannerView {
        let maxHeight: CGFloat = 60
        let banner = BannerView(adSize: inlineAdaptiveBanner(width: width, maxHeight: maxHeight))
        banner.adUnitID = adUnitID
        banner.delegate = context.coordinator
        let canRequestAds = ConsentInformation.shared.canRequestAds
        context.coordinator.prepareDiagnostics(
            for: banner, width: width, maxHeight: maxHeight, canRequestAds: canRequestAds
        )
        if canRequestAds {
            banner.load(Request())
        }
        return banner
    }

    func updateUIView(_ uiView: BannerView, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(
            collectsDiagnostics: collectsDiagnostics, height: $height, bannerDiagnostics: $bannerDiagnostics,
            onLoadResult: onLoadResult
        )
    }

    @MainActor
    final class Coordinator: NSObject, BannerViewDelegate {
        private let collectsDiagnostics: Bool
        private let onLoadResult: ((Bool) -> Void)?
        @Binding var height: CGFloat
        @Binding var bannerDiagnostics: [String]
        private var requestLines: [String] = []
        private var requestStart: ContinuousClock.Instant?
        private var didReceiveCallback = false

        init(
            collectsDiagnostics: Bool, height: Binding<CGFloat>, bannerDiagnostics: Binding<[String]>,
            onLoadResult: ((Bool) -> Void)?
        ) {
            self.collectsDiagnostics = collectsDiagnostics
            self.onLoadResult = onLoadResult
            _height = height
            _bannerDiagnostics = bannerDiagnostics
        }

        func prepareDiagnostics(for banner: BannerView, width: CGFloat, maxHeight: CGFloat, canRequestAds: Bool) {
            guard collectsDiagnostics else { return }
            let sdk = MobileAds.shared
            let version = sdk.versionNumber
            let applicationID = Bundle.main.object(forInfoDictionaryKey: "GADApplicationIdentifier") as? String
            let consent = ConsentInformation.shared
            requestLines = [
                "GMA SDK: \(version.majorVersion).\(version.minorVersion).\(version.patchVersion)",
                "GMA app ID: \(applicationID ?? "missing")",
                "UMP at load: canRequestAds=\(canRequestAds), consentStatus=\(consent.consentStatus), privacyOptions=\(consent.privacyOptionsRequirementStatus)",
                "Banner ad unit: \(banner.adUnitID ?? "missing")",
                "Banner format: inline adaptive, width=\(width) pt, maxHeight=\(maxHeight) pt",
                "Banner before load: attached=\(banner.window != nil), rootViewController set=\(banner.rootViewController != nil)",
            ]
            for (name, adapter) in sdk.initializationStatus.adapterStatusesByClassName.sorted(by: { $0.key < $1.key }) {
                requestLines.append(
                    "GMA adapter \(name): \(adapter.state), \(adapter.latency) s, \(adapter.description)")
            }
            if canRequestAds {
                requestLines.append("Banner request started: \(Date.now.ISO8601Format())")
                requestStart = .now
            } else {
                requestLines.append("Banner: request skipped because UMP blocked requests at load")
            }
            // makeUIView runs during a SwiftUI update. Publish the initial report after it returns.
            Task { @MainActor [weak self] in
                guard let self, !didReceiveCallback else { return }
                bannerDiagnostics = requestLines
            }
        }

        func bannerViewDidReceiveAd(_ bannerView: BannerView) {
            height = max(0, bannerView.intrinsicContentSize.height)
            onLoadResult?(false)
            if collectsDiagnostics {
                didReceiveCallback = true
                bannerDiagnostics =
                    requestLines + callbackLines(for: bannerView) + [
                        "Banner: loaded; displayed height=\(height) pt",
                        responseLine(bannerView.responseInfo),
                    ]
            }
        }

        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
            height = 0
            onLoadResult?(true)
            guard collectsDiagnostics else { return }
            didReceiveCallback = true
            let nsError = error as NSError
            let responseInfo = nsError.userInfo[GADErrorUserInfoKeyResponseInfo] as? ResponseInfo
            let underlyingError = nsError.userInfo[NSUnderlyingErrorKey] as? NSError
            bannerDiagnostics =
                requestLines + callbackLines(for: bannerView) + [
                    "Banner error: \(nsError.domain) (\(nsError.code)): \(nsError.localizedDescription)",
                    "Underlying error: \(underlyingError.map { String(describing: $0) } ?? "unavailable")",
                    "SDK error details: \(nsError)",
                    responseLine(responseInfo),
                ]
        }

        private func callbackLines(for banner: BannerView) -> [String] {
            let elapsed = requestStart.map { String(describing: $0.duration(to: .now)) } ?? "unavailable"
            return [
                "Banner callback: \(Date.now.ISO8601Format()), elapsed=\(elapsed)",
                "Banner at callback: bounds=\(banner.bounds.size), intrinsicSize=\(banner.intrinsicContentSize), attached=\(banner.window != nil), rootViewController set=\(banner.rootViewController != nil)",
            ]
        }

        private func responseLine(_ info: ResponseInfo?) -> String {
            guard let info else { return "GMA response info: unavailable" }
            return
                "GMA response ID: \(info.responseIdentifier ?? "unavailable")\nGMA response details: \(info.dictionaryRepresentation)"
        }
    }
}
