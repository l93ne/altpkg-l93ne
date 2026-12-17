#!/bin/bash
# Функциональная проверка лабораторной работы № 5 (задания 1-7).
# Запуск: lab05/check/check-lab05.sh  (из любого каталога клона репозитория)
# Проект собирается во временной копии каталога sources.
# Группы: обычные проверки; отладочные пакеты и debuginfod (SKIP без пакета/сети);
# hasher (SKIP без hasher или без разрешённого /proc); вторая пара пользователей hasher.
# Изменение kernel.yama.ptrace_scope требует прав root, поэтому для него проверяется протокол,
# а вживую - только отказ при текущем значении 1.
# Переменные окружения: HSH, HSH2 - каталоги окружений (~/hasher, ~/hasher2).
set -u

cd "$(dirname "$0")/.." || exit 2
LAB=$PWD
HSH="${HSH:-$HOME/hasher}"
HSH2="${HSH2:-$HOME/hasher2}"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LC_ALL=C
B="$TMP/src"
GDB="gdb -nx -q -batch"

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
have_proc() { have_hsh && grep -qs '^allowed_mountpoints=.*/proc' /etc/hasher-priv/system && grep -qs '^proc ' /etc/hasher-priv/fstab; }
have_pair2() { have_proc && id -Gn | grep -qw user_a2 && [ -d "$HSH2/chroot" ]; }
have_glibc_dbg() { rpm -q glibc-core-debuginfo > /dev/null 2>&1; }
have_dbgd() { command -v debuginfod > /dev/null && ls "$HOME"/debugrepo/libtinfo6-debuginfo-*.rpm > /dev/null 2>&1; }
retry() { "$@" || { sleep 10 && "$@"; }; }

# --- Задание 1. ELF ---
t1_types() {
    cc -O0 -g -o aprog aprog.c gen.c && cc -g -fPIC -c gen.c -o gen.o && cc -shared -o libgen.so gen.o || return 1
    file gen.o | grep -q relocatable && readelf -h gen.o | grep -q 'Type: *REL' &&
        file libgen.so | grep -q 'shared object' && readelf -h libgen.so | grep -q 'Type: *DYN (Shared object' &&
        file aprog | grep -q 'pie executable' && readelf -h aprog | grep -q 'Type: *DYN (Position-Independent'
}
t1_buildid() {
    local a b
    a=$(file aprog | grep -o 'BuildID\[sha1\]=[0-9a-f]*' | cut -d= -f2)
    b=$(readelf -n aprog | sed -n 's/.*Build ID: //p')
    [ -n "$a" ] && [ "$a" = "$b" ]
}
t1_counts() {
    local ph sh
    ph=$(readelf -h aprog | sed -n 's/.*Number of program headers: *//p')
    sh=$(readelf -h aprog | sed -n 's/.*Number of section headers: *//p')
    [ "$ph" -eq "$(readelf -lW aprog | sed -n '/^Program Headers/,/^$/p' | grep -c '^  [A-Z][A-Z_]*  ')" ] &&
        [ "$sh" -eq "$(readelf -SW aprog | grep -c '^  \[ *[0-9]')" ] && grep -q 'program headers' "$LAB/logs/t1-counts.txt"
}
t1_entry() {
    local e
    e=$(readelf -h aprog | sed -n 's/.*Entry point address: *0x//p')
    objdump -d aprog | grep -q "^ *$e:"
}
t1_debug() {
    readelf -SW aprog | grep -q '\.debug_info' && readelf -SW aprog | grep -q '\.debug_line' &&
        grep -q '\.debug_info' "$LAB/logs/t1-debug-sections.txt"
}

