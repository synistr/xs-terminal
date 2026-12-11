import GhosttyTheme
import UIKit

/// The strip above the terminal: the tabs, a button for a new one, and the menu.
final class TabBar: UIView {
    var onSelect: ((Int) -> Void)?
    var onClose: ((Int) -> Void)?
    let add = TabBar.button("plus", "New Tab")
    let more = TabBar.button("ellipsis.circle", "Menu")

    private let scroll = UIScrollView()
    private let stack = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        scroll.showsHorizontalScrollIndicator = false
        stack.spacing = 6
        let buttons = UIStackView(arrangedSubviews: [add, more])
        for part in [scroll, buttons] {
            part.translatesAutoresizingMaskIntoConstraints = false
            addSubview(part)
        }
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            scroll.topAnchor.constraint(equalTo: topAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            scroll.trailingAnchor.constraint(equalTo: buttons.leadingAnchor, constant: -4),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -4),
            stack.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor, constant: -8),
            buttons.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            buttons.centerYAnchor.constraint(equalTo: centerYAnchor),
            add.widthAnchor.constraint(equalToConstant: 42),
            more.widthAnchor.constraint(equalToConstant: 42),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    func show(titles: [String], selected: Int, theme: GhosttyThemeDefinition) {
        let ink = UIColor(hex: theme.foreground)
        add.tintColor = ink.withAlphaComponent(0.75)
        more.tintColor = add.tintColor
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (index, title) in titles.enumerated() {
            let pill = pill(title, index: index, selected: index == selected, closes: titles.count > 1, ink: ink)
            stack.addArrangedSubview(pill)
            guard index == selected, titles.count > 1 else { continue }
            layoutIfNeeded()
            scroll.scrollRectToVisible(pill.frame.insetBy(dx: -8, dy: 0), animated: false)
        }
    }

    private func pill(_ title: String, index: Int, selected: Bool, closes: Bool, ink: UIColor) -> UIView {
        let label = UIButton(configuration: .plain(), primaryAction: UIAction { [weak self] _ in self?.onSelect?(index) })
        label.configuration?.attributedTitle = AttributedString(title, attributes: .init([
            .font: UIFont.systemFont(ofSize: 13, weight: selected ? .semibold : .regular),
        ]))
        label.configuration?.titleLineBreakMode = .byTruncatingMiddle
        label.configuration?.baseForegroundColor = ink.withAlphaComponent(selected ? 1 : 0.6)
        label.configuration?.contentInsets = .init(top: 0, leading: 10, bottom: 0, trailing: selected && closes ? 4 : 10)
        label.widthAnchor.constraint(lessThanOrEqualToConstant: 150).isActive = true

        let pill = UIStackView(arrangedSubviews: [label])
        pill.layer.cornerRadius = 9
        pill.layer.cornerCurve = .continuous
        pill.backgroundColor = selected && closes ? ink.withAlphaComponent(0.14) : .clear
        if selected, closes {
            let close = UIButton(configuration: .plain(), primaryAction: UIAction { [weak self] _ in self?.onClose?(index) })
            close.configuration?.image = UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 9, weight: .bold))
            close.configuration?.baseForegroundColor = ink.withAlphaComponent(0.7)
            close.configuration?.contentInsets = .init(top: 0, leading: 4, bottom: 0, trailing: 10)
            close.accessibilityLabel = "Close Tab"
            pill.addArrangedSubview(close)
        }
        return pill
    }

    private static func button(_ symbol: String, _ label: String) -> UIButton {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .medium)), for: .normal)
        button.accessibilityLabel = label
        return button
    }
}
