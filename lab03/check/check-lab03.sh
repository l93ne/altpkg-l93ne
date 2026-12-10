#!/bin/bash
# Функциональная проверка лабораторной работы № 3 (задания 1-7).
# Запуск: lab03/check/check-lab03.sh  (из любого каталога клона репозитория)
# Проект собирается во временной копии каталога sources, рабочая копия не меняется.
# Проверки в изолированном окружении hasher пропускаются (SKIP), если оно недоступно.
# Переменные окружения: HSH - каталог hasher (по умолчанию ~/hasher).
set -u

cd "$(dirname "$0")/.." || exit 2
LAB=$PWD
HSH="${HSH:-$HOME/hasher}"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LC_ALL=C

PKG=params-l93ne
NVR="$PKG-1.0-alt1"
ARCH=$(uname -m)
RPMS="$HSH/repo/$ARCH/RPMS.hasher"
# shellcheck disable=SC1091,SC2154
PACKAGER=$(. env/hasher-config && echo "$packager")
B="$TMP/build"      # копия исходных текстов для сборки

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

have_hasher() { command -v hsh > /dev/null && id -Gn | grep -qw hashman && mkdir -p "$HSH" 2> /dev/null; }

hcheck() {
    if [ "$HAVE_HSH" = yes ]; then
        check "$@"
    else
        echo "SKIP  $1"
        skip=$((skip + 1))
    fi
}

fresh() { rm -rf "$B" && cp -r "$LAB/sources" "$B" && cd "$B" || return 1; }
M() { echo "steps/Makefile.$1"; }
# Команды hasher обращаются к сетевому репозиторию; при разовом сбое повторяем один раз
retry() { "$@" || { sleep 10 && "$@"; }; }
inb() { hsh-run "$HSH" -- /bin/sh -c "$1"; }

# --- Задание 1. Модули и этапы сборки ---
t1_help() {
    fresh && cc -Wall -o params main.c output.c counter.c || return 1
    ! ./params > out 2> err && [ ! -s out ] && grep -q 'version 1.0' err && grep -q 'Usage:' err
}
t1_lines() { [ "$(./params one two three | wc -l)" -eq 5 ] && ./params one two three | grep -qx '2: two'; }
t1_preproc() { cc -E main.c | grep -q 'void print_line(const char \*text);'; }
t1_objects() {
    cc -Wall -c main.c output.c counter.c &&
        [ "$(file main.o output.o counter.o | grep -c 'relocatable')" -eq 3 ]
}
t1_strace() {
    local f=$LAB/logs/t1-strace-execve.txt
    grep ' = 0$' "$f" | grep -q '/cc1"' && grep ' = 0$' "$f" | grep -q '/as"' &&
        grep ' = 0$' "$f" | grep -q '/collect2"' && grep ' = 0$' "$f" | grep -q '/ld"'
}
t1_multidef() {
    grep -q 'twice' "$LAB/logs/t1-multidef.txt" || return 1
    echo 'int twice(int x) { return 2 * x; }' >> project.h
    cc -c main.c output.c counter.c && ! cc -o bad main.o output.o counter.o 2> err &&
        grep -q 'multiple definition of .twice' err
    local rc=$?
    cp "$LAB/sources/project.h" project.h
    return $rc
}

# --- Задание 2. Таблицы символов ---
t2_counter() {
    fresh && cc -Wall -O2 -c main.c output.c counter.c || return 1
    nm counter.o | grep -q ' B counter$' && nm main.o | grep -q ' U counter$' && nm output.o | grep -q ' U counter$' &&
        [ "$(nm --defined-only main.o output.o counter.o | grep -c ' counter$')" -eq 1 ]
}
t2_comm() {
    nm --defined-only -g ./*.o | awk 'NF==3{print $3}' | sort -u > def
    nm --undefined-only -g ./*.o | awk 'NF==2{print $2}' | sort -u > undef
    nm -D --defined-only /lib64/libc.so.6 | awk '{print $3}' | sed 's/@.*//' | sort -u > libc
    comm -23 undef def > ext && [ -s ext ] && [ -z "$(comm -23 ext libc)" ]
}
t2_ldd() {
    cc -o params main.o output.o counter.o && ldd params > ldd.txt &&
        [ "$(wc -l < ldd.txt)" -ge 2 ] && grep -q 'libc.so.6 =>' ldd.txt && ! grep -q 'not found' ldd.txt
}
t2_logs() {
    local l
    for l in t2-nm-main t2-nm-output t2-nm-counter t2-external t2-ldd t2-readelf-output; do
        [ -s "$LAB/logs/$l.txt" ] || return 1
    done
}

