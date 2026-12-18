/* keyshow - код и наименование нажатой клавиши в окне с рамкой.
 * Условно компилируемые параметры:
 *   MARGIN  - отступ окна от края экрана (по умолчанию 2);
 *   KEYPAD  - распознавать последовательности функциональных клавиш (keypad).
 * Без KEYPAD функциональная клавиша приходит как последовательность байтов, первый из
 * которых - ESC; ESC завершает программу. Выход также по клавише q.
 */
#ifdef HAVE_CONFIG_H
#include "config.h"
#endif
#include <error.h>
#include <ncurses.h>
#include <unistd.h>

#ifndef MARGIN
#define MARGIN 2
#endif
#ifndef PACKAGE_STRING
#define PACKAGE_STRING "keyshow (manual build)"
#endif
#ifndef PACKAGE_BUGREPORT
#define PACKAGE_BUGREPORT "-"
#endif

int main(void)
{
    if (!isatty(STDIN_FILENO))
        error(1, 0, "standard input is not a terminal");

    initscr();
    cbreak();
    noecho();
    WINDOW *w = newwin(LINES - 2 * MARGIN, COLS - 2 * MARGIN, MARGIN, MARGIN);
#ifdef KEYPAD
    keypad(w, TRUE);
    const char *mode = "keypad on";
#else
    const char *mode = "keypad off";
#endif
    int last = -1;
    for (;;) {
        werase(w);
        box(w, 0, 0);
        mvwprintw(w, 1, 2, "%s, margin %d, %s", PACKAGE_STRING, MARGIN, mode);
        mvwprintw(w, 2, 2, "bug reports: %s", PACKAGE_BUGREPORT);
        mvwprintw(w, 4, 2, "Press a key (q or ESC to quit)");
        if (last >= 0)
            mvwprintw(w, 6, 2, "last key: code %d, name %s", last, keyname(last));
        wrefresh(w);
        int c = wgetch(w);
        if (c == 'q' || c == 27)
            break;
        last = c;
    }
    delwin(w);
    endwin();
    return 0;
}
