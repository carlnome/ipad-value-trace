import XCTest

final class QYDiagnosticVerificationTests: XCTestCase {
    private func expect(_ value: String, in app: XCUIApplication) {
        let result = app.staticTexts["query-result"]
        let matches = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", value), object: result)
        XCTAssertEqual(XCTWaiter.wait(for: [matches], timeout: 5), .completed)
    }

    func testReadOnlyRoutesOnSimulatedIPad() {
        let app = XCUIApplication()
        app.launch()
        expect("ready", in: app)
        for (button, result) in [
            ("source", "source:reqA"),
            ("calculation", "calculation:round(done / total * 100)"),
            ("branch", "branch:retained-value")
        ] {
            app.buttons[button].tap()
            expect(result, in: app)
        }
    }

    func testWrongRenderIsRejected() {
        let app = XCUIApplication()
        app.launchArguments = ["--wrong-render"]
        app.launch()
        expect("ready", in: app)
        app.buttons["source"].tap()
        expect("QYDiagnosticAdapter:5", in: app)
    }
}