# --- Задание 2. Сборка для отладки ---
t2_list() {
    cc -o p aprog.c gen.c && cc -O0 -g -o g0 aprog.c gen.c && cc -O2 -g -o g2 aprog.c gen.c || return 1
    ! $GDB -ex 'list generate' ./p 2>&1 | grep -q 'value = start' &&
        $GDB -ex 'list generate' ./g0 | grep -q 'value = start' && $GDB -ex 'list generate' ./g2 | grep -q 'value = start'
}
t2_optimized() {
    $GDB -ex 'break generate' -ex 'run 0 3 1 > /dev/null' -ex 'info locals' ./g2 2>&1 | grep -q 'optimized out' &&
        grep -q 'optimized out' "$LAB/logs/t2-O2g-session.txt"
}
t2_nosrc() {
    cc -O0 -g -fdebug-prefix-map="$PWD=." -o rel aprog.c gen.c && mkdir -p ../nosrc && cp rel ../nosrc/ || return 1
    (cd ../nosrc && ! $GDB -ex 'list generate' ./rel 2>&1 | grep -q 'value = start') &&
        $GDB -ex 'list generate' ../nosrc/rel | grep -q 'value = start'
}
t2_sizes() { [ "$(stat -c %s p g0 g2 | sort -u | wc -l)" -eq 3 ]; }

# --- Задание 3. Поиск ошибки ---
t3_warning() {
    cc -Wall -Wextra -O0 -g -o bug bug.c 2> w && grep -q "is used uninitialized" w &&
        grep -q "used uninitialized" "$LAB/logs/t3-warnings.txt"
}
# $1 в шаблоне sed - номер значения gdb, а не переменная оболочки
# shellcheck disable=SC2016
t3_address() {
    local a b
    a=$($GDB -ex 'break remember' -ex run -ex 'print &slot' ./bug 2>&1 | sed -n 's/^\$1 = (long \*\*) //p')
    b=$($GDB -ex 'break square' -ex run -ex 'print &p' ./bug 2>&1 | sed -n 's/^\$1 = (long \*\*) //p')
    [ -n "$a" ] && [ "$a" = "$b" ]
}
t3_stack() {
    [ "$($GDB -ex 'break square' -ex run -ex bt ./bug 2>&1 | grep -c -E '^#[0-9]+ .*(square|sum_squares|main)')" -ge 3 ]
}
t3_fix() {
    ./bug > wrong && cc -O0 -g -DFIXED -o fixed bug.c && ./fixed > right &&
        ! diff -q wrong "$LAB/check/bug.expected" && diff right "$LAB/check/bug.expected"
}

# --- Задание 4. Отладочная информация ---
t4_strip() {
    cc -g -o dbg aprog.c gen.c && cp dbg stripped && strip stripped || return 1
    [ "$(stat -c %s stripped)" -lt "$(stat -c %s dbg)" ] && file dbg | grep -q 'not stripped' &&
        file stripped | grep -q ', stripped' &&
        $GDB -ex 'list generate' ./stripped 2>&1 | grep -q 'No symbol table' && ! $GDB -ex 'list generate' ./dbg 2>&1 | grep -q 'No symbol table'
}
t4_package() {
    apt-cache search -n '^glibc-core-debuginfo$' | grep -q . &&
        rpm -ql glibc-core-debuginfo | grep -q 'libc.so.6.*\.debug$' &&
        ! $GDB -ex 'break generate' -ex 'run 1 > /dev/null' -ex 'info sharedlibrary' ./dbg 2>&1 | grep -q '(\*).*libc.so.6'
}
t4_debuginfod() {
    local port=$((8100 + RANDOM % 500))
    debuginfod -R "$HOME/debugrepo" -p "$port" -d "$TMP/dbgd.sqlite" > /dev/null 2>&1 &
    local pid=$!
    local _i ok=1
    export DEBUGINFOD_URLS="http://127.0.0.1:$port/" DEBUGINFOD_CACHE_PATH="$TMP/cache"
    for _i in $(seq 30); do debuginfod-find debuginfo /lib64/libtinfo.so.6 > /dev/null 2>&1 && ok=0 && break; sleep 2; done
    rm -rf "$TMP/cache"
    [ $ok -eq 0 ] && $GDB -iex 'set debuginfod enabled on' -ex run --args tput -T xterm cols 2>&1 | grep -q 'Downloading.*libtinfo' &&
        [ -n "$(find "$TMP/cache" -name debuginfo -size +1k)" ]
    ok=$?
    rm -rf "$TMP/cache"
    DEBUGINFOD_URLS='' $GDB -iex 'set debuginfod enabled on' -ex run --args tput -T xterm cols 2>&1 | grep -q Downloading && ok=1
    kill "$pid"
    return $ok
}

