import SwiftUI

struct ShortRead: View {
    @Environment(Library.self) private var library
    let lesson: Lesson
    let story: Lesson.Bulletin?
    @Binding var expanded: Bool
    let choose: (Lang) -> Void
    let materialReady: (ReadingMaterial) -> Void
    let discuss: (Example) -> Void
    @State private var article: ReadingMaterial?
    @State private var lookup: Entry?
    @State private var preparing = false
    @State private var attempt = 0
    private var ui:Lang { library.ui }
    private var study:Lang { lesson.entry.source }
    private var help:Lang { lesson.translationLanguage }
    private let green = Color(red:0.02,green:0.40,blue:0.35)
    private let violet = Color(red:0.35,green:0.24,blue:0.67)

    var body: some View {
        let page = story == nil ? ReadingMaterial.offline(lesson) : article
        VStack(alignment:.leading,spacing:15) {
            if let source = story ?? (library.dailyPlan.news ? library.dailyPlan.draw.story.flatMap({ $0.current(at:Date()) ? $0 : nil }) : nil) {
                Link(destination:source.url) {
                    Label(ui.t(story == nil ? "今日新闻" : "阅读新闻原文") + " · " + source.publisher,systemImage:"arrow.up.right.square.fill")
                        .font(.subheadline.bold()).frame(maxWidth:.infinity,minHeight:42)
                        .foregroundStyle(.white).background(Color.cobalt,in:Capsule())
                }.accessibilityIdentifier("explore-source")
            }
            opener
            if story != nil || page != nil { brief(page) }
            if story == nil {
                Label(ui.t("来源 · Lingora 离线练习"),systemImage:"book.closed")
                    .font(.caption).foregroundStyle(Color.soft)
            }
            let vocabulary = examples(page,patterns:false)
            if !vocabulary.isEmpty {
                group("重点词汇",rows:vocabulary,patterns:false)
            }
            group("实用句型",rows:examples(page,patterns:true),patterns:true)
            exchange
        }.task(id:attempt) {
            guard let story else { return }
            preparing = true
            defer { preparing = false }
            guard let material = await ReadingMaterial.brief(story,study:study,help:help,library:library),
                  !Task.isCancelled else { return }
            article = material
            materialReady(material)
            let notes = await material.annotated(for:lesson,library:library)
            if !Task.isCancelled { article = notes; materialReady(notes) }
        }
        .sheet(item:$lookup) { item in
            NavigationStack {
                ResultView(entry:item)
                    .navigationDestination(for:Entry.self) { ResultView(entry:$0) }
                    .toolbar {
                        ToolbarItem(placement:.cancellationAction) {
                            Button(ui.t("返回短文")) { lookup = nil }.accessibilityIdentifier("return-reading")
                        }
                    }
            }.presentationDragIndicator(.visible)
        }
    }

    private func show(_ text:String,language:Lang) {
        if !text.cleaned.isEmpty { lookup = Entry(word:text.cleaned,source:language) }
    }

