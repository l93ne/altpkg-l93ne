#!/bin/bash
# Функциональная проверка лабораторной работы № 6 (задания 1-7).
# Запуск: lab06/check/check-lab06.sh  (из любого каталога клона репозитория)
# Все проверки, кроме группы hasher, выполняются на эталонных данных из репозитория
# (sources/data.txt, check/*) во временном каталоге и не зависят от состояния стенда.
# Переменные окружения: HSH - каталог hasher (~/hasher), GEAR_URL - адрес gear-репозитория пакета.
set -u

cd "$(dirname "$0")/.." || exit 2
LAB=$PWD
HSH="${HSH:-$HOME/hasher}"
GEAR_URL="${GEAR_URL:-https://github.com/l93ne/regex-l93ne.git}"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LC_ALL=C
B="$TMP/src"
CK="$LAB/check"
D="$B/data.txt"
PKG=regex-l93ne
NVR="$PKG-1.0-alt1"
RPMS="$HSH/repo/$(uname -m)/RPMS.hasher"
# shellcheck disable=SC1091,SC2154
PACKAGER=$(. env/hasher-config && echo "$packager")

pass=0
fail=0
skip=0

check() {
    local name=$1
    shift
    if (cd "$B" && "$@") > /dev/null 2>&1; then
        echo "PASS  $name"
        pass=$((pass + 1))
    else
        echo "FAIL  $name"
        fail=$((fail + 1))
    fi
}
skipped() { echo "SKIP  $1"; skip=$((skip + 1)); }
when() { local cond=$1; shift; if $cond; then check "$@"; else skipped "$1"; fi; }
have_hsh() { command -v hsh > /dev/null && id -Gn | grep -qw hashman && [ -d "$HSH" ]; }
have_net() { timeout 30 git ls-remote "$GEAR_URL" > /dev/null 2>&1; }
retry() { "$@" || { sleep 10 && "$@"; }; }
cnt() { grep -c -- "$1" "$D"; }

# --- Задание 1. Шаблоны оболочки ---
t1_glob() {
    mkdir -p g && (cd g && xargs touch < "$CK/glob.names") || return 1
    local key pat
    while IFS=$'\t' read -r key pat; do
        # shellcheck disable=SC2086
        (cd g && printf '%s\n' $pat) | diff - "$CK/glob/$key.expected" || return 1
    done < "$CK/glob/patterns"
}
t1_case() {
    local f
    f=report7.txt
    case $f in report[0-9].txt) ;; *) return 1 ;; esac
    f=reportx.md
    case $f in report?.txt) return 1 ;; *) ;; esac
}
# ls | grep и a* как регулярное выражение здесь и демонстрируются
# shellcheck disable=SC2010,SC2022
t1_glob_vs_regex() {
    [ "$(cd g && printf '%s\n' a*.txt | paste -sd' ')" = "a.txt ab.txt" ] &&
        [ "$(cd g && ls | grep -c 'a*.txt')" -gt 2 ]
}
# незакавыченный шаблон grep - намеренно
# shellcheck disable=SC2062
t1_quotes() {
    ls g > list.txt
    local q u
    q=$(grep 'report?.txt' list.txt; echo "rc=$?")
    u=$(cd g && grep report?.txt ../list.txt 2>&1; echo "rc=$?")
    [ "$q" != "$u" ] && grep -q 'report' "$LAB/logs/t1-quotes.txt"
}
t1_noglob() {
    local a b
    a=$(cd g && echo report?.txt)
    b=$(cd g && set -f && echo report?.txt)
    [ "$a" != "$b" ] && [ "$b" = "report?.txt" ]
}

# --- Задание 2. Регулярные выражения ---
t2_table() {
    # таблица из отчёта: выражение и число строк, разделённые табуляцией (check/regex.table)
    local e n
    while IFS=$'\t' read -r e n; do
        [ "$(cnt "$e")" -eq "$n" ] || return 1
    done < "$CK/regex.table"
}
t2_star_plus() { [ "$(cnt 'o*')" -eq "$(wc -l < "$D")" ] && [ "$(cnt 'oo*')" -lt "$(wc -l < "$D")" ]; }
t2_whole() { grep -x '[0-9][0-9]*' "$D" | diff - "$CK/whole.expected"; }
t2_leftmost() {
    [ "$(echo xabcd | grep -ob -E 'a|ab|abc')" = "1:abc" ] && [ "$(echo 'xyz abc abcd' | grep -ob 'abc[a-z]*' | head -n 1)" = "4:abc" ]
}

