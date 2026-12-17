/* rsubst - однократная замена по расширенному регулярному выражению (как sed -E 's/RE/REPL/').
 *   rsubst [-c] REGEX REPLACEMENT STRING
 * В подстановке: \0..\9 и & - содержимое карманов (& и \0 - всё совпадение),
 * \\ - обратная косая черта, \& - символ &. Ссылка на несуществующий карман - ошибка.
 * -c: каждый карман выделяется своим цветом (управляющие последовательности ANSI).
 */
#include <regex.h>
#include <stdio.h>
#include <string.h>

#define NGROUPS 10

static const char *colors[] = { "\033[1;31m", "\033[1;32m", "\033[1;33m", "\033[1;34m", "\033[1;35m",
                                "\033[1;36m", "\033[1;91m", "\033[1;92m", "\033[1;93m", "\033[1;94m" };

static int color;

static void put_group(const char *s, const regmatch_t *m, int n)
{
    if (m[n].rm_so == -1)
        return;                 /* карман не участвовал в совпадении - пустая строка */
    if (color)
        printf("%s", colors[n]);
    printf("%.*s", (int)(m[n].rm_eo - m[n].rm_so), s + m[n].rm_so);
    if (color)
        printf("\033[0m");
}

int main(int argc, char *argv[])
{
    regex_t re;
    regmatch_t m[NGROUPS];
    int rc, a = 1;

    if (argc > 1 && strcmp(argv[1], "-c") == 0) {
        color = 1;
        a = 2;
    }
    if (argc - a != 3) {
        fprintf(stderr, "Usage: %s [-c] REGEX REPLACEMENT STRING\n", argv[0]);
        return 2;
    }
    const char *pat = argv[a], *repl = argv[a + 1], *s = argv[a + 2];

    rc = regcomp(&re, pat, REG_EXTENDED);
    if (rc != 0) {
        char msg[256];
        regerror(rc, &re, msg, sizeof msg);
        fprintf(stderr, "rsubst: %s\n", msg);
        return 2;
    }
    /* проверка ссылок до вывода: ссылка на несуществующий карман - ошибка */
    for (const char *p = repl; *p; p++) {
        if (*p == '\\' && p[1] >= '0' && p[1] <= '9') {
            size_t n = (size_t)(p[1] - '0');
            if (n > re.re_nsub) {
                fprintf(stderr, "rsubst: invalid reference \\%zu: expression has %zu group(s)\n", n, re.re_nsub);
                regfree(&re);
                return 3;
            }
            p++;
        } else if (*p == '\\' && p[1] != '\0') {
            p++;
        }
    }

    if (regexec(&re, s, NGROUPS, m, 0) != 0) {
        puts(s);                /* совпадения нет - строка без изменений */
        regfree(&re);
        return 0;
    }
    printf("%.*s", (int)m[0].rm_so, s);
    for (const char *p = repl; *p; p++) {
        if (*p == '\\' && p[1] >= '0' && p[1] <= '9') {
            put_group(s, m, p[1] - '0');
            p++;
        } else if (*p == '\\' && p[1] != '\0') {
            putchar(p[1]);      /* \\ -> \, \& -> &, \x -> x */
            p++;
        } else if (*p == '&') {
            put_group(s, m, 0);
        } else {
            putchar(*p);
        }
    }
    printf("%s\n", s + m[0].rm_eo);
    regfree(&re);
    return 0;
}
