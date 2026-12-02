// The demo's clocks (149, 151), an LD_PRELOAD:
// - a fixed wall clock: DEMO_CLOCK_OFFSET seconds added to CLOCK_REALTIME;
// - slow motion: DEMO_CLOCK_FILE names a file of seven int64s (anchors A
//   and fake values F for MONOTONIC, REALTIME and BOOTTIME, then the rate
//   in thousandths), mapped once and read on every call, so the recorder
//   switches every process at once. Fake time = F + (real - A) / rate: at
//   rate 10 a second of the story takes ten real ones, and sleeps, poll,
//   epoll and timerfd timeouts and absolute deadlines are stretched to
//   match. A machine too slow to render the story in real time (llvmpipe)
//   plays it slowly; the compositor's frame times, and so the capture's,
//   are fake, and the video plays at the story's speed.
// libfaketime hangs qs (its jemalloc reads the clock while libfaketime
// starts up): the clocks here use system calls only (no libc init, no
// malloc, no dlsym); the condition and semaphore waits are looked up once,
// when the library loads. syscall() itself is wrapped too (futex waits:
// Rust's std waits with absolute deadlines through it, and an unconverted
// fake deadline lies in the real past, so its threads would spin).
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <pthread.h>
#include <semaphore.h>
#include <signal.h>
#include <stdint.h>
#include <stdlib.h>
#include <sys/epoll.h>
#include <sys/mman.h>
#include <sys/select.h>
#include <sys/syscall.h>
#include <sys/time.h>
#include <sys/timerfd.h>
#include <time.h>
#include <unistd.h>

// A system call without libc's syscall(), which this library wraps.
static long sys(long n, ...) {
    __builtin_va_list ap;
    __builtin_va_start(ap, n);
    long a = __builtin_va_arg(ap, long), b = __builtin_va_arg(ap, long), c = __builtin_va_arg(ap, long);
    long d = __builtin_va_arg(ap, long), e = __builtin_va_arg(ap, long), f = __builtin_va_arg(ap, long);
    __builtin_va_end(ap);
#if defined(__x86_64__)
    register long r10 __asm__("r10") = d, r8 __asm__("r8") = e, r9 __asm__("r9") = f;
    long r;
    __asm__ volatile("syscall"
                     : "=a"(r)
                     : "a"(n), "D"(a), "S"(b), "d"(c), "r"(r10), "r"(r8), "r"(r9)
                     : "rcx", "r11", "memory");
    if (r < 0 && r > -4096) {
        errno = (int)-r;
        return -1;
    }
    return r;
#else
    static long (*real)(long, ...);
    if (!real)
        real = dlsym(RTLD_NEXT, "syscall");
    return real(n, a, b, c, d, e, f);
#endif
}

struct dilation {
    int64_t a_mono, f_mono, a_real, f_real, a_boot, f_boot, rate;
};

static long offset(void) {
    static long off = -1;
    if (off == -1) {
        const char *s = getenv("DEMO_CLOCK_OFFSET");
        off = s ? atol(s) : 0;
    }
    return off;
}

// The mapped file, or NULL (no slow motion).
static const volatile struct dilation *dil(void) {
    static const volatile struct dilation *d;
    static int tried;
    if (!__atomic_load_n(&tried, __ATOMIC_ACQUIRE)) {
        const char *path = getenv("DEMO_CLOCK_FILE");
        if (path) {
            long fd = sys(SYS_openat, AT_FDCWD, path, O_RDONLY | O_CLOEXEC);
            if (fd >= 0) {
                void *m = (void *)sys(SYS_mmap, 0, sizeof(struct dilation), PROT_READ, MAP_SHARED, fd, 0);
                sys(SYS_close, fd);
                if (m != MAP_FAILED)
                    d = m;
            }
        }
        __atomic_store_n(&tried, 1, __ATOMIC_RELEASE);
    }
    return d;
}

static int64_t rate(void) {
    const volatile struct dilation *d = dil();
    int64_t r = d ? d->rate : 1000;
    return r > 0 ? r : 1000;
}

static int64_t ns(const struct timespec *t) { return (int64_t)t->tv_sec * 1000000000 + t->tv_nsec; }
static struct timespec ts(int64_t n) {
    struct timespec t = {n / 1000000000, n % 1000000000};
    if (t.tv_nsec < 0) {
        t.tv_sec--;
        t.tv_nsec += 1000000000;
    }
    return t;
}

// The anchors of a clock (0: not dilated).
static int anchors(clockid_t c, int64_t *a, int64_t *f) {
    const volatile struct dilation *d = dil();
    if (!d)
        return 0;
    switch (c) {
    case CLOCK_MONOTONIC:
    case CLOCK_MONOTONIC_RAW:
    case CLOCK_MONOTONIC_COARSE:
        *a = d->a_mono, *f = d->f_mono;
        return 1;
    case CLOCK_REALTIME:
    case CLOCK_REALTIME_COARSE:
        *a = d->a_real, *f = d->f_real;
        return 1;
    case CLOCK_BOOTTIME:
        *a = d->a_boot, *f = d->f_boot;
        return 1;
    default:
        return 0;
    }
}

