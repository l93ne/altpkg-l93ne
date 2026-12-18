#!/bin/bash
# Функциональная проверка лабораторной работы № 7 (задания 1-7).
# Запуск: lab07/check/check-lab07.sh  (из любого каталога клона репозитория)
# Группы: обычные проверки (временная копия sources); hasher и сеть (gear-репозиторий пакета);
# изменение kernel.yama.ptrace_scope требует root - для него проверяется протокол и отказ вживую.
# Переменные окружения: HSH - каталог hasher (~/hasher), GEAR_URL - адрес gear-репозитория.
set -u

cd "$(dirname "$0")/.." || exit 2
LAB=$PWD
HSH="${HSH:-$HOME/hasher}"
GEAR_URL="${GEAR_URL:-https://github.com/l93ne/fileops-l93ne.git}"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LC_ALL=C
B="$TMP/src"
PKG=fileops-l93ne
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

# --- Задание 1. strace и фильтры ---
t1_stderr() {
    strace true > out 2> err; [ ! -s out ] && grep -q '^execve(' err && grep -q 'exited with 0' err &&
        [ ! -s "$LAB/logs/t1-only-stdout.txt" ] && [ -s "$LAB/logs/t1-stderr.txt" ]
}
t1_summary() {
    strace -c ls / > /dev/null 2> s && grep -q 'calls *errors *syscall' s && grep -q 'total' s &&
        grep -q 'calls *errors' "$LAB/logs/t1-summary.txt"
}
t1_filters() {
    local a b c d e
    a=$(strace ls / 2>&1 > /dev/null | wc -l)
    b=$(strace -e trace=%file ls / 2>&1 > /dev/null | wc -l)
    c=$(strace -e trace=openat ls / 2>&1 > /dev/null | wc -l)
    d=$(strace -e trace=openat -P /usr/lib/locale/locale-archive ls / 2>&1 > /dev/null | wc -l)
    e=$(strace -z -e trace=openat -P /usr/lib/locale/locale-archive ls / 2>&1 > /dev/null | wc -l)
    [ "$a" -gt "$b" ] && [ "$b" -gt "$c" ] && [ "$c" -gt "$d" ] && [ "$d" -ge "$e" ]
}
t1_paths() {
    strace -y -e trace=read,close ls / 2>&1 > /dev/null | grep -q 'close(3</usr/lib64/libc.so.6>)\|close(3</lib64/libc.so.6>)' &&
        ! strace -e trace=read,close ls / 2>&1 > /dev/null | grep -q '<'
}
t1_env() { env -i A=1 strace -v -e trace=execve /usr/bin/true 2>&1 | grep -q '\["A=1"\]'; }

# --- Задание 2. Потомки ---
t2_children() {
    strace -o nof sh -c 'ls / | wc -l; date +%Y > /dev/null' > /dev/null && strace -f -o f sh -c 'ls / | wc -l; date +%Y > /dev/null' > /dev/null &&
        [ "$(wc -l < f)" -ge $(($(wc -l < nof) * 2)) ]
}
t2_execve() {
    strace -f -e trace=execve -o e sh -c 'ls / | wc -l; date +%Y > /dev/null' > /dev/null &&
        [ "$(grep -c ' execve(.*= 0$' e)" -eq 4 ]
}
t2_pids() { [ "$(grep -c -E '^[0-9]+ ' f)" -eq "$(wc -l < f)" ]; }
t2_stack() {
    printf '#include <stdio.h>\nvoid f(void) { puts("hi"); fflush(stdout); }\nint main(void) { f(); return 0; }\n' > h.c &&
        cc -g -o hg h.c && cp hg hn && strip hn || return 1
    strace -k -e trace=write ./hg 2>&1 > /dev/null | grep -q '(f+' &&
        strace -k -e trace=write ./hn 2>&1 > /dev/null | grep -q 'No DWARF information found\|unexpected_backtracing_error\|hn() \[0x'
}
t2_sigchld() { grep -q 'SIGCHLD' f; }

