import Foundation

/// A login shell on its own pseudo-terminal. Everything runs on `queue`.
final class Shell: @unchecked Sendable {
    var onOutput: (@Sendable (Data) -> Void)?
    var onExit: (@Sendable () -> Void)?

    private let directory: String?
    private let queue = DispatchQueue(label: "com.fkeil.terminal.shell", qos: .userInteractive)
    private let writing = DispatchQueue(label: "com.fkeil.terminal.shell.write", qos: .userInteractive)
    private var terminal: Int32 = -1
    private var pid: pid_t = 0
    private var started = false
    private var size: (columns: UInt16, rows: UInt16) = (80, 24)
    private var reading: DispatchSourceRead?
    private var living: DispatchSourceProcess?
    private var paused = false

    init(directory: String?) {
        self.directory = directory
    }

    /// The first size starts the shell, after a moment: until the view is laid out it's a placeholder.
    func resize(columns: UInt16, rows: UInt16) {
        guard columns > 0, rows > 0 else { return }
        queue.async { [self] in
            size = (columns, rows)
            if !started {
                started = true
                queue.asyncAfter(deadline: .now() + 0.15) { [self] in
                    start(columns: size.columns, rows: size.rows)
                }
            } else if terminal >= 0 {
                _ = resize_terminal(terminal, columns, rows)
            }
        }
    }

    func write(_ data: Data) {
        queue.async { [self] in
            guard terminal >= 0 else { return }
            let target = terminal
            // Its own queue: a program that doesn't read its input would block here.
            writing.async {
                data.withUnsafeBytes { bytes in
                    var sent = 0
                    while sent < bytes.count {
                        let count = Darwin.write(target, bytes.baseAddress! + sent, bytes.count - sent)
                        if count < 0 {
                            if errno == EINTR { continue }
                            return
                        }
                        sent += count
                    }
                }
            }
        }
    }

    /// Stops reading while the screen is behind, so a flood of output can't fill the memory.
    func pause(_ pause: Bool) {
        queue.async { [self] in
            guard let reading, paused != pause else { return }
            paused = pause
            pause ? reading.suspend() : reading.resume()
        }
    }

    /// Whether a program is running in front of the shell.
    var isBusy: Bool {
        queue.sync { terminal >= 0 && tcgetpgrp(terminal) != pid }
    }

    func hangUp() {
        queue.async { [self] in
            onExit = nil
            if pid > 0 { kill(pid, SIGHUP) }
            finish()
        }
    }

    private func start(columns: UInt16, rows: UInt16) {
        let account = Account.current
        let helper = Bundle.main.bundlePath + "/login"
        let arguments = [helper, directory ?? account.home, account.shell]
        var environment = account.environment
        // The shell tells the terminal its folder, title and prompts.
        if let resources = try? FileManager.default.contentsOfDirectory(atPath: Bundle.main.bundlePath)
            .first(where: { $0.hasSuffix("_GhosttyTerminal.bundle") }), account.shell.hasSuffix("/zsh")
        {
            environment["ZDOTDIR"] = Bundle.main.bundlePath + "/" + resources + "/Ghostty/shell-integration/zsh"
            environment["GHOSTTY_SHELL_FEATURES"] = "title,cursor"
        }

        var argv = arguments.map { strdup($0) } + [nil]
        var envp = environment.map { strdup("\($0.key)=\($0.value)") } + [nil]
        terminal = spawn_on_terminal(&argv, &envp, columns, rows, &pid)
        let error = errno
        argv.forEach { free($0) }
        envp.forEach { free($0) }
        #if targetEnvironment(simulator)
            if terminal < 0 {
                terminal = connect_to_test_shell()
                // What a resize would do, if this were a real pseudo-terminal.
                write(Data("stty cols \(columns) rows \(rows); clear\r".utf8))
            }
        #endif
        guard terminal >= 0 else {
            onOutput?(Data("Could not start \(account.shell): \(String(cString: strerror(error)))\r\n".utf8))
            return
        }

        if pid > 0 {
            let living = DispatchSource.makeProcessSource(identifier: pid, eventMask: .exit, queue: queue)
            living.setEventHandler { [weak self] in
                // A moment for the last output to arrive.
                self?.queue.asyncAfter(deadline: .now() + 0.2) { [weak self] in self?.finish() }
            }
            living.resume()
            self.living = living
        }

        let source = terminal
        let reading = DispatchSource.makeReadSource(fileDescriptor: source, queue: queue)
        reading.setEventHandler { [weak self] in
            var buffer = [UInt8](repeating: 0, count: 65536)
            let count = read(source, &buffer, buffer.count)
            if count > 0 {
                self?.onOutput?(Data(buffer[0 ..< count]))
            } else if count == 0 || (errno != EINTR && errno != EAGAIN) {
                self?.finish()
            }
        }
        let writing = writing
        reading.setCancelHandler { writing.async { close(source) } }
        reading.resume()
        self.reading = reading
    }

    private func finish() {
        guard terminal >= 0 else { return }
        terminal = -1
        if paused { reading?.resume() }  // a suspended source never cancels
        reading?.cancel()
        reading = nil
        living?.cancel()
        living = nil
        let finished = pid
        DispatchQueue.global().async {
            var status: Int32 = 0
            waitpid(finished, &status, 0)
        }
        onExit?()
    }
}

/// Whose shell to start: `mobile`'s from the jailbreak, or the Mac's own in the simulator.
struct Account {
    let home: String
    let shell: String
    let environment: [String: String]

    static let current: Account = {
        let own = ProcessInfo.processInfo.environment
        var home = "/var/jb/var/mobile"
        var shell = "/var/jb/usr/bin/zsh"
        var name = "mobile"
        if let accounts = try? String(contentsOfFile: "/var/jb/etc/passwd", encoding: .utf8),
           let fields = accounts.split(separator: "\n").first(where: { $0.hasPrefix("mobile:") })?
           .split(separator: ":", omittingEmptySubsequences: false), fields.count >= 7
        {
            home = String(fields[fields.count - 2])
            shell = String(fields[fields.count - 1])
        }
        var environment: [String: String] = [:]
        #if targetEnvironment(simulator)
            home = own["SIMULATOR_HOST_HOME"] ?? "/"
            shell = "/bin/zsh"
            name = "runner"
        #else
            // What the jailbreak gives its processes.
            for (key, value) in own where key.hasPrefix("DYLD_") || key.hasPrefix("JB") {
                environment[key] = value
            }
        #endif
        environment["HOME"] = home
        environment["SHELL"] = shell
        environment["USER"] = name
        environment["LOGNAME"] = name
        environment["PATH"] = "/var/jb/usr/bin:/var/jb/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        environment["TERM"] = "xterm-256color"
        environment["COLORTERM"] = "truecolor"
        environment["TERM_PROGRAM"] = "ghostty"
        return Account(home: home, shell: shell, environment: environment)
    }()
}
