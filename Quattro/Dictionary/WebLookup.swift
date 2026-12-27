import SafariServices
import WebKit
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


struct GoogleImages: View {
    @Environment(Library.self) private var library
    let query:String
    @State private var count = -1
    @State private var show = false
    @State private var armed = false
    @State private var pulled = false
    @State private var generation = 0

    private var link:URL {
        var url = URLComponents(string:"https://www.google.com/search")!
        url.queryItems = [URLQueryItem(name:"q",value:query),URLQueryItem(name:"udm",value:"2"),
                          URLQueryItem(name:"safe",value:"active")]
        return url.url!
    }

    var body: some View {
        let ui = library.ui
        VStack(alignment:.leading,spacing:7) {
            Button { show = true } label: {
                HStack {
                    Label(ui.t("Google 图片"),systemImage:"photo.on.rectangle.angled")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    if count == 0 { Text(ui.t("打开图片搜索")).font(.caption) }
                    Image(systemName:"arrow.up.right").font(.caption.bold())
                }.foregroundStyle(Color.cobalt).contentShape(Rectangle()).frame(minHeight:32)
            }.buttonStyle(.plain)
            if count != 0 {
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:6) {
                        ImagePreviewPage(link:link,count:$count)
                            .id(generation)
                            .frame(width:CGFloat(count < 1 ? 5 : count)*108-6,height:720)
                            .frame(height:76,alignment:.top).clipped()
                            .opacity(count > 0 ? 1 : 0).allowsHitTesting(false)
                            .accessibilityHidden(true)
                            .overlay {
                                if count > 0 {
                                    Button { show = true } label: { Color.clear.contentShape(Rectangle()) }
                                        .buttonStyle(.plain).accessibilityLabel(ui.t("打开图片搜索")).accessibilityIdentifier("image-strip")
                                }
                            }
                        if count > 0 {
                            Button { show = true } label: {
                                Image(systemName:"arrow.right.circle.fill")
                                    .font(.title2).foregroundStyle(Color.cobalt).frame(width:44,height:76)
                            }.accessibilityLabel(ui.t("打开图片搜索"))
                        }
                    }
                }
                .frame(height:76)
                .accessibilityIdentifier("images-scroll")
                .scrollBounceBehavior(.always,axes:.horizontal)
                .onScrollPhaseChange { old,phase,context in
                    let g = context.geometry
                    if phase == .tracking || (phase == .interacting && old != .tracking) {
                        armed = count > 0 && g.visibleRect.maxX >= g.contentSize.width - 4
                        pulled = false
                    } else if phase == .decelerating || phase == .idle {
                        if armed && (pulled || g.contentOffset.x > max(0,g.contentSize.width-g.containerSize.width)+24) { show = true }
                        armed = false
                        pulled = false
                    }
                }
                .onScrollGeometryChange(for:Bool.self) { g in
                    g.contentOffset.x > max(0,g.contentSize.width - g.containerSize.width) + 24
                } action: { _,over in
                    if armed && over { pulled = true }
                }
                .overlay { if count < 0 { ProgressView() } }
                .accessibilityHint(ui.t("继续滑动，查看全部图片"))
            }
        }
        .padding(.horizontal,12).padding(.vertical,9).panel(16)
        .sheet(isPresented:$show,onDismiss:{
            if count == 0 { count = -1; generation += 1 }
        }) {
            NavigationStack {
                Group {
                #if DEBUG && targetEnvironment(simulator)
                if ProcessInfo.processInfo.arguments.contains("-testImageStrip") {
                    Text("Image results").accessibilityIdentifier("image-results")
                } else { ImageSearchPage(link:link) }
                #else
                ImageSearchPage(link:link)
                #endif
                }
                    .navigationTitle(ui.t("Google 图片")).navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement:.cancellationAction) { Link(destination:link) { Image(systemName:"safari") } }
                        ToolbarItem(placement:.confirmationAction) { Button(ui.t("完成")) { show = false } }
                    }
            }
        }
    }
}

private struct ImageSearchPage:UIViewRepresentable {
    let link:URL
    func makeUIView(context:Context) -> WKWebView {
        let view = WKWebView()
        view.allowsBackForwardNavigationGestures = true
        view.load(URLRequest(url:link))
        return view
    }
    func updateUIView(_ view:WKWebView,context:Context) {}
}

/// Keep Google's thumbnails inside WebKit. Only a count crosses into Swift.
/// If the page asks for consent or a challenge, offer the full browser instead.
private struct ImagePreviewPage:UIViewRepresentable {
    let link:URL
    @Binding var count:Int
    func makeCoordinator() -> Coordinator { Coordinator($count) }

