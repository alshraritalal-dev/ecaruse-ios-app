import SwiftUI
import WebKit
import UIKit
import Combine

final class StoreWebController: ObservableObject {
    @Published private(set) var canGoBack = false
    @Published private(set) var canGoForward = false
    @Published private(set) var isAtHome = true

    private weak var webView: WKWebView?
    private var backObservation: NSKeyValueObservation?
    private var forwardObservation: NSKeyValueObservation?
    private var urlObservation: NSKeyValueObservation?

    private let homeURL = URL(string: "https://ecaruse-shop.com/ar")!

    func attach(_ view: WKWebView) {
        guard webView !== view else { return }
        webView = view

        backObservation = view.observe(\.canGoBack, options: [.initial, .new]) { [weak self] observed, _ in
            DispatchQueue.main.async { self?.canGoBack = observed.canGoBack }
        }
        forwardObservation = view.observe(\.canGoForward, options: [.initial, .new]) { [weak self] observed, _ in
            DispatchQueue.main.async { self?.canGoForward = observed.canGoForward }
        }
        urlObservation = view.observe(\.url, options: [.initial, .new]) { [weak self] observed, _ in
            DispatchQueue.main.async {
                self?.isAtHome = observed.url?.host == self?.homeURL.host
                    && (observed.url?.path == "/ar" || observed.url?.path == "/ar/")
            }
        }
        refreshNavigationState()
    }

    func refreshNavigationState() {
        guard let webView else {
            canGoBack = false
            canGoForward = false
            return
        }
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
        isAtHome = webView.url?.host == homeURL.host
            && (webView.url?.path == "/ar" || webView.url?.path == "/ar/")
    }

    func goBack() {
        guard let webView, webView.canGoBack else { return }
        webView.goBack()
    }

    func goForward() {
        guard let webView, webView.canGoForward else { return }
        webView.goForward()
    }

    func goHome() {
        guard let webView else { return }
        webView.load(URLRequest(url: homeURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 40))
    }

    func reload() {
        guard let webView else { return }
        if webView.url == nil {
            goHome()
        } else {
            webView.reload()
        }
    }

    func openAccount() {
        guard let webView else { return }
        let script = """
        (() => {
          const host = document.querySelector('salla-user-menu');
          const candidates = [];
          if (host) {
            if (host.shadowRoot) {
              candidates.push(...host.shadowRoot.querySelectorAll('button,[role="button"],a'));
            }
            candidates.push(...host.querySelectorAll('button[slot="login-btn"],button,[role="button"],a'));
          }
          const trigger = candidates.find(el => {
            const r = el.getBoundingClientRect();
            return r.width > 0 && r.height > 0 && getComputedStyle(el).visibility !== 'hidden';
          });
          if (trigger) {
            trigger.click();
            return 'account-menu';
          }
          if (window.salla && window.salla.event && typeof window.salla.event.dispatch === 'function') {
            window.salla.event.dispatch('login::open');
            return 'login-modal';
          }
          return 'account-control-unavailable';
        })();
        """
        webView.evaluateJavaScript(script) { [weak webView] result, _ in
            if let value = result as? String, value == "account-control-unavailable" {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    webView?.evaluateJavaScript("window.salla?.event?.dispatch?.('login::open');", completionHandler: nil)
                }
            }
        }
    }

    func setInterfaceStyle(dark: Bool) {
        webView?.overrideUserInterfaceStyle = dark ? .dark : .light
    }
}

struct StoreShellView: View {
    @StateObject private var controller = StoreWebController()
    @AppStorage("ecaruse.darkMode") private var darkMode = true
    @State private var isLoading = true
    @State private var loadError: String?
    @State private var showSplash = true

    private var pageBackground: Color { darkMode ? Color(red: 0.035, green: 0.045, blue: 0.065) : Color(red: 0.975, green: 0.972, blue: 0.958) }
    private var chromeBackground: Color { darkMode ? Color(red: 0.055, green: 0.067, blue: 0.090) : Color.white }
    private var primaryText: Color { darkMode ? Color(red: 0.95, green: 0.93, blue: 0.88) : Color(red: 0.11, green: 0.13, blue: 0.16) }
    private var mutedText: Color { darkMode ? Color(red: 0.60, green: 0.62, blue: 0.65) : Color(red: 0.43, green: 0.45, blue: 0.48) }
    private let gold = Color(red: 0.79, green: 0.66, blue: 0.40)

