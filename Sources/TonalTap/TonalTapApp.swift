import AppKit
import ServiceManagement
import SwiftUI
import TonalTapCore

@main
@available(macOS 14.2, *)
struct TonalTapApp: App {
    @StateObject private var model: AppModel

    init() {
        let isUnregistering = CommandLine.arguments.contains("--unregister-launch-at-login")
        _model = StateObject(wrappedValue: AppModel(autoStart: !isUnregistering))
        guard isUnregistering else { return }
        do {
            try SMAppService.mainApp.unregister()
            exit(EXIT_SUCCESS)
        } catch {
            fputs("Could not unregister TonalTap from launch at login: \(error)\n", stderr)
            exit(EXIT_FAILURE)
        }
    }

    var body: some Scene {
        MenuBarExtra {
            TonalTapPanel(model: model)
        } label: {
            if let title = model.menuTitle {
                Text(title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
            } else {
                Image(systemName: "music.note")
            }
        }
        .menuBarExtraStyle(.window)
    }
}

@available(macOS 14.2, *)
struct TonalTapPanel: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 12) {
            header
            resultArea
            controls
        }
        .padding(14)
        .frame(width: 320)
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("TonalTap").font(.headline)
                Text(statusText).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)
                .shadow(color: statusColor.opacity(0.5), radius: 4)
        }
    }

    @ViewBuilder
    private var resultArea: some View {
        switch model.state {
        case let .listening(snapshot):
            HStack(spacing: 12) {
                metricCard(title: "BPM", value: snapshot.tempo.map { String(Int($0.bpm.rounded())) } ?? "—", detail: confidenceText(snapshot.tempo?.confidence))
                keyCard(snapshot.trackedKey)
            }
        case let .warmingUp(progress):
            VStack(spacing: 10) {
                ProgressView(value: progress)
                Text("Building a clean listening window").font(.callout).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 82)
        case .silence:
            emptyState(icon: "speaker.slash", title: "No audio detected", detail: "Play music through this Mac to begin.")
        case .permissionRequired:
            emptyState(icon: "lock.shield", title: "Permission required", detail: "Allow System Audio Recording, then start again.")
        case let .failed(message):
            emptyState(icon: "exclamationmark.triangle", title: "Capture unavailable", detail: message)
        default:
            emptyState(icon: "pause.circle", title: "Listening paused", detail: "Resume when you want to detect a song.")
        }
    }

    private var controls: some View {
        HStack(spacing: 8) {
            Button(model.isRunning ? "Pause" : "Resume Listening") {
                model.isRunning ? model.stop() : model.start()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.regular)

            if case .permissionRequired = model.state {
                Button("Settings") { model.openPrivacySettings() }
                    .buttonStyle(.bordered)
            }

            Spacer(minLength: 0)

            Menu {
                Toggle("Launch at Login", isOn: Binding(
                    get: { model.launchAtLogin.isEnabled },
                    set: { model.launchAtLogin.setEnabled($0) }
                ))
                Divider()
                Button("Quit TonalTap") { NSApplication.shared.terminate(nil) }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
    }

    private func metricCard(title: String, value: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            Text(value).font(.system(size: 34, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            Text(detail).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func keyCard(_ key: TrackedKey?) -> some View {
        let value = keyDisplayValue(key)
        let detail = key.map { "\($0.primary.key.standardName) · \(phaseText($0.phase))" } ?? "Finding key"
        return metricCard(title: "KEY", value: value, detail: detail)
    }

    private func keyDisplayValue(_ key: TrackedKey?) -> String {
        guard let key else { return "—" }
        guard key.phase == .ambiguous || key.phase == .changing,
              let alternative = key.alternativeCamelot else { return key.camelot }
        return "\(key.camelot) ↔ \(alternative)"
    }

    private func phaseText(_ phase: KeyTrackingPhase) -> String {
        switch phase {
        case .developing: "Developing"
        case .stable: "Stable"
        case .ambiguous: "Ambiguous"
        case .changing: "Changing"
        }
    }

    private func emptyState(icon: String, title: String, detail: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 26)).foregroundStyle(.secondary)
            Text(title).font(.headline)
            Text(detail).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 82)
    }

    private func confidenceText(_ confidence: Double?) -> String {
        guard let confidence else { return "Finding tempo" }
        if confidence >= 0.65 { return "High confidence" }
        if confidence >= 0.35 { return "Medium confidence" }
        return "Low confidence"
    }

    private var statusText: String {
        switch model.state {
        case .idle: "Paused"
        case .starting: "Starting"
        case .warmingUp: "Listening"
        case .listening: "Live analysis"
        case .silence: "Waiting for audio"
        case .permissionRequired: "Permission needed"
        case .failed: "Unavailable"
        }
    }

    private var statusColor: Color {
        switch model.state {
        case .listening: .green
        case .warmingUp, .starting: .orange
        case .permissionRequired, .failed: .red
        default: .secondary
        }
    }
}