# --- Задание 3. Диалекты, локаль, экранирование ---
t3_bre_ere() {
    diff <(grep 'colou\?r' "$D") <(grep -E 'colou?r' "$D") && diff <(grep '\(abc\)\{2\}' "$D") <(grep -E '(abc){2}' "$D")
}
t3_cross() {
    [ "$(grep -c 'a{3,}' "$D")" -eq 0 ] && [ "$(grep -E -c 'a{3,}' "$D")" -gt 0 ] &&
        [ "$(grep -c 'colou?r' "$D")" -eq 0 ] && [ "$(grep -E -c 'colou?r' "$D")" -gt 0 ]
}
t3_locale() {
    [ "$(LC_ALL=C grep -c '^[[:alpha:] ]*$' "$D")" -ne "$(LC_ALL=ru_RU.UTF-8 grep -c '^[[:alpha:] ]*$' "$D")" ]
}
t3_echo() {
    command -v zsh > /dev/null || return 1
    local c n=0
    while IFS= read -r c; do
        [ "$(bash -c "$c")" != "$(zsh -c "$c")" ] && n=$((n + 1))
    done < "$CK/echo.cmds"
    [ "$n" -ge 1 ] && [ -s "$LAB/logs/t3-echo.txt" ]
}

# --- Задание 4. Карманы и замена ---
t4_backref() {
    [ "$(grep -c '\([a-z][a-z]*\) \1' "$D")" -eq 2 ] && grep -q '^hello hello world$' "$LAB/logs/t4-backref.txt"
}
t4_ref10() {
    [ "$(echo 'aa0' | grep -o '\(a\)\10')" = "$(echo 'aa0' | grep -o '\(a\)\1''0')" ]
}
t4_once_global() {
    echo 'hello hello world' | sed 's/l/L/' | diff - "$CK/once.expected" &&
        echo 'hello hello world' | sed 's/l/L/g' | diff - "$CK/global.expected"
}
t4_nested() { echo '2026-12-18' | sed -E 's/(([0-9]+)-([0-9]+))-([0-9]+)/\4.\3.\2 [\1]/' | diff - "$CK/nested.expected"; }
t4_y() { [ "$(echo hello | sed 'y/lo/LO/')" = "heLLO" ] && [ "$(echo hello | sed 's/lo/LO/')" = "helLO" ]; }

