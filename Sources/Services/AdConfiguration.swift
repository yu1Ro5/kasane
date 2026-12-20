import Foundation
import StoreKit

struct AdConfigurationResolution {
    let mode: AdConfiguration
    var testFlightDiagnostic: String? = nil
}

enum AdConfiguration: Equatable {
    case off, stub, googleTest, testFlight, appStore

    static let kasaneApplicationID = "ca-app-pub-6618364445291146~2260915290"

    // Set each to the exact approved marketing version in a release PR.
    // The TestFlight value is an operator attestation, since the SDK cannot read AdMob test mode.
    private static let testFlightApprovedVersion: String? = nil
    private static let appStoreApprovedVersion: String? = nil

    var adUnitID: String? {
        switch self {
        case .off, .stub: nil
        case .googleTest: "ca-app-pub-3940256099942544/2934735716"
        case .testFlight, .appStore: "ca-app-pub-6618364445291146/3680895441"
        }
    }

    static func localMode(arguments: [String], isDebug: Bool, isSimulator: Bool, isCI: Bool) -> Self? {
        if arguments.contains("--ui-testing") {
            return arguments.contains("--stub-overview-banner") ? .stub : .off
        }
        if isCI { return .off }
        if isDebug {
            return arguments.contains("--enable-admob-test-banner") ? .googleTest : .off
        }
        return isSimulator ? .off : nil
    }

    static func current() async -> AdConfigurationResolution {
        let process = ProcessInfo.processInfo
        if let mode = localMode(
            arguments: process.arguments,
            isDebug: isDebugBuild,
            isSimulator: isSimulator,
            isCI: process.environment["CI"] != nil || process.environment["CI_XCODE_CLOUD"] != nil
        ) {
            return AdConfigurationResolution(mode: mode)
        }

        do {
            switch try await AppTransaction.shared {
            case .verified(let transaction):
                let bundle = Bundle.main
                return resolveDistribution(
                    environment: transaction.environment, verified: true,
                    version: bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
                    applicationID: bundle.object(forInfoDictionaryKey: "GADApplicationIdentifier") as? String,
                    testFlightVersion: testFlightApprovedVersion, appStoreVersion: appStoreApprovedVersion
                )
            case .unverified(let transaction, let error):
                return resolveDistribution(
                    environment: transaction.environment, verified: false,
                    failure: "StoreKit verification failed: \(error.localizedDescription)"
                )
            }
        } catch {
            // A receipt hint can surface diagnostics but cannot authorize ads.
            let sandboxReceipt = Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
            return resolveDistribution(
                environment: sandboxReceipt ? .sandbox : nil, verified: false,
                failure: "StoreKit lookup failed: \(error.localizedDescription)"
            )
        }
    }

    static func resolveDistribution(
        environment: AppStore.Environment?,
        verified: Bool,
        version: String? = nil,
        applicationID: String? = nil,
        testFlightVersion: String? = nil,
        appStoreVersion: String? = nil,
        failure: String? = nil
    ) -> AdConfigurationResolution {
        let sandbox = environment == .sandbox
        guard verified else {
            return AdConfigurationResolution(
                mode: .off,
                testFlightDiagnostic: sandbox ? (failure ?? "StoreKit: sandbox transaction unverified") : nil
            )
        }
        let matchesApplication = applicationID == kasaneApplicationID
        if sandbox {
            guard let testFlightVersion else { return AdConfigurationResolution(mode: .off) }
            let enabled = matchesApplication && version == testFlightVersion
            return AdConfigurationResolution(
                mode: enabled ? .testFlight : .off,
                testFlightDiagnostic: enabled
                    ? "StoreKit: verified sandbox; AdMob test mode attested for \(testFlightVersion)"
                    : "StoreKit: verified sandbox; ad gate closed (version approval or app ID)"
            )
        }
        let enabled =
            environment == .production && matchesApplication && version != nil && version == appStoreVersion
        return AdConfigurationResolution(mode: enabled ? .appStore : .off)
    }

    private static var isDebugBuild: Bool {
        #if DEBUG
            true
        #else
            false
        #endif
    }

    private static var isSimulator: Bool {
        #if targetEnvironment(simulator)
            true
        #else
            false
        #endif
    }
}
