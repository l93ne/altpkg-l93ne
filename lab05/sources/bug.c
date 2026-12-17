/* bug - сумма квадратов 1..N с преднамеренной ошибкой.
 * remember() сохраняет адрес накопителя в локальной переменной slot;
 * square() пишет результат по неинициализированному указателю p.
 * Кадры обеих функций занимают одно и то же место в стеке, поэтому p
 * получает значение, оставшееся от slot, и запись портит накопитель sum.
 */
#include <stdio.h>
#include <stdlib.h>

static long *last;

static void remember(long *acc)
{
    long *slot = acc;           /* локальная переменная со значением */
    last = slot;
}

static long square(long x)
{
    long result = 0;
#ifdef FIXED
    long *p = &result;          /* исправление: указатель инициализирован */
#else
    long *p;                    /* ошибка: указатель не инициализирован */
#endif
    *p = x * x;
    return result;
}

static long sum_squares(long n)
{
    long sum = 0;
    for (long i = 1; i <= n; i++) {
        remember(&sum);
        sum += square(i);
    }
    return sum;
}

int main(int argc, char *argv[])
{
    long n = argc > 1 ? atol(argv[1]) : 5;
    printf("sum of squares 1..%ld = %ld\n", n, sum_squares(n));
    return 0;
}
