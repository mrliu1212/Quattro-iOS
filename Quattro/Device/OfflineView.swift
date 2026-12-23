import SwiftUI
import Translation
import Speech
import AVFoundation

struct OfflineView: View {
    private struct Pair: Identifiable {
        let from: Lang
        let to: Lang
        var id: String { from.rawValue + "-" + to.rawValue }
    }
    private let pairs = Lang.allCases.enumerated().flatMap { i, lang in
        Lang.allCases.dropFirst(i + 1).map { Pair(from: lang, to: $0) }
    }
    var autoPrepare = false
    @Environment(Library.self) private var library
    @Environment(\.scenePhase) private var phase
    @State private var states: [String:LanguageAvailability.Status] = [:]
    @State private var preparing: Pair?
    @State private var all = false
    @State private var failed: String?
    @State private var started = false
    @State private var voices = Set<Lang>()
    @State private var dictation = Set<Lang>()
    @State private var issue: String?
    @State private var verified = false
    @State private var speechPacks = Set<Lang>()
    @State private var speechNeeded = Set<Lang>()
    @State private var installing = Set<Lang>()
    @State private var fractions: [Lang:Double] = [:]
    @State private var tested = Set<Lang>()
    @State private var speechFailed = false
    private var ui: Lang { library.ui }
    private var count: Int { states.values.filter { $0 == .installed }.count }
    private var missing: Pair? { pairs.first { states[$0.id] == .supported } }

