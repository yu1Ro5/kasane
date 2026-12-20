import GoogleMobileAds
import SwiftUI
import UIKit
import UserMessagingPlatform

struct AdBannerView: View {
    let configuration: AdConfigurationResolution
    let consent: AdConsentManager
    @Environment(\.scenePhase) private var scenePhase
    @State private var width: CGFloat = 0
    @State private var isShowingAdInfo = false

    private var showConsentDiagnostic: Bool {
        configuration.mode == .off
            || (!consent.isBusy && (consent.diagnosticError != nil || consent.diagnosticCanRequestAds == false))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if configuration.mode == .stub && width >= AdSizeBanner.size.width {
                VStack(spacing: 8) {
                    adLabel
                    Text("テストバナー")
                        .frame(width: AdSizeBanner.size.width, height: AdSizeBanner.size.height)
                        .background(.quaternary)
                    adInformationButton
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 22)
            } else if let adUnitID = configuration.mode.adUnitID,
                consent.mayLoadBanner, width >= AdSizeBanner.size.width
            {
                BannerSlot(
                    adUnitID: adUnitID,
                    testFlightDiagnostic: configuration.testFlightDiagnostic,
                    consentLines: consent.diagnosticLines,
                    allowsAdInteraction: configuration.mode != .testFlight,
                    canStartRequest: scenePhase == .active,
                    adInformationButton: adInformationButton
                )
            } else if let diagnostic = configuration.testFlightDiagnostic, showConsentDiagnostic {
                AdDebugPanel(lines: [diagnostic] + consent.diagnosticLines)
                    .padding(.top, 22)
            }
            if consent.needsPrivacyOptions {
                Button("広告のプライバシー設定") {
                    Task { await consent.showPrivacyOptions() }
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .disabled(consent.isBusy)
                .padding(.top, 12)
                if consent.optionsFailed {
                    Text("設定を開けませんでした。もう一度お試しください。")
                        .font(.footnote)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) {
            $0.size.width
        } action: {
            width = $0
        }
        .sheet(isPresented: $isShowingAdInfo) {
            AdInformationView()
        }
    }

    private var adInformationButton: some View {
        Button("この広告について・報告") { isShowingAdInfo = true }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .padding(.top, 8)
    }
}

@MainActor
private var adLabel: some View {
    Text("広告")
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityIdentifier("overview-ad-label")
}

private struct AdInformationView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("広告の選び方") {
                    Text("KASANEはパーソナライズ広告を無効にしています。広告の選択には、GoogleがIPアドレスから推定する大まかな地域などが使われる場合があります。")
                    Text(
                        "KASANEのトレーニング記録やHealthKitのデータは広告の選択に使いません。広告にAdChoicesのアイコンが表示される場合は、その広告に関するGoogleの情報を確認できます。"
                    )
                }
                Section("不適切な広告を報告") {
                    Text("表示日時、広告の内容、報告理由をお知らせください。年齢にふさわしくない広告も報告できます。")
                    if let url = URL(string: "mailto:chips.fishier-4u@icloud.com?subject=KASANE%20Ad%20Report") {
                        Link("メールで報告", destination: url)
                    }
                    Text("chips.fishier-4u@icloud.com")
                        .textSelection(.enabled)
                }
            }
            .navigationTitle("この広告について")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
    }
}

private struct BannerSlot<AdInformationButton: View>: View {
    let adUnitID: String
    let testFlightDiagnostic: String?
    let consentLines: [String]
    let allowsAdInteraction: Bool
    let canStartRequest: Bool
    let adInformationButton: AdInformationButton
    @State private var loaded = false
    @State private var failure: [String]?

    var body: some View {
        VStack(spacing: 6) {
            if loaded { adLabel.padding(.top, 22) }
            if failure == nil {
                GoogleBanner(
                    adUnitID: adUnitID,
                    canStartRequest: canStartRequest,
                    onResult: { lines in
                        loaded = lines == nil
                        failure = lines
                    }
                )
                .frame(width: AdSizeBanner.size.width, height: AdSizeBanner.size.height)
                .frame(height: loaded ? AdSizeBanner.size.height : 0)
                .clipped()
                .opacity(loaded ? 1 : 0)
                .accessibilityHidden(!loaded || !allowsAdInteraction)
                .allowsHitTesting(loaded && allowsAdInteraction)
            }
            if loaded { adInformationButton }
            if let failure, let testFlightDiagnostic {
                AdDebugPanel(lines: [testFlightDiagnostic] + consentLines + failure)
                    .padding(.top, 22)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

private struct GoogleBanner: UIViewRepresentable {
    let adUnitID: String
    let canStartRequest: Bool
    let onResult: ([String]?) -> Void

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: AdSizeBanner)
        banner.frame = CGRect(origin: .zero, size: AdSizeBanner.size)
        banner.adUnitID = adUnitID
        banner.delegate = context.coordinator
        return banner
    }

    func updateUIView(_ banner: BannerView, context: Context) {
        guard canStartRequest, !context.coordinator.didRequest else { return }
        context.coordinator.didRequest = true
        Task { @MainActor [weak banner, weak coordinator = context.coordinator] in
            guard let banner, let coordinator, !coordinator.isDismantled else { return }
            guard UIApplication.shared.applicationState == .active else {
                coordinator.didRequest = false
                return
            }
            guard ConsentInformation.shared.canRequestAds else {
                coordinator.onResult(["Banner: UMP blocked the request"])
                return
            }
            banner.load(Request())
        }
    }

    static func dismantleUIView(_ banner: BannerView, coordinator: Coordinator) {
        coordinator.isDismantled = true
        banner.delegate = nil
    }

    func makeCoordinator() -> Coordinator { Coordinator(onResult: onResult) }

    @MainActor
    final class Coordinator: NSObject, BannerViewDelegate {
        let onResult: ([String]?) -> Void
        var didRequest = false
        var isDismantled = false

        init(onResult: @escaping ([String]?) -> Void) {
            self.onResult = onResult
        }

        func bannerViewDidReceiveAd(_ bannerView: BannerView) {
            guard !isDismantled else { return }
            onResult(nil)
        }

        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
            guard !isDismantled else { return }
            let error = error as NSError
            let response = error.userInfo[GADErrorUserInfoKeyResponseInfo] as? ResponseInfo
            onResult([
                "Banner ad unit: \(bannerView.adUnitID ?? "unknown") (320 × 50 pt)",
                "Banner error: \(error.domain) (\(error.code)): \(error.localizedDescription)",
                "Response ID: \(response?.responseIdentifier ?? "unavailable")",
            ])
        }
    }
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
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.quaternary)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .accessibilityIdentifier("admob-testflight-debug-panel")
    }
}
