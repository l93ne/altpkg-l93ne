#!/bin/bash
# Функциональная проверка лабораторной работы № 4 (задания 1-7).
# Запуск: lab04/check/check-lab04.sh  (из любого каталога клона репозитория)
# Группы: обычные проверки; проверки в hasher (SKIP без hasher); проверки gear-репозитория
# на GitHub (SKIP без сети); проверки, которым нужны и hasher, и сеть.
# Переменные окружения: HSH - каталог hasher (по умолчанию ~/hasher),
#                       GEAR_URL - адрес gear-репозитория пакета.
set -u

cd "$(dirname "$0")/.." || exit 2
LAB=$PWD
HSH="${HSH:-$HOME/hasher}"
GEAR_URL="${GEAR_URL:-https://github.com/l93ne/todo-l93ne.git}"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

PKG=todo-l93ne
OLD=1.0-alt1
NEW=1.1-alt1
RPMS="$HSH/repo/$(uname -m)/RPMS.hasher"
TODO="$LAB/sources/todo-l93ne"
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
hcheck() { if [ "$HAVE_HSH" = yes ]; then check "$@"; else skipped "$1"; fi; }
ncheck() { if [ "$HAVE_NET" = yes ]; then check "$@"; else skipped "$1"; fi; }
hncheck() { if [ "$HAVE_HSH" = yes ] && [ "$HAVE_NET" = yes ]; then check "$@"; else skipped "$1"; fi; }

have_hasher() { command -v hsh > /dev/null && id -Gn | grep -qw hashman && mkdir -p "$HSH" 2> /dev/null; }
have_net() { timeout 30 git ls-remote "$GEAR_URL" > /dev/null 2>&1; }
retry() { "$@" || { sleep 10 && "$@"; }; }
inb() { hsh-run "$HSH" -- /bin/sh -c "$1"; }
inr() { hsh-run --rooter "$HSH" -- /bin/sh -c "$1"; }
q() { rpm -qp --qf '%{NAME}-%{VERSION}-%{RELEASE}' "$1"; }

# --- Задание 1. Оболочка как язык склейки ---
t1_types() {
    [ "$(type -t cd)" = builtin ] && [ "$(type -t echo)" = builtin ] && [ "$(type -t sed)" = file ] &&
        grep -q '^ls.*псевдоним' "$LAB/logs/t1-type.txt" && grep -q '^ll.*псевдоним' "$LAB/logs/t1-type.txt"
}
t1_owners() {
    local _c path pkg
    while read -r _c path pkg; do
        [ "$(rpm -qf "$path")" = "$pkg" ] || return 1
    done < "$LAB/logs/t1-rpm-qf.txt"
    [ "$(wc -l < "$LAB/logs/t1-rpm-qf.txt")" -ge 5 ]
}
t1_env() {
    # переменная V могла остаться экспортированной в вызывающей оболочке - убираем её
    unset V W
    V=shell_only
    [ -z "$(bash -c 'echo "${V-}"')" ] || return 1
    export V
    [ "$(bash -c 'echo "$V"')" = shell_only ] && bash -c 'W=x; export W' && [ -z "${W-}" ]
}
t1_subst() {
    local P=/usr/local/bin:/usr/bin:/bin:/usr/sbin
    printf '%%   %s\n%%%%  %s\n#   %s\n##  %s\n' "${P%:*}" "${P%%:*}" "${P#*:}" "${P##*:}" > subst &&
        diff subst "$LAB/logs/t1-subst.txt" && [ "$(cut -c5- subst | sort -u | wc -l)" -eq 4 ]
}
# порядок перенаправлений во второй команде намеренно неверный
# shellcheck disable=SC2069
t1_redirect() {
    ls /etc/hostname /nonexistent > o1 2>&1
    ls /etc/hostname /nonexistent 2>&1 > o2
    ! diff -q o1 o2 && grep -q nonexistent o1 && ! grep -q nonexistent o2 &&
        ! diff -q "$LAB/logs/t1-order1.txt" "$LAB/logs/t1-order2.txt"
}
t1_pipeline() {
    getent passwd | cut -d: -f7 | sort | uniq -c > shells
    [ "${PIPESTATUS[*]}" = "0 0 0 0" ] || return 1
    while read -r n sh; do
        if test -x "$sh"; then echo "$sh: $n ok"; else echo "$sh: $n missing"; fi
    done < shells > pipeline
    # число учётных записей меняется вместе со стендом, поэтому сравниваются оболочки и их статус,
    # а сохранённый вывод - с эталоном целиком
    diff <(sed 's/: [0-9]* / /' pipeline) <(sed 's/: [0-9]* / /' "$LAB/check/pipeline.expected") &&
        diff "$LAB/logs/t1-pipeline.txt" "$LAB/check/pipeline.expected"
}

