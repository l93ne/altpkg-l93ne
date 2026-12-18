/* greet - интернационализированная программа: несколько строк и счётчик с формами множественного числа.
 * Домен переводов - GETTEXT_PACKAGE из config.h, каталог переводов - LOCALEDIR из configure (localedir).
 * Параметр сборки --enable-farewell добавляет строку прощания (макрос FAREWELL).
 */
#ifdef HAVE_CONFIG_H
#include <config.h>
#endif
#include <libintl.h>
#include <locale.h>
#include <stdio.h>
#include <stdlib.h>

#define _(s) gettext(s)

int main(int argc, char *argv[])
{
    setlocale(LC_ALL, "");
    bindtextdomain(GETTEXT_PACKAGE, LOCALEDIR);
    textdomain(GETTEXT_PACKAGE);

    /* TRANSLATORS: the first line of the program output */
    printf(_("Hello! This program prints a few lines of text.\n"));
    printf(_("The weather is really fine today.\n"));
    for (int i = 1; i < argc || (argc == 1 && i <= 3); i++) {
        int n = argc > 1 ? atoi(argv[i]) : i;
        /* TRANSLATORS: %d is the number of files */
        printf(ngettext("%d file found\n", "%d files found\n", n), n);
    }
    printf(_("Have a nice day!\n"));
#ifdef FAREWELL
    printf(_("See you later!\n"));
#endif
    printf(_("Goodbye.\n"));
    return 0;
}
