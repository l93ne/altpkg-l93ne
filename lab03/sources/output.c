#include <stdio.h>
#include "project.h"

const char *end_mark = "end";

/* Параметр выводится отдельной строкой с порядковым номером */
void print_line(const char *text)
{
    counter++;
    printf("%d: %s\n", counter, text);
}

/* Справка: версия и порядок вызова, в поток диагностики */
void print_help(const char *name)
{
    fprintf(stderr, "%s version %s\n", PROGRAM, VERSION);
    fprintf(stderr, "Usage: %s ARG...\n", name);
    fprintf(stderr, "Prints every ARG on its own numbered line.\n");
}