    func makeUIView(context:Context) -> WKWebView {
        let view = WKWebView()
        view.navigationDelegate = context.coordinator
        view.scrollView.isScrollEnabled = false
        view.isOpaque = false
        view.backgroundColor = .clear
        context.coordinator.start(view,link:link)
        return view
    }
    func updateUIView(_ view:WKWebView,context:Context) {}
    static func dismantleUIView(_ view:WKWebView,coordinator:Coordinator) {
        coordinator.stop()
        view.navigationDelegate = nil
        view.stopLoading()
    }

    @MainActor final class Coordinator:NSObject,WKNavigationDelegate {
        let count:Binding<Int>
        var work:Task<Void,Never>?
        var timeout:Task<Void,Never>?
        init(_ value:Binding<Int>) { count = value }
        func stop() { work?.cancel(); timeout?.cancel() }
        func start(_ view:WKWebView,link:URL) {
            timeout = Task { [weak self] in
                try? await Task.sleep(for:.seconds(12))
                guard !Task.isCancelled else { return }
                self?.finish(0)
            }
            #if DEBUG && targetEnvironment(simulator)
            if ProcessInfo.processInfo.arguments.contains("-testImageStrip") {
                let html = """
                <meta name="viewport" content="width=device-width,initial-scale=1">
                <script>window.onload = () => {
                  for (let i=0;i<6;i++) {
                    const c=document.createElement('canvas'); c.width=110;c.height=80;
                    const x=c.getContext('2d'); x.fillStyle='hsl('+(185+i*15)+',75%,45%)';
                    x.fillRect(0,0,110,80); x.fillStyle='white'; x.font='30px sans-serif'; x.fillText(i+1,36,54);
                    const img = new Image();img.src=c.toDataURL();document.body.append(img);
                  }
                }</script><body></body>
                """
                view.loadHTMLString(html,baseURL:link)
                return
            }
            #endif
            view.load(URLRequest(url:link,timeoutInterval:10))
        }
        func finish(_ n:Int) {
            guard count.wrappedValue < 0 else { return }
            stop()
            count.wrappedValue = n
        }
        func webView(_ view:WKWebView,didFail navigation:WKNavigation!,withError error:Error) { finish(0) }
        func webView(_ view:WKWebView,didFailProvisionalNavigation navigation:WKNavigation!,withError error:Error) { finish(0) }
        func webViewWebContentProcessDidTerminate(_ view:WKWebView) { count.wrappedValue = 0; stop() }
        func webView(_ view:WKWebView,didFinish navigation:WKNavigation!) {
            guard view.url?.host == "www.google.com", view.url?.path == "/search" else { finish(0); return }
            work?.cancel()
            work = Task { [weak self,weak view] in
                for attempt in 0..<8 {
                    guard !Task.isCancelled, let view else { return }
                    let script = "((last) => {" + Self.layout + "})(\(attempt == 7))"
                    let value: Any? = try? await view.evaluateJavaScript(script)
                    guard !Task.isCancelled else { return }
                    if let n = value as? Int, n >= 0 { self?.finish(n); return }
                    try? await Task.sleep(for:.milliseconds(350))
                }
                self?.finish(0)
            }
        }
        static let layout = #"""
        if (location.hostname !== 'www.google.com' || location.pathname !== '/search' ||
            document.querySelector('form[action*="consent"], form[action*="sorry"], #captcha-form, [aria-modal="true"]')) return 0;
        const seen = new Set(), photos = [];
        for (const img of document.images) {
            const src = img.currentSrc || img.src;
            const r = img.getBoundingClientRect();
            if (!img.complete || r.width < 65 || r.height < 50 || img.naturalWidth < 70 ||
                img.naturalHeight < 50 || seen.has(src) || img.closest('header,nav,form,[role="banner"]')) continue;
            if (!/^https:\/\/encrypted-tbn\d*\.gstatic\.com\/images|^data:image\/(jpeg|webp|png)/i.test(src)) continue;
            seen.add(src); photos.push(img);
            if (photos.length === 5) break;
        }
        if (photos.length < 5 && !last) return -1;
        if (!photos.length) return 0;
        let meta = document.querySelector('meta[name="viewport"]');
        if (!meta) { meta = document.createElement('meta'); meta.name = 'viewport'; document.head.append(meta); }
        meta.content = 'width=device-width, initial-scale=1';
        const strip = document.createElement('div');
        strip.style.cssText = 'display:flex;gap:6px;position:fixed;inset:0;background:white;align-items:flex-start';
        for (const image of photos) {
            const tile = image.cloneNode(false);
            tile.removeAttribute('class'); tile.removeAttribute('id'); tile.removeAttribute('srcset');
            tile.src = image.currentSrc || image.src;
            tile.style.cssText = 'flex:none;width:102px;height:76px;object-fit:cover;border-radius:12px;display:block';
            strip.append(tile);
        }
        document.body.replaceChildren(strip);
        document.documentElement.style.overflow = 'hidden';
        return photos.length;
        """#
    }
}
