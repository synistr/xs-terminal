import GhosttyTerminal
import UIKit

/// One terminal: its view and its shell.
@MainActor
final class Tab: NSObject {
    let view = TerminalView(frame: .zero)
    private(set) var title = "Terminal"
    private(set) var directory: String?
    var onChange: (() -> Void)?
    var onExit: (() -> Void)?

    private let shell: Shell
    private let opened = Date()

    init(controller: TerminalController, directory: String?) {
        let shell = Shell(directory: directory)
        self.shell = shell
        super.init()

        let session = InMemoryTerminalSession(
            write: { shell.write($0) },
            resize: { shell.resize(columns: $0.columns, rows: $0.rows) },
            suppressesPixelOnlyResizes: true
        )
        session.setOutputBacklogHandler(highWater: 4 << 20, lowWater: 1 << 20) { shell.pause($0) }
        shell.onOutput = { session.receive($0) }
        shell.onExit = { [weak self] in
            Task { @MainActor in self?.exited(session) }
        }

        view.delegate = self
        view.inputAccessoryItems = [
            .esc, .tab, .ctrl, .alt, .divider,
            .arrowLeft, .arrowUp, .arrowDown, .arrowRight, .divider,
            .symbol("/"), .symbol("-"), .symbol("|"), .symbol("~"), .symbol("_"), .symbol("*"),
            .symbol("$"), .symbol("&"), .symbol(">"), .symbol("\""), .symbol("'"), .symbol("`"), .paste,
        ]
        view.configuration = TerminalSurfaceOptions(backend: .inMemory(session), fontSize: Settings.fontSize)
        view.controller = controller
    }

    var isBusy: Bool { shell.isBusy }

    func type(_ text: String) { shell.write(Data(text.utf8)) }

    func close() {
        shell.onOutput = nil
        shell.hangUp()
        view.removeFromSuperview()
    }

    private func exited(_ session: InMemoryTerminalSession) {
        // A shell that won't even start: keep its message on screen instead of opening the next one.
        if Date().timeIntervalSince(opened) < 2 {
            session.receive("\r\n[The shell ended]\r\n")
        } else {
            onExit?()
        }
    }
}

extension Tab: TerminalSurfaceTitleDelegate, TerminalSurfacePwdDelegate, TerminalSurfaceBellDelegate,
    TerminalSurfaceFontSizeDelegate, TerminalSurfaceOpenURLHandlingDelegate
{
    func terminalDidChangeTitle(_ title: String) {
        self.title = title.isEmpty ? "Terminal" : title
        onChange?()
    }

    func terminalDidChangeWorkingDirectory(_ path: String) {
        directory = path
    }

    func terminalDidRingBell() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func terminalDidChangeFontSize(_ fontSize: Float) {
        Settings.fontSize = fontSize
    }

    func terminalShouldHandleOpenURL(_ url: String, kind _: TerminalOpenURLKind) -> Bool {
        guard let url = URL(string: url), ["http", "https", "mailto"].contains(url.scheme?.lowercased()) else { return false }
        UIApplication.shared.open(url)
        return true
    }
}
