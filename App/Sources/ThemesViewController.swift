import GhosttyTheme
import UIKit

/// All of Ghostty's themes, each row in its own colors. A tap applies one at once.
final class ThemesViewController: UITableViewController, UISearchResultsUpdating {
    private static let favorites = [
        "Catppuccin Mocha", "TokyoNight", "Dracula", "Nord", "Gruvbox Dark", "Rose Pine", "Xcode Dark",
        "Ghostty Default Style Dark", "Catppuccin Latte", "Xcode Light",
    ].compactMap(GhosttyThemeCatalog.theme(named:))

    var onDone: (() -> Void)?
    private let onChoose: (GhosttyThemeDefinition) -> Void
    private var themes: [GhosttyThemeDefinition] = []

    init(onChoose: @escaping (GhosttyThemeDefinition) -> Void) {
        self.onChoose = onChoose
        super.init(style: .plain)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Theme"
        let search = UISearchController()
        search.searchResultsUpdater = self
        search.obscuresBackgroundDuringPresentation = false
        navigationItem.searchController = search
        navigationItem.hidesSearchBarWhenScrolling = false
        navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .done, primaryAction: UIAction { [weak self] _ in
            self?.dismiss(animated: true)
        })
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "theme")
        tableView.separatorStyle = .none
        updateSearchResults(for: search)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        onDone?()
    }

    func updateSearchResults(for search: UISearchController) {
        let text = search.searchBar.text ?? ""
        themes = text.isEmpty
            ? Self.favorites + GhosttyThemeCatalog.allThemes.filter { theme in !Self.favorites.contains { $0.name == theme.name } }
            : GhosttyThemeCatalog.search(text)
        tableView.reloadData()
    }

    override func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int { themes.count }

    override func tableView(_ tableView: UITableView, cellForRowAt path: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "theme", for: path)
        let theme = themes[path.row]
        let font = UIFont.monospacedSystemFont(ofSize: 15, weight: .medium)
        let text = NSMutableAttributedString(string: theme.name + "  ", attributes: [
            .font: font, .foregroundColor: UIColor(hex: theme.foreground),
        ])
        for color in [1, 3, 2, 6, 4, 5].compactMap({ theme.palette[$0] }) {
            text.append(NSAttributedString(string: "●", attributes: [.font: font, .foregroundColor: UIColor(hex: color)]))
        }
        var content = cell.defaultContentConfiguration()
        content.attributedText = text
        cell.contentConfiguration = content
        var background = UIBackgroundConfiguration.clear()
        background.backgroundColor = UIColor(hex: theme.background)
        cell.backgroundConfiguration = background
        cell.tintColor = UIColor(hex: theme.foreground)
        cell.accessoryType = theme.name == Settings.theme.name ? .checkmark : .none
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt path: IndexPath) {
        onChoose(themes[path.row])
        tableView.reloadData()
    }
}
