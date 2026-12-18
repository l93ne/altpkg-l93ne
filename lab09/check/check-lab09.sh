#!/bin/bash
# Функциональная проверка лабораторной работы № 9 (задания 1-7).
# Запуск: lab09/check/check-lab09.sh  (из любого каталога клона репозитория)
# Вывод программ проверяется с явным LC_ALL, поэтому результат не зависит от локали стенда.
# Группы hasher и hasher+сеть пропускаются (SKIP) при отсутствии ресурса.
# Переменные окружения: HSH - каталог hasher (~/hasher), GEAR_URL - адрес gear-репозитория.
set -u

cd "$(dirname "$0")/.." || exit 2
LAB=$PWD
HSH="${HSH:-$HOME/hasher}"
GEAR_URL="${GEAR_URL:-https://github.com/l93ne/greet-l93ne.git}"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
unset LANG LANGUAGE LC_ALL LC_MESSAGES
D=greet-l93ne
S="$LAB/sources"
CK="$LAB/check"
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
build() { cc -Wall -DDOMAIN="\"$D\"" -DLOCALEDIR="\"$TMP/locale\"" -o "$2" "$1"; }

# --- Задание 1 ---
t1_categories() {
    [ "$(LC_ALL=C locale | grep -c '^LC_')" -ge 12 ] && grep -q '^LC_MESSAGES' "$LAB/logs/t1-locale.txt"
}
t1_available() {
    locale -a > l && grep -qx C l && grep -qi '^ru_RU.utf8$' l && grep -qi '^de_DE.utf8$' l &&
        [ "$(rpm -qf --qf '%{NAME}' /usr/lib/locale/ru_RU.utf8/LC_MESSAGES/SYS_LC_MESSAGES)" = glibc-locales ]
}
t1_collate() {
    [ "$(printf 'b\nA\na\nB\n' | LC_ALL=C sort | paste -sd' ')" != "$(printf 'b\nA\na\nB\n' | LC_ALL=ru_RU.UTF-8 sort | paste -sd' ')" ]
}
t1_plain() {
    cc -o g1 "$S/stages/stage1.c" || return 1
    LC_ALL=C ./g1 > a && LC_ALL=ru_RU.UTF-8 ./g1 > b && LC_ALL=de_DE.UTF-8 ./g1 > c && diff a b && diff a c
}

# --- Задание 2 ---
t2_strace() {
    build "$S/stages/stage2.c" g2 || return 1
    LC_ALL=ru_RU.UTF-8 strace -e trace=openat ./g2 2>&1 > /dev/null | grep "$D.mo" > trc
    [ "$(grep -c ENOENT trc)" -eq "$(wc -l < trc)" ] && grep -q "\"$TMP/locale/ru/LC_MESSAGES/$D.mo\"" trc &&
        grep -q "/tmp/translations/ru/LC_MESSAGES/$D.mo" "$LAB/logs/t2-strace-2.txt"
}
t2_same() { LC_ALL=C ./g2 > a && LC_ALL=ru_RU.UTF-8 ./g2 > b && LC_ALL=de_DE.UTF-8 ./g2 > c && diff a b && diff a c; }

