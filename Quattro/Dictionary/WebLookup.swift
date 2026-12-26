import SafariServices
import SwiftUI

struct WebLookup: View {
    @Environment(Library.self) private var library
    let query: String
    @State private var show = false
    var body: some View {
        var url = URLComponents(string:"https://www.google.com/search")!
        let _ = url.queryItems = [URLQueryItem(name:"q",value:query)]
        Button { show = true } label: {
            Label(library.ui.t("Google 网页"),systemImage:"safari")
                .font(.subheadline.weight(.semibold)).frame(maxWidth:.infinity,minHeight:44).panel(15)
        }.sheet(isPresented:$show) {
            if let link = url.url { SearchBrowser(url:link).ignoresSafeArea() }
        }
    }
}

private struct SearchBrowser: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
