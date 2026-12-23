import SwiftUI

extension Interest {
    var tint: Color {
        switch self {
        case .football: Color(red:0.03,green:0.42,blue:0.27)
        case .sport: .cobalt
        case .music: Color(red:0.69,green:0.12,blue:0.38)
        case .travel: Color(red:0.05,green:0.38,blue:0.59)
        case .food: Color(red:0.71,green:0.26,blue:0.06)
        case .nature: Color(red:0.30,green:0.44,blue:0.08)
        case .science: Color(red:0.33,green:0.25,blue:0.67)
        case .screen: Color(red:0.62,green:0.23,blue:0.46)
        case .curiosities: Color(red:0.59,green:0.35,blue:0.03)
        }
    }
}

struct InterestView: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var size
    @State private var choices: Set<Interest>
    @State private var online: Bool
    private var ui: Lang { library.ui }

    init(plan: DailyPlan) {
        _choices = State(initialValue:plan.selected)
        _online = State(initialValue:plan.news)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text(ui.t("每日一句")).font(.headline)
                        Text("\(choices.count)/\(Interest.allCases.count)").monospacedDigit()
                            .font(.subheadline.bold()).foregroundStyle(Color.soft)
                        Spacer()
                        Button(ui.t(choices.count == Interest.allCases.count ? "清空选择" : "全选")) {
                            choices = choices.count == Interest.allCases.count ? [] : Set(Interest.allCases)
                        }.font(.subheadline.bold()).accessibilityIdentifier("interest-all")
                    }
                    Text(ui.t("每天从选中的兴趣里随机抽一个。换一句也会保留当天的主题。"))
                        .font(.subheadline).foregroundStyle(Color.soft).fixedSize(horizontal:false, vertical:true)
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:9),
                                            count:size.isAccessibilitySize ? 1 : (ui == .zh ? 3 : 2)),spacing:9) {
                        ForEach(Interest.allCases) { choice in tile(choice) }
                    }
                    .sensoryFeedback(.selection,trigger:choices)
                    if choices.isEmpty {
                        Text(ui.t("请至少选一个兴趣。")).font(.footnote.weight(.semibold)).foregroundStyle(Lang.es.tint)
                    }
                    VStack(alignment:.leading,spacing:9) {
                        Toggle(isOn:$online) {
                            Label(ui.t("用今日新闻出题"),systemImage:"newspaper")
                                .font(.headline)
                        }.tint(Lang.it.tint).accessibilityIdentifier("interest-news")
                        Text(ui.t(online
                            ? "只选本地今天发布的报道，按发布时间取最新一篇。没有合适的新闻时使用离线短文。"
                            : "仅使用内置练习，不访问新闻网站。"))
                            .font(.footnote).foregroundStyle(Color.soft).lineSpacing(3)
                            .fixedSize(horizontal:false,vertical:true)
                    }.padding(16).panel()
                }.padding(.horizontal,18).padding(.bottom,24).padding(.top,12)
            }
            .background(Color.paper)
            .navigationTitle(ui.t("我的兴趣")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button(ui.t("取消")) { dismiss() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button(ui.t("完成")) {
                        library.dailyPlan.configure(choices, news:online)
                        dismiss()
                    }.disabled(choices.isEmpty).accessibilityIdentifier("interest-done")
                }
            }
        }.environment(\.editMode,.constant(.inactive))
    }

    private func tile(_ topic: Interest) -> some View {
        let on = choices.contains(topic)
        return Button {
            if on { choices.remove(topic) } else { choices.insert(topic) }
        } label: {
            VStack(alignment:.leading,spacing:11) {
                HStack {
                    Image(systemName:topic.symbol).font(.system(size:22, weight:.medium))
                        .foregroundStyle(topic.tint)
                    Spacer()
                    Image(systemName:on ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(on ? topic.tint : Color.secondary.opacity(0.45))
                        .font(.system(size:17,weight:.medium))
                }
                Text(ui.t(topic.name)).font(.subheadline.bold()).multilineTextAlignment(.leading)
                    .foregroundStyle(on ? topic.tint : Color.ink).fixedSize(horizontal:false,vertical:true)
            }.padding(.horizontal,12).padding(.vertical,13)
                .frame(maxWidth:.infinity, minHeight:ui == .zh ? 92 : 88, alignment:.leading)
                .background(on ? topic.tint.opacity(0.095) : Color.white,in:RoundedRectangle(cornerRadius:18))
                .overlay(RoundedRectangle(cornerRadius:18).stroke(on ? topic.tint.opacity(0.36) : Color.ink.opacity(0.07)))
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityLabel(ui.t(topic.name))
            .accessibilityIdentifier("interest-" + topic.rawValue)
            .accessibilityAddTraits(on ? .isSelected : [])
    }
}
