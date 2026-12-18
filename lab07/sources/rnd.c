/* rnd - пять псевдослучайных чисел и параметр командной строки. */
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

int main(int argc, char *argv[])
{
    srand((unsigned)time(NULL) ^ (unsigned)clock());
    for (int i = 0; i < 5; i++)
        printf("%s %d: %d\n", argc > 1 ? argv[1] : "rnd", i, rand() % 1000);
    return 0;
}
