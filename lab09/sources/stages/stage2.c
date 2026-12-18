/* greet - интернационализированная версия: все выводимые строки проходят через gettext.
 * Домен и каталог переводов задаются при компиляции: -DDOMAIN=\"greet-l93ne\" -DLOCALEDIR=\"...\"
 */
#include <libintl.h>
#include <locale.h>
#include <stdio.h>
#include <stdlib.h>

#define _(s) gettext(s)

int main(int argc, char *argv[])
{
    setlocale(LC_ALL, "");
    bindtextdomain(DOMAIN, LOCALEDIR);
    textdomain(DOMAIN);

    /* TRANSLATORS: the first line of the program output */
    printf(_("Hello! This program prints a few lines of text.\n"));
    printf(_("The weather is fine today.\n"));
    printf(_("Counting files:\n"));
    for (int i = 1; i < argc || (argc == 1 && i <= 3); i++) {
        int n = argc > 1 ? atoi(argv[i]) : i;
        /* TRANSLATORS: %d is the number of files */
        printf(_("%d file(s) found\n"), n);
    }
    printf(_("Goodbye.\n"));
    return 0;
}
