# Лабораторная работа № 5. Отладка

Стенд: ALT Workstation 11.1 (p11), x86_64, gcc 13, gdb 14.1, hasher.
Программы: `aprog` — генератор арифметической прогрессии (`aprog.c`, `gen.c`), `bug` — сумма квадратов
с преднамеренной ошибкой.

## Структура каталога

| Путь | Содержимое |
|---|---|
| `sources/aprog.c`, `gen.c`, `gen.h` | генератор прогрессии: `aprog END`, `aprog START END`, `aprog START END STEP` |
| `sources/bug.c` | программа с ошибкой; `-DFIXED` — исправленный вариант |
| `sources/Makefile` | цели `all`, `bug-fixed`, `trace.out`, `range.out`, `check`, `clean` |
| `sources/gdb/trace.gdb`, `range.gdb` | сценарии отладчика |
| `sources/.gdbinit` | начальная настройка gdb для каталога (команда `aprog-info`) |
| `sources/hsh-prep.sh` | подготовка окружения hasher для отладки |
| `specs/proc-snippet.spec` | строка spec-файла, требующая /proc при сборке |
| `check/` | сценарий проверки и эталоны `trace.expected`, `range.expected`, `bug.expected` |
| `logs/` | журналы и протоколы сеансов (имена начинаются с номера задания) |

## Структура файла ELF (`logs/t1-*.txt`)

| Объект | `file` | `readelf -h`, Type |
|---|---|---|
| `gen.o` | relocatable | REL (Relocatable file) — нет адресов загрузки, есть перемещения |
| `libgen.so` | shared object | DYN (Shared object file) — загружается по любому адресу |
| `aprog` | pie executable | DYN (Position-Independent Executable file) — gcc в ALT собирает PIE по умолчанию |

Заголовок `aprog`: ELF64, little endian, точка входа 0x1090 (функция `_start`, найдена в `objdump -d`),
13 заголовков программ и 39 заголовков разделов — столько же записей в таблицах `readelf -l` и `readelf -S`.
Build ID из `file` и из заметки NT_GNU_BUILD_ID (`readelf -n`) совпадает. В сборке с `-g` есть разделы
`.debug_aranges .debug_info .debug_abbrev .debug_line .debug_str .debug_line_str`.

## Три варианта сборки (`logs/t2-*`)

| Вариант | Размер | Исходный текст в gdb | Локальные переменные | Порядок шагов |
|---|---|---|---|---|
| `cc` | 18 832 | нет (`No symbol table`) | нет | — |
| `cc -O0 -g` | 21 976 | есть | доступны | совпадает с текстом |
| `cc -O2 -g` | 23 904 | есть | в начале функции `<optimized out>` | 11 → 10 → 11: цикл переставлен |

Без `-g` в файле нет разделов `.debug_*`. С `-O2` отладочная информация больше: появляются списки
расположения переменных и сведения о встраивании. Путь к исходным файлам хранится в DWARF
(`DW_AT_name` и `DW_AT_comp_dir`). Вариант собран с `-fdebug-prefix-map=$PWD=.`, поэтому каталог
компиляции записан как `.`. Перенесённый в `/tmp/nosrc` файл исходных строк не показывает
(`./gen.c: No such file`), а при запуске из каталога исходных текстов показывает.

## Поиск ошибки (`logs/t3-*`)

`cc -Wall -Wextra`: `'p' is used uninitialized`. Протокол сеанса — `logs/t3-gdb-session.txt`:

| Что | Значение |
|---|---|
| `&slot` в `remember()` | `0x7fffffffe138` |
| `slot` (адрес `sum`) | `0x7fffffffe168` |
| `&p` в `square()` | `0x7fffffffe138` — тот же адрес |
| `p` до присваивания | `0x7fffffffe168` — значение, оставшееся от `slot` |

`remember()` и `square()` вызываются из `sum_squares()` по очереди, их кадры занимают одно и то же
место в стеке. Неинициализированный указатель `p` лежит там же, где лежал `slot`, и запись `*p = x*x`
портит накопитель `sum`. Стек в точке останова: `square` ← `sum_squares` ← `main`. Вывод до
исправления — 25, после — 55 (`check/bug.expected`).

