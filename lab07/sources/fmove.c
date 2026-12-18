/* fmove SRC DST - перенос содержимого файла SRC в DST с удалением SRC.
 * Каждый системный вызов проверяется; сообщение об ошибке - системное (strerror).
 * Коды возврата:
 *   0 успех           1 неверный вызов            2 не открыт исходный файл
 *   3 не создан целевой файл     4 ошибка чтения   5 ошибка записи (в т.ч. неполная)
 *   6 ошибка закрытия целевого   7 не удалён исходный файл
 * Исходный файл удаляется только после успешного закрытия целевого; при ошибке переноса
 * целевой файл удаляется, а исходный сохраняется.
 */
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

static const char *src, *dst;

static int fail(int code, const char *what, const char *path, int err, int out_fd)
{
    fprintf(stderr, "fmove: %s %s: %s\n", what, path, strerror(err));
    if (out_fd >= 0) {
        close(out_fd);
        if (unlink(dst) != 0)           /* неполный перенос: целевой файл удаляется */
            fprintf(stderr, "fmove: unlink %s: %s\n", dst, strerror(errno));
    }
    return code;
}

int main(int argc, char *argv[])
{
    char buf[4096];
    ssize_t n;

    if (argc != 3) {
        fprintf(stderr, "Usage: fmove SRC DST\n");
        return 1;
    }
    src = argv[1];
    dst = argv[2];

    int in = open(src, O_RDONLY);
    if (in < 0)
        return fail(2, "open", src, errno, -1);
    int out = open(dst, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (out < 0) {
        int e = errno;
        close(in);
        return fail(3, "create", dst, e, -1);
    }
    while ((n = read(in, buf, sizeof buf)) != 0) {
        if (n < 0) {
            int e = errno;
            close(in);
            return fail(4, "read", src, e, out);
        }
        ssize_t w = write(out, buf, (size_t)n);
        if (w != n) {
            int e = w < 0 ? errno : EIO;    /* неполная запись - тоже ошибка */
            close(in);
            return fail(5, "write", dst, e, out);
        }
    }
    if (close(in) != 0)
        fprintf(stderr, "fmove: close %s: %s\n", src, strerror(errno));
    if (close(out) != 0) {
        int e = errno;
        fprintf(stderr, "fmove: close %s: %s\n", dst, strerror(e));
        unlink(dst);
        return 6;
    }
    if (unlink(src) != 0) {
        fprintf(stderr, "fmove: unlink %s: %s\n", src, strerror(errno));
        return 7;                           /* перенос выполнен, исходный файл остался */
    }
    return 0;
}
