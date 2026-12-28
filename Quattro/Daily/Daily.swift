import SwiftUI

struct StoryBackground: View {
    let story: Lesson.Bulletin?
    var body: some View {
        AsyncImage(url:story?.imageURL) { phase in
            (phase.image ?? Image("Coast")).resizable().scaledToFill()
        }
        .accessibilityHidden(true)
    }
}

struct DailyCard: View {
    @Environment(Library.self) private var library
    @Environment(\.scenePhase) private var phase
    @State private var choosing = false
    @State private var showSourceInfo = false
    var ui: Lang { library.ui }
    var plan: DailyPlan { library.dailyPlan }
    let open: (Lesson) -> Void

    var body: some View {
        TimelineView(.everyMinute) { context in
            let date = context.date
            let clock = Int(date.timeIntervalSince1970 / 60)
            let key = "\(DailyDraw.dayKey(date))-\(clock)-\(plan.version)-\(phase == .active)"
            let item = plan.lesson(source:library.dailyLanguage,language:library.dailyExplanation ?? ui,order:library.order)
            card(item, topic:plan.draw.topic)
                .task(id:key) {
                    if phase == .active { await plan.refresh(at: Date(), source:library.dailyLanguage) }
                }
        }
        .sheet(isPresented:$choosing) { InterestView(plan:plan) }
    }