# --- Задание 3. Правила make ---
t3_pattern() {
    fresh && make -f "$(M 1-explicit)" > a && rm -f ./*.o params && make -f "$(M 2-pattern)" > b && cmp a b
}
t3_builtin() {
    rm -f ./*.o params && make -f "$(M 3-builtin)" > c && grep -q -- '-c -o main.o main.c$' c &&
        grep -q '^cc -Wall -c main.c -o main.o$' a && ! cmp -s a c
}
t3_touch_one() { sleep 1 && touch output.c && make -f "$(M 3-builtin)" > d && [ "$(wc -l < d)" -eq 2 ] && grep -q 'output.c' d; }
t3_header() {
    sleep 1 && touch project.h && make -f "$(M 3-builtin)" | grep -q 'is up to date' &&
        [ "$(make -f "$(M 4-phony)" | grep -c -- '-c -o')" -eq 3 ]
}
t3_cflags() { make -f "$(M 4-phony)" -B CFLAGS='-O0 -g' main.o | grep -q -- '-O0 -g'; }
t3_phony() {
    touch clean && make -f "$(M 4-phony)" clean | grep -q 'rm -f' &&
        sed '/^.PHONY/d' "$(M 4-phony)" > nophony && make -f nophony clean | grep -q "'clean' is up to date"
}

# --- Задание 4. Статическая библиотека ---
t4_ar() {
    fresh && make libparams.a params > /dev/null &&
        [ "$(ar -t libparams.a | sort | paste -sd' ')" = "counter.o output.o" ]
}
t4_cmp() { make params-static > /dev/null && ./params one two three > a && ./params-static one two three > b && cmp a b; }
t4_full() {
    grep -q -- '-lc' "$LAB/logs/t4-static-fail.txt" || return 1
    rpm -q glibc-devel-static > /dev/null || return 1
    cc -static -o params-full main.o -L. -lparams || return 1
    local s1 s2 n1 n2
    s1=$(stat -c %s params-static); s2=$(stat -c %s params-full)
    n1=$(nm params-static | wc -l); n2=$(nm params-full | wc -l)
    [ "$s2" -gt $((s1 * 10)) ] && [ "$n2" -gt $((n1 * 10)) ] && ldd params-full 2>&1 | grep -q 'not a dynamic executable'
}

# --- Задание 5. Динамическая библиотека ---
t5_nopic() {
    fresh && cc -Wall -O2 -c output.c counter.c && ! cc -shared -o x.so output.o counter.o 2> err &&
        grep -q 'recompile with -fPIC' err && make libparams.so.1 > /dev/null
}
t5_dynsyms() {
    nm -D --defined-only libparams.so.1 > dyn &&
        grep -q ' T print_line$' dyn && grep -q ' T print_help$' dyn && grep -q ' B counter$' dyn && grep -q ' D end_mark$' dyn
}
t5_loader() {
    make params-shared params-static > /dev/null || return 1
    ! ./params-shared one 2> err && grep -q 'libparams.so.1: cannot open shared object file' err &&
        ldd params-shared | grep -q 'libparams.so.1 => not found'
}
t5_ldpath() {
    LD_LIBRARY_PATH=. ldd params-shared | grep -q 'libparams.so.1 => ./libparams.so.1' &&
        ! LD_LIBRARY_PATH=. ldd params-shared | grep -q 'not found' &&
        cmp <(LD_LIBRARY_PATH=. ./params-shared one two three) <(./params-static one two three)
}

# --- Задание 6. Цель тестирования ---
# имена файлов проекта простые, ls здесь безопасен
# shellcheck disable=SC2012
t6_test() { fresh && make > /dev/null && make test > /dev/null && [ "$(ls ./*.out | wc -l)" -eq 9 ]; }
t6_sabotage() {
    sed -i 's/%d: %s/%d) %s/' output.c && make params > /dev/null && ! make test > /dev/null &&
        cp "$LAB/sources/output.c" output.c && make distclean > /dev/null && make > /dev/null && make test > /dev/null
}
# shellcheck disable=SC2012
t6_distclean() {
    make distclean > /dev/null &&
        [ "$(ls | paste -sd' ')" = "$(ls "$LAB/sources" | paste -sd' ')" ]
}

# --- Задание 7. Пакет ---
t7_build() {
    fresh && mkdir -p "$TMP/art" && "$LAB/sources/mktarball.sh" "$TMP/art" > /dev/null &&
        rpmbuild -bs --define "_sourcedir $TMP/art" --define "_srcrpmdir $TMP/art" \
            --define "packager $PACKAGER" "$LAB/specs/$PKG.spec" > /dev/null &&
        retry hsh --packager="$PACKAGER" "$HSH" "$TMP/art/$NVR.src.rpm" > "$TMP/build.log" 2>&1 &&
        grep -q '^test: 9 outputs, all pairs match' "$TMP/build.log" && [ -f "$RPMS/$NVR.$ARCH.rpm" ]
}
t7_files() {
    [ "$(rpm -qpl "$RPMS/$NVR.$ARCH.rpm" | paste -sd' ')" = \
        "/usr/bin/params-shared /usr/bin/params-static $(rpm --eval %_libdir)/libparams.so.1" ]
}
t7_debuginfo() { [ -f "$RPMS/$PKG-debuginfo-1.0-alt1.$ARCH.rpm" ]; }
t7_reqprov() {
    rpm -qp --provides "$RPMS/$NVR.$ARCH.rpm" | grep -q '^libparams.so.1()(64bit)' || return 1
    mkdir -p x && (cd x && rpm2cpio "$RPMS/$NVR.$ARCH.rpm" | cpio -id 2> /dev/null) || return 1
    echo "$PWD/x/usr/bin/params-shared" | RPM_BUILD_ROOT=$PWD/x /usr/lib/rpm/lib.req | grep -q '^libparams.so.1()(64bit)' &&
        ! echo "$PWD/x/usr/bin/params-static" | RPM_BUILD_ROOT=$PWD/x /usr/lib/rpm/lib.req | grep -q 'libparams'
}
t7_install() {
    retry hsh --initroot-only --packager="$PACKAGER" "$HSH" > /dev/null 2>&1 &&
        cp "$RPMS/$NVR.$ARCH.rpm" "$HSH/chroot/.in/" &&
        hsh-run --rooter "$HSH" -- rpm -i "/.in/$NVR.$ARCH.rpm"
}
t7_run() {
    inb 'unset LD_LIBRARY_PATH; params-static one two three > /tmp/s; params-shared one two three > /tmp/d &&
        cmp /tmp/s /tmp/d && grep -qx "3: three" /tmp/d'
}
# $(...) раскрывается внутри окружения, а не на хосте
# shellcheck disable=SC2016
t7_ldd() {
    inb 'ldd /usr/bin/params-shared' | grep -q 'libparams.so.1 => .*/libparams.so.1' &&
        [ "$(inb 'rpm -qf --qf "%{NAME}" "$(readlink -f /usr/lib64/libparams.so.1)"')" = "$PKG" ]
}

