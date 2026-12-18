# Лабораторная работа № 9. Интернационализация и локализация

Стенд: ALT Workstation 11.1 (p11), glibc 2.38 (gettext в libc), gettext-tools 0.21, autotools, hasher, gear.

**Gear-репозиторий пакета:** <https://github.com/l93ne/greet-l93ne> (ветка `master`, тег `1.0-alt1`).

## Структура каталога

| Путь | Содержимое |
|---|---|
| `sources/stages/stage{1,2,4,5}.c` | программа greet по шагам: без i18n, с gettext, после правки строк, с ngettext |
| `sources/i18n/` | рабочий каталог заданий 2–5: `greet.c`, `ru.po`, `Makefile` (цепочка), `.gitignore` |
| `sources/tools/` | `ru.dict` (словарь переводов) и `fill-po.py` (заполнение пустых msgstr по словарю) |
| `sources/greet-l93ne/` | проект с autotools: `src/`, `po/` (`POTFILES.in`, `Makevars`, `ru.po`), spec |
| `check/` | сценарий проверки и эталоны выводов |

## Категории локали (`logs/t1-locale.txt`)

| Категория | Назначение |
|---|---|
| `LC_CTYPE` | классы символов и кодировка |
| `LC_NUMERIC` | десятичный разделитель (`3.00` / `3,00`) |
| `LC_TIME` | формат даты и времени (`Friday 18 December` / `Пятница 18 декабря`) |
| `LC_COLLATE` | порядок сравнения строк (`A B a b` / `a A b B`) |
| `LC_MONETARY` | денежные суммы |
| **`LC_MESSAGES`** | **язык сообщений программ** |
| `LC_PAPER`, `LC_NAME`, `LC_ADDRESS`, `LC_TELEPHONE`, `LC_MEASUREMENT`, `LC_IDENTIFICATION` | размер бумаги, формат имён, адресов, телефонов, единицы измерения, сведения о локали |

`LC_ALL` перекрывает все категории, `LANG` задаёт значение по умолчанию. Доступно 501 локаль
(`locale -a`), среди них C, ru_RU.utf8 и de_DE.utf8 (для неё перевод не создаётся); их
предоставляет пакет `glibc-locales`.

Интернационализация — подготовка программы к переводу (обёртки `_()`, `setlocale`, `bindtextdomain`),
её делает разработчик при написании кода. Локализация — перевод и настройка под конкретный язык и
регион (файлы `.po`/`.mo`), её выполняют переводчики, когда программа уже готова.

## Поиск файла перевода

Домен — имя каталога сообщений программы (`greet-l93ne`). У одного приложения может быть несколько
доменов (своё и библиотеки), а несколько программ одного проекта могут делить один домен.
`strace -e trace=openat` при `LC_ALL=ru_RU.UTF-8` (`logs/t2-strace-1.txt`):

```
LOCALEDIR/ru_RU.UTF-8/LC_MESSAGES/greet-l93ne.mo
LOCALEDIR/ru_RU.utf8/LC_MESSAGES/greet-l93ne.mo
LOCALEDIR/ru_RU/LC_MESSAGES/greet-l93ne.mo
LOCALEDIR/ru.UTF-8/LC_MESSAGES/greet-l93ne.mo
LOCALEDIR/ru.utf8/LC_MESSAGES/greet-l93ne.mo
LOCALEDIR/ru/LC_MESSAGES/greet-l93ne.mo
```

Шаблон: `каталог_локалей/язык[_ТЕРРИТОРИЯ][.кодировка]/LC_MESSAGES/домен.mo`. Все обращения — ENOENT,
поэтому вывод не меняется. При `-DLOCALEDIR="/tmp/translations"` пути начинаются с `/tmp/translations`.

## Три состояния записей после msgmerge

| Изменение в коде | Запись в ru.po | Применяется |
|---|---|---|
| строка изменена (`really fine`) | старый перевод с пометкой `#, fuzzy` | нет — выводится исходная строка |
| строка добавлена (`Have a nice day!`) | пустой `msgstr ""` | нет |
| строка удалена (`Counting files:`) | закомментирована `#~ msgid …` | нет, но перевод сохранён на случай возврата |

После проверки перевода и снятия пометки `fuzzy` строка выводится переведённой.

## Формы множественного числа

```
Plural-Forms: nplurals=3; plural=(n%10==1 && n%100!=11 ? 0 :
              n%10>=2 && n%10<=4 && (n%100<10 || n%100>=20) ? 1 : 2);
```

| Форма | Когда | Пример |
|---|---|---|
| 0 | оканчивается на 1, но не на 11 | 1, 21, 101 — «Найден 1 файл» |
| 1 | оканчивается на 2–4, но не на 12–14 | 2, 22 — «Найдено 2 файла» |
| 2 | остальные | 5, 11, 12, 14, 25, 111 — «Найдено 5 файлов» |

В исходном (английском) языке форм две: 1 — `file found`, иначе `files found`.

## Цепочка переводов

`greet.c` → (`xgettext`) → `greet-l93ne.pot` → (`msgmerge -U`) → `ru.po` → (`msgfmt`) → `.mo`.
Исходные файлы: `greet.c`, `ru.po`, `Makefile`. Порождаемые: `greet-l93ne.pot`, `*.mo`, `locale/`,
`ru.po~`, `greet` — они перечислены в `.gitignore`. После `touch greet.c` make выполняет всю цепочку.

## Проект с autotools

`SUBDIRS = po src`, `AM_GNU_GETTEXT([external])`, `AM_GNU_GETTEXT_REQUIRE_VERSION([0.21])`,
`ALL_LINGUAS="ru"`; `po/POTFILES.in` — `src/greet.c`, `po/Makevars` — из `Makevars.template`. Домен
берётся из `config.h` (`GETTEXT_PACKAGE "greet-l93ne"`), каталог — из `localedir`
(`-DLOCALEDIR=\"/usr/local/share/locale\"`). `make` сам обновляет `ru.po` и собирает `ru.gmo`.
`--enable-farewell` определяет `FAREWELL` (строка «See you later!»).

## Пакет greet-l93ne

`.gear/rules`: `spec: greet-l93ne.spec` и `tar: . name=@name@-@version@`. Переводы ставятся в
`%_datadir/locale/<язык>/LC_MESSAGES/greet-l93ne.mo`, в `%files` они указаны шаблоном
`%_datadir/locale/*/LC_MESSAGES/%name.mo`. В журнале сборки видны `msgmerge --update`, `msgfmt -c` и
`installing ru.gmo as …/usr/share/locale/ru/LC_MESSAGES/greet-l93ne.mo`. `%def_disable farewell` +
`%{subst_enable farewell}`; `gear-hsh --rpmbuild-args='--enable farewell'` собирает второй вариант.
В окружении программа выводит перевод при ru_RU.UTF-8 и исходные строки при C и de_DE.UTF-8.
`rpm -qf` для файла перевода возвращает `greet-l93ne`.

## Выводы

Программа интернационализирована через gettext, создан и обновлён русский перевод с формами
множественного числа, цепочка переводов описана правилами make. Затем проект переведён на
штатную поддержку gettext в autotools и оформлен в пакет. Сценарий `check/check-lab09.sh` проходит
все проверки.
