import Combine
import IperfSwift
import SwiftUI
import UIKit

private enum SpeedtestMode: String, CaseIterable, Identifiable {
    case upload = "Upload"
    case download = "Download"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .upload: return "arrow.up.circle"
        case .download: return "arrow.down.circle"
        }
    }

    var isReverse: Bool { self == .download }
}

@MainActor
private final class SpeedtestViewModel: ObservableObject {
    @Published var runnerState: IperfRunnerState = .ready
    @Published var currentResult: IperfIntervalResult?
    @Published var results: [IperfIntervalResult] = []
    @Published var errorMessage: String?

    private var runner: IperfRunner?

    var isRunning: Bool {
        runnerState == .initialising || runnerState == .running || runnerState == .stopping
    }

    var stateLabel: String {
        switch runnerState {
        case .unknown: return "Unknown"
        case .ready: return "Ready"
        case .initialising: return "Starting"
        case .running: return "Running"
        case .error: return "Error"
        case .stopping: return "Stopping"
        case .finished: return "Finished"
        }
    }

    func start(server: String, port: Int, duration: Int, streams: Int, usesMultipleStreams: Bool, mode: SpeedtestMode) {
        stop()
        errorMessage = nil
        currentResult = nil
        results = []

        var configuration = IperfConfiguration()
        configuration.address = server
        configuration.role = .client
        configuration.port = port
        configuration.prot = .tcp
        configuration.reverse = mode.isReverse ? .download : .upload
        configuration.numStreams = usesMultipleStreams ? streams : 1
        configuration.duration = TimeInterval(duration)
        configuration.timeout = 5
        configuration.reporterInterval = 1
        configuration.statsInterval = 1

        let runner = IperfRunner(with: configuration)
        self.runner = runner
        runner.start(
            { [weak self] result in
                Task { @MainActor in
                    self?.currentResult = result
                    self?.results.append(result)
                }
            },
            { [weak self] error in
                Task { @MainActor in
                    self?.errorMessage = error.debugDescription
                    self?.runnerState = .error
                }
            },
            { [weak self] state in
                Task { @MainActor in
                    self?.runnerState = state
                    if state == .finished || state == .error {
                        self?.runner = nil
                    }
                }
            }
        )
    }

    func stop() {
        runner?.stop()
        runner = nil
    }
}

struct SpeedtestView: View {
    @StateObject private var model = SpeedtestViewModel()
    @AppStorage("speedtestRunTimestamps") private var speedtestRunTimestamps = ""
    @State private var selectedMode: SpeedtestMode = .download
    @State private var usesMultipleStreams = false
    @State private var selectedPort = 5201
    @State private var selectedStreams = 8
    @State private var selectedDuration = 10
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private let server = "speedtest.as212683.net"
    private let ports = Array(5201...5210)
    private let streamOptions = [1, 8, 16, 32]
    private let durationOptions = [5, 10]
    private let maxRunsPerHour = 10
    private let rateLimitWindow: TimeInterval = 60 * 60

    private var usesIPadLayout: Bool {
        UIDevice.current.userInterfaceIdiom == .pad && horizontalSizeClass == .regular
    }