# --- Задание 5. Регулярные выражения в C ---
t5_build() { make -s all rgrep-nofree > /dev/null; }
t5_vs_grep() {
    local e n=0
    while IFS= read -r e; do
        diff <(./rgrep "$e" < "$D") <(grep -E -- "$e" "$D") > /dev/null || return 1
        n=$((n + 1))
    done < tests/grep.exprs
    [ "$n" -ge 5 ]
}
# строки карманов имеют вид '  \N: начало-конец "текст"'
# shellcheck disable=SC1003
t5_groups() {
    ./rgroups '([0-9]+)-([0-9]+)-([0-9]+)' < "$D" > out || return 1
    [ "$(grep -c '^  \\' out)" -eq 4 ] || return 1
    local s n a b t
    s=$(head -n 1 out)
    while read -r n a t; do
        b=${a#*-}; a=${a%-*}; t=${t#\"}; t=${t%\"}
        [ "${s:a:b-a}" = "$t" ] || return 1
    done < <(grep '^  \\' out)
}
t5_errors() {
    ./rgrep < /dev/null 2> e1; [ $? -eq 2 ] && [ -s e1 ] || return 1
    ./rgrep 'a(b' < "$D" 2> e2; [ $? -eq 2 ] && grep -q 'Unmatched ( or \\(' e2
}
t5_memory() {
    seq 1 400000 | sed 's/$/ line of the big input file/' > big.txt
    local m1 m2
    m1=$( { /usr/bin/time -f %M ./rgrep x < big.txt > /dev/null; } 2>&1)
    m2=$( { /usr/bin/time -f %M ./rgrep-nofree x < big.txt > /dev/null; } 2>&1)
    rm -f big.txt
    [ "$m2" -gt $((m1 * 5)) ] && grep -q 'max RSS' "$LAB/logs/t5-memory.txt"
}

# --- Задание 6. Программа замены ---
t6_vs_sed() { make -s check 2>&1 | grep -q 'rsubst = sed -E: 1[0-9] cases'; }
t6_badref() { ! ./rsubst '(a)' '\2' a 2> e && grep -q 'invalid reference' e; }
t6_badre() { ! ./rsubst 'a{2,1}' x a 2> e && grep -q 'Invalid content of \\{\\}' e; }
# число обратных косых черт, дошедших до программы, для шести способов записи (check/bslash.forms)
t6_backslash() {
    local f counts=""
    while IFS= read -r f; do
        eval "set -- $f"
        counts="$counts$(printf %s "$1" | od -An -tx1 | tr -s ' ' '\n' | grep -c 5c) "
    done < "$CK/bslash.forms"
    [ "$counts" = "2 1 1 4 2 2 " ] && [ "$(./rsubst '(\.)' '\\\1' 3.14)" = "$(echo 3.14 | sed -E 's/(\.)/\\\1/')" ] &&
        [ -s "$LAB/logs/t6-backslash.txt" ]
}

# --- Задание 7. Пакет (gear, hasher) ---
t7_build() {
    git clone -q "$GEAR_URL" gear && [ -f gear/.gear/rules ] && grep -q '^tar: ' gear/.gear/rules &&
        (cd gear && retry gear-hsh --packager="$PACKAGER" "$HSH") > gear.log 2>&1
}
t7_rpms() {
    [ -f "$RPMS/$NVR.$(uname -m).rpm" ] && [ -f "$RPMS/$PKG-debuginfo-1.0-alt1.$(uname -m).rpm" ] &&
        [ "$(rpm -qp --qf '%{VERSION}-%{RELEASE}' "$RPMS/$NVR.$(uname -m).rpm")" = \
          "$(rpm -qp --qf '%{VERSION}-%{RELEASE}' "$RPMS/$PKG-debuginfo-1.0-alt1.$(uname -m).rpm")" ]
}
t7_files() { [ "$(rpm -qpl "$RPMS/$NVR.$(uname -m).rpm" | paste -sd' ')" = "/usr/bin/rgrep /usr/bin/rgroups" ]; }
t7_install() {
    retry hsh --initroot-only --packager="$PACKAGER" "$HSH" > /dev/null 2>&1 &&
        cp "$RPMS/$NVR.$(uname -m).rpm" "$D" "$HSH/chroot/.in/" &&
        hsh-run --rooter "$HSH" -- rpm -i "/.in/$NVR.$(uname -m).rpm" &&
        hsh-run "$HSH" -- sh -c 'rgrep "^[0-9]+$" < /.in/data.txt' | diff - "$CK/rgrep-int.expected" &&
        hsh-run "$HSH" -- sh -c 'rgroups "(hello|the) \\1" < /.in/data.txt' | diff - "$CK/rgroups-repeat.expected"
}

mkdir -p "$B" && cp -r "$LAB/sources/." "$B/" || exit 2
if have_hsh && have_net; then HN=true; else HN=false; fi
echo "Каталог работы: $LAB; hasher и сеть: $HN"
echo "== Задание 1. Шаблоны оболочки"
check "1.1 выборки по пяти шаблонам совпадают с эталоном" t1_glob
check "1.2 case сопоставляет по тем же правилам" t1_case
check "1.3 текст a*.txt: шаблон и регулярное выражение дают разное" t1_glob_vs_regex
check "1.4 незакавыченный аргумент grep раскрыт оболочкой" t1_quotes
check "1.5 set -f отключает генерацию имён" t1_noglob
echo "== Задание 2. Регулярные выражения"
check "2.1 число совпадений по таблице отчёта" t2_table
check "2.2 o* совпадает со всеми строками, oo* - с частью" t2_star_plus
check "2.3 строка целиком: эталонное подмножество" t2_whole
check "2.4 самый левый, самый длинный вариант" t2_leftmost
echo "== Задание 3. Диалекты, локаль, экранирование"
check "3.1 BRE и ERE дают одинаковые строки" t3_bre_ere
check "3.2 повторители чужого диалекта - обычные символы" t3_cross
check "3.3 [[:alpha:]] зависит от локали" t3_locale
check "3.4 обратные косые черты: bash и zsh различаются" t3_echo
echo "== Задание 4. Карманы и замена"
check "4.1 обратная ссылка находит повторы" t4_backref
check "4.2 \\10 - это \\1 и цифра 0" t4_ref10
check "4.3 однократная и глобальная замена = эталоны" t4_once_global
check "4.4 вложенные карманы = эталон" t4_nested
check "4.5 y/// и s/// дают разный результат" t4_y
echo "== Задание 5. Регулярные выражения в C"
check "5.1 сборка rgrep, rgroups, rsubst, rgrep-nofree" t5_build
check "5.2 rgrep = grep -E на наборе выражений" t5_vs_grep
check "5.3 rgroups: позиции соответствуют подстрокам" t5_groups
check "5.4 без параметра и с неверным выражением - код 2 и сообщение" t5_errors
check "5.5 без освобождения памяти расход заметно выше" t5_memory
echo "== Задание 6. Программа замены"
check "6.1 rsubst = sed -E на 10+ случаях" t6_vs_sed
check "6.2 ссылка на несуществующий карман - ошибка" t6_badref
check "6.3 неверное выражение - сообщение regerror" t6_badre
check "6.4 число обратных косых черт при трёх записях" t6_backslash
echo "== Задание 7. Пакет (gear, hasher, сеть)"
when $HN "7.1 .gear/rules с tar, сборка из репозитория" t7_build
when $HN "7.2 пакет и debuginfo с одинаковыми версией и релизом" t7_rpms
when $HN "7.3 в пакете ровно rgrep и rgroups в /usr/bin" t7_files
when $HN "7.4 установка в пустое окружение, вывод = эталон" t7_install

echo "ИТОГО: пройдено $pass, не пройдено $fail, пропущено $skip"
[ "$fail" -eq 0 ]
