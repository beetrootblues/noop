import SwiftUI
import StrandDesign

/// Agent Access: share a scoped snapshot of your NOOP data with your own
/// agent (for example Muse). Snapshot-first by design: every share is a
/// deliberate act, nothing is uploaded, and no standing access is granted.
/// Read-only scopes only; journal and raw beats are never included here.
struct AgentAccessView: View {
    @EnvironmentObject private var repo: Repository

    @AppStorage("agentAccess.includeSeries") private var includeSeries = true
    @State private var snapshotURL: URL?

    var body: some View {
        ScreenScaffold(
            title: "Agent Access",
            subtitle: "Share a snapshot with your own agent"
        ) {
            VStack(alignment: .leading, spacing: NoopMetrics.sectionSpacing) {
                scopeSection
                shareSection
                limitsSection
            }
        }
        .task(id: includeSeries) { buildSnapshot() }
        .onChange(of: repo.days.count) { _, _ in buildSnapshot() }
    }

    @ViewBuilder private var scopeSection: some View {
        sectionHeader("What is shared")
        NoopCard(padding: 0) {
            VStack(spacing: 0) {
                row("Daily summary, 14 days", value: "Included")
                divider
                HStack(spacing: 12) {
                    Text("Metric series")
                        .font(StrandFont.body)
                        .foregroundStyle(StrandPalette.textPrimary)
                    Spacer(minLength: 8)
                    Toggle("", isOn: $includeSeries)
                        .labelsHidden()
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                divider
                row("Journal and mood", value: "Never")
                divider
                row("Raw beat data", value: "Never")
            }
            .clipShape(RoundedRectangle(cornerRadius: NoopMetrics.cardRadius, style: .continuous))
        }
    }

    @ViewBuilder private var shareSection: some View {
        sectionHeader("Snapshot")
        if let snapshotURL {
            ShareLink(item: snapshotURL) {
                HStack(spacing: 12) {
                    Image(systemName: "square.and.arrow.up")
                        .foregroundStyle(StrandPalette.accent)
                    Text("Share snapshot")
                        .font(StrandFont.body)
                        .foregroundStyle(StrandPalette.textPrimary)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(StrandPalette.textTertiary)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .background {
                RoundedRectangle(cornerRadius: NoopMetrics.cardRadius, style: .continuous)
                    .fill(StrandPalette.surfaceRaised)
            }
            Text("Send the file to your agent in chat. It carries its scope, "
                 + "expiry and data-as-of time, so the agent can state how "
                 + "fresh the numbers are.")
                .font(StrandFont.caption)
                .foregroundStyle(StrandPalette.textTertiary)
        } else {
            Text("No data to share yet. Sync your strap first.")
                .font(StrandFont.body)
                .foregroundStyle(StrandPalette.textSecondary)
        }
    }

    @ViewBuilder private var limitsSection: some View {
        sectionHeader("Limits")
        NoopCard(padding: 0) {
            VStack(spacing: 0) {
                row("Access", value: "Read-only")
                divider
                row("Standing access", value: "None")
                divider
                row("Cloud upload", value: "None")
                divider
                row("Expiry", value: "7 days")
            }
            .clipShape(RoundedRectangle(cornerRadius: NoopMetrics.cardRadius, style: .continuous))
        }
    }

    private func buildSnapshot() {
        let days = Array(repo.days.suffix(14))
        guard !days.isEmpty else {
            snapshotURL = nil
            return
        }
        let iso = ISO8601DateFormatter()
        var scopes = ["summary"]
        if includeSeries { scopes.append("series") }
        let payload: [String: Any] = [
            "schema": "noop.agent-snapshot/1",
            "generated_at": iso.string(from: Date()),
            "expires_at": iso.string(from: Date().addingTimeInterval(7 * 24 * 3600)),
            "scopes": scopes,
            "source": "NOOP on-device store",
            "limitations": [
                "WHOOP 5.0: blood oxygen not yet decoded offline",
                "Overnight HRV/respiration may be incomplete",
                "Screening metrics only, not diagnosis",
            ],
            "days": days.map { day in
                var entry: [String: Any] = ["day": day.day]
                if let v = day.recovery { entry["recovery"] = v }
                if let v = day.strain { entry["strain"] = v }
                if let v = day.totalSleepMin { entry["sleep_min"] = v }
                if let v = day.restingHr { entry["resting_hr"] = v }
                if let v = day.avgHrv { entry["avg_hrv_ms"] = v }
                if includeSeries {
                    if let v = day.efficiency { entry["sleep_efficiency"] = v }
                    if let v = day.deepMin { entry["deep_min"] = v }
                    if let v = day.remMin { entry["rem_min"] = v }
                    if let v = day.steps { entry["steps"] = v }
                    if let v = day.skinTempDevC { entry["skin_temp_dev_c"] = v }
                    if let v = day.respRateBpm { entry["resp_rate_bpm"] = v }
                }
                return entry
            },
        ]
        guard let data = try? JSONSerialization.data(
            withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
        else {
            snapshotURL = nil
            return
        }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("noop-agent-snapshot.json")
        snapshotURL = (try? data.write(to: url, options: .atomic)) != nil ? url : nil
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
}
