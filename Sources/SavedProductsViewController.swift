import UIKit

final class SavedProductsViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private enum ListMode: Int {
        case favorites = 0
        case recent = 1
    }

    var onOpenProduct: ((URL) -> Void)?

    private let darkMode: Bool
    private let library = ECARUSEProductLibrary.shared
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let modeControl = UISegmentedControl(items: ["المفضلة", "شوهدت مؤخراً"])
    private let emptyLabel = UILabel()
    private var items: [ECARUSEProduct] = []
    private var mode: ListMode = .favorites

    init(darkMode: Bool) {
        self.darkMode = darkMode
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
        overrideUserInterfaceStyle = darkMode ? .dark : .light
    }

    required init?(coder: NSCoder) {
        self.darkMode = true
        super.init(coder: coder)
        modalPresentationStyle = .pageSheet
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "محفوظاتي"
        view.backgroundColor = .systemBackground
        buildInterface()
        reloadItems()
    }

    private func buildInterface() {
        let closeButton = UIButton(type: .system)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.setImage(UIImage(systemName: "xmark"), for: .normal)
        closeButton.tintColor = .secondaryLabel
        closeButton.accessibilityLabel = "إغلاق المحفوظات"
        closeButton.addTarget(self, action: #selector(close), for: .touchUpInside)

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "محفوظاتي"
        titleLabel.font = .systemFont(ofSize: 23, weight: .semibold)
        titleLabel.textColor = .label

        let subtitleLabel = UILabel()
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.text = "منتجاتك المحفوظة وما تصفحته مؤخراً"
        subtitleLabel.font = .systemFont(ofSize: 12, weight: .regular)
        subtitleLabel.textColor = .secondaryLabel

        let titleStack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        titleStack.translatesAutoresizingMaskIntoConstraints = false
        titleStack.axis = .vertical
        titleStack.spacing = 5

        modeControl.translatesAutoresizingMaskIntoConstraints = false
        modeControl.selectedSegmentIndex = 0
        modeControl.selectedSegmentTintColor = UIColor(red: 0.82, green: 0.70, blue: 0.47, alpha: 1)
        modeControl.setTitleTextAttributes([.foregroundColor: UIColor.label], for: .normal)
        modeControl.setTitleTextAttributes([.foregroundColor: UIColor.black], for: .selected)
        modeControl.accessibilityLabel = "نوع قائمة المنتجات"
        modeControl.addTarget(self, action: #selector(changeMode), for: .valueChanged)

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 92
        tableView.estimatedRowHeight = 92
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 90, bottom: 0, right: 18)
        tableView.backgroundColor = .systemBackground
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "saved-product")

        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.textColor = .secondaryLabel
        emptyLabel.font = .systemFont(ofSize: 14, weight: .medium)
        tableView.backgroundView = emptyLabel

        view.addSubview(closeButton)
        view.addSubview(titleStack)
        view.addSubview(modeControl)
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            closeButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 14),
            closeButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            closeButton.widthAnchor.constraint(equalToConstant: 36),
            closeButton.heightAnchor.constraint(equalToConstant: 36),

            titleStack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            titleStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 22),
            titleStack.trailingAnchor.constraint(lessThanOrEqualTo: closeButton.leadingAnchor, constant: -12),

            modeControl.topAnchor.constraint(equalTo: titleStack.bottomAnchor, constant: 20),
            modeControl.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            modeControl.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            modeControl.heightAnchor.constraint(equalToConstant: 36),

            tableView.topAnchor.constraint(equalTo: modeControl.bottomAnchor, constant: 8),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func reloadItems() {
        items = mode == .favorites ? library.favorites : library.recentlyViewed
        emptyLabel.text = mode == .favorites
            ? "ما حفظت أي منتج حتى الآن.\nافتح منتجاً واضغط «حفظ في المفضلة»."
            : "المنتجات التي تتصفحها ستظهر هنا تلقائياً."
        emptyLabel.isHidden = !items.isEmpty
        tableView.reloadData()
    }

    @objc private func changeMode() {
        mode = modeControl.selectedSegmentIndex == 0 ? .favorites : .recent
        reloadItems()
    }

    @objc private func close() {
        dismiss(animated: true)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "saved-product", for: indexPath)
        let product = items[indexPath.row]

        var content = cell.defaultContentConfiguration()
        content.text = product.title
        content.secondaryText = product.price ?? URL(string: product.url)?.host ?? "ECARUSE"
        content.textProperties.font = .systemFont(ofSize: 14, weight: .semibold)
        content.textProperties.numberOfLines = 2
        content.secondaryTextProperties.font = .systemFont(ofSize: 11, weight: .regular)
        content.secondaryTextProperties.color = .secondaryLabel
        content.image = UIImage(systemName: "bag")
        content.imageProperties.maximumSize = CGSize(width: 64, height: 64)
        content.imageProperties.cornerRadius = 10
        content.imageProperties.tintColor = .secondaryLabel
        cell.contentConfiguration = content
        cell.backgroundColor = .secondarySystemGroupedBackground
        cell.accessoryType = .disclosureIndicator
        cell.selectionStyle = .default
        cell.accessibilityIdentifier = product.url

        if let rawImage = product.imageURL, let imageURL = URL(string: rawImage) {
            URLSession.shared.dataTask(with: imageURL) { [weak tableView] data, _, _ in
                guard let data, let image = UIImage(data: data) else { return }
                DispatchQueue.main.async {
                    guard let visibleCell = tableView?.cellForRow(at: indexPath),
                          visibleCell.accessibilityIdentifier == product.url else { return }
                    var updated = visibleCell.defaultContentConfiguration()
                    updated.text = product.title
                    updated.secondaryText = product.price ?? URL(string: product.url)?.host ?? "ECARUSE"
                    updated.textProperties.font = .systemFont(ofSize: 14, weight: .semibold)
                    updated.textProperties.numberOfLines = 2
                    updated.secondaryTextProperties.font = .systemFont(ofSize: 11, weight: .regular)
                    updated.secondaryTextProperties.color = .secondaryLabel
                    updated.image = image
                    updated.imageProperties.maximumSize = CGSize(width: 64, height: 64)
                    updated.imageProperties.cornerRadius = 10
                    visibleCell.contentConfiguration = updated
                }
            }.resume()
        }

        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let url = URL(string: items[indexPath.row].url) else { return }
        dismiss(animated: true) { [weak self] in
            self?.onOpenProduct?(url)
        }
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let product = items[indexPath.row]
        let action = UIContextualAction(style: .destructive, title: "حذف") { [weak self] _, _, completion in
            guard let self else {
                completion(false)
                return
            }
            if self.mode == .favorites {
                self.library.removeFavorite(url: product.url)
            } else {
                self.library.removeRecentlyViewed(url: product.url)
            }
            self.reloadItems()
            completion(true)
        }
        action.image = UIImage(systemName: "trash")
        return UISwipeActionsConfiguration(actions: [action])
    }
}