# --- Задание 5. Сценарии gdb ---
t5_batch() { make -s aprog > /dev/null && timeout 60 gdb --batch --quiet -nx -x gdb/trace.gdb ./aprog < /dev/null > log 2>&1; }
t5_stable() {
    local n1 n2 n3
    make -s -B trace.out > /dev/null 2>&1; n1=$(wc -l < trace.out)
    make -s -B trace.out > /dev/null 2>&1; n2=$(wc -l < trace.out)
    make -s -B trace.out > /dev/null 2>&1; n3=$(wc -l < trace.out)
    [ "$n1" -gt 0 ] && [ "$n1" -eq "$n2" ] && [ "$n2" -eq "$n3" ] && ! grep -q '0x' trace.out
}
t5_check() { make -s check > /dev/null 2>&1; }
t5_broken() {
    mkdir -p ../check2 && cp "$LAB"/check/*.expected ../check2/ && sed -i 's/count=6/count=7/' ../check2/trace.expected &&
        ! make -s check CHECKDIR=../check2 > /dev/null 2>&1 && cp "$LAB/check/trace.expected" ../check2/ &&
        make -s check CHECKDIR=../check2 > /dev/null 2>&1
}
t5_autoload() {
    gdb -q -batch -ex 'aprog-info' ./aprog 2>&1 | grep -q 'Undefined command: "aprog-info"' &&
        gdb -q -batch -iex "add-auto-load-safe-path $PWD/.gdbinit" -ex 'aprog-info' ./aprog 2>&1 | grep -q 'arithmetic progression'
}

# --- Задание 6. Отладка в hasher ---
t6_noproc() {
    retry hsh --initroot-only "$HSH" > /dev/null 2>&1 && retry hsh-install "$HSH" gdb gdbserver > /dev/null 2>&1 || return 1
    grep -q '/proc is not accessible' "$LAB/logs/t6-noproc.txt" && cc -g -o "$HSH/chroot/.in/a" aprog.c gen.c &&
        hsh-run "$HSH" -- gdb -q -batch -ex 'break generate' -ex 'run 1' /.in/a 2>&1 | grep -q '/proc is not accessible'
}
t6_proc() {
    hsh-run --mountpoints=/proc "$HSH" -- sh -c 'grep -q "^proc /proc" /proc/mounts' &&
        hsh-run --mountpoints=/proc "$HSH" -- gdb -q -batch -ex 'break generate' -ex 'run 1 > /dev/null' -ex continue /.in/a 2>&1 |
        grep -q 'exited normally'
}
t6_prep() {
    local d=$TMP/hprep
    "$LAB/sources/hsh-prep.sh" -d "$d" -p strace -n | grep -q 'создаю' &&
        "$LAB/sources/hsh-prep.sh" -d "$d" -p strace -n | grep -q 'уже есть' &&
        "$LAB/sources/hsh-prep.sh" -d "$d" -p strace -c 'rpm -q gdb strace' > /dev/null
    local rc=$?
    hsh --cleanup-only "$d" > /dev/null 2>&1
    return $rc
}

# --- Задание 7. Удалённая отладка и ptrace ---
t7_groups() {
    [ "$(id -Gn | tr ' ' '\n' | grep -c -E '^user_[ab]2?$')" -ge 4 ] && [ -d "$HSH2/chroot/usr" ] && [ -d "$HSH2/aptbox" ]
}
t7_remote() {
    local port=$((2400 + RANDOM % 500)) _i
    retry hsh-install "$HSH" gdbserver > /dev/null 2>&1 && retry hsh-install --number=2 "$HSH2" gdb > /dev/null 2>&1 || return 1
    cc -O0 -g -o "$HSH/chroot/.in/r" aprog.c gen.c && cp aprog.c gen.c gen.h "$HSH/chroot/.in/r" "$HSH2/chroot/.in/" || return 1
    (share_network=1 timeout 90 hsh-run --mountpoints=/proc "$HSH" -- gdbserver ":$port" /.in/r 0 6 2 > srv.log 2>&1 &)
    # ждём, пока сервер начнёт слушать порт
    for _i in $(seq 30); do grep -q "Listening on port $port" srv.log && break; sleep 1; done
    share_network=1 timeout 60 hsh-run --number=2 --mountpoints=/proc "$HSH2" -- gdb -q -batch -ex 'directory /.in' \
        -ex "target remote 127.0.0.1:$port" -ex 'break generate' -ex continue -ex 'list 11,11' -ex continue /.in/r > cli.log 2>&1
    sleep 2
    grep -q "Listening on port $port" srv.log && grep -q 'Remote debugging from host' srv.log &&
        grep -q 'Breakpoint 1, generate' cli.log && grep -q 'printf' cli.log
}
t7_ptrace() {
    local f=$LAB/logs/t7-ptrace.txt
    [ "$(grep -c -i -E 'ptrace: (Operation not permitted|Операция не позволена)' "$f")" -eq 2 ] && grep -q 'detached' "$f" || return 1
    [ "$(cat /proc/sys/kernel/yama/ptrace_scope)" = 1 ] || return 0
    sleep 60 &
    local pid=$!
    sh -c "gdb -q -batch -p $pid" 2>&1 | grep -q 'ptrace: Operation not permitted'
    local rc=$?
    kill $pid
    return $rc
}

mkdir -p "$B" && cp -r "$LAB/sources/." "$B/" && cp -r "$LAB/check" "$TMP/check" || exit 2
echo "Каталог работы: $LAB"
echo "== Задание 1. Формат ELF"
check "1.1 типы REL, DYN (библиотека), DYN (PIE) по file и readelf" t1_types
check "1.2 Build ID из file и readelf -n совпадает" t1_buildid
check "1.3 число заголовков программ и разделов совпадает с таблицами" t1_counts
check "1.4 адрес точки входа есть в дизассемблере" t1_entry
check "1.5 в сборке с -g есть разделы .debug_*" t1_debug
echo "== Задание 2. Правила сборки для отладки"
check "2.1 list: без -g строк нет, с -g есть" t2_list
check "2.2 при -O2 локальные переменные <optimized out>" t2_optimized
check "2.3 без исходных текстов строк нет, в каталоге сборки есть" t2_nosrc
check "2.4 размеры трёх вариантов различаются" t2_sizes
echo "== Задание 3. Поиск ошибки"
check "3.1 предупреждение о неинициализированном указателе" t3_warning
check "3.2 адреса slot и p совпадают" t3_address
check "3.3 стек вызовов: три уровня" t3_stack
check "3.4 до исправления вывод неверный, после - как в эталоне" t3_fix
echo "== Задание 4. Отладочная информация"
check "4.1 strip: размер меньше, признак stripped, gdb без символов" t4_strip
when have_glibc_dbg "4.2 компонент debuginfo: пакет glibc-core-debuginfo и символы libc" t4_package
when have_dbgd "4.3 debuginfod: загрузка с сервера, кэш; без адреса загрузки нет" t4_debuginfod
echo "== Задание 5. Сценарии gdb"
check "5.1 неинтерактивный запуск по сценарию, код 0" t5_batch
check "5.2 три запуска - одинаковое число строк, нет адресов" t5_stable
check "5.3 выделенные строки совпадают с эталоном (make check)" t5_check
check "5.4 испорченный эталон - make check не проходит" t5_broken
check "5.5 .gdbinit каталога: команда только после разрешения" t5_autoload
echo "== Задание 6. Отладка в hasher"
when have_hsh "6.1 без /proc отладчик отказывает" t6_noproc
when have_proc "6.2 с /proc: точка монтирования есть, сеанс штатный" t6_proc
when have_hsh "6.3 сценарий подготовки: создаёт, не пересоздаёт, пакеты есть" t6_prep
echo "== Задание 7. Удалённая отладка и ptrace"
when have_pair2 "7.1 две пары служебных групп, второе окружение" t7_groups
when have_pair2 "7.2 gdbserver в окружении 1, gdb в окружении 2" t7_remote
check "7.3 ptrace_scope: отказ, подключение при 0, отказ после возврата" t7_ptrace

echo "ИТОГО: пройдено $pass, не пройдено $fail, пропущено $skip"
[ "$fail" -eq 0 ]
