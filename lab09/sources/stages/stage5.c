/* greet - строка со счётчиком выводится через ngettext (формы множественного числа). */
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
    printf(_("The weather is really fine today.\n"));
    for (int i = 1; i < argc || (argc == 1 && i <= 3); i++) {
        int n = argc > 1 ? atoi(argv[i]) : i;
        /* TRANSLATORS: %d is the number of files */
        printf(ngettext("%d file found\n", "%d files found\n", n), n);
    }
    printf(_("Have a nice day!\n"));
    printf(_("Goodbye.\n"));
    return 0;
}
