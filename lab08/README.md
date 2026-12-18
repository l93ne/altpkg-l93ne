# Лабораторная работа № 8. Адаптация к окружению при сборке

Стенд: ALT Workstation 11.1 (p11), autoconf 2.71, automake 1.16, gettext, hasher, gear.

**Gear-репозиторий пакета:** <https://github.com/l93ne/keyshow-l93ne> (ветка `master`, тег `1.0-alt1`).

## Структура каталога

| Путь | Содержимое |
|---|---|
| `sources/keyshow/` | `keyshow.c` (ncursesw), `configure.ac`, `Makefile.am`, `tests/notty.sh`, `.gitignore`, spec |
| `sources/keyshow/steps/` | профиль по шагам: `configure.ac.1` (после autoscan), `.2` (библиотеки), `.3` (config.h, параметры), `Makefile.am.1` (без тестов) |
| `sources/keyshow/*.final` | итоговые `configure.ac` и `Makefile.am` |
| `sources/hashsum/` | `hashsum.c` (librhash, readline), `configure.ac`, `Makefile.am`, тесты, `pkgconfig/librhash.pc` |
| `logs/` | протоколы по заданиям |

## Что не решает make

make выполняет правила, но не знает, где на конкретной машине лежат компилятор, заголовки и
библиотеки, какие функции есть в libc, как называется библиотека (`-lncursesw` или `-lncurses`), какие
необязательные возможности можно включить, куда устанавливать файлы (`--prefix`, `libdir`) и как
собрать архив для распространения. Эти задачи решает высокоуровневый инструмент — autotools: он
проверяет окружение и порождает `Makefile` и `config.h` под него.

## Последовательность инструментов

`autoscan` → `configure.scan` (по исходнику найдены `AC_PROG_CC`, `AC_CHECK_HEADERS([unistd.h])`,
`AC_FUNC_ERROR_AT_LINE`) → правка в `configure.ac` → `autoconf` → `configure` (4016 строк из
19 строк профиля). `autoreconf -fisv` вызывает: `aclocal` → `autoconf` → `autoheader` → `automake
--add-missing`, затем `./configure` → `config.status` → `Makefile`, `config.h` → `make`, `make check`.

## Обязательная и необязательная проверка

```
AC_CHECK_LIB([ncursesw], [initscr], [], [AC_MSG_ERROR([library ncursesw not found ...])])
AC_CHECK_LIB([nosuch_l93ne], [nosuch_function])
```

Различаются четвёртым аргументом («если не найдено»): `AC_MSG_ERROR` прерывает конфигурацию, а без
него печатается `... no`. Найденная библиотека добавляется в `LIBS` (`LIBS='-lncursesw '` в
`config.log`), откуда попадает в `Makefile` и в команду компоновки `gcc ... -o keyshow keyshow.o -lncursesw`.
Проверка — временная программа `char initscr (void); int main () { return initscr (); }`: если она
компонуется с `-lncursesw`, библиотека есть (`logs/t2-config-log.txt`, неуспешный вариант из hasher,
где нет `libncursesw-devel`).

## Параметры конфигурации и config.h

| Параметр configure | Макрос config.h | Значение |
|---|---|---|
| (по умолчанию) | `KEYPAD` | `/* #undef KEYPAD */` |
| `--enable-keypad` | `KEYPAD` | `#define KEYPAD 1` |
| (по умолчанию) | `MARGIN` | `#define MARGIN 2` |
| `--with-margin=5` / `=8` | `MARGIN` | `5` / `8` |
| — | `PACKAGE_STRING`, `PACKAGE_BUGREPORT` | из `AC_INIT` |

`config.h.in` (прототип, порождается `autoheader`) содержит только `#undef`; `config.status`
превращает его в `config.h` с фактическими значениями. После этого `-DKEYPAD -DMARGIN=…` компилятору
не нужны.

## Сборка в отдельном дереве

Исходные для пользователя — `configure`, `Makefile.in`, `config.h.in`: их порождает разработчик, а
пользователь только запускает `configure`. В каталоге `build` компиляция идёт с `-I. -I..`
(`config.h` в каталоге сборки, исходники — в `..`), каталог исходников не меняется (`diff` пуст).
Цель `gitclean` (`git clean -dfX`) удаляет всё, что попадает под `.gitignore`, включая файлы autoreconf,
которые `make distclean` оставляет.

## hashsum: зависимости

| Средство | Параметры |
|---|---|
| `pkg-config --cflags --libs readline` | `-D_DEFAULT_SOURCE -D_XOPEN_SOURCE=600 -lreadline` |
| `PKG_CONFIG_PATH=pkgconfig pkg-config --libs librhash` | `-lrhash` (в ALT у librhash нет .pc-файла — написан свой) |
| `LIBS` в Makefile | `-lreadline -lrhash` |

Без `librhash-devel` конфигурация прерывается, без `libreadline-devel` — проходит, программа
собирается с `getline`. `--without-readline` отключает readline даже при наличии (в `ldd` её нет).

## Пакет keyshow-l93ne: журнал сборки (`logs/t7-gear-hsh.log`)

* `%autoreconf` → `autoreconf -fisv`;
* `%configure` → `./configure --build=x86_64-alt-linux --host=… --prefix=/usr --bindir=/usr/bin … --enable-keypad`;
* `%make_build` → `make -j3`, `%makeinstall_std` → `make install DESTDIR=…buildroot`, `%check` → `make -j3 check`;
* проверки окружения: `checking for initscr in -lncursesw... yes`, сводка тестов `# FAIL:  0`.

`%def_enable keypad` + `%{subst_enable keypad}` связывают параметр сборки пакета с `--enable-keypad`;
`gear-hsh --rpmbuild-args='--disable keypad'` даёт `--disable-keypad` без правки spec-файла.
Установленные варианты различаются: с keypad F1 показывается как `KEY_F(1)`, без него программа
завершается по ESC.

## Альтернативные средства

CMake и Meson тоже проверяют окружение и порождают файлы сборки, но описываются на собственном
языке (CMakeLists.txt, meson.build) и сразу поддерживают сборку вне дерева. autotools порождают
переносимый сценарий оболочки, которому не нужно ничего, кроме sh и make на машине пользователя.

## Выводы

Проект keyshow переведён с ручной сборки на autotools: проверки библиотек и заголовков, параметры
сборки через config.h, тесты automake, сборка вне дерева и исключения git. Проект hashsum показывает
обязательную и необязательную зависимость. Пакет собран штатными макросами и в двух вариантах
переключателем. Сценарий `check/check-lab08.sh` проходит все проверки.
