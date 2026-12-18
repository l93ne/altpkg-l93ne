/* sumargs - сумма целых чисел из командной строки */
#include <stdio.h>
#include <stdlib.h>
#include "stats.h"

int main(int argc, char *argv[])
{
    long sum = 0;

    for (int i = 1; i < argc; i++)
        sum += atol(argv[i]);
    printf("sum: %ld\n", sum);
    print_stats(argc - 1, sum);
    return 0;
}