    private var opener: some View {
        VStack(alignment:.leading,spacing:5) {
            HStack(spacing:6) {
                Label(study.native,systemImage:"sun.max.fill").font(.subheadline.bold()).foregroundStyle(study.tint)
                Spacer()
                Button {
                    library.keepTranslations(lesson)
                    show(lesson.line,language:study)
                } label: {
                    Image(systemName:"character.book.closed.fill").foregroundStyle(green)
                        .frame(width:40,height:40).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel(ui.t("查看四语对照")).accessibilityIdentifier("daily-compare")
                Listen(entry:lesson.entry)
            }
            LookupText(text:lesson.line,language:study,identifier:"daily-title",heading:true) { show($0,language:study) }
            Text(lesson.meaning).font(.callout.weight(.medium)).fixedSize(horizontal:false,vertical:true)
                .accessibilityIdentifier("daily-title-gloss")
        }.padding(.horizontal,16).padding(.top,4).padding(.bottom,15)
            .background {
                GeometryReader { proxy in
                    StoryBackground(story:story)
                        .frame(width:proxy.size.width,height:proxy.size.height,alignment:.bottomTrailing).clipped()
                        .overlay(LinearGradient(colors:[Color(red:1,green:0.94,blue:0.79),Color(red:1,green:0.94,blue:0.79).opacity(0.94),Color.white.opacity(0.50)],
                                                startPoint:.leading,endPoint:.trailing))
                }
            }.clipShape(RoundedRectangle(cornerRadius:22))
    }

    @ViewBuilder private func brief(_ page:ReadingMaterial?) -> some View {
        VStack(alignment:.leading,spacing:10) {
            HStack(spacing:6) {
                Label(ui.t(story == nil ? "离线短文" : "新闻摘要"),systemImage:"text.book.closed.fill")
                    .font(.subheadline.bold()).foregroundStyle(green)
                Spacer(minLength:4)
                translationMenu
                if let page { Listen(entry:Entry(word:page.text,source:page.language)) }
            }
            if let story {
                HStack(alignment:.top,spacing:6) {
                    Link(destination:story.url) {
                        VStack(alignment:.leading,spacing:5) {
                            HStack(spacing:4) {
                                Image(systemName:"newspaper")
                                Text(ui.t("阅读新闻原文") + " · " + story.publisher)
                                Image(systemName:"arrow.up.right")
                            }.font(.caption.bold()).foregroundStyle(violet)
                            Text(story.title).font(.subheadline.weight(.medium)).foregroundStyle(Color.ink)
                                .multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true)
                            Text(verbatim:story.url.absoluteString).font(.caption2).foregroundStyle(violet)
                                .lineLimit(1).truncationMode(.middle).accessibilityIdentifier("article-url")
                            Text(story.published.formatted(.dateTime.month(.abbreviated).day().hour().minute().locale(Locale(identifier:ui.voice))))
                                .font(.caption2).foregroundStyle(Color.soft)
                        }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
                    }.accessibilityIdentifier("daily-article")
                    ShareLink(item:story.url) {
                        Image(systemName:"square.and.arrow.up").font(.subheadline.weight(.medium))
                            .frame(width:36,height:36).glassChip(violet,in:Circle())
                    }.accessibilityIdentifier("share-article")
                }.buttonStyle(.plain).padding(11)
                    .background(violet.opacity(0.06),in:RoundedRectangle(cornerRadius:15))
            }
            if let story, let summary = story.summary, page?.language != story.originalLanguage {
                DisclosureGroup(ui.t("原文摘录") + " · " + story.originalLanguage.native) {
                    LookupText(text:summary,language:story.originalLanguage,identifier:"original-excerpt",mode:.definition) {
                        show($0,language:story.originalLanguage)
                    }.padding(.top,6)
                }.font(.footnote.weight(.medium)).tint(violet)
            }
            if let page {
                if page.language != study {
                    Label(ui.t("显示新闻原文") + " · " + page.language.native,systemImage:"globe")
                        .font(.caption.bold()).foregroundStyle(Color.soft)
                }
                if let headline = page.headline {
                    LookupText(text:headline.sentence,language:page.language,identifier:"article-title",heading:true) {
                        show($0,language:page.language)
                    }
                    if expanded && !headline.translation.isEmpty {
                        gloss(headline.translation,id:"article-translation")
                    }
                }
                if expanded && page.translated {
                    ForEach(page.sentences.indices,id:\.self) { i in
                        let pair = page.sentences[i]
                        VStack(alignment:.leading,spacing:6) {
                            LookupText(text:pair.sentence,language:page.language,identifier:i == 0 ? "daily-reading" : "daily-reading-\(i)") {
                                show($0,language:page.language)
                            }
                            gloss(pair.translation,id:"brief-translation-\(i)")
                        }
                    }
                } else {
                    LookupText(text:page.text,language:page.language) { show($0,language:page.language) }
                }
                if page.language != study || (!page.translated && expanded) {
                    HStack {
                        Text(ui.t("请检查系统语言包")).font(.footnote).foregroundStyle(Color.soft)
                        Spacer()
                        Button(ui.t("重试")) { attempt += 1 }.disabled(preparing)
                    }
                }
                // Do not cross-fade a selectable paragraph with its sentence views.
                Button { setTranslation(!expanded) } label: {
                    HStack(spacing:6) {
                        Image(systemName:"character.bubble")
                        Text(ui.t(expanded ? "收起译文" : "逐句翻译"))
                        Spacer()
                        Text(help.native).fontWeight(.medium)
                        Image(systemName:expanded ? "chevron.up" : "chevron.down").font(.caption.bold())
                    }.font(.subheadline.bold()).foregroundStyle(help.tint)
                        .padding(.horizontal,12).frame(minHeight:43)
                        .background(help.tint.opacity(0.075),in:RoundedRectangle(cornerRadius:13))
                }.buttonStyle(.plain).accessibilityIdentifier("brief-toggle")
                Label(ui.t("点词查询，长按拖选短语"),systemImage:"hand.tap").font(.caption).foregroundStyle(Color.soft)
            } else if preparing {
                ProgressView().frame(maxWidth:.infinity,minHeight:65)
            }
        }.padding(.horizontal,15).padding(.top,5).padding(.bottom,14).panel(19)
    }

    private func setTranslation(_ visible:Bool, language:Lang? = nil) {
        var transaction = Transaction(animation:nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            if let language { choose(language) }
            expanded = visible
        }
    }

    private var translationMenu: some View {
        Menu {
            ForEach(Lang.targets(for:study,order:library.order)) { lang in
                Button {
                    setTranslation(true,language:lang)
                } label: {
                    if help == lang { Label(lang.native,systemImage:"checkmark") }
                    else { Text(lang.native) }
                }.accessibilityIdentifier("translate-" + lang.rawValue)
            }
        } label: {
            HStack(spacing:4) {
                Image(systemName:"character.bubble")
                Text(help.native)
                Image(systemName:"chevron.down").font(.caption2.bold())
            }.font(.caption.bold()).foregroundStyle(help.tint)
                .padding(.horizontal,9).frame(minHeight:33).background(help.tint.opacity(0.09),in:Capsule())
        }.accessibilityLabel(ui.t("翻译语言") + " " + help.native).accessibilityIdentifier("brief-language")
    }

