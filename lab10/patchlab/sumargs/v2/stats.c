/* stats.c - число аргументов и среднее значение */
#include <stdio.h>
#include "stats.h"

void print_stats(int count, long sum)
{
    printf("count: %d\n", count);
    if (count > 0)
        printf("mean: %.2f\n", (double)sum / count);
}