# --- Задание 2. Временные файлы и сигналы ---
DEMO="$LAB/sources/tmpdemo.sh"
t2_names() {
    TMPDEMO_NAME=n1 "$DEMO" ok && TMPDEMO_NAME=n2 "$DEMO" ok && [ "$(cat n1)" != "$(cat n2)" ]
}
t2_perms() {
    local f d
    f=$(mktemp) && d=$(mktemp -d) || return 1
    [ "$(stat -c %a "$f")" = 600 ] && [ "$(stat -c %a "$d")" = 700 ]
    local rc=$?
    rm -rf "$f" "$d"
    return $rc
}
t2_exit() {
    TMPDEMO_NAME=n3 "$DEMO" ok && [ ! -e "$(cat n3)" ] &&
        { TMPDEMO_NAME=n4 "$DEMO" fail; [ $? -eq 1 ]; } && [ ! -e "$(cat n4)" ]
}
# сигнал фоновому процессу: с set -m фоновое задание не игнорирует SIGINT
signal_test() {
    set -m
    TMPDEMO_NAME=$2 "$DEMO" sleep 30 &
    local pid=$!
    sleep 1
    [ -e "$(cat "$2")" ] || return 1
    kill "-$1" "$pid"
    wait "$pid"
    local rc=$?
    set +m
    [ "$rc" -eq "$3" ] && [ ! -e "$(cat "$2")" ]
}
t2_int() { signal_test INT n5 130; }
t2_term() { signal_test TERM n6 143; }
t2_mktemp() {
    local u
    u=$(mktemp -u) && [ -n "$u" ] && [ ! -e "$u" ] &&
        ! mktemp -u /tmp/abc.XX 2> err && [ -s err ] && grep -q XX "$LAB/logs/t2-too-few.txt"
}

# --- Задание 3. Обработка текстов ---
t3_join() {
    LC_ALL=ru_RU.UTF-8 sort "$LAB/logs/t3-comm-pid.txt" > a && LC_ALL=ru_RU.UTF-8 sort "$LAB/logs/t3-comm-user.txt" > b &&
        ! LC_ALL=ru_RU.UTF-8 join a b > /dev/null 2> err && grep -q 'not sorted\|не отсортированы' err || return 1
    LC_ALL=C sort a -o a && LC_ALL=C sort b -o b && LC_ALL=C join a b > j 2> err && [ ! -s err ] &&
        [ "$(wc -l < j)" -ge "$(cut -d' ' -f1 a | sort -u | LC_ALL=C comm -12 - <(cut -d' ' -f1 b | sort -u) | wc -l)" ]
}
t3_hex() {
    head -c 16 /etc/os-release > frag
    local h1 h2 h3
    h1=$(hexdump -C frag | head -n 1 | cut -c11-58 | tr -s ' ' | sed 's/^ //;s/ $//')
    h2=$(od -A n -t x1 frag | tr -s ' \n' ' ' | sed 's/^ //;s/ $//')
    h3=$(xxd -p frag | sed 's/../& /g;s/ $//')
    [ -n "$h1" ] && [ "$h1" = "$h2" ] && [ "$h2" = "$h3" ]
}
t3_owners() {
    [ "$(for u in hexdump od xxd; do rpm -qf --qf '%{NAME}\n' "$(type -P $u)"; done | sort -u | wc -l)" -eq 3 ]
}
# чтение и запись одного файла в конвейере - это и демонстрируется
# shellcheck disable=SC2094
t3_sponge() {
    seq 5 > n && sort -r n > n && [ ! -s n ] &&
        seq 5 > n && sort -r n | sponge n && [ "$(paste -sd' ' n)" = "5 4 3 2 1" ]
}