# --- Задание 3. Уровни трассировки ---
t3_levels() {
    make -s rnd > /dev/null && ltrace ./rnd x 2>&1 > /dev/null | grep -q '^rand()' &&
        ! strace ./rnd x 2>&1 > /dev/null | grep -q '^rand(' && strace ./rnd x 2>&1 > /dev/null | grep -q '^write('
}
t3_static() {
    rpm -q glibc-devel-static > /dev/null || return 0
    make -s rnd-static > /dev/null && [ "$(ltrace ./rnd-static x 2>&1 > /dev/null | grep -c -E '^(rand|printf|srand)')" -eq 0 ]
}
t3_tracers() { grep -q 'function' "$LAB/logs/t3-tracers.txt" && grep -q 'nop' "$LAB/logs/t3-tracers.txt"; }
t3_ptrace() {
    [ "$(grep -c -i 'Operation not permitted\|Операция не позволена' "$LAB/logs/t3-ptrace.txt")" -ge 2 ] || return 1
    [ "$(cat /proc/sys/kernel/yama/ptrace_scope)" = 1 ] || return 0
    sleep 60 &
    local p=$!
    sh -c "strace -p $p" 2>&1 | grep -q 'Operation not permitted' && sh -c "gdb -q -batch -p $p" 2>&1 | grep -q 'Operation not permitted'
    local rc=$?
    kill $p
    return $rc
}

# --- Задание 4. LD_PRELOAD ---
t4_symbols() {
    make -s rnd fakerand.so > /dev/null && nm -D rnd | grep -q ' U rand' && nm -D fakerand.so | grep -q ' T rand'
}
t4_preload() {
    local _i
    for _i in 1 2 3; do LD_PRELOAD=$PWD/fakerand.so ./rnd run | paste -sd' '; done > pre
    for _i in 1 2 3; do ./rnd run | paste -sd' '; sleep 1; done > plain
    [ "$(sort -u pre | wc -l)" -eq 1 ] && diff <(sort -u pre) "$LAB/check/preload.expected" && [ "$(sort -u plain | wc -l)" -gt 1 ]
}
t4_order() {
    LD_PRELOAD=$PWD/fakerand.so ldd ./rnd > l && grep -n fakerand.so l | grep -q . &&
        [ "$(grep -n fakerand.so l | cut -d: -f1)" -lt "$(grep -n libc.so.6 l | cut -d: -f1)" ]
}

# --- Задания 5-6. fmove, внедрение ошибок, nounlink ---
t5_table() { make -s fmove nounlink.so > /dev/null && ./tests/fmove-tests.sh | diff - tests/fmove.expected; }
t5_rows() { [ "$(grep -c ' rc=' tests/fmove.expected)" -ge 6 ] && grep -q 'rc=0 src=no dst==src' tests/fmove.expected; }
t5_strerror() { ./fmove nosuch x 2>&1 | grep -qx "fmove: open nosuch: $(errno ENOENT | cut -d' ' -f3-)"; }
t6_read_shift() {
    printf 'abc\n' > a.txt
    strace -o tr -e inject=read:error=EIO:when=2 ./fmove a.txt b.txt 2> e; [ $? -eq 4 ] || return 1
    [ "$(grep -c '^read(' tr)" -eq 2 ] && grep -q 'read a.txt: Input/output error' e && [ -e a.txt ] && [ ! -e b.txt ]
}
t6_preload_unlink() {
    printf 'x\n' > keep-1.txt && printf 'y\n' > other.txt &&
        LD_PRELOAD=$PWD/nounlink.so rm -f keep-1.txt other.txt 2> /dev/null
    [ -e keep-1.txt ] && [ ! -e other.txt ]
}

