// login DIRECTORY SHELL: makes the terminal on stdin its own and becomes a login shell.
// A separate program because posix_spawn can't hand over a controlling terminal.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

int main(int argc, char **argv) {
    if (argc != 3) return 64;
    setsid();
    ioctl(STDIN_FILENO, TIOCSCTTY, 0);
    const char *home = getenv("HOME");
    if (chdir(argv[1]) != 0 && home) chdir(home);
    const char *name = strrchr(argv[2], '/');
    char dashed[64];
    snprintf(dashed, sizeof dashed, "-%s", name ? name + 1 : argv[2]);
    execl(argv[2], dashed, (char *)NULL);
    perror(argv[2]);
    return 127;
}