# --- Задание 4. Прикладной сценарий ---
t4_first_run() {
    export HOME=$TMP/home XDG_CONFIG_HOME=
    rm -rf "$HOME" && mkdir "$HOME" && "$TODO" list > /dev/null && [ -f "$HOME/.config/todo-l93ne/tasks" ] &&
        "$TODO" add один > /dev/null && "$TODO" list > /dev/null && [ "$(wc -l < "$HOME/.config/todo-l93ne/tasks")" -eq 1 ]
}
todo_seq() {
    "$1" add Купить хлеб && "$1" add "Позвонить в сервис по ремонту" &&
        "$1" add "Сдать лабораторную работу № 4" && "$1" "done" 2 && "$1" list
}
t4_sequence() {
    export HOME=$TMP/home2 XDG_CONFIG_HOME=
    rm -rf "$HOME" && mkdir "$HOME" && todo_seq "$TODO" > out && diff out "$LAB/check/todo.expected"
}
t4_spaces() {
    export HOME=$TMP/home2
    [ "$(wc -l < "$HOME/.config/todo-l93ne/tasks")" -eq 3 ] && grep -qx '1|Позвонить в сервис по ремонту' "$HOME/.config/todo-l93ne/tasks"
}
t4_dialog() {
    export HOME=$TMP/home2 TMPDIR=$TMP/tdir TERM=xterm-256color
    mkdir -p "$TMPDIR" && { sleep 2; printf 'q\r'; } | script -qec "$TODO" typescript > /dev/null &&
        grep -q 'Список задач' typescript && [ -z "$(ls -A "$TMPDIR")" ]
}

# --- Задание 5. Пакет из spec-файла (hasher) ---
t5_build() {
    mkdir -p srpm && rpmbuild -bs --define "_sourcedir $LAB/sources" --define "_srcrpmdir $TMP/srpm" \
        --define "packager $PACKAGER" "$LAB/specs/$PKG.spec" > /dev/null &&
        retry hsh --packager="$PACKAGER" "$HSH" "srpm/$PKG-$OLD.src.rpm" > build.log 2>&1 &&
        grep -q 'FINDPACKAGE-COMMANDS:.* dialog' build.log && cp "$RPMS/$PKG-$OLD.noarch.rpm" spec.rpm
}
t5_requires() {
    rpm -qp --requires spec.rpm > req && grep -qx /bin/bash req && grep -qx dialog req &&
        grep -qx coreutils req && grep -qx sed req && ! grep -qi '^Requires' "$LAB/specs/$PKG.spec"
}
t5_install() {
    retry hsh --initroot-only --packager="$PACKAGER" "$HSH" > /dev/null 2>&1 || return 1
    inb 'rpm -q dialog' && return 1
    cp spec.rpm "$HSH/chroot/.in/" && ! inr 'rpm -i /.in/spec.rpm' > err 2>&1 && grep -q dialog err &&
        retry hsh-install "$HSH" dialog > /dev/null 2>&1 && cp spec.rpm "$HSH/chroot/.in/" && inr 'rpm -i /.in/spec.rpm' &&
        inb 'todo-l93ne add test > /dev/null && todo-l93ne list' | grep -qx '  1. test'
}

# --- Задания 6-7. gear-репозиторий ---
t6_clone() {
    git clone -q "$GEAR_URL" gear && cd gear && git fetch -q origin srpms:srpms &&
        [ -f .gear/rules ] && git rev-parse -q --verify "refs/tags/$OLD" && git rev-parse -q --verify "refs/tags/$NEW" &&
        git branch -a | grep -q 'master' && git branch -a | grep -q 'srpms'
}
t6_tree() {
    cd gear && [ -f todo-l93ne ] && [ -f todo-l93ne.spec ] && head -n 1 todo-l93ne | grep -q '^#!/bin/bash' &&
        grep -qx 'copy: todo-l93ne' .gear/rules
}
t6_build_old() {
    (cd gear && retry gear -t "$OLD" --hasher -- hsh --packager="$PACKAGER" "$HSH") > gear-old.log 2>&1 &&
        cp "$RPMS/$PKG-$OLD.noarch.rpm" gear-old.rpm && [ "$(q gear-old.rpm)" = "$PKG-$OLD" ]
}
t6_same() {
    diff <(rpm -qpl spec.rpm | sort) <(rpm -qpl gear-old.rpm | sort) &&
        diff <(rpm -qp --requires spec.rpm | sort) <(rpm -qp --requires gear-old.rpm | sort) &&
        [ "$(q spec.rpm)" = "$(q gear-old.rpm)" ]
}
t7_message() {
    cd gear && git log -1 --format=%B "$NEW" | grep -q 'count' &&
        sed -n '/^%changelog/,/^$/p' todo-l93ne.spec | grep -q 'count'
}
t7_build_new() {
    (cd gear && retry gear --hasher -- hsh --packager="$PACKAGER" "$HSH") > gear-new.log 2>&1 &&
        cp "$RPMS/$PKG-$NEW.noarch.rpm" gear-new.rpm && [ "$(q gear-new.rpm)" = "$PKG-$NEW" ] &&
        rpm -qp --changelog gear-new.rpm | head -n 3 | grep -q 'count'
}
t7_versions() {
    retry hsh --initroot-only --packager="$PACKAGER" "$HSH" > /dev/null 2>&1 && retry hsh-install "$HSH" dialog > /dev/null 2>&1 &&
        cp gear-old.rpm gear-new.rpm "$HSH/chroot/.in/" || return 1
    inr 'rpm -i /.in/gear-old.rpm' && ! inb 'todo-l93ne count' &&
        inb 'cd && todo-l93ne add a && todo-l93ne add b c && todo-l93ne done 1 && todo-l93ne list' | grep -q 'Выполнено' &&
        inr 'rpm -U /.in/gear-new.rpm' && [ "$(inb 'todo-l93ne count')" = 1 ]
}