if have_hasher; then HAVE_HSH=yes; else HAVE_HSH=no; fi
mkdir -p "$B"
echo "Каталог работы: $LAB; hasher: $HAVE_HSH"
echo "== Задание 1. Модули и этапы сборки"
check "1.1 без параметров: справка в stderr, код возврата не 0" t1_help
check "1.2 три параметра - пять строк вывода" t1_lines
check "1.3 вывод препроцессора содержит объявление из project.h" t1_preproc
check "1.4 раздельная компиляция: три перемещаемых объектных файла" t1_objects
check "1.5 в трассировке запуски cc1, as, collect2, ld" t1_strace
check "1.6 определение функции в заголовке: повторное определение при компоновке" t1_multidef
echo "== Задание 2. Таблицы символов"
check "2.1 counter определён ровно в одном модуле" t2_counter
check "2.2 внешние символы проекта - только из libc (comm)" t2_comm
check "2.3 ldd: не меньше двух записей, libc, нет not found" t2_ldd
check "2.4 журналы nm, readelf, ldd сохранены" t2_logs
echo "== Задание 3. Правила make"
check "3.1 шаблонное правило даёт те же команды, что явные" t3_pattern
check "3.2 встроенное правило: другой порядок аргументов, CFLAGS" t3_builtin
check "3.3 touch одного модуля - ровно две команды" t3_touch_one
check "3.4 заголовок: без зависимости up to date, с ней три компиляции" t3_header
check "3.5 CFLAGS из командной строки попадает в команды" t3_cflags
check "3.6 фиктивная цель clean выполняется при наличии файла clean" t3_phony
echo "== Задание 4. Статическая библиотека"
check "4.1 архив содержит оба объектных модуля" t4_ar
check "4.2 вывод варианта со статической библиотекой совпадает" t4_cmp
check "4.3 -static: размер и число символов многократно больше, ldd" t4_full
echo "== Задание 5. Динамическая библиотека"
check "5.1 без -fPIC - ошибка перемещения, с -fPIC библиотека собрана" t5_nopic
check "5.2 динамическая таблица: функции и переменные" t5_dynsyms
check "5.3 без каталога поиска - ошибка загрузчика, ldd not found" t5_loader
check "5.4 с LD_LIBRARY_PATH запуск успешен, вывод совпадает" t5_ldpath
echo "== Задание 6. Цель тестирования"
check "6.1 make test: код 0, девять файлов выводов" t6_test
check "6.2 пересборка одного варианта после правки - тест не проходит" t6_sabotage
check "6.3 make distclean оставляет только исходные тексты" t6_distclean
echo "== Задание 7. Пакет (hasher)"
hcheck "7.1 сборка пакета в hasher, make test в %check" t7_build
hcheck "7.2 файлы пакета: два исполняемых в %_bindir, библиотека в %_libdir" t7_files
hcheck "7.3 сформирован подпакет debuginfo" t7_debuginfo
hcheck "7.4 provides и вычисленная зависимость: libparams.so.1" t7_reqprov
hcheck "7.5 пакет устанавливается в окружение" t7_install
hcheck "7.6 оба файла запускаются по имени, вывод совпадает" t7_run
hcheck "7.7 ldd указывает на библиотеку из пакета" t7_ldd

echo "ИТОГО: пройдено $pass, не пройдено $fail, пропущено $skip"
[ "$fail" -eq 0 ]
