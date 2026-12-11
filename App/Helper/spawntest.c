// Checks on the phone, over SSH, that the app's way of starting a shell works: spawntest LOGIN_HELPER
#include "../Sources/Spawn.h"
#include <errno.h>
#include <poll.h>
#include <stdio.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

int main(int argc, char **argv) {
    char *arguments[] = {argv[1], "/var/jb/var/mobile", "/var/jb/usr/bin/zsh", NULL};
    char *environment[] = {"HOME=/var/jb/var/mobile", "TERM=xterm-256color", "USER=mobile", NULL};
    pid_t pid;
    int terminal = spawn_on_terminal(arguments, environment, 80, 24, &pid);
    if (terminal < 0) return fprintf(stderr, "failed: %s\n", strerror(errno)), 1;
    sleep(2);
    const char *commands = "tty; tput cols; echo shell $SHLVL $PATH; jobs; ps -o pid,pgid,tpgid,command -p $$; exit\r";
    write(terminal, commands, strlen(commands));
    struct pollfd ready = {.fd = terminal, .events = POLLIN};
    char buffer[4096];
    ssize_t count;
    while (poll(&ready, 1, 8000) > 0 && (count = read(terminal, buffer, sizeof buffer)) > 0) fwrite(buffer, 1, count, stdout);
    int status = -1;
    waitpid(pid, &status, 0);
    printf("\nexit status %d\n", WEXITSTATUS(status));
}