static int64_t to_fake(clockid_t c, int64_t real) {
    int64_t a, f;
    if (!anchors(c, &a, &f))
        return real;
    return f + (int64_t)((__int128)(real - a) * 1000 / rate());
}

static int64_t to_real(clockid_t c, int64_t fake) {
    int64_t a, f;
    if (!anchors(c, &a, &f))
        return fake;
    return a + (int64_t)((__int128)(fake - f) * rate() / 1000);
}

// A fake duration in real time.
static int64_t stretch(int64_t d) { return (int64_t)((__int128)d * rate() / 1000); }

static int realtime(clockid_t c) { return c == CLOCK_REALTIME || c == CLOCK_REALTIME_COARSE; }

int clock_gettime(clockid_t c, struct timespec *t) {
    long r = sys(SYS_clock_gettime, c, t);
    if (r == 0) {
        *t = ts(to_fake(c, ns(t)));
        if (realtime(c))
            t->tv_sec += offset();
    }
    return (int)r;
}

int gettimeofday(struct timeval *tv, void *tz) {
    struct timespec t;
    (void)tz;
    clock_gettime(CLOCK_REALTIME, &t);
    if (tv) {
        tv->tv_sec = t.tv_sec;
        tv->tv_usec = t.tv_nsec / 1000;
    }
    return 0;
}

time_t time(time_t *p) {
    struct timespec t;
    clock_gettime(CLOCK_REALTIME, &t);
    if (p)
        *p = t.tv_sec;
    return t.tv_sec;
}

// An absolute fake deadline (offset included for the wall clock) in real time.
static struct timespec deadline(clockid_t c, const struct timespec *t) {
    int64_t n = ns(t);
    if (realtime(c))
        n -= (int64_t)offset() * 1000000000;
    return ts(to_real(c, n));
}

int clock_nanosleep(clockid_t c, int flags, const struct timespec *req, struct timespec *rem) {
    struct timespec t = (flags & TIMER_ABSTIME) ? deadline(c, req) : ts(stretch(ns(req)));
    // It returns the error rather than setting errno.
    return sys(SYS_clock_nanosleep, c, flags, &t, rem) == 0 ? 0 : errno;
}

int nanosleep(const struct timespec *req, struct timespec *rem) {
    struct timespec t = ts(stretch(ns(req)));
    return (int)sys(SYS_nanosleep, &t, rem);
}

int usleep(useconds_t us) {
    struct timespec t = ts(stretch((int64_t)us * 1000));
    return (int)sys(SYS_nanosleep, &t, NULL);
}

unsigned int sleep(unsigned int s) {
    struct timespec t = ts(stretch((int64_t)s * 1000000000));
    return sys(SYS_nanosleep, &t, NULL) == 0 ? 0 : s;
}

static int stretch_ms(int ms) {
    if (ms <= 0)
        return ms;
    int64_t r = stretch(ms);
    return r > 0x7fffffff ? 0x7fffffff : (int)r;
}

int poll(struct pollfd *fds, nfds_t n, int ms) {
    struct timespec s = ts((int64_t)stretch_ms(ms) * 1000000);
    return (int)sys(SYS_ppoll, fds, n, ms < 0 ? NULL : &s, NULL, 8);
}

int ppoll(struct pollfd *fds, nfds_t n, const struct timespec *t, const sigset_t *m) {
    struct timespec s;
    if (t)
        s = ts(stretch(ns(t)));
    return (int)sys(SYS_ppoll, fds, n, t ? &s : NULL, m, 8);
}

int epoll_wait(int fd, struct epoll_event *ev, int n, int ms) {
    return (int)sys(SYS_epoll_pwait, fd, ev, n, stretch_ms(ms), NULL, 8);
}

int epoll_pwait(int fd, struct epoll_event *ev, int n, int ms, const sigset_t *m) {
    return (int)sys(SYS_epoll_pwait, fd, ev, n, stretch_ms(ms), m, 8);
}

int epoll_pwait2(int fd, struct epoll_event *ev, int n, const struct timespec *t, const sigset_t *m) {
    struct timespec s;
    if (t)
        s = ts(stretch(ns(t)));
    return (int)sys(SYS_epoll_pwait2, fd, ev, n, t ? &s : NULL, m, 8);
}

int select(int n, fd_set *r, fd_set *w, fd_set *e, struct timeval *tv) {
    struct timeval s = {0, 0};
    if (tv) {
        int64_t d = stretch(((int64_t)tv->tv_sec * 1000000 + tv->tv_usec) * 1000) / 1000;
        s.tv_sec = d / 1000000;
        s.tv_usec = d % 1000000;
    }
    struct timespec t = {s.tv_sec, s.tv_usec * 1000};
    return (int)sys(SYS_pselect6, n, r, w, e, tv ? &t : NULL, NULL);
}

