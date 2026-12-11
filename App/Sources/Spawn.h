#include <sys/types.h>

// Starts argv[0] on a new pseudo-terminal. Returns the terminal's descriptor, or -1 with errno set.
int spawn_on_terminal(char *const argv[], char *const envp[], unsigned short columns, unsigned short rows, pid_t *pid);

int resize_terminal(int terminal, unsigned short columns, unsigned short rows);