    var body: some View {
        List {
            Section(ui.t("内置词库")) {
                database("Lexicon", label: "四语词典", icon: "books.vertical.fill", tint: .cobalt)
                database("Atlas", label: "扩展词典与例句", icon: "text.book.closed.fill", tint: Lang.zh.tint)
                database("Verbs", label: "动词变位", icon: "tablecells", tint: Lang.es.tint)
            }
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(ui.t("双向翻译")).font(.headline)
                        Spacer()
                        Text("\(count) / \(pairs.count)").monospacedDigit().foregroundStyle(Lang.it.tint).bold()
                    }
                    ProgressView(value: Double(count), total: Double(pairs.count)).tint(Lang.it.tint)
                    if let missing, preparing == nil {
                        Button { begin(missing, batch: true) } label: {
                            Label(ui.t("下载全部所需语言包"), systemImage: "arrow.down.circle.fill")
                                .font(.subheadline.bold()).frame(maxWidth: .infinity, minHeight: 34)
                        }.buttonStyle(.borderedProminent).accessibilityIdentifier("prepare-all")
                    }
                }.padding(.vertical, 6)
                    .accessibilityIdentifier("offline-pairs")
                ForEach(pairs) { pair in pairRow(pair) }
                if failed != nil {
                    Text(ui.t("下载未完成，请检查网络后重试。")).font(.footnote).foregroundStyle(Color.soft)
                }
            } header: {
                Text(ui.t("系统翻译语言包"))
            } footer: {
                Text(ui.t("下载需要联网并按系统提示确认。相同语言的资源可共用。下拉可重新检查。"))
            }
            Section {
                HStack {
                    Label(ui.t("Apple 智能"), systemImage: "sparkles")
                    Spacer()
                    Text(ui.t(issue == nil ? "可用" : "未就绪")).font(.subheadline.bold())
                        .foregroundStyle(issue == nil ? Lang.it.tint : Color.soft)
                }
                if let issue { Text(ui.t(issue)).font(.footnote).foregroundStyle(Color.soft) }
                support("朗读", icon: "speaker.wave.2", langs: voices)
                support("离线听写", icon: "mic", langs: dictation)
                ForEach(Lang.allCases.filter { installing.contains($0) }) { language in
                    HStack {
                        Text(ui.t(language.name)).foregroundStyle(language.tint)
                        Spacer()
                        if let amount = fractions[language], amount > 0 {
                            ProgressView(value: amount).frame(width: 100).tint(language.tint)
                            Text(amount.formatted(.percent.precision(.fractionLength(0)))).monospacedDigit()
                        } else { ProgressView().controlSize(.small) }
                    }.font(.subheadline)
                }
                if !speechNeeded.subtracting(installing).isEmpty {
                    Button {
                        Task { await installSpeech() }
                    } label: {
                        Label(ui.t("下载听写语言包"), systemImage: "arrow.down.circle")
                    }.disabled(preparing != nil)
                }
                if speechFailed && !speechNeeded.isEmpty {
                    Text(ui.t("下载未完成，请检查网络后重试。")).font(.footnote).foregroundStyle(Color.soft)
                }
            } header: {
                Text(ui.t("本机能力"))
            } footer: {
                Text(ui.t("语音标记表示系统支持该语言。实际使用还取决于系统语音资源和听写权限。"))
            }
        }
        .background(Color.paper).scrollContentBackground(.hidden).listSectionSpacing(17)
        .navigationTitle(ui.t("离线资源")).navigationBarTitleDisplayMode(.inline)
        .task {
            await refresh()
            guard !Task.isCancelled, autoPrepare, !started else { return }
            started = true
            if let missing { begin(missing, batch: true) }
            else { await verify(); await installSpeech() }
        }
        .onChange(of: phase) {
            if phase == .active && preparing == nil && (started || !autoPrepare) {
                Task { await refresh(); await verify() }
            }
        }
        .refreshable { if preparing == nil { await refresh(); await verify() } }
        .background {
            if let pair = preparing {
                Color.clear.translationTask(source: pair.from.language, target: pair.to.language) { session in
                    await prepare(pair, session: session)
                }.id(pair.id)
            }
        }
    }

    private func pairRow(_ pair: Pair) -> some View {
        HStack(spacing: 7) {
            Text(ui.t(pair.from.name)).foregroundStyle(pair.from.tint)
            Image(systemName: "arrow.left.arrow.right").font(.caption.bold()).foregroundStyle(Color.soft)
            Text(ui.t(pair.to.name)).foregroundStyle(pair.to.tint)
            Spacer()
            if preparing?.id == pair.id || states[pair.id] == nil {
                ProgressView().controlSize(.small)
            } else if states[pair.id] == .installed {
                Label(ui.t("已安装"),systemImage: "checkmark.circle.fill")
                    .font(.caption.bold()).foregroundStyle(Lang.it.tint)
            } else if states[pair.id] == .supported {
                Button { begin(pair, batch: false) } label: {
                    Label(ui.t(failed == pair.id ? "重试" : "下载"),systemImage: "arrow.down.circle")
                        .font(.subheadline.bold())
                }.buttonStyle(.borderless).disabled(preparing != nil)
            } else {
                Text(ui.t("不可用")).font(.caption).foregroundStyle(Color.soft)
            }
        }.font(.subheadline.weight(.medium)).frame(minHeight: 30)
    }

    private func support(_ label: String, icon: String, langs: Set<Lang>) -> some View {
        HStack {
            Label(ui.t(label), systemImage: icon)
            Spacer()
            ForEach(Lang.allCases) { lang in
                Text(lang.rawValue.uppercased()).font(.caption.bold())
                    .foregroundStyle(langs.contains(lang) ? lang.tint : Color.soft)
                    .strikethrough(!langs.contains(lang))
                    .accessibilityLabel(ui.t(lang.name) + " " + ui.t(langs.contains(lang) ? "可用" : "不可用"))
            }
        }.frame(minHeight: 34)
    }

    private func database(_ name: String, label: String, icon: String, tint: Color) -> some View {
        HStack {
            Label { Text(ui.t(label)) } icon: { Image(systemName: icon).foregroundStyle(tint) }
            Spacer()
            if let url = Bundle.main.url(forResource: name, withExtension: "sqlite"),
               let bytes = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, bytes > 0 {
                Text(ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file))
                    .font(.caption).foregroundStyle(Color.soft)
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Lang.it.tint)
            } else {
                Text(ui.t("不可用")).foregroundStyle(.secondary)
            }
        }.frame(minHeight: 32)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("offline-" + name)
    }

    private func begin(_ pair: Pair, batch: Bool) {
        failed = nil
        all = batch
        preparing = pair
        report("PREPARE " + pair.id)
    }

    @MainActor private func prepare(_ pair: Pair, session: TranslationSession) async {
        do {
            try await session.prepareTranslation()
        } catch {
            guard !Task.isCancelled else { return }
            report("STOP " + pair.id + " " + String((error as NSError).code))
            all = false
        }
        for i in 0..<4 {
            if i > 0 { try? await Task.sleep(for: .milliseconds(500)) }
            guard !Task.isCancelled, preparing?.id == pair.id else { return }
            await refresh()
            if states[pair.id] == .installed || !all { break }
        }
        guard !Task.isCancelled, preparing?.id == pair.id else { return }
        if states[pair.id] != .installed { failed = pair.id; all = false }
        if all, let missing { begin(missing, batch: true) }
        else {
            preparing = nil
            all = false
            await verify()
            if autoPrepare { await installSpeech() }
        }
    }

    @MainActor private func refresh() async {
        let availability = LanguageAvailability()
        var next: [String:LanguageAvailability.Status] = [:]
        for pair in pairs {
            let a = await availability.status(from: pair.from.language, to: pair.to.language)
            let b = await availability.status(from: pair.to.language, to: pair.from.language)
            guard !Task.isCancelled else { return }
            if a == .installed && b == .installed { next[pair.id] = .installed }
            else if a == .unsupported || b == .unsupported { next[pair.id] = .unsupported }
            else { next[pair.id] = .supported }
        }
        states = next
        if let failed, states[failed] == .installed { self.failed = nil }
        issue = Tutor.issue
        voices = Set(Lang.allCases.filter { AVSpeechSynthesisVoice(language: $0.voice) != nil })
        await checkSpeech()
        report(pairs.map { "\($0.id)=\(String(describing: next[$0.id]!))" }.joined(separator: " "))
        report("AI=\(issue == nil) voices=\(voices.map(\.rawValue).sorted()) dictation=\(dictation.map(\.rawValue).sorted())")
    }

    @MainActor private func checkSpeech() async {
        var installed = Set<Lang>()
        var pending = Set<Lang>()
        if #available(iOS 26, *) {
            for lang in Lang.allCases {
                let state = await OfflineSpeech.status(lang)
                if state == .installed { installed.insert(lang) }
                if state == .supported || state == .downloading { pending.insert(lang) }
            }
        }
        let legacy = Set(Lang.allCases.filter { SFSpeechRecognizer(locale: Locale(identifier: $0.voice))?.supportsOnDeviceRecognition == true })
        speechPacks = installed
        speechNeeded = pending
        installing.subtract(installed)
        dictation = installed.union(legacy)
        report("SPEECH installed=\(installed.map(\.rawValue).sorted()) pending=\(pending.map(\.rawValue).sorted())")
    }

    @MainActor private func installSpeech() async {
        guard #available(iOS 26, *) else { return }
        let needed = speechNeeded.subtracting(installing)
        installing.formUnion(needed)
        speechFailed = false
        // Downloads are independent. An asset waiting on iOS should not block other locales.
        let jobs = needed.map { lang in
            Task { @MainActor in
                report("INSTALL_DICTATION " + lang.rawValue)
                do {
                    try await OfflineSpeech.install(lang) { amount in
                        if fractions[lang] != amount { report("PROGRESS " + lang.rawValue + " " + String(amount)) }
                        fractions[lang] = amount
                    }
                } catch {
                    report("SPEECH_ERROR " + lang.rawValue + " " + error.localizedDescription)
                    speechFailed = true
                }
                installing.remove(lang)
                fractions[lang] = nil
                await checkSpeech()
            }
        }
        await testSpeech()
        for job in jobs {
            await job.value
            await testSpeech()
        }
        report("FINISHED")
    }

    @available(iOS 26, *)
    @MainActor private func testSpeech() async {
        guard autoPrepare else { return }
        let samples: [Lang:String] = [.es:"Me gusta el chocolate.", .it:"Mi piace il cioccolato.", .en:"I like chocolate.", .zh:"我喜欢吃巧克力。"]
        for lang in Lang.allCases where speechPacks.contains(lang) && !tested.contains(lang) {
            guard !Task.isCancelled else { return }
            tested.insert(lang)
            report("TEST " + lang.rawValue)
            guard let local = await OfflineSpeech(lang) else { continue }
            do {
                let value = try await local.check(lang, sample: samples[lang]!)
                report("HEARD " + lang.rawValue + " " + value)
            } catch { report("TEST_ERROR " + lang.rawValue + " " + error.localizedDescription) }
        }
    }

    // Only during setup from Xcode. Use fixed samples, never a user's history.
    @MainActor private func verify() async {
        guard autoPrepare, !verified, count == pairs.count, #available(iOS 26.0, *) else { return }
        verified = true
        let examples: [Lang:String] = [.es:"Hoy hace buen tiempo.", .zh:"今天天气很好。", .en:"The weather is nice today.", .it:"Oggi è una bella giornata."]
        var checks = 0
        for from in Lang.allCases {
            for to in Lang.allCases where from != to {
                guard !Task.isCancelled else { return }
                let line = examples[from]!
                let result = await Tutor.installedTranslations([line], from: from, to: to)[line] ?? ""
                if !result.isEmpty && result != line { checks += 1 }
                report(from.rawValue + "-" + to.rawValue + " " + result)
            }
        }
        report("CHECKED \(checks)/12")
    }

    private func report(_ message: String) {
        if autoPrepare { FileHandle.standardOutput.write(Data(("OFFLINE_" + message + "\n").utf8)) }
    }
}