// timerfds: their clock, for absolute times.
static clockid_t tfd_clock[4096];

int timerfd_create(clockid_t c, int flags) {
    long fd = sys(SYS_timerfd_create, c, flags);
    if (fd >= 0 && fd < 4096)
        tfd_clock[fd] = c;
    return (int)fd;
}

static clockid_t tfd(int fd) { return fd >= 0 && fd < 4096 ? tfd_clock[fd] : CLOCK_MONOTONIC; }

static void fake_spec(struct itimerspec *o) {
    int64_t r = rate();
    o->it_value = ts((int64_t)((__int128)ns(&o->it_value) * 1000 / r));
    o->it_interval = ts((int64_t)((__int128)ns(&o->it_interval) * 1000 / r));
}

int timerfd_settime(int fd, int flags, const struct itimerspec *n, struct itimerspec *o) {
    struct itimerspec s = *n;
    if (ns(&n->it_value) != 0)
        s.it_value = (flags & TFD_TIMER_ABSTIME) ? deadline(tfd(fd), &n->it_value) : ts(stretch(ns(&n->it_value)));
    s.it_interval = ts(stretch(ns(&n->it_interval)));
    long r = sys(SYS_timerfd_settime, fd, flags, &s, o);
    if (r == 0 && o)
        fake_spec(o);
    return (int)r;
}

int timerfd_gettime(int fd, struct itimerspec *o) {
    long r = sys(SYS_timerfd_gettime, fd, o);
    if (r == 0)
        fake_spec(o);
    return (int)r;
}

// The real waits (RTLD_NEXT), looked up when the library loads.
static int (*real_timedwait)(pthread_cond_t *, pthread_mutex_t *, const struct timespec *);
static int (*real_clockwait)(pthread_cond_t *, pthread_mutex_t *, clockid_t, const struct timespec *);
static int (*real_sem_timedwait)(sem_t *, const struct timespec *);
static int (*real_sem_clockwait)(sem_t *, clockid_t, const struct timespec *);

__attribute__((constructor)) static void waits(void) {
    real_timedwait = dlsym(RTLD_NEXT, "pthread_cond_timedwait");
    real_clockwait = dlsym(RTLD_NEXT, "pthread_cond_clockwait");
    real_sem_timedwait = dlsym(RTLD_NEXT, "sem_timedwait");
    real_sem_clockwait = dlsym(RTLD_NEXT, "sem_clockwait");
}

// Condition variables keep their clock in __wrefs (bit 1: monotonic).
int pthread_cond_timedwait(pthread_cond_t *c, pthread_mutex_t *m, const struct timespec *t) {
    struct timespec s = deadline((c->__data.__wrefs & 2) ? CLOCK_MONOTONIC : CLOCK_REALTIME, t);
    return real_timedwait(c, m, &s);
}

int pthread_cond_clockwait(pthread_cond_t *c, pthread_mutex_t *m, clockid_t k, const struct timespec *t) {
    struct timespec s = deadline(k, t);
    return real_clockwait(c, m, k, &s);
}

int sem_timedwait(sem_t *sem, const struct timespec *t) {
    struct timespec s = deadline(CLOCK_REALTIME, t);
    return real_sem_timedwait(sem, &s);
}

int sem_clockwait(sem_t *sem, clockid_t k, const struct timespec *t) {
    struct timespec s = deadline(k, t);
    return real_sem_clockwait(sem, k, &s);
}

// futex waits: FUTEX_WAIT's timeout is relative, the bitset and PI waits'
// absolute (CLOCK_REALTIME with FUTEX_CLOCK_REALTIME, else MONOTONIC).
long syscall(long n, ...) {
    __builtin_va_list ap;
    __builtin_va_start(ap, n);
    long a = __builtin_va_arg(ap, long), b = __builtin_va_arg(ap, long), c = __builtin_va_arg(ap, long);
    long d = __builtin_va_arg(ap, long), e = __builtin_va_arg(ap, long), f = __builtin_va_arg(ap, long);
    __builtin_va_end(ap);
    if (n == SYS_futex && d && rate() != 1000) {
        int op = (int)b & 0x7f;
        struct timespec t, *in = (struct timespec *)d;
        if (op == 0)
            t = ts(stretch(ns(in)));
        else if (op == 9 || op == 11)
            t = deadline(((int)b & 256) ? CLOCK_REALTIME : CLOCK_MONOTONIC, in);
        else
            return sys(n, a, b, c, d, e, f);
        return sys(n, a, b, c, (long)&t, e, f);
    }
    if (n == SYS_clock_gettime)
        return clock_gettime((clockid_t)a, (struct timespec *)b);
    return sys(n, a, b, c, d, e, f);
}
