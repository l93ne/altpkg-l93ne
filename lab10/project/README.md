# Итоговый проект: пакет nyancat для ALT p11

Gear-репозиторий пакета: https://github.com/l93ne/nyancat-gear (тег `1.5.2-alt1`).
Здесь лежат копии того, что ушло в gear-репозиторий: `nyancat.spec`, три патча,
а также `nyancat-edit.py`, которым правки вносились в рабочем клоне.

## Выбор проекта

| Параметр | Значение |
|---|---|
| Проект | nyancat — анимация Nyan Cat в терминале (ANSI-цвета, режим VT220, режим telnet) |
| Автор, адрес | K. Lange, https://github.com/klange/nyancat |
| Версия | 1.5.2 (тег автора, архив `nyancat-1.5.2.tar.gz`, sha256 `88cdcaa9…2032`) |
| Язык и средство сборки | C99, два Makefile (корневой и `src/Makefile`), без configure |
| В репозитории ALT | нет: `apt-cache search -n nyancat` пусто (`logs/t6-apt-search.txt`) |

Почему этот проект: небольшой, но настоящий сторонний проект на C, который
нельзя собрать «как есть». Корневой `make install` пишет прямо в `/usr/bin` и
`/usr/share/man`, не знает про `DESTDIR` и сам сжимает man-страницу. `src/Makefile`
задаёт флаги предупреждений внутри `CFLAGS ?=`, и они пропадают, когда сборочная
система передаёт свои `CFLAGS`. Результат легко проверить автоматически:
первый кадр в режиме VT220 на экране 80×24 всегда одинаков.

## Лицензия

README.md (раздел «Licenses», строка 56) называет лицензию: University of Illinois/NCSA
Open Source License. Её полный текст стоит в заголовке `src/nyancat.c`
(«Developed by: K. Lange … deal with the Software without restriction»).
Это свободная лицензия, совместимая с включением в дистрибутив. В ALT она пишется
как `License: NCSA` (так же записывается в других пакетах Sisyphus).
Фрагмент текста лежит в `logs/t6-license.txt`.

## Зависимости

| Класс | Зависимость | Пакет ALT | Как установлено |
|---|---|---|---|
| Инструментальные | make | make | `rpm -q --whatprovides /usr/bin/make` |
| | компилятор C | gcc-common (gcc) | `rpm -q --whatprovides /usr/bin/gcc` |
| | install | coreutils | `rpm -q --whatprovides /usr/bin/install` |
| | gzip (только в авторском `install`) | gzip | после патча 0002 не нужен |
| Сборочные | заголовки и libc (stdio, signal, getopt_long, termios, ioctl) | glibc-devel | входит в базовый набор hasher (`rpm-build`), отдельный BuildRequires не нужен |
| Эксплуатационные | libc.so.6, ld-linux-x86-64.so.2 | glibc-core | rpm находит сам, `rpm -qp --requires` (`logs/t7-files.txt`, кадр 17) |
| | `script` (только для теста) | util-linux | ставится в chroot отдельно для функциональной проверки |

Сторонних библиотек нет, поэтому пробная сборка в чистом hasher проходит компиляцию
и падает только на установке (`logs/t6-trial.txt`):
`install: cannot create regular file '/usr/bin/nyancat': Permission denied`.

## Патчи

Порядок задан в spec (`Patch1..3`, `%autopatch -p2`). Патчи сняты `git format-patch`
с трёх отдельных коммитов. Исходники в gear лежат в каталоге `nyancat/`, поэтому
имена в патчах имеют вид `a/nyancat/src/Makefile`, и отбрасывать нужно два элемента пути.

| № | Файл | Класс | Что делает и почему |
|---|---|---|---|
| 1 | `0001-src-Makefile-keep-project-warnings-with-distribution.patch` | сборка | `CFLAGS ?= -g`, а `-Wall -Wextra -std=c99 -pedantic -Wwrite-strings` добавляются через `override CFLAGS +=`. Без этого `%optflags` из spec затирал бы флаги проекта, в том числе `-std=c99` |
| 2 | `0002-Makefile-install-into-DESTDIR-using-standard-directo.patch` | размещение | переменные `prefix/bindir/mandir`, установка через `install -D` в `$(DESTDIR)`, без ручного `gzip`: сжатие man-страниц делает rpm (в пакете `nyancat.1.xz`). Причина — отказ установки в `logs/t6-trial.txt` и строки 35–37 авторского `Makefile` |
| 3 | `0003-Add-v-version-option.patch` | функциональный | ключ `-v/--version` (печатает `nyancat 1.5.2`), описание в `usage()` и в `nyancat.1`. Нужен для `%check` и для проверки установленной программы |

## Обновление на новую версию автора

1. В gear-клоне заменить содержимое `nyancat/` новым архивом автора
   (`gear-update` или распаковать и `git add -A nyancat`), отдельным коммитом.
2. Поменять `Version:`, сбросить `Release: alt1`.
3. Проверить каждый патч: `patch -p2 --dry-run` в распакованном дереве.
   Патч, принятый автором, удалить из spec и из репозитория. Не применившийся —
   переделать в рабочем клоне (`git am` старого патча → правка → `git format-patch`).
4. Если `NYANCAT_VERSION` в патче 3 стоит по умолчанию, проверить, не появилась ли
   у автора своя опция версии. Обновить `check/nyancat-frame.expected`, если поменялся
   кадр (`check/nyancat-test.sh` с новой программой).
5. `gear-commit` с записью в `%changelog`, `gear-hsh -v`, `sisyphus_check`,
   установка в чистый hasher и `nyancat-test.sh`; затем тег `<версия>-alt1` и push.
