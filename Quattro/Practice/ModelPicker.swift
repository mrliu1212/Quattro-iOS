import SwiftUI

private extension ChatModel {
    var symbol: String {
        switch self {
        case .auto: "sparkles"
        case .oss120: "bolt.fill"
        case .qwen: "character.bubble.fill"
        case .oss20: "hare.fill"
        case .router: "arrow.triangle.branch"
        case .device: "iphone"
        }
    }

    var tint: Color {
        switch self {
        case .auto, .qwen: Lang.zh.tint
        case .oss120, .router: .cobalt
        case .device, .oss20: Lang.it.tint
        }
    }
}

struct ChatEnginePicker: View {
    @Environment(Library.self) private var library
    @Binding var next: ChatModel?
    @State private var choosing = false
    var body: some View {
        let ui = library.ui
        let model = next ?? library.chat.preferred
        Button { choosing = true } label: {
            HStack(spacing: 6) {
                Image(systemName: model.symbol)
                Text(ui.t(model.title)).lineLimit(1).minimumScaleFactor(0.82)
                Image(systemName: "chevron.up.chevron.down").font(.caption2.bold())
            }.font(.subheadline.bold()).foregroundStyle(model.tint)
                .padding(.horizontal, 12).frame(height: 35)
                .background(model.tint.opacity(0.11), in: Capsule())
                .frame(minHeight: 40).contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityLabel(ui.t("本次模型") + " · " + ui.t(model.title))
            .accessibilityIdentifier("choose-model")
            .sheet(isPresented: $choosing) {
                ModelPicker(selection: model, choosingDefault: false) { next = $0 }
            }
    }
}

struct ModelPicker: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    let selection: ChatModel
    let choosingDefault: Bool
    let choose: (ChatModel) -> Void
    @State private var editing: ChatProvider?
    @State private var pending: ChatModel?
    private var settings: ChatSettings { library.chat }
    private var ui: Lang { library.ui }

    private func select(_ model: ChatModel) {
        if let provider = model.provider, !settings.enabled.contains(provider) {
            pending = model
            editing = provider
        } else {
            choose(model)
            dismiss()
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    if !choosingDefault {
                        Text(ui.t("只用于下一条消息，之后恢复默认。") + "  " + ui.t("默认模型") + " · " + ui.t(settings.preferred.title))
                            .font(.footnote).foregroundStyle(Color.soft)
                    }
                    row(.auto).panel(18)
                    ForEach(ChatProvider.allCases) { provider in
                        VStack(spacing: 5) {
                            HStack {
                                Text(provider.id).font(.headline)
                                Spacer()
                                Button {
                                    pending = nil
                                    editing = provider
                                } label: {
                                    Label(ui.t(keyLabel(provider)), systemImage: "key.fill")
                                        .font(.footnote.weight(.semibold)).frame(minHeight: 34)
                                }.accessibilityIdentifier("keys-" + provider.id)
                            }.padding(.horizontal, 4)
                            VStack(spacing: 0) {
                                let models = ChatModel.allCases.filter { $0.provider == provider }
                                ForEach(models) { model in
                                    if model != models.first { Divider().padding(.leading, 59) }
                                    row(model)
                                }
                            }.panel(18)
                        }
                    }
                    row(.device).panel(18)
                    VStack(alignment: .leading, spacing: 10) {
                        Label(ui.t("今日用量"), systemImage: "chart.bar.fill").font(.subheadline.bold())
                        Text(ui.t("按本机自然日统计。Groq 按免费计划每个模型每天 20 万 tokens 估算，OpenRouter 按每天 50 次估算。其他设备用量和服务商重置时间可能不同。"))
                        Text(ui.t("用云端模型时，当前问题、学习材料和本对话的近期问答（包括本机和折叠记录）会发送给对应服务商。选择本机时不会上传。"))
                        Text(ui.t("云端限流、断网或回答不可用时，自动尝试本机 AI。"))
                    }.font(.footnote).lineSpacing(2).foregroundStyle(Color.soft).padding(.horizontal, 6)
                }.padding(.horizontal, 17).padding(.vertical, 12)
            }
            .background(Color.paper)
            .navigationTitle(ui.t(choosingDefault ? "默认模型" : "本次模型")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(ui.t("关闭")) { dismiss() } } }
            .sheet(item: $editing, onDismiss: {
                if let pending, let provider = pending.provider, settings.enabled.contains(provider) {
                    select(pending)
                }
                pending = nil
            }) { provider in
                ChatConfiguration(provider: provider)
            }
        }.environment(\.editMode, .constant(.inactive))
    }

    private func keyLabel(_ provider: ChatProvider) -> String {
        if settings.enabled.contains(provider) { return "管理密钥" }
        return settings.stored.contains(provider) ? "确认启用" : "配置密钥"
    }

    private func row(_ model: ChatModel) -> some View {
        let selected = selection == model
        return Button { select(model) } label: {
            HStack(spacing: 11) {
                Image(systemName: model.symbol).font(.body.bold()).foregroundStyle(model.tint)
                    .frame(width: 36, height: 36).background(model.tint.opacity(0.11), in: Circle())
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Text(ui.t(model.title)).font(.body.weight(.semibold)).foregroundStyle(Color.ink)
                        if model == .oss120 || model == .qwen {
                            Text(ui.t(model == .oss120 ? "推荐" : "预览"))
                                .font(.caption2.bold()).foregroundStyle(model.tint)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(model.tint.opacity(0.08), in: Capsule())
                        }
                    }
                    detail(model).font(.caption).foregroundStyle(Color.soft)
                }.fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let provider = model.provider, !settings.enabled.contains(provider) {
                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(Color.soft)
                } else {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.title3).foregroundStyle(selected ? model.tint : Color.soft.opacity(0.35))
                }
            }.padding(.horizontal, 14).padding(.vertical, 13)
                .background(selected ? model.tint.opacity(0.05) : Color.clear)
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityIdentifier("model-" + model.id)
            .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private func detail(_ model: ChatModel) -> some View {
        if model == .auto {
            Text(ui.t("当前") + " · " + ui.t(settings.resolved(.auto).title))
        } else if model == .device {
            Text(ui.t(Tutor.issue ?? "离线可用，无云端日额度"))
        } else if let provider = model.provider, !settings.enabled.contains(provider) {
            Text(ui.t(settings.stored.contains(provider) ? "确认共享上下文后启用" : "添加密钥后可用"))
        } else {
            TimelineView(.periodic(from: .now, by: 30)) { tick in
                let usage = settings.usage(model, at: tick.date)
                VStack(alignment: .leading, spacing: 4) {
                    if model == .router {
                        Text(ui.t("免费路由") + " · " + ui.t("预计剩余") + " \(usage.estimatedRequests) " + ui.t("次请求"))
                    } else if let left = usage.estimatedTokens(for: model) {
                        Text(ui.t("预计剩余") + " \(left.formatted()) tokens").monospacedDigit()
                        ProgressView(value: Double(left), total: Double(ModelUsage.groqDailyTokens))
                            .tint(model.tint).accessibilityHidden(true)
                    }
                    HStack(spacing: 5) {
                        Text(ui.t("今日已用") + " \(usage.tokens.formatted())\(usage.missingUsage ? "+" : "") tokens")
                        if let count = usage.reportedRequests {
                            Text("· \(ui.t("上次剩余")) \(count) \(ui.t("次请求"))")
                        }
                    }.font(.caption2).monospacedDigit()
                    if usage.missingUsage { Text(ui.t("部分请求未返回用量")) }
                    if let until = usage.retryAt, usage.paused(at: tick.date) {
                        Text(ui.t("限流至") + " " + until.formatted(date: .omitted, time: .standard))
                            .foregroundStyle(Lang.es.tint)
                    }
                }
            }
        }
    }
}