# --- Задание 7. Пакет с %check ---
t7_check_local() { (cd fileops && make -s check) | grep -q 'fileops check: 4 tests passed'; }
t7_broken_local() {
    (cd fileops && sed -i 's/^op 1: ok$/op 1: OK/' tests/1.expected && ! make -s check > /dev/null 2>&1)
}
t7_gear_build() {
    git clone -q "$GEAR_URL" gear && grep -q '^BuildRequires: strace' gear/$PKG.spec &&
        (cd gear && retry gear-hsh --packager="$PACKAGER" "$HSH") > gear.log 2>&1 &&
        grep -q '^+ make check' gear.log && grep -q 'fileops check: 4 tests passed' gear.log && [ -f "$RPMS/$PKG-1.0-alt1.$(uname -m).rpm" ]
}
t7_gear_broken() {
    (cd gear && sed -i 's/^op 1: ok$/op 1: OK/' tests/1.expected && git -c user.name=check -c user.email=check@localhost commit -qam broken &&
        ! gear-hsh --packager="$PACKAGER" "$HSH" > ../broken.log 2>&1) &&
        grep -q 'error: Bad exit status' broken.log
}
t7_breq() {
    grep -q 'not found' "$LAB/logs/t7-no-breq.log" && grep -q 'Bad exit status' "$LAB/logs/t7-no-breq.log"
}

mkdir -p "$B" && cp -r "$LAB/sources/." "$B/" || exit 2
if have_hsh && have_net; then HN=true; else HN=false; fi
echo "Каталог работы: $LAB; hasher и сеть: $HN"
echo "== Задание 1. strace и фильтры"
check "1.1 протокол идёт в stderr, а не в stdout" t1_stderr
check "1.2 -c: число обращений и ошибок по каждому вызову" t1_summary
check "1.3 фильтры монотонно уменьшают протокол" t1_filters
check "1.4 -y: пути вместо номеров дескрипторов" t1_paths
check "1.5 -v: полное окружение при запуске" t1_env
echo "== Задание 2. Потомки"
check "2.1 с -f протокол больше не менее чем вдвое" t2_children
check "2.2 execve: четыре запущенные программы" t2_execve
check "2.3 при -f каждая строка начинается с PID" t2_pids
check "2.4 -k: имена функций только при отладочной информации" t2_stack
check "2.5 SIGCHLD в протоколе родителя" t2_sigchld
echo "== Задание 3. Уровни трассировки"
check "3.1 ltrace видит rand(), strace - только системные вызовы" t3_levels
check "3.2 статический файл: ltrace не видит библиотечных функций" t3_static
check "3.3 перечень трассировщиков ядра сохранён" t3_tracers
check "3.4 ptrace_scope: отказ strace и gdb" t3_ptrace
echo "== Задание 4. LD_PRELOAD"
check "4.1 rand: U в программе, T в fakerand.so" t4_symbols
check "4.2 с подменой вывод постоянный и = эталону, без неё - разный" t4_preload
check "4.3 fakerand.so загружается раньше libc" t4_order
echo "== Задания 5-6. fmove и внедрение ошибок"
check "5.1 таблица из 12 ситуаций совпадает с эталоном" t5_table
check "5.2 в таблице не менее шести ситуаций и успешный перенос" t5_rows
check "5.3 сообщение - системное описание ошибки" t5_strerror
check "6.1 ошибка во втором read: код 4, файлы в исходном состоянии" t6_read_shift
check "6.2 nounlink.so: файл с keep сохранён, другой удалён" t6_preload_unlink
echo "== Задание 7. Пакет с %check"
check "7.1 make check: 4 теста проходят" t7_check_local
check "7.2 испорченный эталон - make check не проходит" t7_broken_local
when $HN "7.3 сборка из gear: %check с make check" t7_gear_build
when $HN "7.4 испорченный эталон прерывает сборку пакета" t7_gear_broken
check "7.5 без BuildRequires: strace сборка падала (журнал)" t7_breq

echo "ИТОГО: пройдено $pass, не пройдено $fail, пропущено $skip"
[ "$fail" -eq 0 ]
