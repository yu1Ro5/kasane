import GoogleMobileAds
import SwiftUI
import UIKit
import UserMessagingPlatform

struct AdBannerView: View {
    let mode: AdConfiguration
    let consent: AdConsentManager
    /// Only populated for TestFlight. Never show this in an App Store release.
    let testFlightDiagnostic: String?
    let productionUnitTestEnabled: Bool
    @Environment(\.scenePhase) private var scenePhase
    let liveBanner: LiveAdBannerViewModel
    @State private var width: CGFloat = 0
    @State private var demoStatus = "待機中"

    private var canTestProductionUnit: Bool {
        productionUnitTestEnabled && mode == .googleTest && consent.mayLoadBanner
            && consent.diagnosticSDKStarted && scenePhase == .active && width >= AdSizeBanner.size.width
    }

    private var sdkTestDeviceConfigured: Bool {
        guard consent.diagnosticSDKStarted else { return false }
        return !(MobileAds.shared.requestConfiguration.testDeviceIdentifiers ?? []).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if mode == .googleTest && consent.needsPrivacyOptions {
                Button {
                    liveBanner.discardBanner()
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
                if consent.mayLoadBanner && width >= AdSizeBanner.size.width {
                    if testFlightDiagnostic != nil {
                        Text("Googleのテスト広告")
                            .font(.subheadline.weight(.semibold))
                            .accessibilityAddTraits(.isHeader)
                    }
                    FixedBanner(
                        testFlightDiagnostic: testFlightDiagnostic,
                        consentLines: consent.diagnosticLines
                    ) { result in
                        demoStatus = result == .loaded ? "表示済み" : "読み込み失敗"
                    }
                } else if let testFlightDiagnostic {
                    AdDebugPanel(
                        lines: [testFlightDiagnostic] + consent.diagnosticLines + [
                            "Banner: waiting for consent/SDK readiness or layout",
                            "Banner gate: mayLoadBanner=\(consent.mayLoadBanner), width=\(width) pt",
                        ])
                }
                if productionUnitTestEnabled, let testFlightDiagnostic {
                    liveComparison(testFlightDiagnostic: testFlightDiagnostic)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) {
            floor($0.size.width)
        } action: { width in
            self.width = width
        }
        .onChange(of: canTestProductionUnit, initial: true) { _, available in
            liveBanner.updateAvailability(available)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
            liveBanner.discardBanner()
        }
        .onDisappear { liveBanner.discardBanner() }
    }

    private func liveComparison(testFlightDiagnostic: String) -> some View {
        @Bindable var liveBanner = liveBanner

        return VStack(alignment: .leading, spacing: 12) {
            Text("本番広告ユニットのテスト")
                .font(.subheadline.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("production-ad-unit-test")
            Text("Google公式テスト広告：\(consent.mayLoadBanner ? demoStatus : "待機中")")
            Text(LiveAdBannerViewModel.productionAdUnitID)
                .font(.caption.monospaced())
                .textSelection(.enabled)

            if liveBanner.stopped {
                Text("検証を停止しました")
                    .accessibilityIdentifier("production-ad-unit-test-stopped")
            } else {
                Text(productionTestStatus)
                    .font(.subheadline)
                Text("広告はタップせず、「Test mode」ラベルを確認してください。ラベルがなければ直ちに検証を停止してください。")
                    .font(.footnote)
                SecureField("このiPhoneのGoogle SDKテスト端末識別子", text: $liveBanner.deviceIdentifier)
                    .keyboardType(.asciiCapable)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textFieldStyle(.roundedBorder)
                Toggle(
                    "対象バージョンのテストモードONとバナーの自動更新OFFを管理画面で確認した",
                    isOn: $liveBanner.consoleSettingsConfirmed)
                Button {
                    guard canTestProductionUnit else { return }
                    liveBanner.load()
                } label: {
                    Text("テスト広告を読み込む").frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                .disabled(!canTestProductionUnit || !liveBanner.canLoad)
                Button(role: .destructive, action: liveBanner.stop) {
                    Text("検証を停止").frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                if canTestProductionUnit, let request = liveBanner.request, liveBanner.loadResult != .failed {
                    if liveBanner.loadResult == .loaded { adLabel }
                    GoogleBanner(
                        adUnitID: LiveAdBannerViewModel.productionAdUnitID,
                        collectsDiagnostics: true, height: .constant(0), bannerDiagnostics: .constant([]),
                        onLoadResult: nil,
                        authorizeProductionLoad: {
                            guard canTestProductionUnit, UIApplication.shared.applicationState == .active,
                                consent.mayLoadBanner, consent.diagnosticSDKStarted,
                                let identifier = liveBanner.consume(request)
                            else { return false }
                            let configuration = MobileAds.shared.requestConfiguration
                            configuration.testDeviceIdentifiers = [identifier]
                            return configuration.testDeviceIdentifiers == [identifier]
                        },
                        onReport: { lines, result in
                            liveBanner.record(lines, result: result, for: request)
                        }
                    )
                    .id(request.id)
                    .frame(width: AdSizeBanner.size.width, height: AdSizeBanner.size.height)
                    .clipped()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
            if liveBanner.request != nil && liveBanner.loadResult == .loaded {
                Button(action: liveBanner.confirmLabel) {
                    Text("「Test mode」ラベルを確認").frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                .disabled(liveBanner.labelConfirmed)
            }
            AdDebugPanel(
                lines: [testFlightDiagnostic] + consent.diagnosticLines + [
                    "Ad mode: production ad unit test (manual)",
                    "Verification build/version and StoreKit verified: true",
                    "Load gate (active, layout, UMP, SDK): \(canTestProductionUnit)",
                    "Console settings reported by tester: \(liveBanner.consoleSettingsConfirmed)",
                    "GMA test device configuration present: \(sdkTestDeviceConfigured)",
                    "GMA app ID: \(AdConfiguration.kasaneApplicationID)",
                    "Banner ad unit: \(LiveAdBannerViewModel.productionAdUnitID)",
                    "Banner format: fixed, 320 × 50 pt",
                    "Test mode: unavailable from SDK; label reported by tester: \(liveBanner.labelConfirmed)",
                    "Session stopped: \(liveBanner.stopped)",
                ] + liveBanner.diagnostics)
        }
        .onChange(of: liveBanner.consoleSettingsConfirmed) { _, confirmed in
            if !confirmed { liveBanner.discardBanner() }
        }
        .onChange(of: liveBanner.deviceIdentifier) {
            liveBanner.discardBanner()
        }
    }

    private var productionTestStatus: String {
        guard canTestProductionUnit else { return "同意・SDKの準備、画面幅、またはフォアグラウンドへの復帰を待っています" }
        guard liveBanner.request != nil else { return "手動読み込み待ち" }
        switch liveBanner.loadResult {
        case .loaded:
            return liveBanner.labelConfirmed ? "ラベルを目視確認済み" : "読み込み成功。ラベルを確認してください"
        case .failed:
            return "読み込み失敗。診断情報を確認して再試行できます"
        case nil:
            return "読み込み中"
        }
    }
}

@MainActor
private var adLabel: some View {
    Text("広告")
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityIdentifier("overview-ad-label")
}

/// Diagnostic information for TestFlight builds.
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

private struct FixedBanner: View {
    let testFlightDiagnostic: String?
    let consentLines: [String]
    var onLoadResult: ((LiveAdBannerViewModel.LoadResult) -> Void)?
    @State private var height: CGFloat = 0
    @State private var bannerDiagnostics = ["Banner: preparing ad request"]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if height > 0 { adLabel }
            GoogleBanner(
                adUnitID: LiveAdBannerViewModel.demoAdUnitID, collectsDiagnostics: testFlightDiagnostic != nil,
                height: $height, bannerDiagnostics: $bannerDiagnostics, onLoadResult: onLoadResult
            )
            .frame(width: AdSizeBanner.size.width, height: AdSizeBanner.size.height)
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
    let adUnitID: String
    let collectsDiagnostics: Bool
    @Binding var height: CGFloat
    @Binding var bannerDiagnostics: [String]
    let onLoadResult: ((LiveAdBannerViewModel.LoadResult) -> Void)?
    var authorizeProductionLoad: (() -> Bool)?
    var onReport: (([String], LiveAdBannerViewModel.LoadResult?) -> Void)?

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: AdSizeBanner)
        banner.frame = CGRect(origin: .zero, size: AdSizeBanner.size)
        banner.adUnitID = adUnitID
        banner.delegate = context.coordinator
        if adUnitID == LiveAdBannerViewModel.productionAdUnitID {
            banner.isUserInteractionEnabled = false
            banner.accessibilityElementsHidden = true
        }
        let canRequestAds = ConsentInformation.shared.canRequestAds
        let authorized =
            canRequestAds
            && (adUnitID == LiveAdBannerViewModel.demoAdUnitID || authorizeProductionLoad?() == true)
        context.coordinator.prepareDiagnostics(for: banner, authorized: authorized)
        if authorized {
            banner.load(Request())
        }
        return banner
    }

    func updateUIView(_ uiView: BannerView, context: Context) {}

    static func dismantleUIView(_ uiView: BannerView, coordinator: Coordinator) {
        coordinator.isDismantled = true
        uiView.delegate = nil
        uiView.removeFromSuperview()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(
            collectsDiagnostics: collectsDiagnostics, height: $height, bannerDiagnostics: $bannerDiagnostics,
            onLoadResult: onLoadResult, onReport: onReport
        )
    }

    @MainActor
    final class Coordinator: NSObject, BannerViewDelegate {
        private let collectsDiagnostics: Bool
        private let onLoadResult: ((LiveAdBannerViewModel.LoadResult) -> Void)?
        private let onReport: (([String], LiveAdBannerViewModel.LoadResult?) -> Void)?
        var isDismantled = false
        @Binding var height: CGFloat
        @Binding var bannerDiagnostics: [String]
        private var requestLines: [String] = []
        private var requestStart: ContinuousClock.Instant?
        private var didReceiveCallback = false

        init(
            collectsDiagnostics: Bool, height: Binding<CGFloat>, bannerDiagnostics: Binding<[String]>,
            onLoadResult: ((LiveAdBannerViewModel.LoadResult) -> Void)?,
            onReport: (([String], LiveAdBannerViewModel.LoadResult?) -> Void)?
        ) {
            self.collectsDiagnostics = collectsDiagnostics
            self.onLoadResult = onLoadResult
            self.onReport = onReport
            _height = height
            _bannerDiagnostics = bannerDiagnostics
        }

        func prepareDiagnostics(for banner: BannerView, authorized: Bool) {
            guard collectsDiagnostics else { return }
            let sdk = MobileAds.shared
            let version = sdk.versionNumber
            let applicationID = Bundle.main.object(forInfoDictionaryKey: "GADApplicationIdentifier") as? String
            let consent = ConsentInformation.shared
            requestLines = [
                "GMA SDK: \(version.majorVersion).\(version.minorVersion).\(version.patchVersion)",
                "GMA app ID: \(applicationID ?? "missing")",
                "UMP at load: canRequestAds=\(consent.canRequestAds), consentStatus=\(consent.consentStatus), privacyOptions=\(consent.privacyOptionsRequirementStatus)",
                "Banner ad unit: \(banner.adUnitID ?? "missing")",
                "Banner format: fixed, 320 × 50 pt",
                "Banner before load: bounds=\(banner.bounds.size), attached=\(banner.window != nil), rootViewController set=\(banner.rootViewController != nil)",
            ]
            for (name, adapter) in sdk.initializationStatus.adapterStatusesByClassName.sorted(by: { $0.key < $1.key }) {
                requestLines.append(
                    "GMA adapter \(name): \(adapter.state), \(adapter.latency) s, \(adapter.description)")
            }
            if authorized {
                requestLines.append("Banner request started: \(Date.now.ISO8601Format())")
                requestStart = .now
            } else {
                requestLines.append("Banner: request skipped (authorization gate closed)")
            }
            // makeUIView runs during a SwiftUI update. Publish the initial report after it returns.
            Task { @MainActor [weak self] in
                guard let self, !isDismantled, !didReceiveCallback else { return }
                publish(requestLines, result: authorized ? nil : .failed)
            }
        }

        func bannerViewDidReceiveAd(_ bannerView: BannerView) {
            guard !isDismantled else { return }
            let displayedHeight = max(0, bannerView.intrinsicContentSize.height)
            height = displayedHeight
            onLoadResult?(.loaded)
            if collectsDiagnostics {
                didReceiveCallback = true
                publish(
                    requestLines + callbackLines(for: bannerView) + [
                        "Banner: loaded; displayed height=\(displayedHeight) pt",
                        responseLine(bannerView.responseInfo),
                    ], result: .loaded)
            }
        }

        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
            guard !isDismantled else { return }
            height = 0
            onLoadResult?(.failed)
            guard collectsDiagnostics else { return }
            didReceiveCallback = true
            let nsError = error as NSError
            let responseInfo = nsError.userInfo[GADErrorUserInfoKeyResponseInfo] as? ResponseInfo
            let underlyingError = nsError.userInfo[NSUnderlyingErrorKey] as? NSError
            publish(
                requestLines + callbackLines(for: bannerView) + [
                    "Banner error: \(nsError.domain) (\(nsError.code))",
                    "Underlying error: \(underlyingError.map { "\($0.domain) (\($0.code))" } ?? "unavailable")",
                    responseLine(responseInfo),
                ], result: .failed)
        }

        private func publish(_ lines: [String], result: LiveAdBannerViewModel.LoadResult?) {
            bannerDiagnostics = lines
            onReport?(lines, result)
        }

        private func callbackLines(for banner: BannerView) -> [String] {
            let elapsed = requestStart.map { String(describing: $0.duration(to: .now)) } ?? "unavailable"
            return [
                "Banner callback: \(Date.now.ISO8601Format()), elapsed=\(elapsed)",
                "Banner at callback: bounds=\(banner.bounds.size), intrinsicSize=\(banner.intrinsicContentSize), attached=\(banner.window != nil), rootViewController set=\(banner.rootViewController != nil)",
            ]
        }

        private func errorLine(_ error: NSError) -> String {
            let summary = "\(error.domain) (\(error.code))"
            return onReport == nil ? "\(summary): \(error.localizedDescription)" : summary
        }

        private func responseLine(_ info: ResponseInfo?) -> String {
            guard let info else { return "GMA response info: unavailable" }
            let responseID = "GMA response ID: \(info.responseIdentifier ?? "unavailable")"
            if onReport == nil { return "\(responseID)\nGMA response details: \(info.dictionaryRepresentation)" }
            return
                "\(responseID)\nGMA response adapter: \(info.loadedAdNetworkResponseInfo?.adNetworkClassName ?? "unavailable")"
        }
    }
}
