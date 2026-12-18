import AppKit
@preconcurrency import ScreenCaptureKit

@MainActor
final class ApplicationPicker: NSObject, SCContentSharingPickerObserver {
    private let picker = SCContentSharingPicker.shared
    private weak var monitor: AudioMonitor?

    func present(for monitor: AudioMonitor) {
        guard #available(macOS 15.2, *) else {
            monitor.selected(.failure(.unavailable))
            return
        }
        self.monitor = monitor
        var config = SCContentSharingPickerConfiguration()
        config.allowedPickerModes = [.singleApplication]
        config.allowsChangingSelectedContent = false
        if let id = Bundle.main.bundleIdentifier { config.excludedBundleIDs = [id] }
        picker.defaultConfiguration = config
        picker.maximumStreamCount = 1
        picker.add(self)
        picker.isActive = true
        picker.present(using: .application)
    }

    func close() {
        picker.remove(self)
        picker.isActive = false
        monitor = nil
    }

    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker,
                                          didCancelFor stream: SCStream?) {
        Task { @MainActor [weak self] in self?.monitor?.selected(nil) }
    }

    nonisolated func contentSharingPickerStartDidFailWithError(_ error: Error) {
        let failure = captureFailure(error)
        Task { @MainActor [weak self] in self?.monitor?.selected(.failure(failure)) }
    }

    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker,
                                          didUpdateWith filter: SCContentFilter, for stream: SCStream?) {
        guard stream == nil else { return }
        Task { @MainActor [weak self] in
            guard let self, let monitor, monitor.phase == .choosing else { return }
            guard #available(macOS 15.2, *), filter.style == .application,
                  filter.includedApplications.count == 1,
                  let selected = filter.includedApplications.first,
                  selected.processID != ProcessInfo.processInfo.processIdentifier,
                  let app = NSRunningApplication(processIdentifier: selected.processID),
                  !app.isTerminated else {
                monitor.selected(.failure(.selection))
                return
            }
            monitor.selected(.success(ApplicationAudio(filter: filter, app: app, name: selected.applicationName)))
        }
    }
}

private func captureFailure(_ error: Error) -> CaptureFailure {
    guard let failure = error as? SCStreamError else { return .start }
    switch failure.code {
    case .userDeclined: return .permission
    case .userStopped, .systemStoppedStream: return .interrupted
    case .noCaptureSource: return .sourceLost
    default: return .start
    }
}

@MainActor
private final class ApplicationAudio: AudioSource {
    let name: String
    private let filter: SCContentFilter
    private let app: NSRunningApplication
    private var stream: SCStream?
    private var output: MeterOutput?
    private var termination: NSKeyValueObservation?

    init(filter: SCContentFilter, app: NSRunningApplication, name: String) {
        self.filter = filter
        self.app = app
        self.name = name
    }

    func start(speech: SpeechBuffer?, _ handler: @escaping AudioHandler) async throws {
        guard !app.isTerminated else { throw CaptureFailure.sourceLost }
        let config = SCStreamConfiguration()
        config.capturesAudio = true
        config.excludesCurrentProcessAudio = true
        config.captureMicrophone = false
        config.sampleRate = 48_000
        config.channelCount = 2
        config.showsCursor = false
        // ScreenCaptureKit requires video dimensions even with no video output.
        config.width = 64
        config.height = 64
        config.minimumFrameInterval = CMTime(value: 1, timescale: 1)
        let output = MeterOutput(handler: handler, speech: speech)
        let stream = SCStream(filter: filter, configuration: config, delegate: output)
        self.stream = stream
        self.output = output
        termination = app.observe(\.isTerminated, options: [.initial, .new]) { app, _ in
            guard app.isTerminated else { return }
            Task { @MainActor in handler(.failed(.sourceLost)) }
        }
        do {
            try stream.addStreamOutput(output, type: .audio, sampleHandlerQueue: output.queue)
            try await stream.startCapture()
        } catch {
            throw captureFailure(error)
        }
    }

    func stop() async {
        termination = nil
        guard let stream else { return }
        if let output { try? stream.removeStreamOutput(output, type: .audio) }
        await withCheckedContinuation { continuation in
            stream.stopCapture { _ in continuation.resume() }
        }
        self.stream = nil
        output = nil
    }
}

private final class MeterOutput: NSObject, SCStreamOutput, SCStreamDelegate {
    let queue = DispatchQueue(label: "local.hearly.audio.meter", qos: .userInitiated)
    private let handler: AudioHandler
    // Only accessed on the serial sampleHandlerQueue.
    private var meter = AudioMeter()
    private var invalidFormat = false

    private let speech: SpeechBuffer?

    init(handler: @escaping AudioHandler, speech: SpeechBuffer?) {
        self.handler = handler
        self.speech = speech
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio, !invalidFormat else { return }
        do {
            guard let reading = try meter.consume(buffer, now: ProcessInfo.processInfo.systemUptime, speech: speech) else { return }
            Task { @MainActor [handler] in handler(.level(reading)) }
        } catch {
            invalidFormat = true
            Task { @MainActor [handler] in handler(.failed(.format)) }
        }
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        let issue = captureFailure(error)
        Task { @MainActor [handler] in handler(.failed(issue == .start ? .interrupted : issue)) }
    }
}
