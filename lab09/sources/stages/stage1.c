/* greet - несколько строк текста и строка со счётчиком (без интернационализации). */
#include <stdio.h>
#include <stdlib.h>

int main(int argc, char *argv[])
{
    printf("Hello! This program prints a few lines of text.\n");
    printf("The weather is fine today.\n");
    printf("Counting files:\n");
    for (int i = 1; i < argc || (argc == 1 && i <= 3); i++) {
        int n = argc > 1 ? atoi(argv[i]) : i;
        printf("%d file(s) found\n", n);
    }
    printf("Goodbye.\n");
    return 0;
}