# --- Задание 3 ---
t3_pot() {
    xgettext --keyword=_ --add-comments=TRANSLATORS -o p.pot "$S/stages/stage2.c" &&
        [ "$(grep -c '^msgid "[^"]' p.pot)" -eq "$(grep -o '_("' "$S/stages/stage2.c" | wc -l)" ] && grep -q '^#\. TRANSLATORS' p.pot
}
t3_msginit() {
    msginit --no-translator -l ru_RU.UTF-8 -i p.pot -o r.po > /dev/null 2>&1 &&
        ! grep -q '^"Plural-Forms: nplurals=3' p.pot && grep -q '^"Plural-Forms: nplurals=3' r.po && grep -q '^"Language: ru' r.po
}
t3_translated() {
    mkdir -p locale/ru/LC_MESSAGES && msgfmt -o "locale/ru/LC_MESSAGES/$D.mo" "$S/i18n/ru.po" &&
        LC_ALL=C msgfmt --check --statistics -o /dev/null "$S/i18n/ru.po" 2>&1 | grep -q -E '^[0-9]+ translated messages\.$' &&
        build "$S/stages/stage5.c" g5 && LC_ALL=ru_RU.UTF-8 ./g5 1 2 5 11 12 14 21 22 25 101 111 | diff - "$CK/ru-plural.expected" &&
        LC_ALL=C ./g5 1 2 5 11 12 14 21 22 25 101 111 | diff - "$CK/c-plural.expected"
}

# --- Задание 4 ---
t4_merge() {
    # перевод состояния задания 3 (stage2 + словарь) объединяется с шаблоном stage4
    xgettext --keyword=_ --add-comments=TRANSLATORS -o o.pot "$S/stages/stage2.c" &&
        msginit --no-translator -l ru_RU.UTF-8 -i o.pot -o m.po > /dev/null 2>&1 &&
        "$S/tools/fill-po.py" "$S/tools/ru.dict" m.po &&
        xgettext --keyword=_ --add-comments=TRANSLATORS -o n.pot "$S/stages/stage4.c" && msgmerge -q -U m.po n.pot || return 1
    msgattrib --only-fuzzy m.po | grep -q 'really fine' && msgattrib --untranslated m.po | grep -q 'Have a nice day' &&
        grep -q '^#~ msgid "Counting files' m.po
}
t4_fuzzy() {
    ! grep -q '^#, fuzzy' "$S/i18n/ru.po" && msgfmt -o x.mo m.po && ! msgunfmt x.mo | grep -q 'really fine'
}
t4_chain() {
    cp -r "$S/i18n" ch && cp -r "$S/tools" . && cd ch && make -s > /dev/null 2>&1 && sleep 1 && touch greet.c && make > out 2>&1 &&
        grep -q '^xgettext' out && grep -q '^msgmerge' out && grep -q '^msgfmt' out
}
t4_ignore() {
    local f
    for f in greet locale/ru/LC_MESSAGES/x.mo x.pot ru.po~ a.mo; do git -C "$S/i18n" check-ignore -q "$f" || return 1; done
    ! git -C "$S/i18n" check-ignore -q ru.po && ! git -C "$S/i18n" check-ignore -q greet.c
}

# --- Задание 5 ---
t5_forms() {
    grep -A4 '^msgid_plural' "$S/i18n/ru.po" > pl && [ "$(grep -c '^msgstr\[' pl)" -eq 3 ] &&
        grep -q 'nplurals=3' "$S/i18n/ru.po" && msgfmt --check -o /dev/null "$S/i18n/ru.po"
}
t5_values() {
    LC_ALL=ru_RU.UTF-8 ./g5 1 21 101 > a && LC_ALL=ru_RU.UTF-8 ./g5 2 22 > b && LC_ALL=ru_RU.UTF-8 ./g5 5 11 12 14 111 > c || return 1
    [ "$(grep -c 'файл$' a)" -eq 3 ] && [ "$(grep -c 'файла$' b)" -eq 2 ] && [ "$(grep -c 'файлов$' c)" -eq 5 ] &&
        [ "$(LC_ALL=C ./g5 1 2 5 11 | grep -c 'files found')" -eq 3 ]
}

# --- Задание 6 ---
t6_project() {
    cp -r "$S/greet-l93ne" pr && cd pr && rm -f po/*.gmo po/*.pot && autoreconf -fis > /dev/null 2>&1 && ./configure > /dev/null && make > m 2>&1 &&
        [ -f po/ru.gmo ] && grep -q 'msgfmt' m && grep -q '#define GETTEXT_PACKAGE "greet-l93ne"' config.h &&
        grep -q 'LOCALEDIR=\\"/usr/local/share/locale\\"' m
}
t6_option() {
    cd pr && cp config.h d.h && ./configure --enable-farewell > /dev/null && ! diff -q d.h config.h &&
        grep -q '#define FAREWELL 1' config.h && grep -q 'undef FAREWELL' d.h
}
# shellcheck disable=SC2012
t6_linguas() {
    [ "$(sed -n 's/^ALL_LINGUAS="\(.*\)"/\1/p' "$S/greet-l93ne/configure.ac")" = "$(cd "$S/greet-l93ne/po" && ls ./*.po | sed 's|^\./||; s/\.po$//' | paste -sd' ')" ]
}

# --- Задание 7 ---
t7_build() {
    git clone -q "$GEAR_URL" gear && grep -q '^spec: ' gear/.gear/rules && grep -q '^tar: ' gear/.gear/rules &&
        (cd gear && retry gear-hsh -v --packager="$PACKAGER" "$HSH") > b.log 2>&1 && cp "$RPMS/$D-1.0-alt1.$(uname -m).rpm" def.rpm &&
        [ "$(rpm -qpl def.rpm | paste -sd' ')" = "/usr/bin/greet /usr/share/locale/ru/LC_MESSAGES/$D.mo" ] &&
        grep -q 'msgmerge --update' b.log && grep -q 'msgfmt -c' b.log && grep -q "installing ru.gmo as .*LC_MESSAGES/$D.mo" b.log
}
t7_switch() {
    (cd gear && retry gear-hsh --rpmbuild-args='--enable farewell' --packager="$PACKAGER" "$HSH") > f.log 2>&1 &&
        cp "$RPMS/$D-1.0-alt1.$(uname -m).rpm" fw.rpm && grep -q -- '--enable-farewell' f.log && grep -q -- '--disable-farewell' b.log &&
        [ -z "$(cd gear && git status --porcelain)" ]
}
t7_install() {
    retry hsh --initroot-only --packager="$PACKAGER" "$HSH" > /dev/null 2>&1 && retry hsh-install "$HSH" glibc-locales > /dev/null 2>&1 &&
        cp def.rpm fw.rpm "$HSH/chroot/.in/" && hsh-run --rooter "$HSH" -- rpm -i /.in/def.rpm || return 1
    hsh-run "$HSH" -- env LC_ALL=ru_RU.UTF-8 greet 1 2 5 | diff - "$CK/ru-final.expected" &&
        hsh-run "$HSH" -- env LC_ALL=C greet 1 2 5 | diff - "$CK/c-final.expected" &&
        hsh-run "$HSH" -- env LC_ALL=de_DE.UTF-8 greet 1 2 5 | diff - "$CK/c-final.expected" &&
        [ "$(hsh-run "$HSH" -- rpm -qf --qf '%{NAME}' /usr/share/locale/ru/LC_MESSAGES/$D.mo)" = "$D" ] &&
        hsh-run --rooter "$HSH" -- sh -c 'rpm -e greet-l93ne && rpm -i /.in/fw.rpm' &&
        hsh-run "$HSH" -- env LC_ALL=ru_RU.UTF-8 greet 1 | grep -q 'До скорой встречи'
}

if have_hsh && have_net; then HN=true; else HN=false; fi
echo "Каталог работы: $LAB; hasher и сеть: $HN"
echo "== Задание 1. Локаль"
check "1.1 категории локали, в том числе LC_MESSAGES" t1_categories
check "1.2 есть C, ru_RU и de_DE; пакет glibc-locales" t1_available
check "1.3 порядок сортировки зависит от LC_COLLATE" t1_collate
check "1.4 вывод без интернационализации одинаков при трёх локалях" t1_plain
echo "== Задание 2. Интернационализация"
check "2.1 поиск файла перевода: шаблон пути, все попытки ENOENT" t2_strace
check "2.2 без файлов перевода вывод не меняется" t2_same
echo "== Задание 3. Создание перевода"
check "3.1 шаблон: столько msgid, сколько обёрток, комментарии" t3_pot
check "3.2 msginit добавил язык и Plural-Forms" t3_msginit
check "3.3 перевод без ошибок, вывод ru и C = эталонам" t3_translated
echo "== Задание 4. Обновление перевода"
check "4.1 msgmerge: неточный, новый и устаревший перевод" t4_merge
check "4.2 неточный перевод не применяется, в ru.po пометок нет" t4_fuzzy
check "4.3 touch greet.c запускает всю цепочку" t4_chain
check "4.4 исключения: порождаемые файлы игнорируются, ru.po нет" t4_ignore
echo "== Задание 5. Формы множественного числа"
check "5.1 три формы, msgfmt --check без ошибок" t5_forms
check "5.2 формы для 1/21/101, 2/22, 5/11..14/111 и две формы в C" t5_values
echo "== Задание 6. autotools и gettext"
check "6.1 ru.gmo собирается сам, домен в config.h, LOCALEDIR из localedir" t6_project
check "6.2 --enable-farewell меняет config.h" t6_option
check "6.3 ALL_LINGUAS = набор po-файлов" t6_linguas
echo "== Задание 7. Пакет greet-l93ne"
when $HN "7.1 сборка из gear: файлы пакета и этапы переводов" t7_build
when $HN "7.2 --enable farewell без правки spec" t7_switch
when $HN "7.3 ru - перевод, C и de - исходные строки; rpm -qf; вариант с прощанием" t7_install

echo "ИТОГО: пройдено $pass, не пройдено $fail, пропущено $skip"
[ "$fail" -eq 0 ]
