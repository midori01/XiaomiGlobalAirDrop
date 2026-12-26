/*
 * fwsel: point firmware_class at the patched Wi-Fi firmware from a KernelSU preinit hook.
 *
 * Usage: fwsel STATE_DIR FIRMWARE_DIR KERNEL
 *
 * STATE_DIR/pending counts the boots that selected the firmware and were not confirmed;
 * service.sh removes it once the whole stack is up. After MAX_TRIES such boots in a row,
 * STATE_DIR/failed keeps the stock firmware until the module action or a reinstall
 * clears it. Every outcome exits 0 so the runner never aborts the module.
 */
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/utsname.h>
#include <unistd.h>

#define FW_PATH_PARAM "/sys/module/firmware_class/parameters/path"
#define MAX_TRIES 2

static int write_file(const char *path, int flags, const char *data)
{
    int fd = open(path, flags | O_WRONLY | O_CLOEXEC, 0600);
    if (fd < 0)
        return -1;
    size_t len = strlen(data);
    int ok = write(fd, data, len) == (ssize_t)len;
    if ((flags & O_CREAT) && fsync(fd))
        ok = 0;
    if (close(fd))
        ok = 0;
    return ok ? 0 : -1;
}

static int sync_dir(const char *path)
{
    int fd = open(path, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (fd < 0)
        return -1;
    int rc = fsync(fd);
    close(fd);
    return rc;
}

/* Replace DIR/NAME durably, or leave the old one. */
static int put_state(const char *dir, const char *name, const char *data)
{
    char path[256], tmp[256];

    snprintf(path, sizeof(path), "%s/%s", dir, name);
    snprintf(tmp, sizeof(tmp), "%s/%s.new", dir, name);
    if (write_file(tmp, O_CREAT | O_TRUNC, data) || rename(tmp, path)) {
        unlink(tmp);
        return -1;
    }
    return sync_dir(dir);
}

/* The count, 0 without a marker, or -1 if it cannot be read. */
static int read_tries(const char *path)
{
    char c = '0';
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0)
        return errno == ENOENT ? 0 : -1;
    ssize_t n = read(fd, &c, 1);
    close(fd);
    return n == 1 && c >= '0' && c <= '9' ? c - '0' : MAX_TRIES;
}

/* The modules load on this kernel only, which a system update may have replaced. */
static int kernel_is(const char *version)
{
    struct utsname u;
    size_t len = strlen(version);

    return !uname(&u) && !strncmp(u.release, version, len) &&
           (u.release[len] < '0' || u.release[len] > '9');
}

int main(int argc, char **argv)
{
    char pending[256], failed[256], count[] = "0\n";

    if (argc != 4 || strlen(argv[1]) > 200) {
        puts("usage: fwsel STATE_DIR FIRMWARE_DIR KERNEL");
        return 0;
    }
    if (!kernel_is(argv[3])) {
        puts("another kernel is running; using stock firmware");
        return 0;
    }
    snprintf(pending, sizeof(pending), "%s/pending", argv[1]);
    snprintf(failed, sizeof(failed), "%s/failed", argv[1]);
    if (!mkdir(argv[1], 0700)) {
        char parent[256];

        snprintf(parent, sizeof(parent), "%s/..", argv[1]);
        if (sync_dir(parent)) {
            rmdir(argv[1]);
            puts("cannot create the state directory; using stock firmware");
            return 0;
        }
    }

    if (!access(failed, F_OK)) {
        puts("disabled after failed boots; using stock firmware");
        return 0;
    }
    int tries = read_tries(pending);
    if (tries < 0) {
        puts("cannot read the pending marker; using stock firmware");
        return 0;
    }
    if (tries >= MAX_TRIES) {
        put_state(argv[1], "failed", "patched boots were not confirmed\n");
        puts("too many unconfirmed boots; using stock firmware");
        return 0;
    }
    /* The marker must be durable before the firmware can be requested. */
    count[0] += tries + 1;
    if (put_state(argv[1], "pending", count)) {
        puts("cannot write the pending marker; using stock firmware");
        return 0;
    }
    if (write_file(FW_PATH_PARAM, 0, argv[2])) {
        count[0]--;
        put_state(argv[1], "pending", count);
        puts("cannot set firmware_class.path; using stock firmware");
        return 0;
    }
    printf("patched firmware selected (try %d)\n", tries + 1);
    return 0;
}
