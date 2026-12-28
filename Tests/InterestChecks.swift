import Foundation

@main
struct InterestChecks {
    @MainActor static func main() async {
        let suite = "Quattro.Interests." + UUID().uuidString
        let defaults = UserDefaults(suiteName:suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let deck = InterestDeck(url: URL(fileURLWithPath: "Quattro/DailyTopics.txt"))
        let now = Date()
        let plan = DailyPlan(defaults: defaults, deck: deck, now: now)
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding:.day,value:1,to:now)!
        let stories = try! String(contentsOfFile:"Quattro/ShortReads.txt",encoding:.utf8)
        let blocks = stories.components(separatedBy:"\n\n")
        precondition(Set(blocks.compactMap { $0.split(separator:"\n").first.map(String.init) }) == Set(Interest.allCases.map(\.rawValue)))
        for block in blocks {
            let rows = block.split(separator:"\n").dropFirst().map { $0.components(separatedBy:";") }
            precondition(Set(rows.map { $0[0] }) == Set(Lang.editorial.map(\.rawValue)))
            precondition(rows.allSatisfy { $0.count == 5 && $0[1].contains($0[2]) && $0[1].contains($0[3]) && !$0[4].isEmpty })
        }
        let extras = DailyFocus.load(URL(fileURLWithPath:"Quattro/ReadingExtras.txt"),count:4)
        let guides = DailyFocus.load(URL(fileURLWithPath:"Quattro/DailyFocus.txt"),count:3)
        precondition(guides.count == 32 && extras.count == 9)
        for block in blocks {
            let topic = String(block.split(separator:"\n").first!)
            let data = block.split(separator:"\n").dropFirst().map { $0.components(separatedBy:";") }
            var counts: [Int] = []
            for row in data {
                let lang = Lang(rawValue:row[0])!
                for cue in extras[topic]!.rows.prefix(3) { precondition(row[1].localizedCaseInsensitiveContains(cue[lang]!),row[1]) }
                counts.append(ReadingLines.split(row[1],language:lang).count)
            }
            precondition(Set(counts).count == 1 && counts[0] >= 2,topic + String(describing:counts))
        }
        let mismatched = ReadingLines.pairs(["one","two"],["uno y dos"],language:.en,help:.es)
        precondition(mismatched == [Example(sentence:"one two",translation:"uno y dos")])
        print("PASS 36 readings, secondary vocabulary, aligned sentences, safe mismatch fallback")
        var lessons = 0
        for topic in Interest.allCases {
            plan.configure([topic], news:false, now: now)
            precondition(!plan.lookupNeeded(at:now))
            precondition(plan.draw.topic == topic)
            let n = deck.cards[topic,default:[]].count
            precondition(n >= 3, topic.name)
            var seen = Set<String>()
            for _ in 0..<n {
                for src in Lang.editorial {
                    for target in Lang.editorial {
                        let item = plan.lesson(source:src,language:target,order:Lang.editorial)
                        let guide = guides[item.terms[.en]!]!
                        for cue in guide.rows.prefix(2) { precondition(item.line.contains(cue[src]!),item.line) }
                        if let streak = guide.streak {
                            precondition(item.example.word.contains(streak[src]!))
                            let note = guide.tip(learning:src,in:target)
                            precondition(note.contains(streak[src]!))
                            if src == .es && target == .en { precondition(!note.contains("In a row")) }
                        }
                        let flipped = item.displaying(study:target,translation:src,order:Lang.editorial)
                        precondition(flipped.line == item.terms[target]! && flipped.translationLanguage != target)
                        precondition(item.entry.source == src && item.language == target && item.translationLanguage != src)
                        precondition(item.line != item.meaning && item.words.count >= 2 && !item.note.isEmpty)
                        precondition(item.example.word != item.translatedExample && item.terms.count == 4 && item.examples.count == 4)
                        if src == .es { seen.insert(item.line) }
                        lessons += 1
                    }
                }
                plan.rotate()
            }
            precondition(seen.count == n)
            let copy = DailyPlan(defaults:defaults,deck:deck,now:now)
            precondition(copy.selected == [topic] && !copy.news && copy.draw.token == plan.draw.token)
            let old = plan.draw.fallback
            plan.roll(tomorrow)
            precondition(plan.draw.fallback != old && plan.draw.topic == topic)
            precondition(!NewsFeed.sources(for: topic).isEmpty)
        }
        let cup = deck.relatedIndex(.football,title:"Qatar and the winter World Cup")!
        precondition(deck.cards[.football]![cup].exercise.translations[.es]!.line.contains("Mundial"))
        let ep = deck.relatedIndex(.music,title:"Artists link up for new EP")!
        precondition(deck.cards[.music]![ep].exercise.translations[.es]!.line.contains("EP"))
        let choices: Set<Interest> = [.music,.football]
        plan.configure(choices,news:true,now:now)
        for day in 1...80 {
            let when = calendar.date(byAdding:.day,value:day,to:now)!
            plan.roll(when)
            let d = plan.draw
            precondition(choices.contains(d.topic))
            plan.roll(when)
            precondition(d.token == plan.draw.token)
        }
        plan.configure([.football],news:true,now:now)
        let feed = NewsFeed.sources(for:.football)[0]
        let stamp = ISO8601DateFormatter().date(from:"2026-03-15T00:10:00Z")!
        var madrid = Calendar(identifier:.gregorian)
        madrid.timeZone = TimeZone(identifier:"Europe/Madrid")!
        let xml = """
        <rss xmlns:media="http://search.yahoo.com/mrss/"><channel><title>Channel</title>
        <item><media:thumbnail url="https://ichef.bbci.co.uk/photo.jpg" width="640"/><description><![CDATA[<p>A goal in the last minute changed the game.</p><p>Fans stayed to celebrate.</p><a>Continue reading…</a>]]></description><title><![CDATA[Last-minute goal in a historic derby]]></title><pubDate>Sat, 14 Mar 2026 23:30:00 GMT</pubDate><link>https://www.bbc.com/sport/football/abc</link></item>
        <item><description><![CDATA[<p>A goal in the last minute changed the game.</p><p>Fans stayed to celebrate.</p><a>Continue reading…</a>]]></description><title>Old headline example</title><link>https://www.bbc.com/sport/football/a</link><pubDate>Sat, 14 Mar 2026 22:30:00 GMT</pubDate></item>
        <item><description><![CDATA[<p>A goal in the last minute changed the game.</p><p>Fans stayed to celebrate.</p><a>Continue reading…</a>]]></description><title>Future headline example</title><link>https://www.bbc.com/sport/football/b</link><pubDate>Sun, 15 Mar 2026 00:11:00 GMT</pubDate></item>
        <item><description><![CDATA[<p>A goal in the last minute changed the game.</p><p>Fans stayed to celebrate.</p><a>Continue reading…</a>]]></description><title>Another sports headline</title><link>https://bbc.com.example.org/test</link><pubDate>Sun, 15 Mar 2026 00:01:00 GMT</pubDate></item>
        </channel></rss>
        """
        let data = Data(xml.utf8)
        let list = feed.items(data,for:.football,at:stamp,calendar:madrid)
        precondition(list.count == 1 && list[0].title.hasPrefix("Last-minute"))
        precondition(list[0].summary == "A goal in the last minute changed the game. Fans stayed to celebrate.")
        let savedSource = try! JSONEncoder().encode(list[0])
        let decodedArticle = try! JSONDecoder().decode(Lesson.Bulletin.self,from:savedSource)
        precondition(decodedArticle.url.absoluteString == "https://www.bbc.com/sport/football/abc")
        precondition(list[0].imageURL?.host == "ichef.bbci.co.uk")
        let foreign = xml.replacingOccurrences(of:"ichef.bbci.co.uk",with:"bbci.co.uk.example.org")
        precondition(feed.items(Data(foreign.utf8),for:.football,at:stamp,calendar:madrid).first?.imageURL == nil)
        let ordered = xml.replacingOccurrences(of:"00:11:00",with:"00:03:00")
        let pair = feed.items(Data(ordered.utf8),for:.football,at:stamp,calendar:madrid)
        precondition(pair.count == 2)
        for group in [pair,Array(pair.reversed())] {
            precondition(NewsFeed.latest(group, at:stamp, calendar:madrid)?.title == "Future headline example")
        }
        let noTime = xml.replacingOccurrences(of:"pubDate",with:"updated")
        precondition(feed.items(Data(noTime.utf8),for:.football,at:stamp,calendar:madrid).isEmpty)
        let oldPath = xml.replacingOccurrences(of:"www.bbc.com/sport/football/abc",with:"www.theguardian.com/football/2025/mar/07/abc")
        precondition(NewsFeed.sources(for:.football)[1].items(Data(oldPath.utf8),for:.football,at:stamp,calendar:madrid).isEmpty)
        precondition(feed.items(data,for:.sport,at:stamp,calendar:madrid).isEmpty)
        precondition(feed.items(Data("invalid".utf8),for:.football,at:stamp).isEmpty)
        let story = Lesson.Bulletin(title:list[0].title,publisher:feed.publisher,url:list[0].url,published:now,summary:list[0].summary)
        let token = plan.draw.token
        plan.rotate()
        plan.accept(story,generated:nil,token:token,now:now)
        precondition(plan.draw.story == nil)
        while plan.draw.offset != 0 { plan.rotate() }
        plan.accept(story,generated:nil,token:plan.draw.token,now:now)
        plan.rotate()
        precondition(plan.draw.story == story && plan.lesson(source:.es,language:.zh,order:Lang.editorial,now:now).bulletin == nil)
        plan.returnToNews(now:now)
        precondition(plan.lesson(source:.es,language:.zh,order:Lang.editorial,now:now).bulletin?.url == story.url)
        let copy = DailyPlan(defaults:defaults,deck:deck,now:now)
        let news = copy.lesson(source:.es,language:.zh,order:Lang.editorial)
        precondition(news.context.contains(story.title) && news.context.contains(story.summary!))
        precondition(!news.studyContext(story:nil).contains(story.title))
        copy.useAlternative(.music,token:copy.draw.token,now:now)
        precondition(copy.draw.story == story)
        print("PASS news context, publisher thumbnail and unrelated host rejection")
        precondition(news.bulletin == story && !copy.lookupNeeded(at:now))
        precondition(copy.lookupNeeded(at:now.addingTimeInterval(901)))
        precondition(copy.lesson(source:.es,language:.zh,order:Lang.editorial,now:tomorrow).bulletin == nil)
        let stale = Lesson.Bulletin(title:story.title,publisher:feed.publisher,url:story.url,published:now.addingTimeInterval(-3600),summary:"Outdated")
        copy.accept(stale,generated:nil,token:copy.draw.token,now:now)
        precondition(copy.draw.story == story)
        copy.configure([.football],news:false,now:now)
        precondition(copy.lesson(source:.es,language:.zh,order:Lang.editorial).bulletin == nil)
        copy.configure([.music],news:true,now:now)
        precondition(copy.draw.story == nil && copy.lookupNeeded(at:now))
        copy.accept(story,generated:nil,token:token,now:now)
        precondition(copy.draw.story == nil)
        copy.accept(nil,generated:nil,token:copy.draw.token,now:now)
        precondition(!copy.lookupNeeded(at:now) && copy.lookupNeeded(at:now.addingTimeInterval(3601)))
        let song = Lesson.Bulletin(title:"New album out this week",publisher:"Pitchfork",url:URL(string:"https://pitchfork.com/news/")!,published:now,summary:"A musician recorded a new album in a small studio.")
        let sample = deck.cards[.music]![0].exercise
        copy.accept(song,generated:sample,token:copy.draw.token,now:now)
        precondition(copy.lesson(source:.it,language:.zh,order:Lang.editorial).bulletin == song)
        for _ in 0..<deck.cards[.music]!.count {
            copy.rotate()
            precondition(copy.lesson(source:.zh,language:.es,order:Lang.editorial).bulletin == nil)
        }
        copy.rotate()
        precondition(copy.lesson(source:.it,language:.zh,order:Lang.editorial).bulletin == song)
        copy.roll(tomorrow)
        precondition(copy.draw.story == nil && copy.draw.generated == nil)
        print("PASS \(lessons) combinations, nine interests, daily draws, filters, date boundaries, caching, offline and late response")
        if let position = CommandLine.arguments.firstIndex(of:"--feeds"), CommandLine.arguments.count > position+1 {
            let folder = URL(fileURLWithPath:CommandLine.arguments[position+1])
            for topic in Interest.allCases {
                for source in NewsFeed.sources(for:topic) {
                    let filename = topic.rawValue+"-"+source.publisher.replacingOccurrences(of:" ",with:"_")+".xml"
                    guard let body = try? Data(contentsOf:folder.appendingPathComponent(filename)) else { continue }
                    let yesterday = calendar.startOfDay(for:now).addingTimeInterval(-1)
                    let recent = source.items(body,for:topic,at:yesterday)
                    let today = source.items(body,for:topic,at:now)
                    let latest = NewsFeed.latest(today,at:now)
                    precondition(today.allSatisfy { $0.current(at:now) && $0.summary?.isEmpty == false })
                    precondition(latest?.published == today.map(\.published).max())
                    print(topic.rawValue,source.publisher,recent.count, "yesterday",today.count,"today",latest?.published.formatted() ?? "-")
                }
            }
        }
    }
}
