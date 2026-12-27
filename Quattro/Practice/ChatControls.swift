import SwiftUI

struct WindowOptions {
    var model:ChatModel?
    var effort:ChatEffort?
    var cloudContext,cloudOutput,deviceContext,deviceOutput:Int?
}

struct WindowControls: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Binding var options:WindowOptions
    let model:ChatModel
    private var ui:Lang { library.ui }
    private func limits(_ title:String,_ binding:Binding<Int?>,_ choices:[Int],_ inherited:Int) -> some View {
        Picker(ui.t(title),selection:binding) {
            Text(ui.t("跟随设置") + " · " + (inherited == 0 ? "Auto" : String(inherited))).tag(nil as Int?)
            Text("Auto").tag(Optional(0))
            ForEach(choices,id:\.self) { Text("\($0) tokens").tag(Optional($0)) }
        }
    }
    var body:some View {
        let defaults = library.chat
        NavigationStack {
            Form {
                Section(ui.t("当前窗口")) {
                    LabeledContent(ui.t("模型"),value:ui.t(model.title))
                    Picker(ui.t("推理强度"),selection:$options.effort) {
                        Text(ui.t("跟随设置") + " · " + defaults.effort.title).tag(nil as ChatEffort?)
                        ForEach(ChatEffort.allCases) { Text($0.title).tag(Optional($0)) }
                    }
                    Text(ui.t("推理强度适用于 Groq。Auto 根据问题选择速度和深度。")).font(.footnote).foregroundStyle(Color.soft)
                }
                Section(ui.t("云端模型")) {
                    limits("上下文预算",$options.cloudContext,[2048,4096,8192,16384],defaults.cloudContext)
                    limits("输出上限",$options.cloudOutput,[512,1024,2048,4096,8192],defaults.cloudOutput)
                }
                Section(ui.t("本机 AI")) {
                    limits("上下文预算",$options.deviceContext,PracticePlan.localBudgets,defaults.deviceContext)
                    limits("输出上限",$options.deviceOutput,PracticePlan.localLimits,defaults.deviceOutput)
                }
                Button(ui.t("恢复跟随设置")) { options = WindowOptions() }
            }.navigationTitle(ui.t("当前窗口")).navigationBarTitleDisplayMode(.inline)
            .toolbar { Button(ui.t("完成")) { dismiss() } }
        }
    }
}

struct TokenDetails:View {
    @Environment(Library.self) private var library
    let turn:DialogueTurn
    @State private var expanded = false
    private var ui:Lang { library.ui }
    var body:some View {
        if let m = turn.metering {
            VStack(alignment:.leading,spacing:6) {
                Button { expanded.toggle() } label: {
                    HStack(spacing:5) {
                        Image(systemName:"chart.bar")
                        Text(ui.t("Token 用量"))
                        if let total = turn.tokenCount { Text(String(total)) }
                        if let effort = turn.effortName { Text(effort) }
                        Image(systemName:expanded ? "chevron.up" : "chevron.down")
                    }.frame(minHeight:28).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityIdentifier("token-usage")
                if expanded {
                    LabeledContent(ui.t("上下文预算"),value:String(m.budget))
                    LabeledContent(ui.t("系统指令"),value:"≈ \(m.instructions)")
                    LabeledContent(ui.t("历史") + " · \(m.exchanges)",value:"≈ \(m.history)")
                    LabeledContent(ui.t("问题与材料"),value:"≈ \(m.prompt)")
                    LabeledContent(ui.t("输入"),value:m.input.map(String.init) ?? "≈ \(m.instructions+m.history+m.prompt)")
                    LabeledContent(ui.t("输出"),value:(m.output.map(String.init) ?? "≈ \(m.estimatedOutput ?? 0)") + " / \(m.outputLimit)")
                    if let finish = m.finish { LabeledContent(ui.t("结束原因"),value:finish) }
                    if m.retried { Text(ui.t("已降档重试")) }
                    Text(ui.t("≈ 为估算，实际用量以服务商为准。")).font(.caption2)
                }
            }.font(.caption.monospacedDigit()).foregroundStyle(Color.soft)
        } else if let tokens = turn.tokenCount {
            Text("\(tokens) tokens").font(.caption2).foregroundStyle(Color.soft)
        }
    }
}
