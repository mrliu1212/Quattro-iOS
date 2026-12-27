import Foundation
import NaturalLanguage

struct NewsFeed {
    let publisher: String
    let address: String
    let domain: String
    init(_ publisher: String, _ address: String, _ domain: String) {
        self.publisher = publisher
        self.address = address
        self.domain = domain
    }
    static func sources(for topic: Interest) -> [NewsFeed] {
        func guardian(_ path: String) -> NewsFeed {
            .init("The Guardian", "https://www.theguardian.com/" + path + "/rss", "theguardian.com")
        }
        func pais(_ path: String) -> NewsFeed {
            .init("El País", "https://feeds.elpais.com/mrss-s/pages/ep/site/elpais.com/section/" + path + "/portada", "elpais.com")
        }
        func bbc(_ path: String) -> NewsFeed {
            .init("BBC Sport", "https://feeds.bbci.co.uk/sport/" + path + "rss.xml", "bbc.co.uk")
        }
        switch topic {
        case .football: return [bbc("football/"), guardian("football")]
        case .sport: return [bbc(""), guardian("sport")]
        case .music: return [.init("Pitchfork","https://pitchfork.com/feed/feed-news/rss","pitchfork.com"), guardian("music")]
        case .travel: return [pais("elviajero"), guardian("travel")]
        case .food: return [guardian("food"), guardian("lifeandstyle")]
        case .nature: return [guardian("environment/wildlife")]
        case .science: return [pais("ciencia"), guardian("technology")]
        case .screen: return [guardian("film")]
        case .curiosities: return [guardian("science"), .init("NASA","https://www.nasa.gov/feeds/iotd-feed/","nasa.gov")]
        }
    }

    private func allowed(_ host: String) -> Bool {
        let domains = domain == "bbc.co.uk" ? [domain, "bbc.com"] : [domain]
        return domains.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    static func latest(_ list: [Lesson.Bulletin], at now: Date, calendar: Calendar = .current) -> Lesson.Bulletin? {
        list.filter { $0.current(at:now,calendar:calendar) }.max {
            if $0.published != $1.published { return $0.published < $1.published }
            return $0.url.absoluteString < $1.url.absoluteString
        }
    }

    // Reject a republished item when its permalink has an older original date.
    // The date in the URL uses the publisher's calendar, not the reader's.
    private func plausibleDate(_ url: URL, stamp: Date) -> Bool {
        let path = url.path.lowercased()
        let guardian = domain == "theguardian.com"
        guard guardian || domain == "elpais.com" else { return true }
        let pattern = guardian ? #"/\d{4}/[a-z]{3}/\d{2}/"# : #"/\d{4}-\d{2}-\d{2}/"#
        guard let range = path.range(of:pattern,options:.regularExpression) else { return true }
        let date = String(path[range])
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier:"en_US_POSIX")
        fmt.dateFormat = guardian ? "/yyyy/MMM/dd/" : "/yyyy-MM-dd/"
        return ["GMT",guardian ? "Europe/London" : "Europe/Madrid"].contains { zone in
            fmt.timeZone = TimeZone(identifier:zone)
            return fmt.string(from:stamp).lowercased() == date
        }
    }

