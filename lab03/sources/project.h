#ifndef PROJECT_H
#define PROJECT_H

#define VERSION "1.0"          /* версия программы */
#define PROGRAM "params"       /* имя программы для справки */

extern int counter;            /* число выведенных параметров (counter.c) */
extern const char *end_mark;   /* текст метки завершения (output.c) */

void print_line(const char *text);     /* вывести параметр с номером */
void print_help(const char *name);     /* вывести справку в stderr */

#endif
