/* rgrep - вывод строк стандартного ввода, соответствующих расширенному регулярному выражению.
 *   rgrep REGEX < file          как grep -E REGEX
 *   rgroups REGEX < file        дополнительно карманы: номер, начало, конец, текст
 * Сборка с -DGROUPS даёт rgroups, с -DNOFREE - вариант без освобождения буфера строки
 * (для измерения расхода памяти).
 */
#include <regex.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define NGROUPS 10

int main(int argc, char *argv[])
{
    regex_t re;
    regmatch_t m[NGROUPS];
    char *line = NULL;
    size_t cap = 0;
    ssize_t len;
    int rc;

    if (argc != 2) {
        fprintf(stderr, "Usage: %s REGEX < input\n", argv[0]);
        return 2;
    }
    rc = regcomp(&re, argv[1], REG_EXTENDED);
    if (rc != 0) {
        char msg[256];
        regerror(rc, &re, msg, sizeof msg);     /* текст ошибки - штатный */
        fprintf(stderr, "%s: %s: %s\n", argv[0], argv[1], msg);
        return 2;
    }

    while ((len = getline(&line, &cap, stdin)) != -1) {
        if (len > 0 && line[len - 1] == '\n')
            line[len - 1] = '\0';
        if (regexec(&re, line, NGROUPS, m, 0) == 0) {
            puts(line);
#ifdef GROUPS
            for (size_t i = 0; i <= re.re_nsub && i < NGROUPS; i++) {
                if (m[i].rm_so == -1)
                    printf("  \\%zu: -\n", i);
                else
                    printf("  \\%zu: %d-%d \"%.*s\"\n", i, (int)m[i].rm_so, (int)m[i].rm_eo,
                           (int)(m[i].rm_eo - m[i].rm_so), line + m[i].rm_so);
            }
#endif
        }
#ifdef NOFREE
        line = NULL;            /* ошибка: буфер не освобождается, getline выделяет новый */
        cap = 0;
#endif
    }
    free(line);
    regfree(&re);
    return 0;
}
