# ECARUSE — App Store Review Preparation

## Current product
- iPhone storefront app for ECARUSE.
- Native app chrome: brand, light/dark appearance, saved products, native share, and five bottom navigation controls.
- Native local features: favorites and recently viewed products.
- Store/catalog/product/account/cart/checkout content remains served by the official ECARUSE Salla site.

## What to verify on a real iPhone
1. Confirm the store loads and the customer can navigate categories and products.
2. Open a product page and verify the Save to Favorites control appears only on an actual product detail page.
3. Save a product; verify it appears in the native Favorites list after closing and reopening the app.
4. Remove a favorite using the row swipe action and verify the product page button updates.
5. Open a product from Recently Viewed and verify it returns to the same product page.
6. Test the native iOS share sheet from the top bar.
7. Test light/dark mode and confirm the ECARUSE logo variant changes with the theme.
8. Test account login, cart, checkout, order confirmation, and payment flows in the live Salla site.
9. Test calls, email, SMS, and WhatsApp links if exposed by the storefront.
10. Test on current iPhone sizes, including a smaller device, and verify the header and bottom navigation do not overlap the website.

## App Review risk
This is not a promise of App Store approval. The storefront's catalogue, product detail pages, account, basket, and checkout are still rendered in WKWebView. Native favorites, local recent history, native sharing, and app navigation provide additional iOS utility, but Apple may still decide the app is primarily a repackaged website under Guideline 4.2. If Apple rejects it for minimum functionality, the durable remediation is a more native storefront experience backed by Salla APIs or an approved commerce integration, not cosmetic changes to the WebView.

## Before submission
- Replace the demonstration bundle ID with the final registered identifier if required.
- Submit from the ECARUSE content owner's Apple Developer Organization account.
- Supply the live privacy policy URL and complete App Privacy disclosures accurately for Salla and any other providers.
- Provide working review credentials or clear review steps for any feature that requires sign-in.
- Complete metadata, screenshots, age rating, support URL, privacy policy, and export-compliance responses in App Store Connect.
- Ensure the app's actual purchase model follows Apple's current rules for physical goods and services. ECARUSE is a physical-goods store; payment processing should follow the applicable external payment rules.