    private func clean(_ raw: String) -> String {
        var text = raw.replacingOccurrences(of:#"(?is)<(script|style|iframe)\b.*?</\1>"#,with:" ",options:.regularExpression)
            .replacingOccurrences(of:#"(?is)<[^>]*>"#,with:" ",options:.regularExpression)
            .replacingOccurrences(of:#"(?i)\b(continue reading|read more|seguir leyendo)\s*[…\.]*.*$"#,with:"",options:.regularExpression)
        for (escaped,plain) in [("&nbsp;"," "),("&quot;","\""),("&rsquo;","’"),("&#39;","'"),("&#x27;","'"),("&apos;","'"),("&amp;","&")] {
            text = text.replacingOccurrences(of:escaped,with:plain)
        }
        return text.split(whereSeparator:\.isWhitespace).joined(separator:" ")
    }

    // Use the publisher's own short description, never an invented continuation of a headline.
    private func excerpt(_ raw: String, title: String) -> String? {
        let body = raw.replacingOccurrences(of:#"(?is)<(ul|ol)\b.*?</\1>"#,with:" ",options:.regularExpression)
            .replacingOccurrences(of:#"(?i)</p>"#,with:"\n",options:.regularExpression)
        var lines: [String] = []
        let tokenizer = NLTokenizer(unit:.sentence)
        tokenizer.setLanguage(publisher == "El País" ? .spanish : .english)
        outer: for paragraph in body.split(separator:"\n") {
            let text = clean(String(paragraph))
            guard !text.isEmpty, !text.contains("://"), !text.contains("<"), !text.contains(">"),
                  !text.lowercased().contains("sign up for") else { continue }
            tokenizer.string = text
            for range in tokenizer.tokens(for:text.startIndex..<text.endIndex) {
                let sentence = String(text[range]).trimmingCharacters(in:.whitespacesAndNewlines)
                guard sentence.count > 10, sentence.cleaned != title.cleaned, !lines.contains(sentence),
                      !sentence.hasSuffix("…"), !sentence.hasSuffix("...") else { continue }
                if sentence.count > 480 { break outer }
                if !lines.isEmpty && lines.joined().count + sentence.count > 410 { break outer }
                lines.append(sentence)
                if lines.count >= 3 || lines.joined().count >= 260 { break outer }
            }
        }
        return lines.isEmpty ? nil : lines.joined(separator:" ")
    }

    private func photo(_ fields:[String:String]) -> URL? {
        let cdns = ["theguardian.com":["guim.co.uk"], "bbc.co.uk":["bbci.co.uk","bbc.com"],
                    "elpais.com":["epimg.net"], "pitchfork.com":["pitchfork.com","condecdn.net"]]
        let hosts = [domain] + (cdns[domain] ?? [])
        for key in ["photo","thumb"] {
            guard let raw = fields[key], let url = URL(string:raw),url.scheme == "https",
                  url.port == nil,url.user == nil,url.password == nil,let host = url.host?.lowercased(),
                  hosts.contains(where:{ host == $0 || host.hasSuffix("." + $0) }) else { continue }
            return url
        }
        return nil
    }

    func items(_ data: Data, for topic: Interest, at date: Date, calendar: Calendar = .current) -> [Lesson.Bulletin] {
        guard data.count <= 1_500_000, let text = String(data: data, encoding: .utf8),
              !text.contains("<!DOCTYPE"), !text.contains("<!ENTITY") else { return [] }
        let decoder = ChannelReader()
        let parser = XMLParser(data: data)
        parser.shouldResolveExternalEntities = false
        parser.externalEntityResolvingPolicy = .never
        parser.delegate = decoder
        guard parser.parse() else { return [] }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE, d MMM yyyy HH:mm:ss Z"
        let short = DateFormatter()
        short.locale = formatter.locale
        short.dateFormat = "EEE, d MMM yyyy HH:mm z"
        return decoder.items.compactMap { fields in
            guard let rawTitle = fields["title"], let rawLink = fields["link"], let rawDate = fields["pubDate"],
                  let stamp = formatter.date(from: rawDate) ?? short.date(from: rawDate),
                  stamp <= date, calendar.isDate(stamp, inSameDayAs: date),
                  let url = URL(string: rawLink), url.scheme == "https", url.user == nil,
                  url.password == nil, url.port == nil, let host = url.host, allowed(host.lowercased()),
                  plausibleDate(url, stamp:stamp) else { return nil }
            let title = clean(rawTitle)
            let summary = excerpt(fields["description"] ?? "",title:title)
            let words = Set((title + " " + (summary ?? "")).lowercased().split { !$0.isLetter }.map(String.init))
            let avoid: Set<String> = ["killed","died","death","assault","terror","rape","war","suicide","shooting","muerte","asesinato","guerra","abuse","fatal","murder","explosion"]
            guard (10...175).contains(title.count), words.isDisjoint(with: avoid),
                  !title.contains("://"), summary != nil else { return nil }
            if topic == .sport, url.path.contains("/football/") || words.contains("soccer") ||
                (words.contains("football") && !words.contains("american")) { return nil }
            if topic == .football, url.path.contains("/american-football/") { return nil }
            return Lesson.Bulletin(title: title, publisher: publisher, url: url, published: stamp, summary:summary,imageURL:photo(fields))
        }
    }

    // Only the chosen public section is requested. No queries, credentials or user history.
    func load(topic: Interest, now: Date) async -> [Lesson.Bulletin] {
        guard let url = URL(string: address) else { return [] }
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = 6
        config.timeoutIntervalForResource = 10
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        do {
            let (body, response) = try await session.data(from: url)
            guard !Task.isCancelled, let http = response as? HTTPURLResponse,
                  http.statusCode == 200, http.url?.scheme == "https", http.url?.host == url.host else { return [] }
            return items(body, for: topic, at: now)
        } catch { return [] }
    }
}

private final class ChannelReader: NSObject, XMLParserDelegate {
    var items: [[String:String]] = []
    private var current: [String:String]?
    private var field: String?
    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?,
                attributes: [String:String] = [:]) {
        if name == "item" { current = [:] }
        if current != nil, ["media:content","media:thumbnail","enclosure"].contains(name),
           let url = attributes["url"], url.count < 4096 {
            let type = attributes["type"] ?? ""
            let medium = attributes["medium"] ?? ""
            let ext = URL(string:url)?.pathExtension.lowercased() ?? ""
            if name == "media:thumbnail" || type.hasPrefix("image/") || medium == "image" ||
                (type.isEmpty && medium.isEmpty && ["jpg","jpeg","webp","png"].contains(ext)) {
                let key = name == "media:thumbnail" ? "thumb" : "photo"
                let width = Int(attributes["width"] ?? "") ?? 0
                let previous = Int(current?[key+"Width"] ?? "") ?? -1
                if width > previous {
                    current?[key] = url
                    current?[key+"Width"] = String(width)
                }
            }
        }
        if current != nil, ["link","pubDate","title","description"].contains(name) { field = name }
    }
    func parser(_ parser: XMLParser, foundCharacters text: String) {
        if let field, (current?[field]?.utf8.count ?? 0) < 4096 { current?[field,default:""] += text }
    }
    func parser(_ parser: XMLParser, foundCDATA data: Data) {
        self.parser(parser, foundCharacters: String(decoding: data, as: UTF8.self))
    }
    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        if name == field {
            let value = current?[name]?.trimmingCharacters(in: .whitespacesAndNewlines)
            current?[name] = value
            field = nil
        }
        if name == "item", let current {
            items.append(current)
            self.current = nil
        }
    }
}
