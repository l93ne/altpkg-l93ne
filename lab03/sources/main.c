#include <stdio.h>
#include "project.h"

int main(int argc, char *argv[])
{
    if (argc < 2) {
        print_help(argv[0]);
        return 1;
    }
    printf("[begin]\n");
    for (int i = 1; i < argc; i++)
        print_line(argv[i]);
    printf("[%s: %d parameters]\n", end_mark, counter);
    return 0;
}