if have_hasher; then HAVE_HSH=yes; else HAVE_HSH=no; fi
if have_net; then HAVE_NET=yes; else HAVE_NET=no; fi
echo "Каталог работы: $LAB; hasher: $HAVE_HSH; сеть: $HAVE_NET"
echo "== Задание 1. Оболочка как язык склейки"
check "1.1 классы команд: встроенная, внешняя, псевдоним" t1_types
check "1.2 пакеты-владельцы внешних программ подтверждены rpm -qf" t1_owners
check "1.3 переменная видна в дочерней оболочке только после export" t1_env
check "1.4 четыре подстановки дают четыре разных результата" t1_subst
check "1.5 два порядка перенаправлений дают разные файлы" t1_redirect
check "1.6 конвейер: коды 0, вывод совпадает с эталоном" t1_pipeline
echo "== Задание 2. Временные файлы и сигналы"
check "2.1 два запуска - разные имена временных файлов" t2_names
check "2.2 права: файл 600, каталог 700" t2_perms
check "2.3 файл удалён после штатного завершения и ошибки" t2_exit
check "2.4 файл удалён после SIGINT" t2_int
check "2.5 файл удалён после SIGTERM" t2_term
check "2.6 mktemp -u не создаёт файл, шаблон XX отвергнут" t2_mktemp
echo "== Задание 3. Обработка текстов"
check "3.1 join: диагностика в ru_RU, без неё в C" t3_join
check "3.2 hexdump, od, xxd дают одинаковые байты" t3_hex
check "3.3 три преобразователя из трёх разных пакетов" t3_owners
check "3.4 > теряет содержимое файла, sponge сохраняет" t3_sponge
echo "== Задание 4. Прикладной сценарий"
check "4.1 первый запуск создаёт каталог и файл, данные сохраняются" t4_first_run
check "4.2 три записи, отметка, список - совпадает с эталоном" t4_sequence
check "4.3 запись с пробелами хранится целиком" t4_spaces
check "4.4 диалог в псевдотерминале: меню, код 0, нет временного файла" t4_dialog
echo "== Задание 5. Пакет из spec-файла (hasher)"
hcheck "5.1 сборка без dialog в окружении, dialog найден в сценарии" t5_build
hcheck "5.2 вычисленные зависимости: bash, dialog, coreutils, sed" t5_requires
hcheck "5.3 без dialog установка отклонена, с ним - успешна" t5_install
echo "== Задания 6-7. gear-репозиторий (сеть)"
ncheck "6.1 клон: .gear/rules, ветви master и srpms, теги обеих версий" t6_clone
ncheck "6.2 рабочее дерево: сценарий и spec без архива" t6_tree
hncheck "6.3 сборка из gear по тегу $OLD" t6_build_old
hncheck "6.4 пакеты из spec и из gear совпадают: NVR, файлы, зависимости" t6_same
ncheck "7.1 сообщение коммита $NEW содержит запись changelog" t7_message
hncheck "7.2 сборка текущего состояния: $NEW, новая запись changelog" t7_build_new
hncheck "7.3 $OLD без новой операции, $NEW с ней" t7_versions

echo "ИТОГО: пройдено $pass, не пройдено $fail, пропущено $skip"
[ "$fail" -eq 0 ]