## devel-пакет и пакет отладочной информации

* devel-пакет (`glibc-devel`): заголовочные файлы и ссылки `.so` для компоновки — нужен для **сборки**.
* debuginfo-пакет (`glibc-core-debuginfo`): отделённые файлы DWARF `/usr/lib/debug/...*.debug` по
  Build ID и исходные тексты в `/usr/src/debug` — нужен только для **отладки** и анализа аварийных
  дампов уже собранной программы.

Отладочные пакеты ALT лежат в компоненте `debuginfo` репозитория (компонент дописан в строку
`p11/branch/x86_64 classic debuginfo`). Публичный сервер `debuginfod.altlinux.org` на Build ID пакетов
p11 отвечает 404 (`logs/t4-public-404.txt`). Поэтому работа сервера показана на локальном `debuginfod`,
который раздаёт пакет `libtinfo6-debuginfo`, не установленный в систему. gdb загружает
отладочную информацию в `~/.cache/debuginfod_client`. При пустом `DEBUGINFOD_URLS` загрузки нет.

## Сценарии отладчика

`trace.gdb` — условная точка `break gen.c:11 if value % 3 == 0`, при срабатывании `backtrace` и
`printf "@@ ..."`; `range.gdb` — только элементы 3–6. Значимые строки помечены `@@`, адресов в них
нет, вывод программы уходит в `/dev/null` (`run ... > /dev/null`), `set pagination off`,
запуск `gdb --batch -x`. `make check` сравнивает строки `@@` с эталонами. Файл `./.gdbinit`
загружается только из каталогов, разрешённых `auto-load safe-path`. Без разрешения команда
`aprog-info` не определена, с `add-auto-load-safe-path` — доступна. `~/.gdbinit` загружается всегда.

## Четыре условия монтирования /proc в hasher

1. `/etc/hasher-priv/fstab`: `proc /proc proc rw,nosuid,nodev,noexec,gid=proc 0 0`;
2. `/etc/hasher-priv/system`: `allowed_mountpoints=/dev/pts,/proc`;
3. `systemctl restart hasher-privd`;
4. `--mountpoints=/proc` при входе или `known_mountpoints=/proc,/dev/pts` в `~/.hasher/config`.

Без /proc gdb не может открыть `/proc/PID/mem` и не ставит точки останова. В сборке пакета точка
монтирования запрашивается директивой `BuildRequires: /proc` (`specs/proc-snippet.spec`).

## Удалённая отладка и ограничения ptrace

`hasher-useradd --number=2 user` добавил вторую пару `user_a2`/`user_b2` (`user.d/1000:2`). Каждая
пара — это отдельные служебные пользователи и отдельное окружение. Одна пара не может одновременно
обслуживать два окружения, а hasher-priv блокирует второй сеанс той же пары. Окружение 1 —
`gdbserver :2345`, окружение 2 — `gdb` с `target remote`. Оба запущены с `share_network=1`.
Исходные тексты нужны на стороне gdb: gdbserver только управляет процессом, а строки и символы
читает отладчик.

`kernel.yama.ptrace_scope`: 0 — подключение к любому процессу своего пользователя; 1 (по умолчанию) — только
к своим потомкам; 2 — только с CAP_SYS_PTRACE; 3 — ptrace запрещён до перезагрузки. При значении 1
`gdb -p` отвечает `ptrace: Operation not permitted`. При 0 подключение проходит. После возврата
значения 1 отказ повторяется (`logs/t7-ptrace.txt`).

## Выводы

Разобраны типы и структура ELF, влияние ключей `-g` и `-O` на отладку, поиск ошибки по адресам
переменных и стеку вызовов, распространение отладочной информации пакетами и сервером debuginfod.
Сценарии gdb дают воспроизводимый вывод для автоматической проверки. Отладка настроена внутри hasher
и между двумя окружениями. Сценарий `check/check-lab05.sh` проходит все проверки.
