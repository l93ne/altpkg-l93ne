/* nounlink.so - LD_PRELOAD-объект: запрещает удаление файлов, в имени которых есть подстрока
 * из переменной NOUNLINK (по умолчанию "keep"). Остальные файлы удаляются настоящими функциями.
 * Перехватываются unlink() (её вызывает fmove) и unlinkat() (её вызывает rm из coreutils). */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <stdlib.h>
#include <string.h>

static int protected(const char *path)
{
    const char *pat = getenv("NOUNLINK");

    if (!pat || !*pat)
        pat = "keep";
    return strstr(path, pat) != NULL;
}

int unlink(const char *path)
{
    static int (*real_unlink)(const char *);

    if (protected(path)) {
        errno = EPERM;                  /* файл защищён: удаление отклоняется */
        return -1;
    }
    if (!real_unlink)
        real_unlink = (int (*)(const char *))dlsym(RTLD_NEXT, "unlink");
    return real_unlink(path);
}

int unlinkat(int dirfd, const char *path, int flags)
{
    static int (*real_unlinkat)(int, const char *, int);

    if (protected(path)) {
        errno = EPERM;
        return -1;
    }
    if (!real_unlinkat)
        real_unlinkat = (int (*)(int, const char *, int))dlsym(RTLD_NEXT, "unlinkat");
    return real_unlinkat(dirfd, path, flags);
}
