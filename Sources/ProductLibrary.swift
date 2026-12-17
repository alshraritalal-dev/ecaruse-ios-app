import Foundation

struct ECARUSEProduct: Codable, Identifiable, Equatable {
    var id: String { url }

    let url: String
    let title: String
    let imageURL: String?
    let price: String?
    let updatedAt: Date

    init(url: String, title: String, imageURL: String? = nil, price: String? = nil, updatedAt: Date = Date()) {
        self.url = url
        self.title = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "منتج من ECARUSE" : title
        self.imageURL = imageURL
        self.price = price
        self.updatedAt = updatedAt
    }
}

final class ECARUSEProductLibrary {
    static let shared = ECARUSEProductLibrary()

    private enum Key {
        static let favorites = "ecaruse.native.favorites.v1"
        static let recentlyViewed = "ecaruse.native.recent.v1"
    }

    private let defaults = UserDefaults.standard
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private let maximumRecentItems = 30

    private init() {}

    var favorites: [ECARUSEProduct] {
        read(Key.favorites)
    }

    var recentlyViewed: [ECARUSEProduct] {
        read(Key.recentlyViewed)
    }

    func containsFavorite(_ url: String) -> Bool {
        favorites.contains { $0.url == url }
    }

    func saveFavorite(_ product: ECARUSEProduct) {
        guard isStoreURL(product.url) else { return }
        var items = favorites.filter { $0.url != product.url }
        items.insert(product, at: 0)
        write(items, for: Key.favorites)
    }

    func removeFavorite(url: String) {
        write(favorites.filter { $0.url != url }, for: Key.favorites)
    }

    func addRecentlyViewed(_ product: ECARUSEProduct) {
        guard isStoreURL(product.url) else { return }
        var items = recentlyViewed.filter { $0.url != product.url }
        items.insert(product, at: 0)
        write(Array(items.prefix(maximumRecentItems)), for: Key.recentlyViewed)
    }

    func removeRecentlyViewed(url: String) {
        write(recentlyViewed.filter { $0.url != url }, for: Key.recentlyViewed)
    }

    private func isStoreURL(_ rawValue: String) -> Bool {
        guard let url = URL(string: rawValue),
              let host = url.host?.lowercased() else { return false }
        return host == "ecaruse-shop.com" || host == "www.ecaruse-shop.com"
    }

    private func read(_ key: String) -> [ECARUSEProduct] {
        guard let data = defaults.data(forKey: key),
              let items = try? decoder.decode([ECARUSEProduct].self, from: data) else {
            return []
        }
        return items
    }

    private func write(_ items: [ECARUSEProduct], for key: String) {
        guard let data = try? encoder.encode(items) else { return }
        defaults.set(data, forKey: key)
    }
}