    private func gloss(_ text:String,id:String) -> some View {
        Text(text).font(.callout).lineSpacing(3).foregroundStyle(Color.ink.opacity(0.8))
            .fixedSize(horizontal:false,vertical:true).padding(.leading,11)
            .overlay(alignment:.leading) { Capsule().fill(help.tint.opacity(0.45)).frame(width:3) }
            .accessibilityIdentifier(id)
    }

    private func examples(_ page:ReadingMaterial?,patterns:Bool) -> [Example] {
        var items = patterns ? page?.patterns ?? [] : page?.terms ?? []
        if let focus = lesson.focus {
            let item = focus.rows[patterns ? 1 : 0]
            let point = Example(sentence:item[study]!,translation:item[help]!)
            items.removeAll { $0.sentence.cleaned.lowercased() == point.sentence.cleaned.lowercased() }
            if patterns { items.insert(point,at:0) } else { items.insert(point,at:min(items.count,1)) }
            if let streak = focus.streak {
                if patterns {
                    items.insert(Example(sentence:streak[study]!,translation:streak[help]!),at:1)
                } else {
                    let team:[Lang:String] = [.es:"equipo",.zh:"队",.it:"squadra",.en:"team"]
                    items.insert(Example(sentence:team[study]!,translation:team[help]!),at:0)
                }
            }
        } else if patterns {
            items.insert(Example(sentence:lesson.line,translation:lesson.meaning),at:0)
        }
        var seen = Set<String>()
        return Array(items.filter { seen.insert($0.sentence.cleaned.lowercased()).inserted }.prefix(patterns ? 4 : 5))
    }

    private func group(_ title:String,rows:[Example],patterns:Bool) -> some View {
        let tint = patterns ? violet : green
        return VStack(alignment:.leading,spacing:0) {
            HStack {
                Label(ui.t(title),systemImage:patterns ? "text.quote" : "bookmark.fill")
                Text("\(rows.count)").font(.caption.bold()).padding(.horizontal,7).padding(.vertical,3)
                    .background(tint.opacity(0.1),in:Capsule())
                Spacer()
            }.font(.subheadline.bold()).foregroundStyle(tint).padding(.bottom,4)
            ForEach(rows.indices,id:\.self) { i in
                if i > 0 { Divider() }
                let row = rows[i]
                VStack(alignment:.leading,spacing:4) {
                    LookupText(text:row.sentence,language:study,
                               identifier:(patterns ? "reading-pattern" : "reading-term") + (i == 0 ? "" : "-\(i)"),
                               mode:.learning) { show($0,language:study) }
                    LookupText(text:row.translation,language:help,identifier:"reading-gloss-\(i)",
                               mode:.definition) { show($0,language:help) }
                }.padding(.vertical,8)
            }
            if patterns {
                VStack(alignment:.leading,spacing:4) {
                    Label(ui.t("用法提示"),systemImage:"lightbulb.fill").font(.caption.bold()).foregroundStyle(violet)
                    Text(lesson.note).font(.subheadline).lineSpacing(3).fixedSize(horizontal:false,vertical:true)
                        .accessibilityIdentifier("daily-usage-note")
                }.frame(maxWidth:.infinity,alignment:.leading).padding(12)
                    .background(violet.opacity(0.075),in:RoundedRectangle(cornerRadius:13))
            }
        }.padding(.horizontal,15).padding(.top,15).padding(.bottom,patterns ? 15 : 6).panel(19)
    }

    private var exchange: some View {
        VStack(alignment:.leading,spacing:12) {
            Label(ui.t("对话示例"),systemImage:"bubble.left.and.bubble.right.fill")
                .font(.subheadline.bold()).foregroundStyle(green)
            dialogueLine("A",line:lesson.entry,translation:lesson.meaning,color:study.tint)
            Divider()
            dialogueLine("B",line:lesson.example,translation:lesson.translatedExample,color:green)
        }.padding(15).background(green.opacity(0.065),in:RoundedRectangle(cornerRadius:19))
    }

    private func dialogueLine(_ name:String,line:Entry,translation:String,color:Color) -> some View {
        let example = Example(sentence:line.word,translation:translation)
        return HStack(alignment:.top,spacing:9) {
            Text(name).font(.caption.bold()).frame(width:23,height:23).foregroundStyle(.white).background(color,in:Circle())
            Button { discuss(example) } label: {
                VStack(alignment:.leading,spacing:5) {
                    Text(line.word).font(.callout.weight(.semibold)).foregroundStyle(Color.ink)
                    Text(translation).font(.subheadline).foregroundStyle(Color.soft)
                }.multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true)
                    .frame(maxWidth:.infinity,alignment:.leading)
            }.buttonStyle(.plain)
            VStack(spacing:0) {
                Listen(entry:line)
                Button { discuss(example) } label: {
                    Image(systemName:"bubble.left.and.text.bubble.right.fill").foregroundStyle(color).frame(width:44,height:36)
                }.accessibilityLabel(ui.t("问这句")).accessibilityIdentifier(name == "B" ? "ask-context" : "ask-starter")
            }
        }
    }
}