struct ChatConfiguration: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    let provider: ChatProvider
    @State private var secret = ""
    @State private var failed = false
    @State private var confirm = false
    var body: some View {
        let ui = library.ui
        let settings = library.chat
        let stored = settings.stored.contains(provider)
        let legacy = stored && !settings.enabled.contains(provider)
        NavigationStack {
            Form {
                Section {
                    Text(ui.t(provider == .groq
                         ? "请使用 Groq 免费计划的个人密钥。付费账号可能计费，App 无法核实你的套餐。"
                         : "使用 OpenRouter 免费路由，实际回答的模型可能变化。"))
                    Link(ui.t("创建个人密钥"), destination: provider.keyPage)
                    Link(ui.t("查看服务商额度"), destination: provider.limitsPage)
                }
                Section {
                    Text(ui.t("用云端模型时，当前问题、学习材料和本对话的近期问答（包括本机和折叠记录）会发送给对应服务商。选择本机时不会上传。"))
                        .font(.footnote)
                    if provider == .router {
                        Text(ui.t("OpenRouter 会将请求转交给实际运行模型的服务商。")).font(.footnote)
                    }
                    SecureField(stored ? ui.t("替换密钥") : provider.keyPrefix + "…", text: $secret)
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                    if stored {
                        Button(ui.t("移除密钥"), role: .destructive) { confirm = true }
                            .confirmationDialog(ui.t("移除密钥"), isPresented: $confirm) {
                                Button(ui.t("移除密钥"), role: .destructive) {
                                    if settings.remove(provider) { dismiss() } else { failed = true }
                                }.accessibilityIdentifier("confirm-remove-key")
                            }
                    }
                } header: {
                    Text(ui.t(stored ? "已保存密钥" : "个人 API 密钥"))
                } footer: {
                    Text(ui.t("密钥只保存在本机钥匙串。"))
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Button {
                    if legacy && secret.isEmpty { settings.activate(provider) }
                    else if !settings.save(secret, for: provider) { failed = true; return }
                    secret = ""
                    dismiss()
                } label: {
                    Text(ui.t(legacy && secret.isEmpty ? "同意并启用已保存的密钥" : "保存并启用共享上下文"))
                        .font(.headline).multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.borderedProminent).tint(.cobalt)
                .disabled(!legacy && secret.isEmpty).accessibilityIdentifier("save-provider-key")
                .padding(.horizontal, 20).padding(.vertical, 10).background(.bar)
            }
            .navigationTitle(provider.id).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(ui.t("关闭")) { dismiss() } } }
            .alert(ui.t("密钥操作失败，请检查后再试。"), isPresented: $failed) { Button(ui.t("知道了")) {} }
        }.environment(\.editMode, .constant(.inactive))
    }
}
