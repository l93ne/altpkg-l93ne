/* aprog - генератор арифметической прогрессии.
 *   aprog END              0, 1, ..., END
 *   aprog START END        START ... END с шагом 1
 *   aprog START END STEP   с заданным шагом (STEP != 0)
 */
#include <stdio.h>
#include <stdlib.h>
#include "gen.h"

static void usage(const char *name)
{
    fprintf(stderr, "Usage: %s [START] END [STEP]\n", name);
    fprintf(stderr, "Prints an arithmetic progression from START (default 0) to END.\n");
}

static int parse(const char *s, long *out)
{
    char *end;
    *out = strtol(s, &end, 10);
    return *s != '\0' && *end == '\0';
}

int main(int argc, char *argv[])
{
    long start = 0, end = 0, step = 1;
    int ok = 1;

    if (argc < 2 || argc > 4) {
        usage(argv[0]);
        return 1;
    }
    if (argc == 2) {
        ok = parse(argv[1], &end);
    } else {
        ok = parse(argv[1], &start) && parse(argv[2], &end);
        if (argc == 4)
            ok = ok && parse(argv[3], &step);
    }
    if (!ok || step == 0) {
        usage(argv[0]);
        return 1;
    }
    generate(start, end, step);
    return 0;
}
