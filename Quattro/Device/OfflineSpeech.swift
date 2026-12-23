import Speech
import AVFoundation

/// Each session owns a single serial producer (microphone or generated PCM).
@available(iOS 26, *)
private final class SpeechInput: @unchecked Sendable {
    private let format: AVAudioFormat
    private var converter: AVAudioConverter?
    private let channel = AsyncStream<AnalyzerInput>.makeStream(bufferingPolicy: .bufferingOldest(512))
    var stream: AsyncStream<AnalyzerInput> { channel.stream }

    init(_ format: AVAudioFormat) { self.format = format }

    func append(_ audio: AVAudioPCMBuffer) {
        guard audio.frameLength > 0 else { finish(); return }
        if converter == nil || converter?.inputFormat != audio.format {
            converter = AVAudioConverter(from: audio.format, to: format)
            converter?.primeMethod = .none
        }
        let frames = ceil(Double(audio.frameLength) * format.sampleRate / audio.format.sampleRate)
        guard let converter, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames) + 32) else { return }
        var used = false
        var issue: NSError?
        let status = converter.convert(to: buffer, error: &issue) { _, flag in
            if used { flag.pointee = .noDataNow; return nil }
            used = true
            flag.pointee = .haveData
            return audio
        }
        if status != .error, buffer.frameLength > 0 { channel.continuation.yield(AnalyzerInput(buffer: buffer)) }
    }

    func finish() { channel.continuation.finish() }
}

@available(iOS 26, *)
@MainActor
final class OfflineSpeech {
    private let module: DictationTranscriber
    private let analyzer: SpeechAnalyzer
    private let input: SpeechInput

    private static func transcriber(_ lang: Lang) async -> DictationTranscriber? {
        guard let locale = await DictationTranscriber.supportedLocale(equivalentTo: Locale(identifier: lang.voice)) else { return nil }
        return DictationTranscriber(locale: locale, preset: .progressiveShortDictation)
    }

    static func status(_ lang: Lang) async -> AssetInventory.Status {
        guard let module = await transcriber(lang) else { return .unsupported }
        return await AssetInventory.status(forModules: [module])
    }

    static func install(_ lang: Lang, progress: @escaping (Double) -> Void) async throws {
        guard let module = await transcriber(lang) else { throw CocoaError(.featureUnsupported) }
        if let locale = module.selectedLocales.first {
            try await AssetInventory.reserve(locale: locale)
        }
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [module]) {
            let monitor = Task {
                while !Task.isCancelled {
                    progress(request.progress.fractionCompleted)
                    try await Task.sleep(for: .seconds(2))
                }
            }
            defer { monitor.cancel() }
            try await request.downloadAndInstall()
        }
    }

    init?(_ lang: Lang) async {
        guard let module = await Self.transcriber(lang),
              await AssetInventory.status(forModules: [module]) == .installed,
              let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [module]) else { return nil }
        self.module = module
        analyzer = SpeechAnalyzer(modules: [module])
        input = SpeechInput(format)
    }

    func start() async throws {
        try await analyzer.start(inputSequence: input.stream)
    }

    func attach(_ node: AVAudioInputNode, format: AVAudioFormat) {
        node.installTap(onBus: 0, bufferSize: 1024, format: format) { [input] buffer, _ in
            input.append(buffer)
        }
    }

    func observe(_ update: @escaping (String,Bool) -> Void) async throws {
        for try await result in module.results {
            try Task.checkCancellation()
            let text = String(result.text.characters).cleaned
            if !text.isEmpty { update(text, result.isFinal) }
        }
    }

    func stop() {
        input.finish()
        Task { await analyzer.cancelAndFinishNow() }
    }

    /// Check the same converter and speech model with a fixed, synthesized sentence.
    /// No microphone, audio session, file, or user content is involved.
    func check(_ lang: Lang, sample: String) async throws -> String {
        let synth = AVSpeechSynthesizer()
        let phrase = AVSpeechUtterance(string: sample)
        phrase.voice = AVSpeechSynthesisVoice(language: lang.voice)
        phrase.rate = 0.43
        let timeout = Task { [input] in
            try await Task.sleep(for: .seconds(12))
            input.finish()
        }
        let result = Task { () throws -> String in
            var latest = ""
            try await observe { text, _ in latest = text }
            return latest
        }
        defer {
            timeout.cancel()
            result.cancel()
            synth.stopSpeaking(at: .immediate)
            stop()
        }
        synth.write(phrase) { [input] data in
            guard let pcm = data as? AVAudioPCMBuffer, pcm.frameLength > 1 else { input.finish(); return }
            input.append(pcm)
        }
        _ = try await analyzer.analyzeSequence(input.stream)
        try await analyzer.finalizeAndFinishThroughEndOfInput()
        return try await result.value
    }
}