    var body: some View {
        ZStack {
            pageBackground.ignoresSafeArea()

            // Keep the real store WebView alive and loading behind the launch screen.
            // This avoids delaying WebKit creation until after the splash has disappeared.
            storeContent

            if showSplash {
                LaunchSplash()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.layoutDirection, .leftToRight)
        .preferredColorScheme(darkMode ? .dark : .light)
        .onAppear {
            // A main-queue deadline is deliberately used instead of a view task,
            // so navigation/screen updates cannot cancel the splash dismissal.
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                withAnimation(.easeOut(duration: 0.28)) {
                    showSplash = false
                }
            }
        }
    }

    private var storeContent: some View {
        VStack(spacing: 0) {
            topBar

            ZStack(alignment: .top) {
                pageBackground
                StoreWebView(
                    controller: controller,
                    isLoading: $isLoading,
                    loadError: $loadError,
                    darkMode: darkMode
                )
                .background(pageBackground)

                if isLoading {
                    ProgressView()
                        .progressViewStyle(.linear)
                        .tint(gold)
                        .frame(maxWidth: .infinity, alignment: .top)
                        .allowsHitTesting(false)
                }

                if let loadError, !isLoading {
                    errorCard(message: loadError)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(pageBackground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomBar
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            LogoMark(size: 30)
            VStack(alignment: .leading, spacing: 1) {
                Text("ECARUSE")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .tracking(2.2)
                    .foregroundColor(primaryText)
                Text("THE OFFICIAL STORE")
                    .font(.system(size: 8, weight: .medium))
                    .tracking(1.5)
                    .foregroundColor(mutedText)
            }

            Spacer()

            Button {
                withAnimation(.easeInOut(duration: 0.25)) {
                    darkMode.toggle()
                }
                controller.setInterfaceStyle(dark: darkMode)
            } label: {
                Image(systemName: darkMode ? "sun.max.fill" : "moon.stars.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(gold)
                    .frame(width: 42, height: 38)
                    .background(darkMode ? Color.white.opacity(0.07) : Color.black.opacity(0.045))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(gold.opacity(0.28), lineWidth: 0.8))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(darkMode ? "\u{0625}\u{064A}\u{0642}\u{0627}\u{0641} \u{0627}\u{0644}\u{0648}\u{0636}\u{0639} \u{0627}\u{0644}\u{062F}\u{0627}\u{0643}\u{0646}" : "\u{062A}\u{0634}\u{063A}\u{064A}\u{0644} \u{0627}\u{0644}\u{0648}\u{0636}\u{0639} \u{0627}\u{0644}\u{062F}\u{0627}\u{0643}\u{0646}")
        }
        .padding(.horizontal, 16)
        .frame(height: 54)
        .background(chromeBackground)
        .overlay(alignment: .bottom) {
            Rectangle().fill(darkMode ? Color.white.opacity(0.07) : Color.black.opacity(0.07)).frame(height: 0.5)
        }
    }

    private var bottomBar: some View {
        HStack(alignment: .center, spacing: 0) {
            navigationItem(
                system: "chevron.backward",
                title: "\u{0631}\u{062C}\u{0648}\u{0639}",
                enabled: controller.canGoBack,
                action: controller.goBack
            )

            navigationItem(
                system: "chevron.forward",
                title: "\u{062A}\u{0642}\u{062F}\u{0651}\u{0645}",
                enabled: controller.canGoForward,
                action: controller.goForward
            )

            Button(action: controller.goHome) {
                VStack(spacing: 1) {
                    LogoMark(size: 53)
                        .shadow(color: gold.opacity(0.25), radius: 9, y: 4)
                    Text("\u{0627}\u{0644}\u{0631}\u{0626}\u{064A}\u{0633}\u{064A}\u{0629}")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(primaryText)
                        .offset(y: -1)
                }
                .frame(maxWidth: .infinity, minHeight: 70)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .offset(y: -12)
            .accessibilityLabel("\u{0627}\u{0644}\u{0639}\u{0648}\u{062F}\u{0629} \u{0625}\u{0644}\u{0649} \u{0645}\u{062A}\u{062C}\u{0631} ECARUSE")

            navigationItem(
                system: "person.crop.circle",
                title: "\u{062D}\u{0633}\u{0627}\u{0628}\u{064A}",
                enabled: true,
                action: controller.openAccount
            )

            navigationItem(
                system: "arrow.clockwise",
                title: "\u{062A}\u{062D}\u{062F}\u{064A}\u{062B}",
                enabled: true,
                action: controller.reload
            )
        }
        .padding(.top, 10)
        .padding(.bottom, 7)
        .background(chromeBackground)
        .overlay(alignment: .top) {
            Rectangle().fill(darkMode ? Color.white.opacity(0.10) : Color.black.opacity(0.08)).frame(height: 0.5)
        }
        .background(chromeBackground.ignoresSafeArea(edges: .bottom))
    }

    private func navigationItem(
        system: String,
        title: String,
        enabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: system)
                    .font(.system(size: 19, weight: .medium))
                    .frame(height: 23)
                Text(title)
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundColor(enabled ? primaryText : mutedText.opacity(0.38))
            .frame(maxWidth: .infinity, minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(title)
    }

    private func errorCard(message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 30, weight: .regular))
                .foregroundColor(gold)
            Text("\u{062A}\u{0639}\u{0630}\u{0631} \u{062A}\u{062D}\u{0645}\u{064A}\u{0644} \u{0627}\u{0644}\u{0645}\u{062A}\u{062C}\u{0631}")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(primaryText)
            Text(message)
                .font(.system(size: 12))
                .multilineTextAlignment(.center)
                .foregroundColor(mutedText)
                .lineLimit(3)
            Button(action: controller.reload) {
                Label("\u{0625}\u{0639}\u{0627}\u{062F}\u{0629} \u{0627}\u{0644}\u{0645}\u{062D}\u{0627}\u{0648}\u{0644}\u{0629}", systemImage: "arrow.clockwise")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Color.black)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(gold)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(24)
        .frame(maxWidth: 300)
        .background(chromeBackground.opacity(0.97))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(gold.opacity(0.25), lineWidth: 1))
        .shadow(color: .black.opacity(0.14), radius: 22, y: 10)
        .padding(26)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct StoreWebView: UIViewRepresentable {
    @ObservedObject var controller: StoreWebController
    @Binding var isLoading: Bool
    @Binding var loadError: String?
    let darkMode: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(controller: controller, isLoading: $isLoading, loadError: $loadError)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        // A persistent website data store keeps the store's cookies and local storage across launches.
        configuration.websiteDataStore = .default()
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true

        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        view.uiDelegate = context.coordinator
        view.allowsBackForwardNavigationGestures = true
        view.scrollView.contentInsetAdjustmentBehavior = .automatic
        view.isOpaque = false
        view.backgroundColor = UIColor.systemBackground
        view.scrollView.backgroundColor = UIColor.systemBackground
        view.overrideUserInterfaceStyle = darkMode ? .dark : .light

        DispatchQueue.main.async {
            controller.attach(view)
        }

        let startURL = URL(string: "https://ecaruse-shop.com/ar")!
        var request = URLRequest(url: startURL, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 45)
        request.httpShouldHandleCookies = true
        view.load(request)
        return view
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        uiView.overrideUserInterfaceStyle = darkMode ? .dark : .light
        controller.refreshNavigationState()
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        private let controller: StoreWebController
        @Binding private var isLoading: Bool
        @Binding private var loadError: String?

        init(controller: StoreWebController, isLoading: Binding<Bool>, loadError: Binding<String?>) {
            self.controller = controller
            _isLoading = isLoading
            _loadError = loadError
        }

        private func syncState() {
            controller.refreshNavigationState()
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            isLoading = true
            loadError = nil
            syncState()
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            syncState()
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            isLoading = false
            loadError = nil
            syncState()
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            isLoading = false
            loadError = error.localizedDescription
            syncState()
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            isLoading = false
            loadError = error.localizedDescription
            syncState()
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url,
                  let scheme = url.scheme?.lowercased() else {
                decisionHandler(.allow)
                return
            }

            if ["tel", "mailto", "sms", "whatsapp"].contains(scheme) {
                decisionHandler(.cancel)
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
                return
            }
            decisionHandler(.allow)
        }

        // Store links that request a new window (including some checkout flows) stay inside this app.
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if navigationAction.targetFrame == nil {
                webView.load(navigationAction.request)
            }
            return nil
        }
    }
}

private struct LogoMark: View {
    let size: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.08, green: 0.10, blue: 0.14), Color(red: 0.025, green: 0.035, blue: 0.055)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
                .stroke(
                    LinearGradient(colors: [Color(red: 0.94, green: 0.81, blue: 0.55), Color(red: 0.55, green: 0.42, blue: 0.21)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: max(1, size * 0.025)
                )
                .padding(size * 0.07)
            Text("E")
                .font(.system(size: size * 0.66, weight: .bold, design: .serif))
                .foregroundStyle(
                    LinearGradient(colors: [Color(red: 1.0, green: 0.93, blue: 0.76), Color(red: 0.79, green: 0.66, blue: 0.40)], startPoint: .top, endPoint: .bottom)
                )
                .offset(y: -size * 0.025)
            if size > 40 {
                Text("ECARUSE")
                    .font(.system(size: size * 0.085, weight: .bold, design: .rounded))
                    .tracking(size * 0.012)
                    .foregroundColor(Color(red: 0.86, green: 0.74, blue: 0.49))
                    .offset(y: size * 0.33)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct LaunchSplash: View {
    @State private var progress: CGFloat = 0

    private let gold = Color(red: 0.82, green: 0.70, blue: 0.47)
    private let ivory = Color(red: 0.94, green: 0.91, blue: 0.83)

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.018, green: 0.022, blue: 0.030),
                        Color(red: 0.060, green: 0.058, blue: 0.050),
                        Color(red: 0.022, green: 0.026, blue: 0.034)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                RadialGradient(
                    colors: [gold.opacity(0.14), .clear],
                    center: .center,
                    startRadius: 8,
                    endRadius: 230
                )

                VStack(spacing: 22) {
                    ZStack {
                        Circle()
                            .stroke(gold.opacity(0.18), lineWidth: 2.5)

                        Circle()
                            .trim(from: 0, to: max(progress, 0.015))
                            .stroke(
                                AngularGradient(
                                    colors: [gold.opacity(0.25), gold, ivory, gold],
                                    center: .center
                                ),
                                style: StrokeStyle(lineWidth: 3.2, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .shadow(color: gold.opacity(0.45), radius: 7)

                        LogoMark(size: 82)
                            .shadow(color: gold.opacity(0.23), radius: 18, y: 5)
                    }
                    .frame(width: 124, height: 124)

                    VStack(spacing: 8) {
                        Text("ECARUSE")
                            .font(.system(size: 25, weight: .semibold, design: .serif))
                            .tracking(5.5)
                            .foregroundStyle(
                                LinearGradient(colors: [ivory, gold], startPoint: .top, endPoint: .bottom)
                            )

                        Text("THE OFFICIAL STORE")
                            .font(.system(size: 9, weight: .medium, design: .rounded))
                            .tracking(3.1)
                            .foregroundColor(gold.opacity(0.78))
                    }

                    VStack(spacing: 9) {
                        Capsule()
                            .fill(gold.opacity(0.15))
                            .frame(width: 116, height: 2.5)
                            .overlay(alignment: .leading) {
                                Capsule()
                                    .fill(gold)
                                    .frame(width: 116 * progress, height: 2.5)
                                    .shadow(color: gold.opacity(0.6), radius: 4)
                            }

                        Text("PREPARING YOUR STORE")
                            .font(.system(size: 8, weight: .medium, design: .rounded))
                            .tracking(2.2)
                            .foregroundColor(ivory.opacity(0.55))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .background(Color(red: 0.018, green: 0.022, blue: 0.030))
        .ignoresSafeArea()
        .onAppear {
            progress = 0
            withAnimation(.linear(duration: 2.15)) {
                progress = 1
            }
        }
        .accessibilityLabel("ECARUSE")
    }
}
