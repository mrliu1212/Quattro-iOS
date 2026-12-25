import SafariServices
import SwiftUI

struct WebLookup: View {
    @Environment(Library.self) private var library
    let query: String
    @State private var expanded = false
    @State private var page: Page?

    private enum Page: String, Identifiable {
        case web, images
        var id: String { rawValue }
        var title: String { self == .web ? "Google 网页" : "Google 图片" }
        var icon: String { self == .web ? "globe" : "photo.on.rectangle" }
        func url(for query: String) -> URL? {
            var url = URLComponents()
            url.scheme = "https"
            url.host = "www.google.com"
            url.path = "/search"
            url.queryItems = [URLQueryItem(name: "q", value: query)]
            if self == .images { url.queryItems?.append(URLQueryItem(name: "tbm", value: "isch")) }
            return url.url
        }
    }

    var body: some View {
        let ui = library.ui
        DisclosureGroup(isExpanded: $expanded) {
            VStack(alignment: .leading, spacing: 8) {
                Text(ui.t("打开时才会把查询发送给 Google。"))
                    .font(.caption).foregroundStyle(Color.soft)
                HStack {
                    if library.webResults { button(.web) }
                    if library.imageResults { button(.images) }
                }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
        } label: {
            Label(ui.t("网页与图片"), systemImage: "safari").font(.subheadline.bold())
        }
        .padding(14).panel(16)
        .sheet(item: $page) { selection in
            if let url = selection.url(for: query) { SearchBrowser(url: url).ignoresSafeArea() }
        }
    }

    private func button(_ selection: Page) -> some View {
        Button { page = selection } label: {
            Label(library.ui.t(selection.title), systemImage: selection.icon)
                .font(.footnote.weight(.semibold))
                .frame(minHeight: 44)
        }.buttonStyle(.bordered)
    }
}

private struct SearchBrowser: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
