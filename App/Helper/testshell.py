"""Serves a shell on 127.0.0.1:7777 for the simulator, which can't start one itself (CI only)."""
import os, pty, select, socket, threading

def serve(connection):
    pid, terminal = pty.fork()
    if pid == 0:
        os.chdir(os.path.expanduser("~"))
        os.execve("/bin/zsh", ["-zsh"], {**os.environ, "TERM": "xterm-256color", "COLORTERM": "truecolor", "CLICOLOR": "1"})
    while True:
        for source in select.select([connection, terminal], [], [])[0]:
            try:
                data = connection.recv(65536) if source is connection else os.read(terminal, 65536)
            except OSError:
                data = b""
            if not data:
                connection.close()
                os.close(terminal)
                return
            connection.sendall(data) if source is terminal else os.write(terminal, data)

server = socket.create_server(("127.0.0.1", 7777))
while True:
    threading.Thread(target=serve, args=(server.accept()[0],), daemon=True).start()
