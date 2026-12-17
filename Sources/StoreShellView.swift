import SwiftUI
import UIKit
import WebKit

struct StoreShellView: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> StoreViewController {
        StoreViewController()
    }

    func updateUIViewController(_ controller: StoreViewController, context: Context) {
        controller.refreshTheme()
    }
}

final class StoreViewController: UIViewController, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    private let homeURL = URL(string: "https://ecaruse-shop.com/ar/")!
    private let accountURL = URL(string: "https://accounts.salla.com/ar/profile")!
    private var navigationButtons: [UIButton] = []
    private let websiteContentController = WKUserContentController()
    private var webView: WKWebView!
    private var webContainer = UIView()
    private var topBar = UIView()
    private var bottomBar = UIView()
    private var loadingOverlay = UIView()
    private var errorOverlay: UIView?
    private var progressView = UIProgressView(progressViewStyle: .default)

    private var backButton: UIButton!
    private var forwardButton: UIButton!
    private var themeButton: UIButton!
    private var favoritesButton: UIButton!
    private var shareButton: UIButton!
    private var scriptMessageProxy: WeakScriptMessageHandler!
    private weak var brandImageView: UIImageView?
    private var loadingLabel = UILabel()
    private var loadingSpinner = UIActivityIndicatorView(style: .large)
    private var estimatedProgressObservation: NSKeyValueObservation?

    private var darkMode: Bool {
        get {
            if UserDefaults.standard.object(forKey: "ecaruse.darkMode") == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: "ecaruse.darkMode")
        }
        set {
            UserDefaults.standard.set(newValue, forKey: "ecaruse.darkMode")
        }
    }

    private let gold = UIColor(red: 0.82, green: 0.70, blue: 0.47, alpha: 1)
    private let ivory = UIColor(red: 0.94, green: 0.91, blue: 0.83, alpha: 1)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = chromeColor

        buildWebView()
        buildChrome()
        applyTheme()
        observeWebView()

        // Start the official store immediately. The splash is only a visual layer.
        loadHome()
        showLaunchSplash()
    }

    deinit {
        estimatedProgressObservation?.invalidate()
    }

    private var chromeColor: UIColor {
        darkMode
            ? UIColor(red: 0.045, green: 0.053, blue: 0.070, alpha: 1)
            : UIColor(red: 0.985, green: 0.980, blue: 0.960, alpha: 1)
    }

    private var foregroundColor: UIColor {
        darkMode ? ivory : UIColor(red: 0.12, green: 0.13, blue: 0.15, alpha: 1)
    }

    private func buildWebView() {
        let configuration = WKWebViewConfiguration()
        // The default data store is persistent: cookies and website storage survive relaunches.
        configuration.websiteDataStore = .default()
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
        configuration.userContentController = websiteContentController
        scriptMessageProxy = WeakScriptMessageHandler(delegate: self)
        websiteContentController.add(scriptMessageProxy, name: "ecaruse")
        installThemeScripts()

        webView = WKWebView(frame: .zero, configuration: configuration)
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.accessibilityIdentifier = "store-webview"
        webView.accessibilityLabel = "ECARUSE Store"
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.isOpaque = false
        webView.backgroundColor = chromeColor
        webView.scrollView.backgroundColor = chromeColor
        webView.scrollView.indicatorStyle = .white

        webContainer.translatesAutoresizingMaskIntoConstraints = false
        webContainer.backgroundColor = chromeColor
        view.addSubview(webContainer)
        webContainer.addSubview(webView)

        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: webContainer.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: webContainer.trailingAnchor),
            webView.topAnchor.constraint(equalTo: webContainer.topAnchor),
            webView.bottomAnchor.constraint(equalTo: webContainer.bottomAnchor)
        ])

        progressView.translatesAutoresizingMaskIntoConstraints = false
        progressView.progressTintColor = gold
        progressView.trackTintColor = UIColor.clear
        progressView.isHidden = true
        webContainer.addSubview(progressView)
        NSLayoutConstraint.activate([
            progressView.leadingAnchor.constraint(equalTo: webContainer.leadingAnchor),
            progressView.trailingAnchor.constraint(equalTo: webContainer.trailingAnchor),
            progressView.topAnchor.constraint(equalTo: webContainer.topAnchor),
            progressView.heightAnchor.constraint(equalToConstant: 2)
        ])
    }

    private func buildChrome() {
        topBar.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        topBar.backgroundColor = chromeColor
        bottomBar.backgroundColor = chromeColor
        view.addSubview(topBar)
        view.addSubview(bottomBar)

        let brand = makeBrandHeader()
        themeButton = makeHeaderAction(symbol: "moon.stars.fill", label: "تغيير مظهر التطبيق", identifier: "theme-toggle", action: #selector(toggleTheme))
        favoritesButton = makeHeaderAction(symbol: "heart", label: "محفوظاتي", identifier: "saved-products", action: #selector(openSavedProducts))
        shareButton = makeHeaderAction(symbol: "square.and.arrow.up", label: "مشاركة", identifier: "share-store", action: #selector(shareCurrentPage))

        let actions = UIStackView(arrangedSubviews: [favoritesButton, shareButton, themeButton])
        actions.axis = .horizontal
        actions.alignment = .center
        actions.distribution = .fillEqually
        actions.spacing = 2
        actions.semanticContentAttribute = .forceLeftToRight

        let headerStack = UIStackView(arrangedSubviews: [actions, UIView(), brand])
        headerStack.translatesAutoresizingMaskIntoConstraints = false
        headerStack.axis = .horizontal
        // Keep the ECARUSE brand on the physical right, matching the approved header placement.
        headerStack.semanticContentAttribute = .forceLeftToRight
        headerStack.alignment = .center
        headerStack.spacing = 8
        topBar.addSubview(headerStack)

        NSLayoutConstraint.activate([
            headerStack.leftAnchor.constraint(equalTo: topBar.leftAnchor, constant: 12),
            headerStack.rightAnchor.constraint(equalTo: topBar.rightAnchor, constant: -12),
            headerStack.topAnchor.constraint(equalTo: topBar.topAnchor),
            headerStack.bottomAnchor.constraint(equalTo: topBar.bottomAnchor),
            brand.widthAnchor.constraint(equalToConstant: 148),
            themeButton.widthAnchor.constraint(equalToConstant: 38),
            themeButton.heightAnchor.constraint(equalToConstant: 38),
            favoritesButton.widthAnchor.constraint(equalToConstant: 38),
            favoritesButton.heightAnchor.constraint(equalToConstant: 38),
            shareButton.widthAnchor.constraint(equalToConstant: 38),
            shareButton.heightAnchor.constraint(equalToConstant: 38)
        ])

        let back = makeNavigationButton(symbol: "chevron.backward", title: "رجوع", action: #selector(goBack))
        let forward = makeNavigationButton(symbol: "chevron.forward", title: "تقدّم", action: #selector(goForward))
        let home = makeHomeButton()
        let account = makeNavigationButton(symbol: "person.crop.circle", title: "حسابي", action: #selector(openAccount))
        account.accessibilityIdentifier = "nav-account"
        let refresh = makeNavigationButton(symbol: "arrow.clockwise", title: "تحديث", action: #selector(reloadPage))
        refresh.accessibilityIdentifier = "nav-refresh"

        backButton = back
        forwardButton = forward
        back.accessibilityIdentifier = "nav-back"
        forward.accessibilityIdentifier = "nav-forward"

        let navStack = UIStackView(arrangedSubviews: [back, forward, home, account, refresh])
        navStack.translatesAutoresizingMaskIntoConstraints = false
        navStack.axis = .horizontal
        navStack.alignment = .center
        navStack.distribution = .fillEqually
        navStack.spacing = 0
        bottomBar.addSubview(navStack)

        NSLayoutConstraint.activate([
            navStack.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 2),
            navStack.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -2),
            navStack.topAnchor.constraint(equalTo: bottomBar.topAnchor, constant: 3),
            navStack.bottomAnchor.constraint(equalTo: bottomBar.bottomAnchor, constant: -2)
        ])

        NSLayoutConstraint.activate([
            topBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            topBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            topBar.heightAnchor.constraint(equalToConstant: 56),

            bottomBar.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBar.heightAnchor.constraint(equalToConstant: 72),

            webContainer.topAnchor.constraint(equalTo: topBar.bottomAnchor),
            webContainer.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),
            webContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        let separatorTop = makeSeparator()
        topBar.addSubview(separatorTop)
        NSLayoutConstraint.activate([
            separatorTop.leadingAnchor.constraint(equalTo: topBar.leadingAnchor),
            separatorTop.trailingAnchor.constraint(equalTo: topBar.trailingAnchor),
            separatorTop.bottomAnchor.constraint(equalTo: topBar.bottomAnchor),
            separatorTop.heightAnchor.constraint(equalToConstant: 0.5)
        ])

        let separatorBottom = makeSeparator()
        bottomBar.addSubview(separatorBottom)
        NSLayoutConstraint.activate([
            separatorBottom.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor),
            separatorBottom.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor),
            separatorBottom.topAnchor.constraint(equalTo: bottomBar.topAnchor),
            separatorBottom.heightAnchor.constraint(equalToConstant: 0.5)
        ])

        loadingOverlay.translatesAutoresizingMaskIntoConstraints = false
        loadingOverlay.backgroundColor = chromeColor
        webContainer.addSubview(loadingOverlay)

        loadingSpinner.translatesAutoresizingMaskIntoConstraints = false
        loadingSpinner.color = UIColor(red: 0.55, green: 0.43, blue: 0.24, alpha: 1)
        loadingSpinner.startAnimating()

        loadingLabel.translatesAutoresizingMaskIntoConstraints = false
        loadingLabel.text = "جارٍ تحميل المتجر..."
        loadingLabel.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        loadingLabel.textColor = foregroundColor

        let loadStack = UIStackView(arrangedSubviews: [loadingSpinner, loadingLabel])
        loadStack.translatesAutoresizingMaskIntoConstraints = false
        loadStack.axis = .vertical
        loadStack.alignment = .center
        loadStack.spacing = 14
        loadingOverlay.addSubview(loadStack)

        NSLayoutConstraint.activate([
            loadingOverlay.leadingAnchor.constraint(equalTo: webContainer.leadingAnchor),
            loadingOverlay.trailingAnchor.constraint(equalTo: webContainer.trailingAnchor),
            loadingOverlay.topAnchor.constraint(equalTo: webContainer.topAnchor),
            loadingOverlay.bottomAnchor.constraint(equalTo: webContainer.bottomAnchor),
            loadStack.centerXAnchor.constraint(equalTo: loadingOverlay.centerXAnchor),
            loadStack.centerYAnchor.constraint(equalTo: loadingOverlay.centerYAnchor)
        ])
    }

    private func makeHeaderAction(symbol: String, label: String, identifier: String, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setImage(UIImage(systemName: symbol), for: .normal)
        button.tintColor = gold
        button.accessibilityLabel = label
        button.accessibilityIdentifier = identifier
        button.addTarget(self, action: action, for: .touchUpInside)
        return button
    }

    private func makeSeparator() -> UIView {
        let v = UIView()
        v.translatesAutoresizingMaskIntoConstraints = false
        v.backgroundColor = darkMode ? UIColor.white.withAlphaComponent(0.11) : UIColor.black.withAlphaComponent(0.08)
        return v
    }

    private func makeBrandHeader() -> UIView {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        container.isAccessibilityElement = true
        container.accessibilityLabel = "ECARUSE SHOP"

        // Prefer the supplied brand artwork; keep a native fallback so the header
        // never becomes blank if an asset catalog image fails to resolve.
        if let artwork = UIImage(named: darkMode ? "ECARUSEBrand" : "ECARUSEBrandLight") {
            let image = UIImageView(image: artwork)
            brandImageView = image
            image.translatesAutoresizingMaskIntoConstraints = false
            image.contentMode = .scaleAspectFit
            image.clipsToBounds = true
            image.isUserInteractionEnabled = false
            container.addSubview(image)
            NSLayoutConstraint.activate([
                image.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                image.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                image.topAnchor.constraint(equalTo: container.topAnchor),
                image.bottomAnchor.constraint(equalTo: container.bottomAnchor)
            ])
        } else {
            let logo = makeLogoView(size: 38)
            logo.translatesAutoresizingMaskIntoConstraints = false
            logo.isUserInteractionEnabled = false
            let name = UILabel()
            name.translatesAutoresizingMaskIntoConstraints = false
            name.text = "ECARUSE"
            name.font = UIFont.systemFont(ofSize: 17, weight: .bold)
            name.textColor = foregroundColor
            let subtitle = UILabel()
            subtitle.translatesAutoresizingMaskIntoConstraints = false
            subtitle.text = "THE OFFICIAL STORE"
            subtitle.font = UIFont.systemFont(ofSize: 8, weight: .medium)
            subtitle.textColor = darkMode ? gold : UIColor(red: 0.39, green: 0.43, blue: 0.32, alpha: 1)
            let labels = UIStackView(arrangedSubviews: [name, subtitle])
            labels.translatesAutoresizingMaskIntoConstraints = false
            labels.axis = .vertical
            labels.alignment = .leading
            labels.spacing = 2
            container.addSubview(logo)
            container.addSubview(labels)
            NSLayoutConstraint.activate([
                logo.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                logo.centerYAnchor.constraint(equalTo: container.centerYAnchor),
                labels.leadingAnchor.constraint(equalTo: logo.trailingAnchor, constant: 10),
                labels.centerYAnchor.constraint(equalTo: container.centerYAnchor),
                labels.trailingAnchor.constraint(lessThanOrEqualTo: container.trailingAnchor)
            ])
        }

        NSLayoutConstraint.activate([
            container.widthAnchor.constraint(equalToConstant: 148),
            container.heightAnchor.constraint(equalToConstant: 46)
        ])
        return container
    }

    private func makeLogoView(size: CGFloat) -> UIView {
        let box = UIView()
        box.translatesAutoresizingMaskIntoConstraints = false
        box.backgroundColor = UIColor(red: 0.035, green: 0.045, blue: 0.065, alpha: 1)
        box.layer.cornerRadius = size * 0.24
        box.layer.borderWidth = 1.3
        box.layer.borderColor = gold.cgColor
        box.layer.shadowColor = gold.cgColor
        box.layer.shadowOpacity = 0.15
        box.layer.shadowRadius = 7
        box.layer.shadowOffset = CGSize(width: 0, height: 2)

        let e = UILabel()
        e.translatesAutoresizingMaskIntoConstraints = false
        e.text = "E"
        e.textAlignment = .center
        e.font = UIFont(name: "Georgia-Bold", size: size * 0.64) ?? UIFont.boldSystemFont(ofSize: size * 0.64)
        e.textColor = ivory

        box.addSubview(e)
        NSLayoutConstraint.activate([
            box.widthAnchor.constraint(equalToConstant: size),
            box.heightAnchor.constraint(equalToConstant: size),
            e.centerXAnchor.constraint(equalTo: box.centerXAnchor),
            e.centerYAnchor.constraint(equalTo: box.centerYAnchor, constant: -size * 0.03)
        ])

        if size > 60 {
            let name = UILabel()
            name.translatesAutoresizingMaskIntoConstraints = false
            name.text = "ECARUSE"
            name.font = UIFont.systemFont(ofSize: size * 0.085, weight: .bold)
            name.textColor = gold
            name.textAlignment = .center
            name.letterSpacing(size * 0.008)
            box.addSubview(name)
            NSLayoutConstraint.activate([
                name.centerXAnchor.constraint(equalTo: box.centerXAnchor),
                name.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -size * 0.12)
            ])
        }
        return box
    }

    private func makeNavigationButton(symbol: String, title: String, action: Selector) -> UIButton {
        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: symbol)
        config.title = title
        config.imagePlacement = .top
        config.imagePadding = 4
        config.baseForegroundColor = foregroundColor
        config.imageColorTransformer = UIConfigurationColorTransformer { _ in self.gold }
        config.contentInsets = NSDirectionalEdgeInsets(top: 5, leading: 2, bottom: 4, trailing: 2)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = UIFont.systemFont(ofSize: 10, weight: .semibold)
            outgoing.foregroundColor = self.ivory
            return outgoing
        }

        let button = UIButton(type: .system)
        button.configuration = config
        button.tintColor = gold
        navigationButtons.append(button)
        button.addTarget(self, action: action, for: .touchUpInside)
        button.accessibilityLabel = title
        return button
    }

    private func makeHomeButton() -> UIButton {
        let button = UIButton(type: .custom)
        let logo = makeLogoView(size: 47)
        logo.translatesAutoresizingMaskIntoConstraints = false
        // The logo itself must be tappable, not just the small caption below it.
        logo.isUserInteractionEnabled = true
        let logoTap = UITapGestureRecognizer(target: self, action: #selector(goHome))
        logoTap.cancelsTouchesInView = true
        logo.addGestureRecognizer(logoTap)
        logo.accessibilityLabel = "الرئيسية"
        let title = UILabel()
        title.translatesAutoresizingMaskIntoConstraints = false
        title.text = "الرئيسية"
        title.font = UIFont.systemFont(ofSize: 10, weight: .semibold)
        title.textColor = foregroundColor
        title.textAlignment = .center
        title.isUserInteractionEnabled = false

        button.addSubview(logo)
        button.addSubview(title)
        NSLayoutConstraint.activate([
            logo.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            logo.topAnchor.constraint(equalTo: button.topAnchor, constant: -8),
            title.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            title.topAnchor.constraint(equalTo: logo.bottomAnchor, constant: 2),
            title.bottomAnchor.constraint(lessThanOrEqualTo: button.bottomAnchor, constant: -1)
        ])
        button.accessibilityLabel = "العودة إلى متجر ECARUSE"
        button.accessibilityIdentifier = "nav-home"
        logo.accessibilityIdentifier = "nav-home-logo"
        button.addTarget(self, action: #selector(goHome), for: .touchUpInside)
        return button
    }

    private func storeThemeScript() -> String {
        let enabled = darkMode ? "true" : "false"
        return """
        (() => {
          let dark = \(enabled);
          const styleID = 'ecaruse-native-dark-theme';
          const tracked = new WeakSet();
          const shadowRoots = [];
          const lightCss = [
            ':root,html,body{min-height:100%!important;background:#fff!important;background-color:#fff!important;color:#171717!important;color-scheme:light!important}',
            'body#app,.app-inner,.top-navbar,#mainnav,.main-nav-container,main,.store-footer,.store-footer__inner{background-color:#fff!important;color:#171717!important}',
            'body :is(.s-product-card,.s-product-card-content,.s-product-card-details,.s-product-card-image,.s-product-card-footer,.s-product-card-add-to-cart,[class*="product-card"],[class*="product-card-content"],[class*="product-card-details"]){background-color:#fff!important;color:#171717!important}',
            'body :is(#mobile-menu,[role="dialog"],[role="menu"],[aria-modal="true"],salla-side-menu,salla-menu,.s-side-menu,.s-mobile-menu,.s-menu,.s-drawer,.s-offcanvas,.s-modal,.modal,.modal-content,[class*="drawer"],[class*="sidebar"],[class*="offcanvas"],[class*="side-menu"],[class*="mobile-menu"],[class*="menu-panel"]){background:#fff!important;background-color:#fff!important;color:#171717!important;opacity:1!important}',
            'body :is(input,textarea,select,[contenteditable="true"]){background:#fff!important;background-color:#fff!important;color:#171717!important;border-color:#dedbd3!important}',
            'body,body *:not(img):not(picture):not(video):not(canvas):not(svg):not(path){color-scheme:light}',
            'body a,body a *{color:inherit}'
          ].join(String.fromCharCode(10));
          const css = [
            ':root{color-scheme:dark!important}',
            'html,body{min-height:100%!important;background:#0b0d10!important;background-color:#0b0d10!important;color:#eee8dc!important;color-scheme:dark!important}',
            'body,body *:not(img):not(picture):not(video):not(canvas):not(svg):not(path){color:#eee8dc!important;border-color:rgba(218,191,137,.22)!important}',
            'body a,body a *{color:#dfc58f!important}',
            'body :is(#app,#root,#__next,main,[role="main"],salla-app,salla-store,.storefront,.store-container,.page-wrapper,.page-content,.main-content){background-color:#0b0d10!important;color:#eee8dc!important}',
            'body :is(.s-product-card,.s-product-card-content,.s-product-card-details,.s-product-card-image,.s-product-card-footer,.s-product-card-add-to-cart,.s-product-card-wishlist,[class*="product-card"],[class*="product-card-content"],[class*="product-card-details"],[class*="add-to-cart"],[data-product-id]){background-color:#17191e!important;color:#eee8dc!important}',
            'body :is(.s-product-card,[class*="product-card"]) :is(button,a[role="button"],.s-button-element,[class*="add-to-cart"],[class*="button"]){background-color:#242832!important;color:#f1ecdf!important;border-color:rgba(218,191,137,.34)!important}',
            'body :is([role="dialog"],[role="menu"],[aria-modal="true"],salla-side-menu,salla-menu,.s-side-menu,.s-mobile-menu,.s-menu,.s-drawer,.s-offcanvas,.s-modal,.modal,.modal-content,[class*="drawer"],[class*="sidebar"],[class*="offcanvas"],[class*="side-menu"],[class*="mobile-menu"],[class*="menu-panel"],[data-testid*="drawer"],[data-testid*="menu"]){background:#111318!important;background-color:#111318!important;color:#eee8dc!important;opacity:1!important;isolation:isolate!important;z-index:99999!important}',
            'body :is([role="dialog"],[role="menu"],[aria-modal="true"],salla-side-menu,salla-menu,.s-side-menu,.s-mobile-menu,.s-menu,.s-drawer,.s-offcanvas,.s-modal,.modal,.modal-content,[class*="drawer"],[class*="sidebar"],[class*="offcanvas"],[class*="side-menu"],[class*="mobile-menu"],[class*="menu-panel"]) *{color:#eee8dc!important}',
            'body :is([class*="backdrop"],[class*="overlay"],.s-backdrop){background-color:rgba(0,0,0,.72)!important}',
            'body :is(input,textarea,select,[contenteditable="true"]){background:#17191e!important;color:#f1ecdf!important;border:1px solid rgba(218,191,137,.32)!important}',
            'body :is(button,[role="button"]){color:#eee8dc!important;border-color:rgba(218,191,137,.28)!important}',
            'body ::placeholder{color:#aaa49a!important;opacity:1!important}',
            'body table,body tr,body td,body th{background-color:#111318!important;color:#eee8dc!important}',
            'body img,body picture,body video,body canvas{background-color:transparent!important}'
          ].join(String.fromCharCode(10));

          function addStyles(doc) {
            if (!doc || !doc.documentElement) return;
            let style = doc.getElementById(styleID);
            if (!style) {
              style = doc.createElement('style');
              style.id = styleID;
              (doc.head || doc.documentElement).appendChild(style);
            }
            if (style.textContent !== css) style.textContent = css;
          }
          function isWhite(value) {
            if (!value || value === 'transparent') return false;
            const v = String(value).trim().toLowerCase();
            const values = (v.match(/-?(?:[0-9]+\\.?[0-9]*|\\.[0-9]+)%?/g) || []).map(x => parseFloat(x));
            if (v.startsWith('oklab(') && values.length >= 3) {
              const alpha = v.includes('/') && values.length > 3 ? values[3] : 1;
              return alpha > .08 && values[0] >= .86 && Math.hypot(values[1], values[2]) <= .15;
            }
            if (v.startsWith('oklch(') && values.length >= 2) {
              const alpha = v.includes('/') && values.length > 2 ? values[2] : 1;
              return alpha > .08 && values[0] >= .86 && values[1] <= .16;
            }
            if (v.startsWith('lab(') && values.length >= 3) {
              const alpha = v.includes('/') && values.length > 3 ? values[3] : 1;
              return alpha > .08 && values[0] >= 88 && Math.hypot(values[1], values[2]) <= 20;
            }
            if (v.startsWith('lch(') && values.length >= 2) {
              const alpha = v.includes('/') && values.length > 2 ? values[2] : 1;
              return alpha > .08 && values[0] >= 88 && values[1] <= 20;
            }
            if ((v.startsWith('rgb(') || v.startsWith('rgba(')) && values.length >= 3) {
              const alpha = values.length > 3 ? values[3] : 1;
              return alpha > .08 && Math.min(values[0],values[1],values[2]) >= 218 &&
                Math.max(values[0],values[1],values[2])-Math.min(values[0],values[1],values[2]) <= 48;
            }
            if ((v.startsWith('hsl(') || v.startsWith('hsla(')) && values.length >= 3) {
              const alpha = values.length > 3 ? values[3] : 1;
              return alpha > .08 && values[1] <= 8 && values[2] >= 86;
            }
            return false;
          }
          function paint(el) {
            if (!dark || !el || el.nodeType!==1 || el.hasAttribute('data-ecaruse-painted')) return;
            const tag=(el.tagName||'').toLowerCase();
            if (['img','picture','video','canvas','svg','path','iframe'].includes(tag)) return;
            const cls=typeof el.className==='string'?el.className:'';
            const meta=[tag,el.id||'',cls,el.getAttribute('role')||'',el.getAttribute('aria-modal')||''].join(' ').toLowerCase();
            const menu=/drawer|sidebar|offcanvas|side-menu|mobile-menu|menu-panel|salla-menu/.test(meta) ||
              el.getAttribute('role')==='dialog' || el.getAttribute('role')==='menu' || el.getAttribute('aria-modal')==='true';
            const bg=getComputedStyle(el).backgroundColor;
            if (!menu && !isWhite(bg)) return;
            el.setAttribute('data-ecaruse-painted','1');
            el.setAttribute('data-ecaruse-old-bg',el.style.getPropertyValue('background-color'));
            el.setAttribute('data-ecaruse-old-priority',el.style.getPropertyPriority('background-color'));
            el.setAttribute('data-ecaruse-old-image',el.style.getPropertyValue('background-image'));
            el.setAttribute('data-ecaruse-old-image-priority',el.style.getPropertyPriority('background-image'));
            el.style.setProperty('background-color',menu?'#111318':'#17191e','important');
            el.style.setProperty('background-image','none','important');
          }
          function scan(root) {
            if (!dark || !root) return;
            if (root.nodeType===1) paint(root);
            if (root.querySelectorAll) root.querySelectorAll('*').forEach(el=>{
              paint(el);
              if (el.shadowRoot) observe(el.shadowRoot);
            });
          }
          function restore(root) {
            if (!root || !root.querySelectorAll) return;
            const all=[];
            if (root.nodeType===1 && root.hasAttribute('data-ecaruse-painted')) all.push(root);
            root.querySelectorAll('[data-ecaruse-painted="1"]').forEach(el=>all.push(el));
            all.forEach(el=>{
              const bg=el.getAttribute('data-ecaruse-old-bg'), bp=el.getAttribute('data-ecaruse-old-priority')||'';
              const im=el.getAttribute('data-ecaruse-old-image'), ip=el.getAttribute('data-ecaruse-old-image-priority')||'';
              el.style.removeProperty('background-color'); el.style.removeProperty('background-image');
              if(bg)el.style.setProperty('background-color',bg,bp);
              if(im)el.style.setProperty('background-image',im,ip);
              ['data-ecaruse-painted','data-ecaruse-old-bg','data-ecaruse-old-priority','data-ecaruse-old-image','data-ecaruse-old-image-priority'].forEach(k=>el.removeAttribute(k));
            });
          }
          function observe(root) {
            if(!root||tracked.has(root))return;
            tracked.add(root);
            if(root.nodeType===9)addStyles(root);
            const mo=new MutationObserver(records=>{
              if(!dark)return;
              records.forEach(m=>{
                if(m.type==='childList')m.addedNodes.forEach(n=>{if(n.nodeType===1)scan(n);});
                else if(m.type==='attributes'&&!m.target.hasAttribute('data-ecaruse-painted'))paint(m.target);
              });
            });
            mo.observe(root,{childList:true,subtree:true,attributes:true,attributeFilter:['class','style','role','aria-modal','aria-expanded','aria-hidden']});
          }
          function patchShadow() {
            if(Element.prototype.__ecarusePatched||!Element.prototype.attachShadow)return;
            const original=Element.prototype.attachShadow;
            try {
              Element.prototype.attachShadow=function(init){
                const shadow=original.call(this,init);
                if(dark&&init&&init.mode==='open'){shadowRoots.push(shadow);observe(shadow);scan(shadow);}
                return shadow;
              };
              Object.defineProperty(Element.prototype,'__ecarusePatched',{value:true});
            } catch(_){}
          }
          function setTheme(value) {
            dark=!!value;
            if(!dark){
              // Restore every inline surface saved by the dark painter, then
              // keep a deliberate light stylesheet active. This is more
              // reliable in WKWebView than removing the stylesheet entirely:
              // transparent page wrappers would otherwise show a dark native
              // WebView underlay on iOS.
              restore(document); shadowRoots.forEach(restore);
              const root=document.documentElement;
              if(root){
                root.classList.remove('ecaruse-native-dark');
                root.style.removeProperty('color-scheme');
                root.style.removeProperty('background-color');
              }
              let style=document.getElementById(styleID);
              if(!style){
                style=document.createElement('style');
                style.id=styleID;
                (document.head||root).appendChild(style);
              }
              style.textContent=lightCss;
              if(document.body) document.body.style.removeProperty('background-color');
              return;
            }
            const root=document.documentElement;
            if(root){root.classList.add('ecaruse-native-dark');root.style.setProperty('color-scheme','dark','important');root.style.setProperty('background-color','#0b0d10','important');}
            addStyles(document);scan(document);shadowRoots.forEach(scan);patchShadow();observe(document);

            // Salla can apply gallery/slider styles after creating the nodes.
            // MutationObserver sees the nodes being inserted, but not a later
            // stylesheet changing their computed background. Re-scan a short,
            // bounded sequence after each navigation/theme application.
            [200,500,1000,1800,2800,4200,6000,8500].forEach(delay => {
              window.setTimeout(() => {
                if (!dark) return;
                addStyles(document);
                scan(document);
                shadowRoots.forEach(scan);
              }, delay);
            });
          }
          window.__ecaruseSetTheme=setTheme;
          window.__ecaruseDarkThemeVersion='4.0';
          patchShadow();
          if(document.documentElement)setTheme(dark);
          else document.addEventListener('DOMContentLoaded',()=>setTheme(dark),{once:true});
        })();
        """
    }

    private func storeInteractionScript() -> String {
        return #"""
        (() => {
          if (window.__ecaruseNativeCommerceV1) return;
          window.__ecaruseNativeCommerceV1 = true;

          const allowedHost = (host) => host === 'ecaruse-shop.com' || host === 'www.ecaruse-shop.com';
          const send = (type, product) => {
            try {
              if (!product || !allowedHost(new URL(product.url).hostname)) return;
              window.webkit.messageHandlers.ecaruse.postMessage({type, product});
            } catch (_) {}
          };

          function textFrom(selectors) {
            for (const selector of selectors) {
              const node = document.querySelector(selector);
              const value = node && (node.getAttribute('content') || node.textContent);
              if (value && value.trim()) return value.trim().replace(/\s+/g, ' ').slice(0, 180);
            }
            return '';
          }

          function productFromPage() {
            const ogType = (document.querySelector('meta[property="og:type"]')?.content || '').toLowerCase();
            const isProductRoute = /\/p\d+(?:\/|$)/i.test(location.pathname);
            const hasProductSignals =
              ogType.includes('product') || isProductRoute ||
              !!document.querySelector('meta[property="product:price:amount"], salla-product-options, [data-product-id].product, .product-single, .product-detail, [class*="product-detail"]');
            if (!hasProductSignals) return null;

            const canonical = document.querySelector('link[rel="canonical"]')?.href || location.href;
            const url = new URL(canonical, location.href);
            if (!allowedHost(url.hostname)) return null;

            const title = textFrom([
              'meta[property="og:title"]',
              'meta[name="twitter:title"]',
              'h1',
              '[class*="product-name"]',
              '[class*="product-title"]'
            ]) || document.title || 'منتج من ECARUSE';

            const imageURL = textFrom(['meta[property="og:image"]']) ||
              document.querySelector('meta[property="og:image"]')?.content ||
              document.querySelector('.s-product-card img, .product-image img, [class*="product-image"] img')?.currentSrc ||
              document.querySelector('.s-product-card img, .product-image img, [class*="product-image"] img')?.getAttribute('data-src') ||
              document.querySelector('main img')?.currentSrc || '';

            const price = textFrom([
              'meta[property="product:price:amount"]',
              '.price-wrapper .price',
              '.s-product-price',
              '[class*="product-price"]',
              '[itemprop="price"]'
            ]);

            return {url: url.href, title, imageURL, price};
          }

          function productFromCard(card, anchor) {
            const href = anchor && anchor.href;
            if (!href) return null;
            const url = new URL(href, location.href);
            if (!allowedHost(url.hostname)) return null;
            const title = textFromCard(card, [
              '.s-product-card-title',
              'h3',
              'h2',
              '[class*="title"]',
              '[class*="name"]'
            ]) || anchor.getAttribute('aria-label') || 'منتج من ECARUSE';
            const image = card.querySelector('img');
            const price = textFromCard(card, ['.s-product-card-price', '[class*="price"]', '[itemprop="price"]']);
            return {
              url: url.href,
              title: title.slice(0, 180),
              imageURL: image ? (image.currentSrc || image.src || '') : '',
              price
            };
          }

          function textFromCard(card, selectors) {
            for (const selector of selectors) {
              const node = card.querySelector(selector);
              if (node && node.textContent.trim()) return node.textContent.trim().replace(/\s+/g, ' ').slice(0, 180);
            }
            return '';
          }

          function setSaved(saved) {
            const button = document.getElementById('ecaruse-native-save');
            if (!button) return;
            button.dataset.saved = saved ? '1' : '0';
            button.innerHTML = saved ? '♥ محفوظ في المفضلة' : '♡ حفظ في المفضلة';
            button.setAttribute('aria-pressed', saved ? 'true' : 'false');
          }
          window.__ecaruseSetSaved = setSaved;

          function addSaveButton(product) {
            if (!product) return;
            let button = document.getElementById('ecaruse-native-save');
            if (!button) {
              button = document.createElement('button');
              button.id = 'ecaruse-native-save';
              button.type = 'button';
              button.style.cssText = [
                'position:fixed!important',
                'z-index:2147483000!important',
                'right:14px!important',
                'bottom:14px!important',
                'border:1px solid rgba(218,191,137,.72)!important',
                'border-radius:24px!important',
                'padding:11px 16px!important',
                'background:#14171d!important',
                'color:#f0dfb6!important',
                'font:600 13px -apple-system,BlinkMacSystemFont,sans-serif!important',
                'box-shadow:0 5px 20px rgba(0,0,0,.25)!important',
                'direction:rtl!important',
                'cursor:pointer!important',
                '-webkit-tap-highlight-color:transparent!important'
              ].join(';');
              button.addEventListener('click', () => {
                const current = productFromPage();
                if (current) send('toggleFavorite', current);
              });
              document.body.appendChild(button);
            }
            setSaved(button.dataset.saved === '1');
          }

          function captureCurrentProduct() {
            const product = productFromPage();
            if (product) {
              send('recent', product);
              addSaveButton(product);
            } else {
              document.getElementById('ecaruse-native-save')?.remove();
            }
          }
          window.__ecaruseCaptureCurrentProduct = captureCurrentProduct;

          document.addEventListener('click', (event) => {
            const target = event.target;
            if (!(target instanceof Element)) return;
            const card = target.closest('.s-product-card, [class*="product-card"], [data-product-id]');
            if (!card) return;
            const anchor = target.closest('a[href]') || card.querySelector('a[href]');
            const product = productFromCard(card, anchor);
            if (product) send('recent', product);
          }, true);

          let lastURL = location.href;
          const sync = () => {
            if (location.href !== lastURL) lastURL = location.href;
            captureCurrentProduct();
          };
          const observer = new MutationObserver(() => {
            if (location.href !== lastURL) {
              lastURL = location.href;
              window.setTimeout(sync, 180);
            }
          });
          if (document.documentElement) observer.observe(document.documentElement, {childList:true, subtree:true});
          window.addEventListener('popstate', () => window.setTimeout(sync, 120));
          window.setTimeout(sync, 120);
        })();
        """#
    }

    @objc private func openSavedProducts() {
        let controller = SavedProductsViewController(darkMode: darkMode)
        controller.onOpenProduct = { [weak self] url in
            guard let self else { return }
            self.webView.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 35))
        }
        if let sheet = controller.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = 22
        }
        present(controller, animated: true)
    }

    @objc private func shareCurrentPage() {
        let url = webView?.url ?? homeURL
        guard let host = url.host?.lowercased(),
              host == "ecaruse-shop.com" || host == "www.ecaruse-shop.com" else { return }
        let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        if let popover = activity.popoverPresentationController {
            popover.sourceView = shareButton
            popover.sourceRect = shareButton.bounds
        }
        present(activity, animated: true)
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "ecaruse",
              let body = message.body as? [String: Any],
              let type = body["type"] as? String,
              let rawProduct = body["product"] as? [String: Any],
              let rawURL = rawProduct["url"] as? String,
              let url = URL(string: rawURL),
              let host = url.host?.lowercased(),
              host == "ecaruse-shop.com" || host == "www.ecaruse-shop.com" else { return }

        let product = ECARUSEProduct(
            url: url.absoluteString,
            title: rawProduct["title"] as? String ?? "منتج من ECARUSE",
            imageURL: rawProduct["imageURL"] as? String,
            price: rawProduct["price"] as? String
        )

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            switch type {
            case "recent":
                ECARUSEProductLibrary.shared.addRecentlyViewed(product)
                let isSaved = ECARUSEProductLibrary.shared.containsFavorite(product.url)
                self.webView.evaluateJavaScript("window.__ecaruseSetSaved && window.__ecaruseSetSaved(\(isSaved ? "true" : "false"));", completionHandler: nil)
                self.favoritesButton.setImage(UIImage(systemName: ECARUSEProductLibrary.shared.favorites.isEmpty ? "heart" : "heart.fill"), for: .normal)
            case "toggleFavorite":
                if ECARUSEProductLibrary.shared.containsFavorite(product.url) {
                    ECARUSEProductLibrary.shared.removeFavorite(url: product.url)
                } else {
                    ECARUSEProductLibrary.shared.saveFavorite(product)
                }
                let saved = ECARUSEProductLibrary.shared.containsFavorite(product.url)
                self.webView.evaluateJavaScript("window.__ecaruseSetSaved && window.__ecaruseSetSaved(\(saved ? "true" : "false"));", completionHandler: nil)
                self.favoritesButton.setImage(UIImage(systemName: saved ? "heart.fill" : "heart"), for: .normal)
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            default:
                break
            }
        }
    }

    private func installThemeScripts() {
        websiteContentController.removeAllUserScripts()
        let source=storeThemeScript()
        websiteContentController.addUserScript(WKUserScript(source:source,injectionTime:.atDocumentStart,forMainFrameOnly:true))
        websiteContentController.addUserScript(WKUserScript(source:source,injectionTime:.atDocumentEnd,forMainFrameOnly:true))
        websiteContentController.addUserScript(WKUserScript(source:storeInteractionScript(),injectionTime:.atDocumentEnd,forMainFrameOnly:true))
    }

    private func applyTheme() {
        brandImageView?.image = UIImage(named: darkMode ? "ECARUSEBrand" : "ECARUSEBrandLight")
        view.backgroundColor = chromeColor
        topBar.backgroundColor = chromeColor
        bottomBar.backgroundColor = darkMode
            ? UIColor(red: 0.025, green: 0.030, blue: 0.040, alpha: 1)
            : UIColor(red: 0.965, green: 0.950, blue: 0.915, alpha: 1)
        let pageUnderlay = darkMode ? chromeColor : UIColor.white
        webContainer.backgroundColor = pageUnderlay
        webView?.backgroundColor = pageUnderlay
        webView?.scrollView.backgroundColor = pageUnderlay
        loadingOverlay.backgroundColor = chromeColor
        themeButton?.setImage(UIImage(systemName: darkMode ? "sun.max.fill" : "moon.stars.fill"), for: .normal)
        themeButton?.tintColor = gold
        favoritesButton?.setImage(UIImage(systemName: ECARUSEProductLibrary.shared.favorites.isEmpty ? "heart" : "heart.fill"), for: .normal)
        favoritesButton?.tintColor = gold
        shareButton?.tintColor = gold
        navigationButtons.forEach { button in
            button.tintColor = gold
            var config = button.configuration
            config?.baseForegroundColor = foregroundColor
            config?.imageColorTransformer = UIConfigurationColorTransformer { _ in self.gold }
            config?.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var outgoing = incoming
                outgoing.font = UIFont.systemFont(ofSize: 10, weight: .semibold)
                outgoing.foregroundColor = self.foregroundColor
                return outgoing
            }
            button.configuration = config
        }
        backButton?.alpha = (webView?.canGoBack ?? false) ? 1 : 0.60
        forwardButton?.alpha = (webView?.canGoForward ?? false) ? 1 : 0.60
        webView?.overrideUserInterfaceStyle = darkMode ? .dark : .light
        let value = darkMode ? "true" : "false"
        webView?.evaluateJavaScript("window.__ecaruseSetTheme && window.__ecaruseSetTheme(\(value));", completionHandler: nil)
    }

    func refreshTheme() {
        guard isViewLoaded else { return }
        applyTheme()
    }

    @objc private func toggleTheme() {
        darkMode.toggle()
        installThemeScripts()
        applyTheme()
    }

    @objc private func goBack() {
        guard webView.canGoBack else { return }
        webView.goBack()
    }

    @objc private func goForward() {
        guard webView.canGoForward else { return }
        webView.goForward()
    }

    @objc private func goHome() {
        loadHome()
    }

    @objc private func reloadPage() {
        if webView.url == nil {
            loadHome()
        } else {
            webView.reload()
        }
    }

    @objc private func openAccount() {
        var request = URLRequest(url: accountURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 35)
        request.httpShouldHandleCookies = true
        webView.load(request)
    }

    private func loadHome() {
        var request = URLRequest(url: homeURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 35)
        request.httpShouldHandleCookies = true
        loadingOverlay.isHidden = false
        loadingSpinner.startAnimating()
        errorOverlay?.removeFromSuperview()
        errorOverlay = nil
        webView.load(request)
    }

    private func observeWebView() {
        estimatedProgressObservation = webView.observe(\.estimatedProgress, options: [.initial, .new]) { [weak self] web, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                self.progressView.isHidden = web.estimatedProgress >= 1
                self.progressView.setProgress(Float(web.estimatedProgress), animated: true)
            }
        }
    }

    private func showLaunchSplash() {
        let splash = UIView()
        splash.translatesAutoresizingMaskIntoConstraints = false
        splash.backgroundColor = UIColor(red: 0.018, green: 0.022, blue: 0.030, alpha: 1)
        splash.isUserInteractionEnabled = true
        view.addSubview(splash)
        NSLayoutConstraint.activate([
            splash.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            splash.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            splash.topAnchor.constraint(equalTo: view.topAnchor),
            splash.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        let glow = UIView()
        glow.translatesAutoresizingMaskIntoConstraints = false
        glow.backgroundColor = gold.withAlphaComponent(0.075)
        glow.layer.cornerRadius = 120
        glow.layer.shadowColor = gold.cgColor
        glow.layer.shadowOpacity = 0.20
        glow.layer.shadowRadius = 55
        splash.addSubview(glow)

        let ringView = UIView()
        ringView.translatesAutoresizingMaskIntoConstraints = false
        splash.addSubview(ringView)

        let ring = CAShapeLayer()
        ring.frame = CGRect(x: 0, y: 0, width: 174, height: 174)
        ring.path = UIBezierPath(ovalIn: ring.bounds.insetBy(dx: 3, dy: 3)).cgPath
        ring.fillColor = UIColor.clear.cgColor
        ring.strokeColor = gold.cgColor
        ring.lineWidth = 2.8
        ring.lineCap = .round
        ring.strokeStart = 0
        ring.strokeEnd = 1
        ringView.layer.addSublayer(ring)

        let logo = makeLogoView(size: 104)
        logo.translatesAutoresizingMaskIntoConstraints = false
        ringView.addSubview(logo)

        let brand = UILabel()
        brand.translatesAutoresizingMaskIntoConstraints = false
        brand.text = "ECARUSE"
        brand.font = UIFont(name: "Georgia", size: 27) ?? UIFont.systemFont(ofSize: 27, weight: .semibold)
        brand.textColor = ivory
        brand.textAlignment = .center
        brand.letterSpacing(5.5)

        let subtitle = UILabel()
        subtitle.translatesAutoresizingMaskIntoConstraints = false
        subtitle.text = "THE OFFICIAL STORE"
        subtitle.font = UIFont.systemFont(ofSize: 9, weight: .medium)
        subtitle.textColor = gold
        subtitle.textAlignment = .center
        subtitle.letterSpacing(3.0)

        let track = UIView()
        track.translatesAutoresizingMaskIntoConstraints = false
        track.backgroundColor = gold.withAlphaComponent(0.15)
        track.layer.cornerRadius = 1.5

        let fill = UIView()
        fill.translatesAutoresizingMaskIntoConstraints = false
        fill.backgroundColor = gold
        fill.layer.cornerRadius = 1.5
        track.addSubview(fill)

        let status = UILabel()
        status.translatesAutoresizingMaskIntoConstraints = false
        status.text = "PREPARING YOUR STORE"
        status.font = UIFont.systemFont(ofSize: 8, weight: .medium)
        status.textColor = ivory.withAlphaComponent(0.55)
        status.textAlignment = .center
        status.letterSpacing(2.2)

        splash.addSubview(brand)
        splash.addSubview(subtitle)
        splash.addSubview(track)
        splash.addSubview(status)
        let fillWidthConstraint = fill.widthAnchor.constraint(equalToConstant: 0)

        NSLayoutConstraint.activate([
            glow.centerXAnchor.constraint(equalTo: splash.centerXAnchor),
            glow.centerYAnchor.constraint(equalTo: splash.centerYAnchor, constant: -5),
            glow.widthAnchor.constraint(equalToConstant: 240),
            glow.heightAnchor.constraint(equalToConstant: 240),

            ringView.centerXAnchor.constraint(equalTo: splash.centerXAnchor),
            ringView.centerYAnchor.constraint(equalTo: splash.centerYAnchor, constant: -75),
            ringView.widthAnchor.constraint(equalToConstant: 174),
            ringView.heightAnchor.constraint(equalToConstant: 174),
            logo.centerXAnchor.constraint(equalTo: ringView.centerXAnchor),
            logo.centerYAnchor.constraint(equalTo: ringView.centerYAnchor),
            logo.widthAnchor.constraint(equalToConstant: 104),
            logo.heightAnchor.constraint(equalToConstant: 104),

            brand.topAnchor.constraint(equalTo: ringView.bottomAnchor, constant: 26),
            brand.centerXAnchor.constraint(equalTo: splash.centerXAnchor),
            subtitle.topAnchor.constraint(equalTo: brand.bottomAnchor, constant: 8),
            subtitle.centerXAnchor.constraint(equalTo: splash.centerXAnchor),
            track.topAnchor.constraint(equalTo: subtitle.bottomAnchor, constant: 30),
            track.centerXAnchor.constraint(equalTo: splash.centerXAnchor),
            track.widthAnchor.constraint(equalToConstant: 148),
            track.heightAnchor.constraint(equalToConstant: 3),
            fill.leadingAnchor.constraint(equalTo: track.leadingAnchor),
            fill.topAnchor.constraint(equalTo: track.topAnchor),
            fill.bottomAnchor.constraint(equalTo: track.bottomAnchor),
            fillWidthConstraint,
            status.topAnchor.constraint(equalTo: track.bottomAnchor, constant: 11),
            status.centerXAnchor.constraint(equalTo: splash.centerXAnchor)
        ])

        view.bringSubviewToFront(splash)

        let ringAnimation = CABasicAnimation(keyPath: "strokeEnd")
        ringAnimation.fromValue = 0.01
        ringAnimation.toValue = 1
        ringAnimation.duration = 2.15
        ringAnimation.timingFunction = CAMediaTimingFunction(name: .linear)
        ringAnimation.fillMode = .forwards
        ringAnimation.isRemovedOnCompletion = false
        ring.add(ringAnimation, forKey: "ecaruse-progress")

        logo.transform = CGAffineTransform(scaleX: 0.88, y: 0.88)
        logo.alpha = 0.72
        fill.alpha = 0.8
        UIView.animate(withDuration: 2.15, delay: 0, options: [.curveLinear]) {
            fillWidthConstraint.constant = 148
            fill.backgroundColor = self.ivory
            splash.layoutIfNeeded()
        }

        UIView.animate(withDuration: 0.48, delay: 0.03, options: [.curveEaseOut]) {
            logo.transform = .identity
            logo.alpha = 1
        }

        // This timer belongs to UIKit, not a SwiftUI task, and it always removes the overlay.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.45) { [weak splash] in
            guard let splash else { return }
            UIView.animate(withDuration: 0.22, animations: {
                splash.alpha = 0
            }, completion: { _ in
                splash.removeFromSuperview()
            })
        }
    }

    private func showError(_ error: Error) {
        loadingSpinner.stopAnimating()
        loadingOverlay.isHidden = true
        errorOverlay?.removeFromSuperview()

        let card = UIView()
        card.translatesAutoresizingMaskIntoConstraints = false
        card.backgroundColor = chromeColor
        card.layer.cornerRadius = 18
        card.layer.borderWidth = 1
        card.layer.borderColor = gold.withAlphaComponent(0.35).cgColor

        let title = UILabel()
        title.translatesAutoresizingMaskIntoConstraints = false
        title.text = "تعذّر تحميل المتجر"
        title.textColor = foregroundColor
        title.font = UIFont.systemFont(ofSize: 17, weight: .semibold)
        title.textAlignment = .center

        let detail = UILabel()
        detail.translatesAutoresizingMaskIntoConstraints = false
        detail.text = error.localizedDescription
        detail.textColor = foregroundColor.withAlphaComponent(0.7)
        detail.font = UIFont.systemFont(ofSize: 12)
        detail.textAlignment = .center
        detail.numberOfLines = 3

        let retry = UIButton(type: .system)
        retry.translatesAutoresizingMaskIntoConstraints = false
        retry.setTitle("إعادة المحاولة", for: .normal)
        retry.setTitleColor(UIColor.black, for: .normal)
        retry.backgroundColor = gold
        retry.layer.cornerRadius = 18
        retry.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .semibold)
        retry.addTarget(self, action: #selector(reloadPage), for: .touchUpInside)

        card.addSubview(title)
        card.addSubview(detail)
        card.addSubview(retry)
        webContainer.addSubview(card)

        NSLayoutConstraint.activate([
            card.centerXAnchor.constraint(equalTo: webContainer.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: webContainer.centerYAnchor),
            card.leadingAnchor.constraint(greaterThanOrEqualTo: webContainer.leadingAnchor, constant: 24),
            card.trailingAnchor.constraint(lessThanOrEqualTo: webContainer.trailingAnchor, constant: -24),
            card.widthAnchor.constraint(lessThanOrEqualToConstant: 310),

            title.topAnchor.constraint(equalTo: card.topAnchor, constant: 22),
            title.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18),
            title.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18),

            detail.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 12),
            detail.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18),
            detail.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18),

            retry.topAnchor.constraint(equalTo: detail.bottomAnchor, constant: 18),
            retry.centerXAnchor.constraint(equalTo: card.centerXAnchor),
            retry.widthAnchor.constraint(equalToConstant: 145),
            retry.heightAnchor.constraint(equalToConstant: 38),
            retry.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -18)
        ])
        errorOverlay = card
    }

    private func updateNavigationButtons() {
        webView?.accessibilityValue = webView?.url?.absoluteString
        backButton?.isEnabled = webView?.canGoBack ?? false
        backButton?.alpha = (webView?.canGoBack ?? false) ? 1 : 0.60
        forwardButton?.isEnabled = webView?.canGoForward ?? false
        forwardButton?.alpha = (webView?.canGoForward ?? false) ? 1 : 0.60
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        loadingOverlay.isHidden = false
        loadingSpinner.startAnimating()
        progressView.isHidden = false
        progressView.setProgress(0.05, animated: false)
        errorOverlay?.removeFromSuperview()
        errorOverlay = nil
        updateNavigationButtons()
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        updateNavigationButtons()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loadingSpinner.stopAnimating()
        loadingOverlay.isHidden = true
        let value = darkMode ? "true" : "false"
        webView.evaluateJavaScript("window.__ecaruseSetTheme && window.__ecaruseSetTheme(\(value));", completionHandler: nil)
        webView.evaluateJavaScript("window.__ecaruseCaptureCurrentProduct && window.__ecaruseCaptureCurrentProduct();", completionHandler: nil)
        let currentURL = webView.url?.absoluteString ?? ""
        let isSaved = ECARUSEProductLibrary.shared.containsFavorite(currentURL)
        webView.evaluateJavaScript("window.__ecaruseSetSaved && window.__ecaruseSetSaved(\(isSaved ? "true" : "false"));", completionHandler: nil)
        progressView.setProgress(1, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            self.progressView.isHidden = true
        }
        updateNavigationButtons()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        showError(error)
        updateNavigationButtons()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        showError(error)
        updateNavigationButtons()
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

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
        }
        return nil
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: "ECARUSE", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "حسنًا", style: .default) { _ in completionHandler() })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: "ECARUSE", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "إلغاء", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "موافق", style: .default) { _ in completionHandler(true) })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        let alert = UIAlertController(title: "ECARUSE", message: prompt, preferredStyle: .alert)
        alert.addTextField { $0.text = defaultText }
        alert.addAction(UIAlertAction(title: "إلغاء", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "موافق", style: .default) { _ in
            completionHandler(alert.textFields?.first?.text)
        })
        present(alert, animated: true)
    }
}

private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    weak var delegate: WKScriptMessageHandler?

    init(delegate: WKScriptMessageHandler) {
        self.delegate = delegate
        super.init()
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        delegate?.userContentController(userContentController, didReceive: message)
    }
}

private extension UILabel {
    func letterSpacing(_ value: CGFloat) {
        guard let text else { return }
        let paragraph = NSMutableAttributedString(string: text)
        paragraph.addAttribute(.kern, value: value, range: NSRange(location: 0, length: (text as NSString).length))
        attributedText = paragraph
    }
}
