import SwiftUI
import StrandAnalytics
import StrandDesign

/// Raw Signal Lab: the measurements underneath the scores, with their
/// trustworthiness attached. Apple-style grouped layout, plain copy.
/// Measurement only — non-clinical, no diagnosis.
struct SignalLabView: View {
    @EnvironmentObject private var repo: Repository

    @State private var report: SignalLab.NonlinearReport?
    @State private var windowHours = 6
    @State private var loading = true

    var body: some View {
        ScreenScaffold(
            title: "Signal Lab",
            subtitle: "Beat-to-beat measurements and how much to trust them"
        ) {
            VStack(alignment: .leading, spacing: NoopMetrics.sectionSpacing) {
                windowPicker
                qualitySection
                nonlinearSection
                honestySection
            }
        }
        .task(id: windowHours) { await load() }
    }

    private var windowPicker: some View {
        Picker("Window", selection: $windowHours) {
            Text("1 hour").tag(1)
            Text("6 hours").tag(6)
            Text("24 hours").tag(24)
        }
        .pickerStyle(.segmented)
    }

    @ViewBuilder private var qualitySection: some View {
        sectionHeader("Signal quality")
        NoopCard(padding: 0) {
            VStack(spacing: 0) {
                if loading {
                    row("Analysing", value: "…")
                } else if let q = report?.quality {
                    row("Grade", value: q.grade == .reject ? "Reject" : q.grade.rawValue)
                    divider
                    row("Beats", value: "\(q.beatCount)")
                    divider
                    row("Artefacts", value: "\(q.artefactCount) (\(percent(q.artefactFraction)))")
                    divider
                    row("Window", value: duration(q.spanSeconds))
                    ForEach(q.reasons, id: \.self) { reason in
                        divider
                        row("Note", value: reason)
                    }
                } else {
                    row("No beat data", value: "Sync your strap")
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: NoopMetrics.cardRadius, style: .continuous))
        }
    }

    @ViewBuilder private var nonlinearSection: some View {
        sectionHeader("Nonlinear HRV")
        NoopCard(padding: 0) {
            VStack(spacing: 0) {
                row("DFA alpha-1", value: value(report?.dfaAlpha1))
                divider
                row("Sample entropy", value: value(report?.sampleEntropy))
                divider
                row("Algorithm", value: SignalLab.algorithmVersion)
            }
            .clipShape(RoundedRectangle(cornerRadius: NoopMetrics.cardRadius, style: .continuous))
        }
        Text("DFA alpha-1 near 0.5 is uncorrelated, near 1.0 is fractal. "
             + "Sample entropy rises as beat timing gets less predictable. "
             + "Both need a clean window; poor signal shows no number.")
            .font(StrandFont.caption)
            .foregroundStyle(StrandPalette.textTertiary)
    }

    @ViewBuilder private var honestySection: some View {
        sectionHeader("What this strap gives up")
        NoopCard(padding: 0) {
            VStack(spacing: 0) {
                row("Heart rate and R-R", value: "Decoded")
                divider
                row("Skin temperature", value: "Firmware-dependent")
                divider
                row("Blood oxygen", value: "Not yet decoded")
                divider
                row("Overnight respiration", value: "Incomplete")
            }
            .clipShape(RoundedRectangle(cornerRadius: NoopMetrics.cardRadius, style: .continuous))
        }
    }

    private func load() async {
        loading = true
        let now = Int(Date().timeIntervalSince1970)
        let from = now - windowHours * 3600
        let rr = await repo.rrIntervals(from: from, to: now, limit: 200_000)
        let series = rr.map { Double($0.rrMs) }
        report = series.isEmpty ? nil : SignalLab.nonlinear(rrMs: series)
        loading = false
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(StrandFont.headline)
            .foregroundStyle(StrandPalette.textPrimary)
    }

    private func row(_ title: String, value: String) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(StrandFont.body)
                .foregroundStyle(StrandPalette.textPrimary)
            Spacer(minLength: 8)
            Text(value)
                .font(StrandFont.body)
                .foregroundStyle(StrandPalette.textSecondary)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 44)
    }

    private var divider: some View {
        Rectangle()
            .fill(StrandPalette.hairline)
            .frame(height: 1)
            .padding(.leading, 16)
    }

    private func value(_ v: Double?) -> String {
        guard let v else { return "—" }
        return String(format: "%.2f", v)
    }

    private func percent(_ fraction: Double) -> String {
        String(format: "%.1f%%", fraction * 100)
    }

    private func duration(_ seconds: Double) -> String {
        if seconds < 3600 { return "\(Int(seconds / 60)) min" }
        return String(format: "%.1f h", seconds / 3600)
    }
}
