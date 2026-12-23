import XCTest
@testable import StrandAnalytics

final class SignalLabTests: XCTestCase {

    /// Deterministic pseudo-random R-R series around 850 ms.
    private func series(count: Int, seed: UInt64 = 42) -> [Double] {
        var state = seed
        return (0..<count).map { _ in
            state = state &* 6364136223846793005 &+ 1442695040888963407
            let unit = Double((state >> 33) % 1000) / 1000.0  // 0..<1
            return 800 + unit * 100
        }
    }

    func testCleanSeriesGradesA() {
        let report = SignalLab.quality(rrMs: series(count: 300))
        XCTAssertEqual(report.grade, .a)
        XCTAssertEqual(report.artefactCount, 0)
    }

    func testTooFewBeatsRejects() {
        let report = SignalLab.quality(rrMs: series(count: 10))
        XCTAssertEqual(report.grade, .reject)
    }

    func testArtefactHeavySeriesRejects() {
        var rr = series(count: 200)
        for i in stride(from: 0, to: rr.count, by: 4) { rr[i] = 250 }
        let report = SignalLab.quality(rrMs: rr)
        XCTAssertEqual(report.grade, .reject)
        XCTAssertGreaterThan(report.artefactFraction, 0.15)
    }

    func testCleanedRemovesArtefacts() {
        var rr = series(count: 100)
        rr[10] = 250
        rr[50] = 2500
        let cleaned = SignalLab.cleaned(rrMs: rr)
        XCTAssertLessThan(cleaned.count, rr.count)
        XCTAssertTrue(cleaned.allSatisfy { $0 >= 300 && $0 <= 2000 })
    }

    func testNonlinearOnCleanSeries() {
        let report = SignalLab.nonlinear(rrMs: series(count: 400))
        XCTAssertNotNil(report.dfaAlpha1)
        XCTAssertNotNil(report.sampleEntropy)
        if let alpha = report.dfaAlpha1 {
            // Uncorrelated noise sits near 0.5; allow a wide sanity band.
            XCTAssertGreaterThan(alpha, 0.1)
            XCTAssertLessThan(alpha, 1.1)
        }
        if let entropy = report.sampleEntropy {
            XCTAssertGreaterThan(entropy, 0)
        }
    }

    func testNonlinearNilOnRejectedWindow() {
        let report = SignalLab.nonlinear(rrMs: Array(repeating: 250.0, count: 200))
        XCTAssertNil(report.dfaAlpha1)
        XCTAssertNil(report.sampleEntropy)
        XCTAssertEqual(report.quality.grade, .reject)
    }

    func testConstantSeriesHasNoEntropy() {
        // Zero variance: r = 0, sample entropy is undefined, must be nil.
        let report = SignalLab.nonlinear(rrMs: Array(repeating: 850.0, count: 200))
        XCTAssertNil(report.sampleEntropy)
    }
}