    private func card(_ item: Lesson, topic: Interest) -> some View {
        let short = TermTitle.width(item.line,size:28) < 225
        let date = item.bulletin?.published
        let article = plan.news ? plan.draw.story.flatMap { $0.current(at:Date()) ? $0 : nil } : nil
        return VStack(alignment:.leading,spacing:0) {
            HStack(spacing:7) {
                Image(systemName:"sun.max.fill").foregroundStyle(Color.orange)
                Text(ui.t("每日一句")).font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.82)
                Text(item.entry.source.rawValue.uppercased())
                    .font(.caption2.bold()).tracking(0.7).foregroundStyle(item.entry.source.tint)
                    .padding(.horizontal,7).padding(.vertical,3).background(.white.opacity(0.8),in:Capsule())
                    .accessibilityIdentifier("daily-source")
                Spacer(minLength:0)
                Group {
                    if let article {
                        Link(destination:article.url) {
                            Label(ui.t("原文"),systemImage:"arrow.up.right.square.fill")
                        }
                    } else {
                        Button { showSourceInfo = true } label: {
                            Label(ui.t("原文"),systemImage:"info.circle")
                        }
                    }
                }.font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.75)
                    .padding(.horizontal,10).padding(.vertical,7)
                    .foregroundStyle(article == nil ? Color.ink : Color.white)
                    .background(article == nil ? Color.white.opacity(0.85) : Color.cobalt,in:Capsule())
                    .accessibilityIdentifier("source-action")
                    .alert(ui.t("原文"),isPresented:$showSourceInfo) {
                        if plan.news {
                            Button(ui.t("重试")) { plan.returnToNews() }
                        } else {
                            Button(ui.t("设置")) { choosing = true }
                        }
                        Button(ui.t("取消"),role:.cancel) {}
                    } message: {
                        Text(ui.t(plan.news ? "暂未获取到今日新闻" : "新闻已关闭，离线练习没有新闻原文。"))
                    }
                Button { withAnimation(.easeInOut(duration:0.22)) { plan.rotate() } } label: {
                    Image(systemName:"arrow.triangle.2.circlepath").font(.subheadline.bold())
                        .frame(width:44,height:44).contentShape(Rectangle())
                }.accessibilityLabel(ui.t("换一句")).accessibilityIdentifier("rotate-daily")
            }.foregroundStyle(Color.ink)
            HStack(spacing:9) {
                Button { choosing = true } label: {
                    HStack(spacing:5) {
                        Image(systemName:topic.symbol)
                        Text(ui.t(topic.name))
                        Image(systemName:"chevron.down").font(.system(size:9,weight:.bold))
                    }.font(.caption.bold()).foregroundStyle(topic.tint)
                        .padding(.horizontal,10).padding(.vertical,6)
                        .background(topic.tint.opacity(0.10),in:Capsule())
                }.buttonStyle(.plain)
                    .accessibilityLabel(ui.t(topic.name)).accessibilityIdentifier("daily-topic")
                if let source = item.bulletin, let date {
                    Text(source.publisher + " · " + date.formatted(.dateTime.month(.abbreviated).day().hour().minute().locale(Locale(identifier:ui.voice))))
                        .font(.caption.weight(.medium)).accessibilityIdentifier("daily-publisher")
                } else {
                    Text(ui.t("离线练习")).font(.caption.weight(.medium)).accessibilityIdentifier("daily-offline")
                }
            }.foregroundStyle(Color.soft).fixedSize(horizontal:false, vertical:true)
            Text(item.line).accessibilityIdentifier("daily-line")
                .font(.system(size:short ? 30 : (item.line.count > 72 ? 21 : 24), weight:.bold,design:.serif))
                .tracking(-0.4).lineSpacing(2).fixedSize(horizontal:false,vertical:true)
                .padding(.top,13).padding(.trailing,10)
            Text(item.meaning).font(.subheadline.weight(.medium)).foregroundStyle(Color.ink.opacity(0.8))
                .fixedSize(horizontal:false,vertical:true).padding(.top,7).padding(.trailing,18)
            if plan.news {
                VStack(alignment:.leading,spacing:6) {
                    if let story = article {
                        Link(destination:story.url) {
                            VStack(alignment:.leading,spacing:4) {
                                Label(ui.t("阅读新闻原文") + " · " + story.publisher,systemImage:"arrow.up.right.square")
                                    .font(.caption.bold())
                                Text(story.title).font(.footnote.weight(.medium)).lineLimit(2)
                                    .multilineTextAlignment(.leading).foregroundStyle(Color.ink)
                            }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
                        }.accessibilityIdentifier("daily-source")
                    } else if plan.draw.checked != nil {
                        Text(ui.t("暂未获取到今日新闻")).font(.caption).foregroundStyle(Color.soft)
                    }
                    if plan.draw.offset != 0 || (item.bulletin == nil && plan.draw.checked != nil) {
                        Button { plan.returnToNews() } label: {
                            Label(ui.t(plan.draw.offset != 0 ? "返回今日新闻" : "重试"),systemImage:"arrow.clockwise")
                                .font(.caption.bold()).frame(minHeight:32)
                        }.accessibilityIdentifier("daily-news-retry")
                    }
                }.padding(.trailing,10).padding(.top,10)
            }
            HStack(spacing:12) {
                Listen(entry:item.entry)
                Button { open(item) } label: {
                    HStack(spacing:5) {
                        Text(ui.t("查看拆解"))
                        Image(systemName:"arrow.up.right").font(.caption.bold())
                    }.font(.subheadline.bold()).frame(minHeight:44)
                }.accessibilityIdentifier("open-daily")
                let bookmark = Entry(word:item.line.cleaned,source:item.entry.source)
                Bookmark(entry:bookmark,sense:Sense(id:"",gloss:"",terms:item.terms.mapValues { [$0] })) {
                    library.keepTranslations(item)
                }
            }.lineLimit(1).minimumScaleFactor(0.78).padding(.top,12)
        }.padding(.leading,19).padding(.trailing,11).padding(.top,6).padding(.bottom,24)
            .frame(maxWidth:.infinity,alignment:.leading)
            .background {
                GeometryReader { proxy in
                    let cream = Color(red:1,green:0.97,blue:0.89)
                    ZStack {
                        StoryBackground(story:item.bulletin)
                            .frame(width:proxy.size.width,height:proxy.size.height,alignment:.bottomTrailing).clipped()
                        LinearGradient(colors:[cream.opacity(0.9),cream.opacity(0.93),cream.opacity(0.04)],
                                       startPoint:.init(x:0.24,y:0.3),endPoint:.init(x:0.98,y:0.98))
                    }
                }
            }.clipShape(RoundedRectangle(cornerRadius:24))
    }
}

struct LessonView: View {
    let lesson: Lesson
    let open: (Entry) -> Void

    var body: some View {
        Conversation(entry: lesson.entry, equivalent: lesson.meaning,
                     context: lesson.context, language: lesson.language, lesson: lesson, open: open, terms: lesson.terms)
    }
}
