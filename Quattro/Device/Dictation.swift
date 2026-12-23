import SwiftUI
import Speech
import AVFoundation

/// Single, short utterances only. Never fall back to server recognition.
@MainActor @Observable
final class Dictation {
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var recognizer: SFSpeechRecognizer?
    private var timer: Task<Void,Never>?
    private var installedTap = false
    private var cancelOffline: (() -> Void)?
    private var session = UUID()
    private(set) var listening: Lang?
    private(set) var partial = ""
    var issue: String?

    func start(_ lang: Lang, accept: @escaping (String) -> Void) async {
        stop()
        let id = session
        if #available(iOS 26, *), let local = await OfflineSpeech(lang) {
            guard session == id, await AVAudioApplication.requestRecordPermission() else {
                if session == id { issue = "请在系统设置中允许 Quattro 使用语音识别和麦克风。" }
                return
            }
            guard session == id else { return }
            await startOffline(local, lang: lang, id: id, accept: accept)
            return
        }
        guard session == id else { return }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: lang.voice)),
              recognizer.supportsOnDeviceRecognition else {
            issue = "暂不支持该语言的离线听写，请使用键盘输入。"
            return
        }
        let status = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
        guard session == id else { return }
        guard status == .authorized, await AVAudioApplication.requestRecordPermission() else {
            issue = "请在系统设置中允许 Quattro 使用语音识别和麦克风。"
            return
        }
        guard session == id else { return }
        self.recognizer = recognizer
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        self.request = request
        listening = lang
        partial = ""
        do {
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.record, mode: .measurement)
            try audio.setActive(true)
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0 && format.channelCount > 0 else { throw CocoaError(.featureUnsupported) }
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }
            installedTap = true
            engine.prepare()
            try engine.start()
            task = recognizer.recognitionTask(with: request) { [weak self] result, error in
                let text = result?.bestTranscription.formattedString
                let finished = result?.isFinal == true || error != nil
                Task { @MainActor in
                    guard let self, self.session == id else { return }
                    if let text { self.partial = text }
                    if finished {
                        self.finish(accept)
                    } else if text != nil {
                        self.finishAfter(1.7, accept)
                    }
                }
            }
            finishAfter(12, accept)
        } catch {
            stop()
            issue = "无法启动麦克风，请检查音频输入设备。"
        }
    }

    @available(iOS 26, *)
    private func startOffline(_ local: OfflineSpeech, lang: Lang, id: UUID, accept: @escaping (String) -> Void) async {
        partial = ""
        listening = lang
        cancelOffline = { local.stop() }
        do {
            try await local.start()
            guard session == id else { local.stop(); return }
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.record, mode: .measurement)
            try audio.setActive(true)
            let node = engine.inputNode
            let format = node.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else { throw CocoaError(.featureUnsupported) }
            local.attach(node, format: format)
            installedTap = true
            engine.prepare()
            try engine.start()
            finishAfter(12, accept)
            let listener = Task { [weak self] in
                do {
                    try await local.observe { [weak self] text, final in
                        guard let self, self.session == id else { return }
                        self.partial = text
                        if final { self.finish(accept) } else { self.finishAfter(1.7, accept) }
                    }
                } catch {
                    if self?.session == id { self?.finish(accept) }
                }
            }
            cancelOffline = { listener.cancel(); local.stop() }
        } catch {
            if session == id { stop(); issue = "无法启动麦克风，请检查音频输入设备。" }
        }
    }

    private func finishAfter(_ seconds: Double, _ accept: @escaping (String) -> Void) {
        timer?.cancel()
        timer = Task {
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            finish(accept)
        }
    }

    func finish(_ accept: (String) -> Void) {
        let word = partial.cleaned
        stop()
        if word.isEmpty { issue = "没有听清，请重新说一次，或使用键盘输入。" }
        else { accept(word) }
    }

    func stop() {
        session = UUID()
        timer?.cancel()
        if engine.isRunning { engine.stop() }
        if installedTap {
            engine.inputNode.removeTap(onBus: 0)
            installedTap = false
        }
        cancelOffline?()
        cancelOffline = nil
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        recognizer = nil
        if listening != nil {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        listening = nil
    }
}

struct VoiceButton: View {
    @Environment(Library.self) private var library
    var ui: Lang { library.ui }
    @Binding var source: Lang?
    let order: [Lang]
    let accept: (String, Lang) -> Void
    @State private var dictation = Dictation()
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group {
            if let source {
                Button { start(source) } label: { microphone }
            } else {
                Menu {
                    Section(ui.t("选择听写语言")) {
                        ForEach(order) { lang in Button(ui.t(lang.name)) { start(lang) } }
                    }
                } label: { microphone }
            }
        }
        .accessibilityLabel(ui.t("语音查词"))
        .onDisappear { dictation.stop() }
        .onChange(of: phase) { if phase == .background { dictation.stop() } }
        .alert(ui.t("语音查词"), isPresented: Binding(get: { dictation.issue != nil }, set: { if !$0 { dictation.issue = nil } })) {
            Button(ui.t("知道了")) { dictation.issue = nil }
        } message: { Text(ui.t(dictation.issue ?? "")) }
        .sheet(isPresented: Binding(get: { dictation.listening != nil }, set: { if !$0 { dictation.stop() } })) {
            if let lang = dictation.listening {
                VStack(spacing: 18) {
                    Image(systemName: "waveform").font(.largeTitle).foregroundStyle(Color.cobalt)
                    Text(dictation.partial.isEmpty ? ui.t("请说") + " " + lang.native + "…" : dictation.partial)
                        .font(.title2).lineLimit(2)
                    HStack(spacing: 24) {
                        Button(ui.t("取消")) { dictation.stop() }
                        Button(ui.t("查询")) { dictation.finish { accept($0,lang) } }
                            .buttonStyle(.borderedProminent).disabled(dictation.partial.isEmpty)
                    }
                }.padding().presentationDetents([.height(245)])
            }
        }
    }
    private var microphone: some View {
        Image(systemName: "mic.fill").font(.system(size: 19))
            .foregroundStyle(Color.soft).frame(width: 38, height: 44)
    }
    private func start(_ lang: Lang) {
        Task { await dictation.start(lang) { accept($0,lang) } }
    }
}
