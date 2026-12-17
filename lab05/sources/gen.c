#include <stdio.h>
#include "gen.h"

/* Печать арифметической прогрессии от start до end с шагом step (включительно). */
int generate(long start, long end, long step)
{
    long value = start;
    int count = 0;

    while (step > 0 ? value <= end : value >= end) {
        printf("%ld\n", value);
        value += step;
        count++;
    }
    return count;
}
