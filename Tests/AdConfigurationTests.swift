import StoreKit
import XCTest

@testable import KASANE

final class AdConfigurationTests: XCTestCase {
    func testLocalEnvironmentsCannotUseProductionUnits() {
        func resolve(_ arguments: [String], debug: Bool = true, simulator: Bool = false, ci: Bool = false)
            -> AdConfiguration?
        {
            AdConfiguration.localMode(arguments: arguments, isDebug: debug, isSimulator: simulator, isCI: ci)
        }
        let optIn = ["--enable-admob-test-banner"]
        XCTAssertEqual(resolve([]), .off)
        XCTAssertEqual(resolve(optIn), .googleTest)
        XCTAssertEqual(resolve(optIn, ci: true), .off)
        XCTAssertEqual(resolve(optIn, debug: false, simulator: true), .off)
        XCTAssertEqual(resolve(["--ui-testing"] + optIn, debug: false), .off)
        XCTAssertEqual(resolve(["--ui-testing", "--stub-overview-banner"] + optIn, ci: true), .stub)
        XCTAssertNil(resolve(optIn, debug: false))
        XCTAssertNil(AdConfiguration.stub.adUnitID)
        XCTAssertNil(AdConfiguration.off.adUnitID)
        XCTAssertEqual(AdConfiguration.googleTest.adUnitID, "ca-app-pub-3940256099942544/2934735716")
    }

    func testVersionApprovalsAreIndependentAndUseTheSameUnit() {
        let testFlight = resolve(.sandbox, testFlight: "0.1.5")
        let appStore = resolve(.production, appStore: "0.1.5")
        XCTAssertEqual(testFlight.mode, .testFlight)
        XCTAssertNotNil(testFlight.testFlightDiagnostic)
        XCTAssertEqual(appStore.mode, .appStore)
        XCTAssertNil(appStore.testFlightDiagnostic)
        XCTAssertEqual(testFlight.mode.adUnitID, "ca-app-pub-6618364445291146/3680895441")
        XCTAssertEqual(appStore.mode.adUnitID, testFlight.mode.adUnitID)
        XCTAssertEqual(resolve(.production, testFlight: "0.1.5").mode, .off)
        let disabledTestFlight = resolve(.sandbox, appStore: "0.1.5")
        XCTAssertEqual(disabledTestFlight.mode, .off)
        XCTAssertNil(disabledTestFlight.testFlightDiagnostic)
    }

    func testReleaseConfigurationEnablesAdsForVersion015() {
        for (environment, mode): (AppStore.Environment, AdConfiguration) in [
            (.sandbox, .testFlight), (.production, .appStore),
        ] {
            let resolution = AdConfiguration.resolveDistribution(
                environment: environment, verified: true, version: "0.1.5",
                applicationID: AdConfiguration.kasaneApplicationID
            )
            XCTAssertEqual(resolution.mode, mode)
            XCTAssertEqual(resolution.mode.adUnitID, "ca-app-pub-6618364445291146/3680895441")
            XCTAssertEqual(resolution.testFlightDiagnostic != nil, mode == .testFlight)
        }
    }

    func testUnapprovedUnknownOrUnverifiedDistributionsAreOff() {
        for environment: AppStore.Environment? in [.sandbox, .production, .xcode, nil] {
            XCTAssertEqual(resolve(environment).mode, .off)
            XCTAssertEqual(resolve(environment, version: nil, testFlight: "0.1.5", appStore: "0.1.5").mode, .off)
            XCTAssertEqual(resolve(environment, testFlight: "0.1.6", appStore: "0.1.4").mode, .off)
            XCTAssertEqual(
                resolve(environment, verified: false, testFlight: "0.1.5", appStore: "0.1.5").mode, .off)
            XCTAssertEqual(
                resolve(environment, applicationID: "other", testFlight: "0.1.5", appStore: "0.1.5").mode, .off)
        }
        XCTAssertEqual(resolve(.xcode, testFlight: "0.1.5", appStore: "0.1.5").mode, .off)
        XCTAssertTrue(resolve(.sandbox, verified: false).testFlightDiagnostic?.contains("unverified") == true)
        XCTAssertNil(resolve(.production, verified: false).testFlightDiagnostic)
    }

    private func resolve(
        _ environment: AppStore.Environment?,
        verified: Bool = true,
        version: String? = "0.1.5",
        applicationID: String? = AdConfiguration.kasaneApplicationID,
        testFlight: String? = nil,
        appStore: String? = nil
    ) -> AdConfigurationResolution {
        AdConfiguration.resolveDistribution(
            environment: environment, verified: verified, version: version, applicationID: applicationID,
            testFlightVersion: testFlight, appStoreVersion: appStore
        )
    }
}
