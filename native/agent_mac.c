// Long-lived child processes that speak newline-delimited JSON over stdin/stdout. Blood's
// `std.sys.Process` runs a command to completion, so the agents' two-way pipes live here.
//
// All calls come from the UI thread. Reads never block; the run loop watches `island_agent_fd`.
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <signal.h>
#include <spawn.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <dispatch/dispatch.h>
#include <unistd.h>

extern char **environ;

enum { MAX_AGENTS = 16, READ_CHUNK = 65536, READ_BURST = 1 << 20, MAX_LINE = 8 << 20 };

typedef struct {
    pid_t pid; // 0 = free slot
    int in, out;
    char *buf;
    size_t len, cap, scanned;
    int eof;
    int skip; // inside a line past MAX_LINE, which is dropped
} Agent;

static Agent agents[MAX_AGENTS];

// omp can hang when its pipes close while it is still starting, so closing them is not enough
// once nobody is left to reap it: every way out of this process ends the agents' groups.
static void end_all(void) {
    for (int i = 0; i < MAX_AGENTS; i++) {
        if (agents[i].pid > 0) kill(-agents[i].pid, SIGTERM);
    }
}

static void on_signal(int sig) {
    end_all(); // kill, signal and raise are async-signal-safe
    signal(sig, SIG_DFL);
    raise(sig);
}

static void end_all_on_exit(void) {
    static int armed;
    if (armed) return;
    armed = 1;
    atexit(end_all);
    signal(SIGTERM, on_signal);
    signal(SIGINT, on_signal);
    signal(SIGHUP, on_signal);
}

static Agent *agent_at(int32_t slot) {
    if (slot < 0 || slot >= MAX_AGENTS || agents[slot].pid == 0) return NULL;
    return &agents[slot];
}

static char *c_string(const uint8_t *s, size_t n) {
    char *out = malloc(n + 1);
    if (!out) return NULL;
    memcpy(out, s, n);
    out[n] = 0;
    return out;
}

static void close_pair(int p[2]) {
    close(p[0]);
    close(p[1]);
}

// Runs `cmd` under a login shell in `cwd`, in its own process group. Returns a slot, or -1.
int32_t island_agent_open(const uint8_t *cmd, size_t cmd_n, const uint8_t *cwd, size_t cwd_n) {
    int32_t slot = 0;
    while (slot < MAX_AGENTS && agents[slot].pid != 0) slot++;
    if (slot == MAX_AGENTS) return -1;

    int in[2], out[2];
    if (pipe(in) != 0) return -1;
    if (pipe(out) != 0) {
        close_pair(in);
        return -1;
    }
    char *ccmd = c_string(cmd, cmd_n);
    char *ccwd = c_string(cwd, cwd_n);
    pid_t pid = 0;
    int err = ENOMEM;
    if (ccmd && ccwd) {
        posix_spawn_file_actions_t acts;
        posix_spawnattr_t attr;
        posix_spawn_file_actions_init(&acts);
        posix_spawnattr_init(&attr);
        posix_spawn_file_actions_adddup2(&acts, in[0], 0);
        posix_spawn_file_actions_adddup2(&acts, out[1], 1);
        posix_spawn_file_actions_addopen(&acts, 2, "/dev/null", O_WRONLY, 0);
        posix_spawn_file_actions_addchdir_np(&acts, ccwd);
        posix_spawnattr_setflags(&attr, POSIX_SPAWN_SETPGROUP | POSIX_SPAWN_CLOEXEC_DEFAULT);
        posix_spawnattr_setpgroup(&attr, 0);
        char *argv[] = {"/bin/zsh", "-lc", ccmd, NULL};
        err = posix_spawn(&pid, argv[0], &acts, &attr, argv, environ);
        posix_spawn_file_actions_destroy(&acts);
        posix_spawnattr_destroy(&attr);
    }
    free(ccmd);
    free(ccwd);
    close(in[0]);
    close(out[1]);
    if (err != 0) {
        close(in[1]);
        close(out[0]);
        return -1;
    }
    fcntl(out[0], F_SETFL, O_NONBLOCK);
    fcntl(in[1], F_SETFL, O_NONBLOCK);
    fcntl(in[1], F_SETNOSIGPIPE, 1);
    fcntl(in[1], F_SETFD, FD_CLOEXEC);
    fcntl(out[0], F_SETFD, FD_CLOEXEC);
    end_all_on_exit();
    agents[slot] = (Agent){.pid = pid, .in = in[1], .out = out[0]};
    return slot;
}

int32_t island_agent_fd(int32_t slot) {
    Agent *a = agent_at(slot);
    return a ? a->out : -1;
}

