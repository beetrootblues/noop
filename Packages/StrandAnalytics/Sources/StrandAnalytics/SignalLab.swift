import Foundation

/// Raw Signal Lab analytics: signal-quality grading and nonlinear HRV over an
/// R-R series. Pure and additive — nothing here feeds Charge/Effort/Rest.
///
/// Honesty gates mirror HRVFreqDomain: below minimum beats/span, or when the
/// artefact fraction is too high, results are nil with a stated reason rather
/// than a plausible-looking number. Measurement only, non-clinical.
public enum SignalLab {

    public static let algorithmVersion = "signal-lab-1"

    // MARK: - Signal quality

    public enum QualityGrade: String, Sendable {
        case a = "A"        // clean: artefact fraction <= 2%
        case b = "B"        // usable: <= 5%
        case c = "C"        // poor: <= 15%, interpret with care
        case reject         // > 15% or too few beats: do not score
    }

    public struct QualityReport: Equatable, Sendable {
        public let grade: QualityGrade
        public let beatCount: Int
        public let artefactCount: Int
        public let artefactFraction: Double
        public let spanSeconds: Double
        public let reasons: [String]
    }

    /// Grade an R-R window (milliseconds). An interval is an artefact when it
    /// is physiologically implausible (outside 300–2000 ms) or jumps more
    /// than 20% from its predecessor — the standard ectopic/artefact screen.
    public static func quality(rrMs: [Double]) -> QualityReport {
        let span = rrMs.reduce(0, +) / 1000.0
        guard rrMs.count >= 20 else {
            return QualityReport(grade: .reject, beatCount: rrMs.count,
                                 artefactCount: 0, artefactFraction: 0,
                                 spanSeconds: span,
                                 reasons: ["Fewer than 20 beats"])
        }
        var artefacts = 0
        for i in rrMs.indices {
            let v = rrMs[i]
            if v < 300 || v > 2000 {
                artefacts += 1
            } else if i > 0 {
                let prev = rrMs[i - 1]
                if prev > 0, abs(v - prev) / prev > 0.20 { artefacts += 1 }
            }
        }
        let fraction = Double(artefacts) / Double(rrMs.count)
        let grade: QualityGrade
        var reasons: [String] = []
        switch fraction {
        case ...0.02: grade = .a
        case ...0.05: grade = .b
        case ...0.15:
            grade = .c
            reasons.append("Artefact fraction above 5%")
        default:
            grade = .reject
            reasons.append("Artefact fraction above 15%")
        }
        if span < 60 { reasons.append("Window under 60 seconds") }
        return QualityReport(grade: grade, beatCount: rrMs.count,
                             artefactCount: artefacts,
                             artefactFraction: fraction,
                             spanSeconds: span, reasons: reasons)
    }

    /// R-R series with artefacts removed (same screen as `quality`).
    /// Annotation, not mutation: callers keep the raw series untouched.
    public static func cleaned(rrMs: [Double]) -> [Double] {
        var out: [Double] = []
        out.reserveCapacity(rrMs.count)
        for i in rrMs.indices {
            let v = rrMs[i]
            guard v >= 300, v <= 2000 else { continue }
            if i > 0 {
                let prev = rrMs[i - 1]
                if prev > 0, abs(v - prev) / prev > 0.20 { continue }
            }
            out.append(v)
        }
        return out
    }

    // MARK: - Nonlinear HRV

    public struct NonlinearReport: Equatable, Sendable {
        public let dfaAlpha1: Double?
        public let sampleEntropy: Double?
        public let quality: QualityReport
        public let algorithmVersion: String
    }

    /// Nonlinear HRV over the cleaned series. DFA-alpha1 needs at least 100
    /// beats; sample entropy at least 50. Both nil on a rejected window.
    public static func nonlinear(rrMs: [Double]) -> NonlinearReport {
        let q = quality(rrMs: rrMs)
        guard q.grade != .reject else {
            return NonlinearReport(dfaAlpha1: nil, sampleEntropy: nil,
                                   quality: q, algorithmVersion: algorithmVersion)
        }
        let clean = cleaned(rrMs: rrMs)
        return NonlinearReport(
            dfaAlpha1: clean.count >= 100 ? dfaAlpha1(clean) : nil,
            sampleEntropy: clean.count >= 50 ? sampleEntropy(clean) : nil,
            quality: q, algorithmVersion: algorithmVersion)
    }

    /// Detrended fluctuation analysis, short-term scaling exponent over
    /// window sizes 4–16 beats (Peng et al.). ~0.5 uncorrelated, ~1.0
    /// fractal/pink, ~1.5 strongly correlated.
    static func dfaAlpha1(_ rr: [Double]) -> Double? {
        let n = rr.count
        guard n >= 100 else { return nil }
        let mean = rr.reduce(0, +) / Double(n)
        var integrated: [Double] = []
        integrated.reserveCapacity(n)
        var running = 0.0
        for v in rr {
            running += v - mean
            integrated.append(running)
        }
        var logN: [Double] = []
        var logF: [Double] = []
        for window in 4...16 {
            let segments = n / window
            guard segments >= 2 else { continue }
            var sumSq = 0.0
            var points = 0
            for s in 0..<segments {
                let start = s * window
                // Least-squares line over the segment, then residual RMS.
                let xs = (0..<window).map(Double.init)
                let ys = Array(integrated[start..<(start + window)])
                let mx = xs.reduce(0, +) / Double(window)
                let my = ys.reduce(0, +) / Double(window)
                var num = 0.0, den = 0.0
                for i in 0..<window {
                    num += (xs[i] - mx) * (ys[i] - my)
                    den += (xs[i] - mx) * (xs[i] - mx)
                }
                let slope = den == 0 ? 0 : num / den
                let intercept = my - slope * mx
                for i in 0..<window {
                    let residual = ys[i] - (slope * xs[i] + intercept)
                    sumSq += residual * residual
                    points += 1
                }
            }
            guard points > 0 else { continue }
            let f = (sumSq / Double(points)).squareRoot()
            guard f > 0 else { continue }
            logN.append(log(Double(window)))
            logF.append(log(f))
        }
        guard logN.count >= 4 else { return nil }
        let mx = logN.reduce(0, +) / Double(logN.count)
        let my = logF.reduce(0, +) / Double(logF.count)
        var num = 0.0, den = 0.0
        for i in logN.indices {
            num += (logN[i] - mx) * (logF[i] - my)
            den += (logN[i] - mx) * (logN[i] - mx)
        }
        guard den > 0 else { return nil }
        return num / den
    }

    /// Sample entropy (Richman & Moorman), m = 2, r = 0.2 × SD.
    /// Higher = less predictable beat-to-beat pattern.
    static func sampleEntropy(_ rr: [Double], m: Int = 2) -> Double? {
        let n = rr.count
        guard n >= 50 else { return nil }
        let mean = rr.reduce(0, +) / Double(n)
        let variance = rr.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(n)
        let r = 0.2 * variance.squareRoot()
        guard r > 0 else { return nil }

        func matches(length: Int) -> Int {
            var count = 0
            let templates = n - length
            guard templates > 1 else { return 0 }
            for i in 0..<templates {
                for j in (i + 1)..<templates {
                    var ok = true
                    for k in 0..<length {
                        if abs(rr[i + k] - rr[j + k]) > r { ok = false; break }
                    }
                    if ok { count += 1 }
                }
            }
            return count
        }

        let b = matches(length: m)
        let a = matches(length: m + 1)
        guard b > 0, a > 0 else { return nil }
        return -log(Double(a) / Double(b))
    }
}
