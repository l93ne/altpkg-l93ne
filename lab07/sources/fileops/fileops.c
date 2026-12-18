/* fileops - последовательность однотипных операций с файлами и обработка сигналов.
 *   fileops LOG [N]
 * N раз (по умолчанию 5): создать файл opN.tmp, записать строку, прочитать её, закрыть, удалить.
 * Ход работы пишется в файл LOG (dprintf), без адресов и номеров процессов.
 * SIGUSR1 - информационный: в LOG пишется номер текущей операции.
 * SIGUSR2 - после MAX_USR2 (3) получений программа завершается с кодом 3.
 * Коды возврата: 0 успех, 1 неверный вызов, 2 ошибка операции с файлом, 3 остановлена SIGUSR2.
 */
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#define MAX_USR2 3

static int log_fd = -1;
static volatile sig_atomic_t current;
static volatile sig_atomic_t usr2_count;

static void on_usr1(int sig)
{
    (void)sig;
    dprintf(log_fd, "SIGUSR1: operation %d\n", (int)current);
}

static void on_usr2(int sig)
{
    (void)sig;
    usr2_count++;
    dprintf(log_fd, "SIGUSR2: %d of %d\n", (int)usr2_count, MAX_USR2);
    if (usr2_count >= MAX_USR2) {
        dprintf(log_fd, "stopped by SIGUSR2\n");
        _exit(3);
    }
}

static void install(int sig, void (*handler)(int), const char *name)
{
    struct sigaction sa;
    memset(&sa, 0, sizeof sa);
    sa.sa_handler = handler;
    sigemptyset(&sa.sa_mask);
    sa.sa_flags = SA_RESTART;
    if (sigaction(sig, &sa, NULL) != 0)     /* продолжаем без обработчика: так задумано для теста */
        dprintf(log_fd, "warning: sigaction %s: %s\n", name, strerror(errno));
}

static int op(int i)
{
    char name[32], text[64], back[64];
    int len = snprintf(text, sizeof text, "operation %d\n", i);

    snprintf(name, sizeof name, "op%d.tmp", i);
    current = i;
    int fd = open(name, O_RDWR | O_CREAT | O_TRUNC, 0600);
    if (fd < 0) {
        dprintf(log_fd, "op %d: open: %s\n", i, strerror(errno));
        return -1;
    }
    if (write(fd, text, (size_t)len) != len) {
        dprintf(log_fd, "op %d: write: %s\n", i, strerror(errno));
        close(fd);
        return -1;
    }
    if (lseek(fd, 0, SEEK_SET) != 0) {
        dprintf(log_fd, "op %d: lseek: %s\n", i, strerror(errno));
        close(fd);
        return -1;
    }
    ssize_t n = read(fd, back, sizeof back);
    if (n < 0) {
        dprintf(log_fd, "op %d: read: %s\n", i, strerror(errno));
        close(fd);
        return -1;
    }
    if (n != len || memcmp(text, back, (size_t)len) != 0) {
        dprintf(log_fd, "op %d: read: short or different data (%zd of %d bytes)\n", i, n, len);
        close(fd);
        return -1;
    }
    if (close(fd) != 0) {
        dprintf(log_fd, "op %d: close: %s\n", i, strerror(errno));
        return -1;
    }
    unlink(name);
    dprintf(log_fd, "op %d: ok\n", i);
    return 0;
}

int main(int argc, char *argv[])
{
    if (argc < 2 || argc > 3) {
        fprintf(stderr, "Usage: fileops LOG [N]\n");
        return 1;
    }
    int n = argc == 3 ? atoi(argv[2]) : 5;
    log_fd = open(argv[1], O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (log_fd < 0) {
        fprintf(stderr, "fileops: %s: %s\n", argv[1], strerror(errno));
        return 1;
    }
    install(SIGUSR1, on_usr1, "SIGUSR1");
    install(SIGUSR2, on_usr2, "SIGUSR2");
    dprintf(log_fd, "start: %d operations\n", n);
    for (int i = 1; i <= n; i++)
        if (op(i) != 0) {
            dprintf(log_fd, "failed at operation %d\n", i);
            return 2;
        }
    dprintf(log_fd, "done\n");
    return 0;
}
