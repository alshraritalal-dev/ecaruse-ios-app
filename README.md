# ECARUSE iOS App

A native iPhone shell for the official ECARUSE storefront.

## Included
- Opens the live store at https://ecaruse-shop.com/ar in WKWebView.
- Uses the persistent WKWebsiteDataStore so cookies and local website storage are retained between launches, subject to the store's own session expiry.
- Five-item bottom navigation: Back, Forward, raised ECARUSE Home, My Account, and Refresh.
- Back/Forward availability is observed from the real WKWebView navigation history.
- My Account activates the storefront's own Salla user-menu / login event instead of guessing a customer URL.
- Persistent dark-mode preference for the native app shell, with the selected interface style passed into WKWebView.
- Animated ECARUSE launch screen.
- New-window web navigation is routed into the same WKWebView; tel/mailto/SMS/WhatsApp schemes are handed to iOS.

## Build
GitHub Actions builds an unsigned IPA on macOS. Sideloadly on Windows can sign and install it with the device owner's Apple ID.

## Boundaries
This remains a native WebView wrapper of the live storefront. Product catalog, cart, checkout, account and customer data are served by the official website; this app does not implement independent backend services. Session persistence is subject to the website's own cookie and login rules. The dark-mode toggle themes the app chrome and sets WKWebView's interface appearance; pages that do not provide dark CSS may remain light.
