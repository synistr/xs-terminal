#include "Spawn.h"
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <spawn.h>
#include <stdlib.h>
#include <sys/ioctl.h>
#include <termios.h>
#include <unistd.h>

int spawn_on_terminal(char *const argv[], char *const envp[], unsigned short columns, unsigned short rows, pid_t *pid) {
    int terminal = posix_openpt(O_RDWR | O_NOCTTY);
    if (terminal < 0) return -1;
    int shell = -1;
    if (grantpt(terminal) == 0 && unlockpt(terminal) == 0) {
        char *name = ptsname(terminal);
        if (name) shell = open(name, O_RDWR | O_NOCTTY);
    }
    if (shell < 0) {
        int error = errno;
        close(terminal);
        errno = error;
        return -1;
    }
    resize_terminal(shell, columns, rows);
    struct termios settings;
    if (tcgetattr(shell, &settings) == 0) {
        settings.c_iflag |= IUTF8;  // so Backspace removes a whole ü
        tcsetattr(shell, TCSANOW, &settings);
    }
    fcntl(terminal, F_SETFD, FD_CLOEXEC);

    posix_spawn_file_actions_t files;
    posix_spawn_file_actions_init(&files);
    for (int fd = 0; fd < 3; fd++) posix_spawn_file_actions_adddup2(&files, shell, fd);
    posix_spawnattr_t attributes;
    posix_spawnattr_init(&attributes);
    sigset_t none, all;
    sigemptyset(&none);
    sigfillset(&all);
    posix_spawnattr_setsigmask(&attributes, &none);
    posix_spawnattr_setsigdefault(&attributes, &all);
    posix_spawnattr_setflags(&attributes, POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSIGMASK | POSIX_SPAWN_SETSIGDEF);
    int error = posix_spawn(pid, argv[0], &files, &attributes, argv, envp);
    posix_spawnattr_destroy(&attributes);
    posix_spawn_file_actions_destroy(&files);
    close(shell);
    if (error) {
        close(terminal);
        errno = error;
        return -1;
    }
    return terminal;
}

#include <TargetConditionals.h>
#if TARGET_OS_SIMULATOR
#include <arpa/inet.h>
#include <sys/socket.h>

// The simulator may not start programs; CI serves a shell here instead.
int connect_to_test_shell(void) {
    int connection = socket(AF_INET, SOCK_STREAM, 0);
    struct sockaddr_in address = {.sin_family = AF_INET, .sin_port = htons(7777), .sin_addr.s_addr = htonl(INADDR_LOOPBACK)};
    return connect(connection, (struct sockaddr *)&address, sizeof address) == 0 ? connection : -1;
}
#endif

int resize_terminal(int terminal, unsigned short columns, unsigned short rows) {
    struct winsize size = {.ws_row = rows, .ws_col = columns};
    return ioctl(terminal, TIOCSWINSZ, &size);
}