// Length of the next complete line including its newline, 0 when none is ready yet, or -1 once
// the child closed its output and every full line was taken. A line past MAX_LINE is left out.
int32_t island_agent_next(int32_t slot) {
    Agent *a = agent_at(slot);
    if (!a) return -1;
    size_t burst = 0;
    for (;;) {
        char *nl = a->len > a->scanned ? memchr(a->buf + a->scanned, '\n', a->len - a->scanned) : NULL;
        if (nl && !a->skip) return (int32_t)(nl - a->buf) + 1;
        if (nl) {
            size_t n = (size_t)(nl - a->buf) + 1;
            memmove(a->buf, a->buf + n, a->len - n);
            a->len -= n;
            a->scanned = 0;
            a->skip = 0;
            continue;
        }
        if (a->len > MAX_LINE) a->skip = 1;
        if (a->skip) a->len = 0;
        a->scanned = a->len;
        if (a->eof) return -1;
        if (burst >= READ_BURST) return 0;
        if (a->cap - a->len < READ_CHUNK) {
            size_t cap = a->cap ? a->cap * 2 : READ_CHUNK * 2;
            char *grown = realloc(a->buf, cap);
            if (!grown) return -1;
            a->buf = grown;
            a->cap = cap;
        }
        ssize_t n = read(a->out, a->buf + a->len, READ_CHUNK);
        if (n > 0) {
            a->len += (size_t)n;
            burst += (size_t)n;
        } else if (n == 0) {
            a->eof = 1;
        } else if (errno == EAGAIN) {
            return 0;
        } else if (errno != EINTR) {
            a->eof = 1;
        }
    }
}

// Moves the line `island_agent_next` measured into `out` (`n` is that length).
int32_t island_agent_take(int32_t slot, uint8_t *out, size_t n) {
    Agent *a = agent_at(slot);
    if (!a || !out || n == 0 || n > a->len) return -1;
    memcpy(out, a->buf, n);
    memmove(a->buf, a->buf + n, a->len - n);
    a->len -= n;
    a->scanned = 0;
    if (a->len == 0 && a->cap > READ_BURST) { // Don't sit on the room one big line needed.
        free(a->buf);
        a->buf = NULL;
        a->cap = 0;
    }
    return (int32_t)n;
}

// Writes all of `s`, waiting at most two seconds for a child that stopped reading. 1 on success.
int32_t island_agent_send(int32_t slot, const uint8_t *s, size_t n) {
    Agent *a = agent_at(slot);
    if (!a) return 0;
    while (n > 0) {
        ssize_t w = write(a->in, s, n);
        if (w > 0) {
            s += w;
            n -= (size_t)w;
        } else if (w < 0 && errno == EAGAIN) {
            struct pollfd p = {.fd = a->in, .events = POLLOUT};
            if (poll(&p, 1, 2000) <= 0) return 0;
        } else if (w < 0 && errno != EINTR) {
            return 0;
        }
    }
    return 1;
}

// Asks the child's group to exit and reaps it in the background, killing the group if it is still
// there after five seconds.
void island_agent_close(int32_t slot) {
    Agent *a = agent_at(slot);
    if (!a) return;
    pid_t pid = a->pid;
    kill(-pid, SIGTERM);
    close(a->in);
    close(a->out);
    free(a->buf);
    *a = (Agent){0};
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        for (int i = 0; i < 50; i++) {
            if (waitpid(pid, NULL, WNOHANG) != 0) return;
            usleep(100000);
        }
        kill(-pid, SIGKILL);
        waitpid(pid, NULL, 0);
    });
}

// Runs `cmd` under /bin/sh after every command queued before it, without waiting. Spotify's
// commands and status queries go through here, so a status can't be read before a change lands.
void island_queue(const uint8_t *cmd, size_t n) {
    static dispatch_queue_t queue;
    if (!queue) queue = dispatch_queue_create("dev-island.serial", DISPATCH_QUEUE_SERIAL);
    char *ccmd = c_string(cmd, n);
    if (!ccmd) return;
    dispatch_async(queue, ^{
        posix_spawn_file_actions_t acts;
        posix_spawnattr_t attr;
        posix_spawn_file_actions_init(&acts);
        posix_spawnattr_init(&attr);
        for (int fd = 0; fd < 3; fd++) posix_spawn_file_actions_addopen(&acts, fd, "/dev/null", O_RDWR, 0);
        posix_spawnattr_setflags(&attr, POSIX_SPAWN_CLOEXEC_DEFAULT);
        char *argv[] = {"/bin/sh", "-c", ccmd, NULL};
        pid_t pid = 0;
        if (posix_spawn(&pid, argv[0], &acts, &attr, argv, environ) == 0) {
            while (waitpid(pid, NULL, 0) < 0 && errno == EINTR) {}
        }
        posix_spawn_file_actions_destroy(&acts);
        posix_spawnattr_destroy(&attr);
        free(ccmd);
    });
}

// Process id behind `slot`, 0 when it is free. Saved so a crashed island's agents can be ended.
int32_t island_agent_pid(int32_t slot) {
    Agent *a = agent_at(slot);
    return a ? (int32_t)a->pid : 0;
}
