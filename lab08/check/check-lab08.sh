#!/bin/bash
# Функциональная проверка лабораторной работы № 8 (задания 1-7).
# Запуск: lab08/check/check-lab08.sh  (из любого каталога клона репозитория)
# Проекты собираются во временных копиях; поведение keyshow проверяется в псевдотерминале
# (script) с программной подачей клавиши F1. Группы hasher и hasher+сеть пропускаются (SKIP)
# при отсутствии ресурса.
# Переменные окружения: HSH - каталог hasher (~/hasher), GEAR_URL - адрес gear-репозитория.
set -u

cd "$(dirname "$0")/.." || exit 2
LAB=$PWD
HSH="${HSH:-$HOME/hasher}"
GEAR_URL="${GEAR_URL:-https://github.com/l93ne/keyshow-l93ne.git}"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LC_ALL=C TERM=xterm-256color
K="$TMP/keyshow"
H="$TMP/hashsum"
RPMS="$HSH/repo/$(uname -m)/RPMS.hasher"
# shellcheck disable=SC1091,SC2154
PACKAGER=$(. env/hasher-config && echo "$packager")

pass=0
fail=0
skip=0

check() {
    local name=$1
    shift
    if (cd "$TMP" && "$@") > /dev/null 2>&1; then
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
# сеанс keyshow в псевдотерминале: F1, затем q; вывод - признаки режима и имени клавиши
session() { (sleep 1; printf '\033OP'; sleep 1; printf q) | script -qec "$1" "$2" > /dev/null; grep -a -o -E 'margin [0-9], keypad (on|off)|KEY_F\(1\)' "$2" | sort -u; }
fresh_k() { rm -rf "$K" && cp -r "$LAB/sources/keyshow" "$K" && cd "$K" || return 1; }
gen() { cp "$1" configure.ac && autoreconf -fis > /dev/null 2>&1; }

# --- Задание 1 ---
t1_manual() {
    fresh_k && cc -DKEYPAD -o kp keyshow.c -lncursesw && cc -o nokp keyshow.c -lncursesw || return 1
    session ./kp s1 | grep -q 'KEY_F(1)' && ! session ./nokp s2 | grep -q 'KEY_F(1)' && session ./nokp s2 | grep -q 'keypad off'
}
t1_notty() { cd "$K" && ! ./kp < /dev/null 2> e && grep -q 'standard input is not a terminal' e; }
t1_autoscan() {
    cd "$K" && autoscan 2> /dev/null && grep -q '^AC_PROG_CC' configure.scan && grep -q 'AC_CHECK_HEADERS(\[unistd.h\])' configure.scan &&
        grep -q 'include <unistd.h>' keyshow.c
}
t1_configure() {
    cd "$K" && cp steps/configure.ac.1 configure.ac && autoconf && ./configure > out &&
        [ "$(wc -l < configure)" -ge $(($(wc -l < configure.ac) * 100)) ] && grep -q '^checking for unistd.h' out
}

# --- Задание 2 ---
t2_libs() {
    cd "$K" && cp steps/configure.ac.2 configure.ac && autoconf && ./configure > out &&
        grep -q 'checking for initscr in -lncursesw... yes' out && grep -q 'checking for nosuch_function in -lnosuch_l93ne... no' out &&
        grep -q "^LIBS='-lncursesw" config.log
}
t2_conftest() { grep -q '| char initscr' "$LAB/logs/t2-config-log.txt" && grep -q 'cannot find -lncursesw' "$LAB/logs/t2-config-log.txt"; }
t2_hsh_nolib() {
    retry hsh --initroot-only --packager="$PACKAGER" "$HSH" > /dev/null 2>&1 || return 1
    rm -rf "$HSH/chroot/.in/ks" && cp -r "$K" "$HSH/chroot/.in/ks" &&
        ! hsh-run "$HSH" -- sh -c 'rm -rf ~/ks && cp -r /.in/ks ~/ks && cd ~/ks && ./configure' > out 2>&1 &&
        grep -q 'library ncursesw not found' out
}

# --- Задание 3 ---
t3_help() {
    cd "$K" && cp steps/configure.ac.3 configure.ac && autoheader && autoconf && ./configure --help > h &&
        grep -q 'enable-keypad *recognize function key sequences' h && grep -q 'with-margin=N *window margin' h
}
t3_defines() {
    cd "$K" && ./configure > /dev/null && cp config.h d.h && ./configure --enable-keypad --with-margin=5 > /dev/null && cp config.h k5.h &&
        ./configure --with-margin=8 > /dev/null && cp config.h m8.h || return 1
    grep -q '#undef KEYPAD' d.h && grep -q '#define KEYPAD 1' k5.h && grep -q '#define MARGIN 5' k5.h && grep -q '#define MARGIN 8' m8.h
}
t3_sessions() {
    cd "$K" && ./configure --enable-keypad --with-margin=5 > /dev/null && cc -DHAVE_CONFIG_H -I. -o a keyshow.c -lncursesw &&
        ./configure --with-margin=8 > /dev/null && cc -DHAVE_CONFIG_H -I. -o b keyshow.c -lncursesw || return 1
    [ "$(session ./a sa | paste -sd' ')" = "KEY_F(1) margin 5, keypad on" ] && [ "$(session ./b sb | paste -sd' ')" = "margin 8, keypad off" ]
}

# --- Задание 4 ---
t4_order() {
    fresh_k && cp configure.ac.final configure.ac && cp steps/Makefile.am.1 Makefile.am && autoreconf -fisv > log 2>&1 || return 1
    [ "$(grep 'running:' log | grep -o -E 'aclocal|autoconf|autoheader|automake' | paste -sd' ')" = "aclocal autoconf autoheader automake" ]
}
t4_notests() { cd "$K" && ./configure > /dev/null && make -s > /dev/null && make check > c 2>&1 && [ ! -f test-suite.log ]; }
t4_tests() {
    cd "$K" && cp Makefile.am.final Makefile.am && autoreconf -fis > /dev/null 2>&1 && ./configure > /dev/null && make -s check > c 2>&1 &&
        grep -q '^# TOTAL: 1' c && grep -q '^# PASS:  1' c && grep -q '^# FAIL:  0' c && make -s clean && make 2>&1 | grep -q -- '-o keyshow .*-lncursesw'
}
t4_sensitive() {
    cd "$K" && sed -i 's/standard input is not a terminal/stdin is not a tty/' tests/notty.sh && ! make -s check > /dev/null 2>&1 &&
        cp "$LAB/sources/keyshow/tests/notty.sh" tests/notty.sh && make -s check > /dev/null 2>&1
}

# --- Задание 5 ---
# имена файлов проекта простые
# shellcheck disable=SC2010
t5_vpath() {
    cd "$K" && make -s distclean > /dev/null 2>&1; ls -A > ../before && mkdir build && cd build && ../configure > /dev/null &&
        make 2> /dev/null | grep -q -- '-I\.\.' && make -s check > /dev/null 2>&1 && cd .. && ls -A | grep -v '^build$' | diff - ../before
}
t5_rebuild() { cd "$K" && rm -rf build && mkdir build2 && cd build2 && ../configure > /dev/null && make -s > /dev/null; }
t5_gitignore() {
    cp -r "$LAB/.." "$TMP/repo" && cd "$TMP/repo/lab08/sources/keyshow" && git clean -dfX -q . &&
        cp configure.ac.final configure.ac && cp Makefile.am.final Makefile.am && autoreconf -fis > /dev/null 2>&1 &&
        ./configure > /dev/null && make -s > /dev/null && [ -z "$(git status --porcelain .)" ]
}

# --- Задание 6 ---
fresh_h() { rm -rf "$H" && cp -r "$LAB/sources/hashsum" "$H" && cd "$H" && autoreconf -fis > /dev/null 2>&1; }
t6_check() { fresh_h && ./configure > /dev/null && make -s check > c 2>&1 && grep -q '^# PASS:  2' c && grep -q '^# FAIL:  0' c; }
t6_without() { cd "$H" && ./configure --without-readline > /dev/null && make -s clean all > /dev/null && ! ldd hashsum | grep -q readline; }
t6_pkgconfig() {
    cd "$H" && ./configure > /dev/null || return 1
    # shellcheck disable=SC2046,SC2005,SC2116
    [ "$(echo $(sed -n 's/^LIBS = //p' Makefile))" = "$(echo $(pkg-config --libs readline) $(PKG_CONFIG_PATH=$PWD/pkgconfig pkg-config --libs librhash))" ]
}
t6_hsh() {
    cd "$H" && make -s distclean > /dev/null 2>&1
    retry hsh --initroot-only --packager="$PACKAGER" "$HSH" > /dev/null 2>&1 || return 1
    rm -rf "$HSH/chroot/.in/hs" && cp -r "$H" "$HSH/chroot/.in/hs" || return 1
    hsh-run "$HSH" -- sh -c 'rm -rf ~/hs && cp -r /.in/hs ~/hs && cd ~/hs && ./configure' > o1 2>&1 && return 1
    grep -q 'library rhash not found' o1 || return 1
    retry hsh-install "$HSH" librhash-devel > /dev/null 2>&1 && rm -rf "$HSH/chroot/.in/hs" && cp -r "$H" "$HSH/chroot/.in/hs" &&
        hsh-run "$HSH" -- sh -c 'rm -rf ~/hs && cp -r /.in/hs ~/hs && cd ~/hs && ./configure && make && ldd hashsum' > o2 2>&1 &&
        grep -q 'checking for readline in -lreadline... no' o2 && ! grep -q 'libreadline' o2
}

# --- Задание 7 ---
t7_build() {
    git clone -q "$GEAR_URL" gear && (cd gear && retry gear-hsh -v --packager="$PACKAGER" "$HSH") > kp.log 2>&1 &&
        cp "$RPMS/keyshow-l93ne-1.0-alt1.$(uname -m).rpm" kp.rpm &&
        grep -q '^+ autoreconf -fisv' kp.log && grep -q '^+ ./configure .*--prefix=/usr.*--enable-keypad' kp.log && grep -q '^# FAIL:  0' kp.log
}
t7_switch() {
    (cd gear && retry gear-hsh --rpmbuild-args='--disable keypad' --packager="$PACKAGER" "$HSH") > nokp.log 2>&1 &&
        cp "$RPMS/keyshow-l93ne-1.0-alt1.$(uname -m).rpm" nokp.rpm && grep -q -- '--disable-keypad' nokp.log &&
        [ -z "$(cd gear && git status --porcelain)" ]
}
t7_install() {
    local s='cd; export TERM=xterm-256color; (sleep 1; printf "\033OP"; sleep 1; printf q) | script -qec keyshow s.txt > /dev/null; grep -a -o -E "keypad (on|off)|KEY_F.1." s.txt | sort -u'
    retry hsh --initroot-only --packager="$PACKAGER" "$HSH" > /dev/null 2>&1 && retry hsh-install "$HSH" util-linux > /dev/null 2>&1 &&
        cp kp.rpm nokp.rpm "$HSH/chroot/.in/" && hsh-run --rooter "$HSH" -- rpm -i /.in/kp.rpm &&
        hsh-run --mountpoints=/dev/pts "$HSH" -- sh -c "$s" > a.txt &&
        hsh-run --rooter "$HSH" -- sh -c 'rpm -e keyshow-l93ne && rpm -i /.in/nokp.rpm' &&
        hsh-run --mountpoints=/dev/pts "$HSH" -- sh -c "$s" > b.txt &&
        grep -q 'KEY_F(1)' a.txt && ! grep -q 'KEY_F' b.txt && grep -q 'keypad off' b.txt
}

if have_hsh; then HS=true; else HS=false; fi
if have_hsh && have_net; then HN=true; else HN=false; fi
echo "Каталог работы: $LAB; hasher: $HS; hasher и сеть: $HN"
echo "== Задание 1. Ручная сборка, autoscan, autoconf"
check "1.1 с keypad - KEY_F(1), без него - выход по ESC (псевдотерминал)" t1_manual
check "1.2 ввод не с терминала - сообщение и код 1" t1_notty
check "1.3 заготовка autoscan: компилятор и заголовок из исходника" t1_autoscan
check "1.4 configure в 100+ раз длиннее профиля, вывод проверок" t1_configure
echo "== Задание 2. Проверки библиотек и заголовков"
check "2.1 ncursesw найдена, nosuch - нет без прерывания, LIBS" t2_libs
check "2.2 в журнале конфигурации текст временной программы" t2_conftest
when $HS "2.3 без libncursesw-devel конфигурация прерывается (hasher)" t2_hsh_nolib
echo "== Задание 3. config.h и параметры"
check "3.1 справка configure содержит оба параметра" t3_help
check "3.2 KEYPAD и MARGIN в config.h по параметрам" t3_defines
check "3.3 сборка без -D ведёт себя по параметрам конфигурации" t3_sessions
echo "== Задание 4. automake и тесты"
check "4.1 autoreconf: aclocal, autoconf, autoheader, automake" t4_order
check "4.2 без TESTS make check ничего не выполняет" t4_notests
check "4.3 сводка: 1 тест, 1 пройден, 0 не пройдено" t4_tests
check "4.4 изменённое сообщение - тест не пройден, после восстановления - пройден" t4_sensitive
echo "== Задание 5. Сборка в отдельном дереве"
check "5.1 VPATH: -I.., каталог исходников не изменился" t5_vpath
check "5.2 после удаления каталога сборка заново" t5_rebuild
check "5.3 .gitignore покрывает все порождаемые файлы" t5_gitignore
echo "== Задание 6. hashsum: обязательные и необязательные зависимости"
check "6.1 make check: сравнение с md5sum/sha1sum/sha256sum и не с терминала" t6_check
check "6.2 --without-readline: readline нет в ldd" t6_without
check "6.3 pkg-config даёт те же параметры, что LIBS" t6_pkgconfig
when $HS "6.4 hasher: без rhash - отказ, без readline - сборка с getline" t6_hsh
echo "== Задание 7. Пакет keyshow-l93ne"
when $HN "7.1 сборка из gear: %autoreconf, %configure, тесты" t7_build
when $HN "7.2 --disable keypad без правки spec" t7_switch
when $HN "7.3 два варианта пакета ведут себя по-разному" t7_install

echo "ИТОГО: пройдено $pass, не пройдено $fail, пропущено $skip"
[ "$fail" -eq 0 ]
