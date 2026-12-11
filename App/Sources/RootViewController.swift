import GhosttyTerminal
import GhosttyTheme
import UIKit

final class RootViewController: UIViewController {
    private let controller = TerminalController(theme: Settings.theme.toTerminalTheme()) { config in
        config.withFontSize(Settings.fontSize)
        config.withWindowPaddingX(6)
        config.withWindowPaddingY(2)
        config.withCustom("clipboard-write", "allow")
        config.withCustom("clipboard-read", "deny")
    }

    private var tabs: [Tab] = []
    private var current: Tab?
    private let bar = TabBar()
    private let content = UIView()

    var isBusy: Bool { tabs.contains { $0.isBusy } }

    override func viewDidLoad() {
        super.viewDidLoad()
        bar.onSelect = { [weak self] in self?.select(index: $0) }
        bar.onClose = { [weak self] in self?.close(index: $0) }
        bar.add.addAction(UIAction { [weak self] _ in self?.newTab() }, for: .touchUpInside)
        bar.more.menu = UIMenu(children: [UIDeferredMenuElement.uncached { [weak self] done in done(self?.menu() ?? []) }])
        bar.more.showsMenuAsPrimaryAction = true

        for part in [bar, content] {
            part.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(part)
        }
        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            bar.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            bar.heightAnchor.constraint(equalToConstant: 38),
            content.topAnchor.constraint(equalTo: bar.bottomAnchor),
            content.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            content.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
        ])
        applyTheme()
        newTab()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        applyTheme()
        current?.view.becomeFirstResponder()
        #if targetEnvironment(simulator)
            demo()
        #endif
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        Settings.theme.isDark ? .lightContent : .darkContent
    }

    // MARK: - Tabs

    @objc func newTab() {
        let tab = Tab(controller: controller, directory: current?.directory)
        tab.onChange = { [weak self] in self?.updateBar() }
        tab.onExit = { [weak self, weak tab] in
            guard let self, let tab, let index = tabs.firstIndex(where: { $0 === tab }) else { return }
            close(index: index)
        }
        tab.view.frame = content.bounds
        tab.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        content.addSubview(tab.view)
        tabs.append(tab)
        show(tab)
    }

    private func select(index: Int) {
        guard tabs.indices.contains(index) else { return }
        show(tabs[index])
    }

    private func close(index: Int) {
        guard tabs.indices.contains(index) else { return }
        let tab = tabs.remove(at: index)
        let wasCurrent = tab === current
        tab.close()
        if tabs.isEmpty {
            current = nil
            newTab()
        } else if wasCurrent {
            show(tabs[min(index, tabs.count - 1)])
        } else {
            updateBar()
        }
    }

    private func show(_ tab: Tab) {
        for other in tabs {
            other.view.isHidden = other !== tab
            other.view.setSurfaceVisible(other === tab)
        }
        current = tab
        if view.window != nil { tab.view.becomeFirstResponder() }
        updateBar()
    }

    private func updateBar() {
        bar.show(titles: tabs.map(\.title), selected: tabs.firstIndex { $0 === current } ?? 0, theme: Settings.theme)
    }

    // MARK: - Menu and theme

    private func menu() -> [UIMenuElement] {
        func action(_ title: String, _ image: String, _ run: @escaping () -> Void) -> UIAction {
            UIAction(title: title, image: UIImage(systemName: image)) { _ in run() }
        }
        let size = UIMenu(options: .displayInline, preferredElementSize: .medium, children: [
            action("Smaller", "textformat.size.smaller") { [weak self] in self?.zoom("decrease_font_size:1") },
            action("Bigger", "textformat.size.larger") { [weak self] in self?.zoom("increase_font_size:1") },
        ])
        return [
            size,
            action("Theme", "paintpalette") { [weak self] in self?.chooseTheme() },
            action("Paste", "doc.on.clipboard") { [weak self] in self?.current?.view.paste(nil) },
            action("Clear", "eraser") { [weak self] in self?.current?.view.sendKey(.l, modifiers: .ctrl) },
            UIMenu(options: .displayInline, children: [
                UIAction(title: "Close Tab", image: UIImage(systemName: "xmark"), attributes: .destructive) { [weak self] _ in
                    self?.closeTab()
                },
            ]),
        ]
    }

    private func zoom(_ action: String) {
        _ = current?.view.performBindingAction(action)
    }

    private func chooseTheme() {
        let themes = ThemesViewController { [weak self] theme in
            Settings.theme = theme
            self?.applyTheme()
        }
        themes.onDone = { [weak self] in self?.current?.view.becomeFirstResponder() }
        current?.view.resignFirstResponder()
        let sheet = UINavigationController(rootViewController: themes)
        sheet.sheetPresentationController?.detents = [.medium(), .large()]
        sheet.sheetPresentationController?.largestUndimmedDetentIdentifier = .medium
        present(sheet, animated: true)
    }

    private func applyTheme() {
        let theme = Settings.theme
        controller.setTheme(theme.toTerminalTheme())
        view.backgroundColor = UIColor(hex: theme.background)
        view.window?.overrideUserInterfaceStyle = theme.isDark ? .dark : .light
        setNeedsStatusBarAppearanceUpdate()
        updateBar()
    }

    // MARK: - Keyboard shortcuts

    override var keyCommands: [UIKeyCommand]? {
        var commands = [
            UIKeyCommand(title: "New Tab", action: #selector(newTab), input: "t", modifierFlags: .command),
            UIKeyCommand(title: "Close Tab", action: #selector(closeTab), input: "w", modifierFlags: .command),
        ]
        for number in 1 ... 9 {
            commands.append(UIKeyCommand(input: String(number), modifierFlags: .command, action: #selector(selectTab(_:))))
        }
        return commands
    }

    @objc private func closeTab() {
        guard let index = tabs.firstIndex(where: { $0 === current }) else { return }
        close(index: index)
    }

    @objc private func selectTab(_ command: UIKeyCommand) {
        select(index: (Int(command.input ?? "") ?? 1) - 1)
    }

    #if targetEnvironment(simulator)
        /// For the screenshots CI takes: `-type "command"` types it, `-tabs 3` opens tabs, `-themes 1` the theme list.
        private func demo() {
            let defaults = UserDefaults.standard
            for _ in 1 ..< max(1, defaults.integer(forKey: "tabs")) { newTab() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [self] in
                if let text = defaults.string(forKey: "type") { current?.type(text + "\r") }
                if defaults.bool(forKey: "themes") { chooseTheme() }
            }
        }
    #endif
}
