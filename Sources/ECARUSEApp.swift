import SwiftUI

@main
struct ECARUSEApp: App {
    var body: some Scene {
        WindowGroup {
            StoreShellView()
                .preferredColorScheme(.light)
        }
    }
}
