/* hashsum - хеш-суммы по командам: "АЛГОРИТМ ФАЙЛ" или "АЛГОРИТМ \"СТРОКА".
 * Алгоритмы: md5, sha1, sha256. Строчная первая буква (md5) - шестнадцатеричный вид,
 * заглавная (Md5, MD5) - base64. Ошибки печатаются в stderr, работа продолжается до конца ввода.
 * Чтение команд: библиотека readline (если собрано с HAVE_LIBREADLINE и ввод - терминал)
 * или getline.
 */
#ifdef HAVE_CONFIG_H
#include "config.h"
#endif
#include <ctype.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <unistd.h>
#include <rhash.h>
#ifdef HAVE_LIBREADLINE
#include <readline/readline.h>
#include <readline/history.h>
#endif

static const struct { const char *name; unsigned id; } algs[] = {
    { "md5", RHASH_MD5 }, { "sha1", RHASH_SHA1 }, { "sha256", RHASH_SHA256 },
};

static char *read_command(void)
{
#ifdef HAVE_LIBREADLINE
    if (isatty(STDIN_FILENO)) {
        char *s = readline("hashsum> ");
        if (s && *s)
            add_history(s);
        return s;
    }
#endif
    static char *line;
    static size_t cap;
    ssize_t n = getline(&line, &cap, stdin);
    if (n < 0)
        return NULL;
    if (n > 0 && line[n - 1] == '\n')
        line[n - 1] = '\0';
    return strdup(line);
}

static void process(char *cmd)
{
    char *save;
    char *alg = strtok_r(cmd, " \t", &save);
    if (!alg)
        return;
    char *arg = save + strspn(save, " \t");     /* остаток строки - аргумент целиком */
    unsigned id = 0;
    for (size_t i = 0; i < sizeof algs / sizeof algs[0]; i++)
        if (strcasecmp(alg, algs[i].name) == 0)
            id = algs[i].id;
    if (!id || !*arg) {
        fprintf(stderr, "hashsum: unknown command: %s\n", alg);
        return;
    }
    unsigned char digest[64];
    int rc;
    if (arg[0] == '"')
        rc = rhash_msg(id, arg + 1, strlen(arg + 1), digest);
    else
        rc = rhash_file(id, arg, digest);
    if (rc < 0) {
        fprintf(stderr, "hashsum: %s: %s\n", arg, strerror(errno));
        return;
    }
    char out[130];
    int flags = isupper((unsigned char)alg[0]) ? RHPR_BASE64 : RHPR_HEX;
    rhash_print_bytes(out, digest, rhash_get_digest_size(id), flags);
    printf("%s\n", out);
    fflush(stdout);
}

int main(void)
{
    char *cmd;
    rhash_library_init();
    while ((cmd = read_command()) != NULL) {
        process(cmd);
        free(cmd);
    }
    return 0;
}