    private var rateLimitMessage: String? {
        let recentRuns = recentSpeedtestRuns()
        guard recentRuns.count >= maxRunsPerHour, let oldestRun = recentRuns.first else { return nil }
        let nextRunDate = oldestRun.addingTimeInterval(rateLimitWindow)
        let minutesRemaining = max(1, Int(ceil(nextRunDate.timeIntervalSinceNow / 60)))
        return "Speedtest limit reached. You can run 10 tests per hour. Try again in \(minutesRemaining) min."
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                Group {
                    if usesIPadLayout {
                        HStack(alignment: .top, spacing: 16) {
                            LazyVStack(spacing: 16) {
                                SpeedtestIntroCard()
                                speedtestRunnerCard
                            }
                            speedtestConfigurationCard
                        }
                        .padding(16)
                    } else {
                        LazyVStack(spacing: 16) {
                            SpeedtestIntroCard()
                            speedtestRunnerCard
                            speedtestConfigurationCard
                        }
                        .padding(16)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle("Speedtest")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    OliloToolbarLogo()
                }
            }
            .background(OliloDarkGradientBackground())
        }
        .onChange(of: model.runnerState) { _, state in
            guard state == .finished, model.errorMessage == nil else { return }
            recordSpeedtestRun()
        }
    }

    private func recordSpeedtestRun() {
        var recentRuns = recentSpeedtestRuns()
        guard recentRuns.count < maxRunsPerHour else { return }
        recentRuns.append(Date())
        speedtestRunTimestamps = recentRuns
            .map { String($0.timeIntervalSince1970) }
            .joined(separator: ",")
    }

    private func recentSpeedtestRuns() -> [Date] {
        let cutoff = Date().addingTimeInterval(-rateLimitWindow)
        return speedtestRunTimestamps
            .split(separator: ",")
            .compactMap { TimeInterval($0) }
            .map(Date.init(timeIntervalSince1970:))
            .filter { $0 > cutoff }
            .sorted()
    }

    private var speedtestRunnerCard: some View {
        SpeedtestRunnerCard(
            stateLabel: model.stateLabel,
            isRunning: model.isRunning,
            latestResult: model.currentResult,
            errorMessage: model.errorMessage,
            rateLimitMessage: rateLimitMessage,
            canStart: rateLimitMessage == nil,
            startAction: {
                guard !model.isRunning, rateLimitMessage == nil else { return }
                model.start(
                    server: server,
                    port: selectedPort,
                    duration: selectedDuration,
                    streams: selectedStreams,
                    usesMultipleStreams: usesMultipleStreams,
                    mode: selectedMode
                )
            },
            stopAction: model.stop
        )
        .frame(maxWidth: .infinity, alignment: .top)
    }

    private var speedtestConfigurationCard: some View {
        SpeedtestConfigurationCard(
            selectedMode: $selectedMode,
            usesMultipleStreams: $usesMultipleStreams,
            selectedPort: $selectedPort,
            selectedStreams: $selectedStreams,
            selectedDuration: $selectedDuration,
            isRunning: model.isRunning,
            ports: ports,
            streamOptions: streamOptions,
            durationOptions: durationOptions
        )
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

private struct SpeedtestIntroCard: View {
    var body: some View {
        SpeedtestCard {
            VStack(alignment: .leading, spacing: 12) {
                Label("Check your connection", systemImage: "speedometer")
                    .font(.title3.weight(.bold))
                Text("Measure your download or upload speed to the Olilo network. For a fair result, pause other large downloads and stay near your Wi-Fi router.")
                    .foregroundStyle(.secondary)
                Label("Tests are limited to 10 per hour.", systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct SpeedtestConfigurationCard: View {
    @Binding var selectedMode: SpeedtestMode
    @Binding var usesMultipleStreams: Bool
    @Binding var selectedPort: Int
    @Binding var selectedStreams: Int
    @Binding var selectedDuration: Int
    let isRunning: Bool
    let ports: [Int]
    let streamOptions: [Int]
    let durationOptions: [Int]

    var body: some View {
        SpeedtestCard {
            VStack(alignment: .leading, spacing: 18) {
                Text("Test options")
                    .font(.headline)

                VStack(alignment: .leading, spacing: 8) {
                    Text("What do you want to measure?")
                        .font(.subheadline.weight(.semibold))
                    HStack(spacing: 10) {
                        ForEach(SpeedtestMode.allCases) { mode in
                            SpeedtestModeButton(mode: mode, isSelected: selectedMode == mode, isEnabled: !isRunning) {
                                selectedMode = mode
                            }
                        }
                    }
                    Text(selectedMode == .download
                         ? "How quickly your device can receive data."
                         : "How quickly your device can send data.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Toggle(isOn: $usesMultipleStreams) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Use multiple connections")
                            .font(.subheadline.weight(.semibold))
                        Text("Can improve results on very fast connections.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .disabled(isRunning)
                .tint(Color.oliloTheme)

                if usesMultipleStreams {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Number of connections")
                            .font(.subheadline.weight(.semibold))
                        HStack(spacing: 8) {
                            ForEach(streamOptions, id: \.self) { streams in
                                SpeedtestOptionButton(title: "\(streams)", isSelected: selectedStreams == streams, isEnabled: !isRunning) {
                                    selectedStreams = streams
                                }
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Test length")
                        .font(.subheadline.weight(.semibold))
                    HStack(spacing: 8) {
                        ForEach(durationOptions, id: \.self) { duration in
                            SpeedtestOptionButton(title: "\(duration) sec", isSelected: selectedDuration == duration, isEnabled: !isRunning) {
                                selectedDuration = duration
                            }
                        }
                    }
                    Text("A short test is kinder to the shared speedtest server.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                DisclosureGroup("Advanced: test port \(selectedPort)") {
                    Text("Change this only if the selected port is unavailable.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.top, 4)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(ports, id: \.self) { port in
                                SpeedtestOptionButton(title: "\(port)", isSelected: selectedPort == port, isEnabled: !isRunning) {
                                    selectedPort = port
                                }
                                .frame(width: 64)
                            }
                        }
                        .padding(.vertical, 8)
                    }
                }
                .font(.subheadline.weight(.medium))
                .tint(.secondary)
            }
        }
    }
}

private struct SpeedtestRunnerCard: View {
    let stateLabel: String
    let isRunning: Bool
    let latestResult: IperfIntervalResult?
    let errorMessage: String?
    let rateLimitMessage: String?
    let canStart: Bool
    let startAction: () -> Void
    let stopAction: () -> Void

    var body: some View {
        SpeedtestCard {
            VStack(alignment: .center, spacing: 14) {
                HStack {
                    Label(stateLabel, systemImage: isRunning ? "dot.radiowaves.left.and.right" : "speedometer")
                        .font(.headline)
                    Spacer()
                    if isRunning {
                        ProgressView()
                            .tint(Color.oliloTheme)
                    }
                }

                SpeedtestGauge(speedMbps: latestResult?.throughput.Mbps, isRunning: isRunning)
                    .frame(height: 180)

                if let latestResult {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        SpeedtestMetricTile(title: "Throughput", value: formattedThroughput(latestResult.throughput))
                        SpeedtestMetricTile(title: "Transferred", value: formattedBytes(latestResult.totalBytes))
                        SpeedtestMetricTile(title: "Duration", value: String(format: "%.1fs", latestResult.duration))
                        SpeedtestMetricTile(title: "Streams", value: "\(latestResult.streams.count)")
                    }
                } else {
                    Text(isRunning ? "Connecting to the Olilo speedtest server..." : "Your live speed will appear here when the test starts.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                if let rateLimitMessage, !isRunning {
                    Text(rateLimitMessage)
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }

                Button {
                    isRunning ? stopAction() : startAction()
                } label: {
                    Label(isRunning ? "Stop test" : "Start speed test", systemImage: isRunning ? "stop.fill" : "speedometer")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(isRunning ? .red : Color.oliloTheme)
                .disabled(!isRunning && !canStart)
            }
        }
    }

    private func formattedThroughput(_ throughput: IperfThroughput) -> String {
        if throughput.Gbps >= 1 {
            return String(format: "%.2f Gb/s", throughput.Gbps)
        }
        return String(format: "%.1f Mb/s", throughput.Mbps)
    }

    private func formattedBytes(_ bytes: UInt64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(bytes))
    }
}

private struct SpeedtestGauge: View {
    let speedMbps: Double?
    let isRunning: Bool

    private let maximumMbps = 5000.0

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let inset: CGFloat = 12
            let radius = min(size.width / 2 - inset, size.height - inset)
            let center = CGPoint(x: size.width / 2, y: size.height - inset)
            let progress = min(max((speedMbps ?? 0) / maximumMbps, 0), 1)

            ZStack {
                Canvas { context, _ in
                    let track = gaugeArc(center: center, radius: radius, progress: 1)
                    context.stroke(track, with: .color(.white.opacity(0.14)), style: StrokeStyle(lineWidth: 14, lineCap: .round))

                    if speedMbps != nil {
                        let value = gaugeArc(center: center, radius: radius, progress: progress)
                        context.stroke(value, with: .color(Color.oliloTheme), style: StrokeStyle(lineWidth: 14, lineCap: .round))
                        let angle = .pi - progress * .pi
                        var needle = Path()
                        needle.move(to: center)
                        needle.addLine(to: CGPoint(x: center.x + CGFloat(cos(angle)) * radius * 0.68,
                                                   y: center.y - CGFloat(sin(angle)) * radius * 0.68))
                        context.stroke(needle, with: .color(.white), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        context.fill(Path(ellipseIn: CGRect(x: center.x - 6, y: center.y - 6, width: 12, height: 12)), with: .color(.white))
                    }
                }

                VStack(spacing: 2) {
                    Spacer(minLength: 0)
                    Text(speedMbps.map(formattedGaugeSpeed) ?? "--")
                        .font(.system(size: 42, weight: .bold, design: .rounded))
                        .contentTransition(.numericText())
                    Text(speedMbps == nil ? (isRunning ? "CONNECTING" : "Mbps") : "Mbps")
                        .font(.caption.weight(.semibold))
                        .tracking(1.2)
                        .foregroundStyle(.secondary)
                    HStack {
                        Text("0")
                        Spacer()
                        Text("\(Int(maximumMbps)) Mbps")
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
                }
                .padding(.bottom, 4)
            }
            .frame(width: size.width, height: size.height)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(speedMbps.map { "Speed \(formattedGaugeSpeed($0)) megabits per second" } ?? (isRunning ? "Connecting to speed test" : "Speed test ready"))
        }
    }
}

private func gaugeArc(center: CGPoint, radius: CGFloat, progress: Double) -> Path {
    var path = Path()
    let segments = max(1, Int(progress * 60))
    for segment in 0...segments {
        let fraction = progress * Double(segment) / Double(segments)
        let angle = .pi - fraction * .pi
        let point = CGPoint(x: center.x + CGFloat(cos(angle)) * radius,
                            y: center.y - CGFloat(sin(angle)) * radius)
        if segment == 0 {
            path.move(to: point)
        } else {
            path.addLine(to: point)
        }
    }
    return path
}

private func formattedGaugeSpeed(_ speedMbps: Double) -> String {
    speedMbps >= 100 ? String(format: "%.0f", speedMbps) : String(format: "%.1f", speedMbps)
}

private struct SpeedtestMetricTile: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct SpeedtestCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.oliloCardBackground)
                    .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
            )
    }
}

private struct SpeedtestModeButton: View {
    let mode: SpeedtestMode
    let isSelected: Bool
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(mode.rawValue, systemImage: mode.systemImage)
                .font(.callout.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.roundedRectangle(radius: 8))
        .tint(isSelected ? Color.oliloTheme : .secondary)
        .disabled(!isEnabled)
    }
}

private struct SpeedtestOptionButton: View {
    let title: String
    let isSelected: Bool
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.callout.weight(.semibold))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.roundedRectangle(radius: 8))
        .tint(isSelected ? Color.oliloTheme : .secondary)
        .disabled(!isEnabled)
    }
}

#Preview {
    SpeedtestView()
}
