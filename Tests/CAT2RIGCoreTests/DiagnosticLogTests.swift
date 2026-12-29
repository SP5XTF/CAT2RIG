import XCTest
@testable import CAT2RIGCore

/// Log w pliku i raport do wysłania przez testerów.
final class DiagnosticLogTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("cat2rig-\(UUID().uuidString)")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    func testReportContainsSettingsAndBothLogs() throws {
        let log = DiagnosticLog(directory: dir)
        log.write("Radio odpowiada: 14074000 Hz USB")
        let hamlib = dir.appendingPathComponent("hamlib.log")
        log.flush()
        try Data("rig_open: błąd\n".utf8).write(to: hamlib)

        let text = log.report(header: [("Version", "1.10.2"), ("Radio", "IC-706MKIIG")], hamlibLog: hamlib)
        XCTAssertTrue(text.contains("Version: 1.10.2\nRadio: IC-706MKIIG\n"), text)
        XCTAssertTrue(text.contains("  Radio odpowiada: 14074000 Hz USB\n"), text)
        XCTAssertTrue(text.contains("===== hamlib.log =====\nrig_open: błąd\n"), text)
    }

    func testMissingHamlibLogIsSkipped() {
        let log = DiagnosticLog(directory: dir)
        let text = log.report(header: [], hamlibLog: dir.appendingPathComponent("nie-ma.log"))
        XCTAssertFalse(text.contains("hamlib.log"), text)
    }

    /// Po zawieszeniu tester uruchamia program ponownie – wpisy z poprzedniej sesji muszą zostać.
    func testPreviousSessionIsKept() {
        let first = DiagnosticLog(directory: dir)
        first.write("sesja 1")
        first.flush()
        let second = DiagnosticLog(directory: dir)
        second.write("sesja 2")
        let text = second.report(header: [], hamlibLog: nil)
        XCTAssertTrue(text.contains("sesja 1"), text)
        XCTAssertTrue(text.contains("sesja 2"), text)
    }

    func testRotationLimitsSizeAndKeepsNewest() throws {
        let log = DiagnosticLog(directory: dir, maxBytes: 1000)
        for i in 0..<200 { log.write("wpis \(i).") }
        let text = log.report(header: [], hamlibLog: nil)
        XCTAssertTrue(text.contains("wpis 199."), text)
        XCTAssertTrue(text.contains("wpis 180."), "starsza część też jest w raporcie")
        XCTAssertFalse(text.contains("wpis 0."), text)
        for u in [log.url, log.previousURL] {
            XCTAssertLessThanOrEqual(try Data(contentsOf: u).count, 1000)
        }
    }

    func testTailStartsAtFullLine() throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let f = dir.appendingPathComponent("a.log")
        try Data("pierwsza\ndruga\ntrzecia\n".utf8).write(to: f)
        XCTAssertEqual(DiagnosticLog.tail(of: f, maxBytes: 10), "trzecia\n")
        XCTAssertEqual(DiagnosticLog.tail(of: f, maxBytes: 1000), "pierwsza\ndruga\ntrzecia\n")
    }

    func testHomeDirectoryIsHidden() {
        let log = DiagnosticLog(directory: dir)
        log.write("Szczegółowy log Hamlib: /Users/jan/Library/Logs/CAT2RIG/hamlib.log")
        let text = log.report(header: [], hamlibLog: nil, home: "/Users/jan")
        XCTAssertFalse(text.contains("jan"), text)
        XCTAssertTrue(text.contains("~/Library/Logs/CAT2RIG/hamlib.log"), text)
    }

    func testReportFileName() {
        let name = DiagnosticLog.reportFileName(version: "1.10.2", date: Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertTrue(name.hasPrefix("CAT2RIG-log-1.10.2-20270115-"), name)
        XCTAssertTrue(name.hasSuffix(".txt"), name)
    }
}
