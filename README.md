# ECARUSE iOS App

ECARUSE's iPhone storefront shell, connected to the official Salla storefront.

## Native iPhone features
- Persistent WKWebView session for the live ECARUSE storefront.
- Five-item bottom navigation: Back, Forward, raised ECARUSE Home, My Account, and Refresh.
- Native top-right brand area with quick actions for saved products, system share sheet, and dark/light appearance.
- Native Saved Products sheet with Favorites and Recently Viewed lists.
- Favorites and recently viewed products are stored locally on the device using versioned UserDefaults keys.
- Product pages receive a native-style Save to Favorites action; product cards and product pages are observed to populate Recently Viewed.
- Native share sheet is limited to ECARUSE storefront URLs.
- Back/Forward availability follows the real WKWebView navigation history.
- My Account activates the storefront account flow.
- Persistent dark-mode preference for the native app shell, with theme injected into the storefront.
- Animated ECARUSE launch screen.
- New-window web navigation is routed into the same WKWebView; tel/mailto/SMS/WhatsApp schemes are handed to iOS.

## Build and test
GitHub Actions builds an unsigned IPA on macOS and builds/launches the iOS Simulator app. Windows alone does not include Xcode or the Apple iOS SDK. The workflow is `.github/workflows/build-ios.yml`.

## Storefront integration
The product bridge accepts only URLs hosted on `ecaruse-shop.com` or `www.ecaruse-shop.com`. It does not submit customer credentials, payment details, or order information to the native bridge. Salla remains the storefront, account, cart, checkout, order, and customer-data system.

## App Review limitations
This version adds native product saving, local browsing history, native sharing, and native app chrome. It still displays the store catalogue, product pages, account, and checkout using WKWebView. Apple reviews the complete app and may consider a primarily web-based storefront insufficient under App Review Guideline 4.2. These additions improve native utility but do not guarantee approval. The app should be submitted by the content owner, with the correct organization developer account, a privacy policy, review access/instructions, and store metadata.
