#!/bin/bash
# Функциональная проверка лабораторной работы № 10 (задания 1-7 и публикация).
# Запуск: lab10/check/check-lab10.sh  (из любого каталога клона репозитория)
# Задания 1-5 проверяются на эталонных данных из репозитория (patchlab, logs, check).
# Группы «сеть» и «hasher и сеть» пропускаются (SKIP) при отсутствии ресурса.
# Переменные окружения: HSH - каталог hasher (~/hasher), GEAR_URL, REPO_URL, UP_URL.
set -u

cd "$(dirname "$0")/.." || exit 2
LAB=$PWD
HSH="${HSH:-$HOME/hasher}"
GEAR_URL="${GEAR_URL:-https://github.com/l93ne/nyancat-gear.git}"
REPO_URL="${REPO_URL:-https://github.com/l93ne/altpkg-l93ne.git}"
UP_URL="${UP_URL:-https://github.com/klange/nyancat/archive/refs/tags/1.5.2.tar.gz}"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LC_ALL=C
export GIT_AUTHOR_NAME=check GIT_AUTHOR_EMAIL=check@localhost
export GIT_COMMITTER_NAME=check GIT_COMMITTER_EMAIL=check@localhost
P="$LAB/patchlab/diff"
SA="$LAB/patchlab/sumargs"
PR="$LAB/project"
LG="$LAB/logs"
CK="$LAB/check"
NVR=nyancat-1.5.2-alt1
RPMS="$HSH/repo/$(uname -m)/RPMS.hasher"
# shellcheck disable=SC1091,SC2154
PACKAGER=$(. "$LAB/env/hasher-config" && echo "$packager")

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
have_hsh() { command -v hsh > /dev/null && command -v gear-hsh > /dev/null && id -Gn | grep -qw hashman && [ -d "$HSH" ]; }
have_net() { timeout 30 git ls-remote "$GEAR_URL" > /dev/null 2>&1; }
retry() { "$@" || { sleep 10 && "$@"; }; }
upstream() { [ -s "$TMP/up.tgz" ] || curl -sfL -o "$TMP/up.tgz" "$UP_URL"; }

# --- Задание 1. Форматы описания различий ---
t1_formats() {
    grep -Eq '^[0-9]+c[0-9]+$' "$LG/t1-normal.diff" && grep -Eq '^[0-9]+c$' "$LG/t1-ed.diff" &&
        grep -q '^\*\*\*\*\*\*' "$LG/t1-context.diff" && grep -q '^@@ ' "$LG/t1-unified.diff" &&
        ! grep -q '^@@' "$LG/t1-context.diff"
}
t1_apply() { cp "$P/orig.txt" w1 && patch -s w1 < "$P/two.diff" && cmp w1 "$P/new.txt"; }
t1_reverse() { cp "$P/new.txt" w2 && patch -s -R w2 < "$P/two.diff" && cmp w2 "$P/orig.txt"; }
t1_hunks() { [ "$(grep -c '^@@' "$P/two.diff")" -eq 2 ] && cmp "$P/two.diff" "$LG/t1-two-hunks.diff"; }

# --- Задание 2. Наложение и неточный контекст ---
t2_clean() {
    cp "$P/orig.txt" c.txt && patch --verbose c.txt < "$P/joined.diff" > c.log &&
        ! grep -Eq 'fuzz|offset' c.log && [ "$(grep -c '^---' "$P/joined.diff")" -eq 2 ]
}
t2_fuzz() {
    cp "$P/v-shift.txt" s.txt && patch --verbose s.txt < "$P/joined.diff" > s.log &&
        grep -q 'with fuzz 1 (offset 1 line)' s.log && grep -q 'fuzz' "$LG/t2-apply.txt"
}
t2_reject() {
    cp "$P/v-broken.txt" r.txt && ! patch r.txt < "$P/joined.diff" > /dev/null && [ -s r.txt.rej ] &&
        grep -q '^+locale = ru_RU.UTF-8' r.txt.rej && cmp r.txt.rej "$LG/t2-reject.txt"
}
t2_manual() {
    sed -i 's/^locale = C$/locale = ru_RU.UTF-8/' r.txt &&
        sed 's/^port = 8080$/port = 9090/; s/^locale = C$/locale = ru_RU.UTF-8/' "$P/v-broken.txt" > exp.txt && cmp r.txt exp.txt
}
t2_dryrun() {
    cp "$P/orig.txt" d.txt && a=$(sha256sum < d.txt) && patch -s --dry-run d.txt < "$P/joined.diff" &&
        [ "$a" = "$(sha256sum < d.txt)" ] && patch -s -b d.txt < "$P/joined.diff" && cmp d.txt.orig "$P/orig.txt" && cmp d.txt "$P/new.txt"
}

# --- Задание 3. Операции над патчами ---
t3_combine() {
    cp "$P/s0.txt" x1 && patch -s x1 < "$P/ab.diff" && cp "$P/s0.txt" x2 && patch -s x2 < "$P/a.diff" &&
        patch -s x2 < "$P/b.diff" && cmp x1 x2 && cmp x1 "$P/s2.txt"
}
t3_cancel() {
    grep -q '^+keepalive = on' "$P/b.diff" && grep -q '^-keepalive = on' "$P/c.diff" && ! grep -q keepalive "$LG/t3-abc.diff" &&
        cp "$P/s0.txt" x3 && patch -s x3 < "$LG/t3-abc.diff" && cmp x3 "$P/s3.txt"
}
t3_rediff() {
    cp "$P/s1.txt" y1 && ! patch -s y1 < "$P/bad.diff" && grep -q malformed "$LG/t3-bad.txt" &&
        cp "$P/s1.txt" y2 && patch -s y2 < "$P/fixed.diff" && [ ! -e y2.rej ] && grep -qx 'retry_delay = 5' y2 &&
        grep -q '^@@ -6,7 +6,9 @@' "$P/fixed.diff"
}
t3_files() {
    [ "$(grep '^+++ ' "$P/multi.diff" | awk '{print $2}' | paste -sd' ')" = "b/one.txt b/two.txt" ] &&
        [ "$(grep -c '^+++ ' "$P/two-only.diff")" -eq 1 ] && mkdir f && cp "$P/s0.txt" f/one.txt && cp "$P/s0.txt" f/two.txt &&
        patch -s -d f -p1 < "$P/two-only.diff" && cmp f/two.txt "$P/s2.txt" && cmp f/one.txt "$P/s0.txt"
}

# --- Задание 4. Патчи средствами git ---
mkrepo() {
    mkdir "$1" && cd "$1" && git init -q && cp "$SA/v1/main.c" "$SA/v1/Makefile" . && git add -A && git commit -qm 'sumargs 1.0'
}
t4_compare() {
    grep -q '^diff --git a/main.c b/main.c' "$LG/stats.git.patch" && grep -q '^index ' "$LG/stats.git.patch" &&
        [ "$(grep -c '^new file mode' "$LG/stats.git.patch")" -eq 2 ] &&
        ! grep -Eq '^(index |new file mode|diff --git)' "$LG/stats.plain.patch" && grep -q '^--- v1/stats.c' "$LG/stats.plain.patch"
}
t4_roundtrip() {
    mkrepo rt && cp "$SA"/v2/* . && git add -A && git commit -qm stats && c2=$(git rev-parse HEAD) &&
        git diff --patch --output=../rt.patch HEAD~1 HEAD && cmp ../rt.patch "$LG/stats.git.patch" &&
        git reset -q --hard HEAD~1 && git apply "$LG/stats.git.patch" && git add -A && git diff --cached --quiet "$c2"
}
t4_strict() {
    mkrepo st && sed -i '1a /* extra comment added by someone else */' main.c &&
        ! git apply --check "$LG/stats.git.patch" && grep -q 'patch does not apply' "$LG/t4-git-apply.txt" &&
        patch -p1 --dry-run < "$LG/stats.git.patch" > p.log && grep -q 'with fuzz 1' p.log && grep -q fuzz "$LG/t4-patch-p1.txt"
}
t4_am() {
    mkrepo am && git apply "$LG/stats.git.patch" && git add -A && git commit -qm 'Add count and mean' &&
        sed -i 's/mean: %.2f/mean value: %.2f/' stats.c && git commit -qam 'Print mean value label' &&
        git format-patch -q -o ../fp HEAD~2 && git clone -q . ../am2 && cd ../am2 && git reset -q --hard HEAD~2 &&
        GIT_COMMITTER_NAME=maint git am -q ../fp/*.patch &&
        [ "$(git log --format='%an %ae %s')" = "$(git -C ../am log --format='%an %ae %s')" ] &&
        [ "$(git log -1 --format=%cn)" = maint ]
}

# --- Задание 5. Патч в структуре пакета ---
G5="$SA/gear"
t5_rule() {
    cmp "$G5/sumargs/main.c" "$SA/v1/main.c" && cmp "$G5/sumargs/Makefile" "$SA/v1/Makefile" && [ ! -e "$G5/sumargs/stats.c" ] &&
        grep -q '^tar: sumargs' "$G5/.gear/rules" && grep -q '^copy?: \*.patch' "$G5/.gear/rules"
}
t5_strip() {
    grep -q '^+++ b/sumargs/stats.c' "$G5"/*.patch && mkdir s1 s2 && cp "$SA"/v1/main.c "$SA"/v1/Makefile s1/ &&
        cp "$SA"/v1/main.c "$SA"/v1/Makefile s2/ && ! patch -d s1 -p1 --batch --dry-run -i "$G5"/sumargs-l93ne-1.0-stats.patch < /dev/null &&
        patch -d s2 -p2 --batch -s -i "$G5"/sumargs-l93ne-1.0-stats.patch < /dev/null && [ -s s2/stats.c ] &&
        grep -q '^%autopatch -p2' "$G5/sumargs-l93ne.spec" && grep -q '^Patch1: sumargs-l93ne-1.0-stats.patch' "$G5/sumargs-l93ne.spec"
}
t5_logs() {
    grep -q "can't find file to patch" "$LG/t5-gear-p1.log" && grep -q '^patching file stats.c' "$LG/t5-patch-stage.txt" &&
        grep -q '^+ /usr/bin/patch -p2' "$LG/t5-patch-stage.txt"
}
t5_result() { make -s -C s2 && s2/sumargs 1 2 3 | diff - "$CK/sumargs.expected" && diff "$LG/t5-run.txt" "$CK/sumargs.expected"; }
t5_package() {
    cp -r "$G5" g5 && cd g5 && git init -q && git add -A && git commit -qm 1.0-alt1 &&
        retry gear-hsh --packager="$PACKAGER" "$HSH" > ../g5.log 2>&1 && grep -q '^patching file stats.c' ../g5.log &&
        cp "$RPMS/sumargs-l93ne-1.0-alt1.$(uname -m).rpm" ../s.rpm && cd .. &&
        retry hsh --initroot-only --packager="$PACKAGER" "$HSH" > /dev/null 2>&1 && cp s.rpm "$HSH/chroot/.in/" &&
        hsh-run --rooter "$HSH" -- rpm -i /.in/s.rpm && hsh-run "$HSH" -- sumargs 1 2 3 | diff - "$CK/sumargs.expected"
}

# --- Задание 6. Выбор проекта и препятствия к сборке ---
t6_absent() {
    [ ! -s "$LG/t6-apt-search.txt" ] && { ! command -v apt-cache > /dev/null || [ -z "$(apt-cache search -n '^nyancat$')" ]; }
}
t6_license() {
    grep -qx 'License: NCSA' "$PR/nyancat.spec" && grep -q 'Developed by' "$LG/t6-license.txt" &&
        grep -q 'deal with the Software' "$LG/t6-license.txt"
}
t6_trial() {
    grep -q "cannot create regular file '/usr/bin/nyancat': Permission denied" "$LG/t6-trial.txt" &&
        grep -Eq '^-[[:space:]]+install src/nyancat /usr/bin' "$PR"/0002-*.patch && grep -Eq '^-[[:space:]]+gzip -9' "$PR"/0002-*.patch &&
        grep -Eq '^-CFLAGS[[:space:]]+\?= -g -Wall' "$PR"/0001-*.patch
}
t6_providers() { for f in /usr/bin/make /usr/bin/gcc /usr/bin/install /usr/bin/gzip; do rpm -q --whatprovides "$f" || return 1; done; }
t6_gear() {
    git clone -q "$GEAR_URL" ng && [ -s ng/.gear/rules ] && [ -s ng/nyancat.spec ] && upstream && mkdir up &&
        tar xzf up.tgz -C up && diff -r up/nyancat-1.5.2 ng/nyancat && [ "$(git -C ng tag -l)" = 1.5.2-alt1 ]
}

# --- Задание 7. Адаптация, сборка, проверка ---
t7_order() {
    [ "$(grep '^Patch[0-9]*:' "$PR/nyancat.spec" | awk '{print $2}' | paste -sd' ')" = "$(cd "$PR" && printf '%s\n' 0*.patch | paste -sd' ')" ] &&
        grep -q '^%autopatch -p2' "$PR/nyancat.spec" && grep -q '^%check' "$PR/nyancat.spec" &&
        for p in "$PR"/0*.patch; do cmp "$p" "ng/$(basename "$p")" || return 1; done && cmp "$PR/nyancat.spec" ng/nyancat.spec
}
t7_patches() {
    [ "$(grep -c '^+ /usr/bin/patch -p2' "$LG/t7-patch-stage.txt")" -eq 3 ] && ! grep -Eq 'FAILED|\.rej' "$LG/t7-gear-hsh.log" &&
        upstream && mkdir ap && tar xzf up.tgz -C ap && cd ap/nyancat-1.5.2 &&
        for p in "$PR"/0*.patch; do patch -p2 -s --batch < "$p" || return 1; done && [ -z "$(find . -name '*.rej')" ]
}
t7_fhs() {
    grep -qx /usr/bin/nyancat "$LG/t7-files.txt" && grep -qx /usr/share/man/man1/nyancat.1.xz "$LG/t7-files.txt" &&
        ! grep -Ev '^/usr/(bin/|share/(man/|doc/nyancat-1.5.2))' "$LG/t7-files.txt"
}
t7_testscript() {
    sh -n "$CK/nyancat-test.sh" && [ "$(wc -l < "$CK/nyancat-frame.expected")" -eq 25 ] &&
        grep -qx 'nyancat-test: OK' "$LG/t7-functional.txt" && grep -qx 'rc=0' "$LG/t7-functional.txt"
}
t7_build() {
    cd ng && retry gear-hsh -v --packager="$PACKAGER" "$HSH" > ../n.log 2>&1 &&
        [ "$(grep -c '^+ /usr/bin/patch -p2' ../n.log)" -eq 3 ] && ! grep -q FAILED ../n.log &&
        [ "$(rpm -qp --qf '%{NAME}-%{VERSION}-%{RELEASE}' "$RPMS/$NVR.$(uname -m).rpm")" = "$NVR" ] &&
        { ! command -v sisyphus_check > /dev/null || sisyphus_check --no-check=gpg --files "$RPMS/$NVR.$(uname -m).rpm"; }
}
t7_install() {
    retry hsh --initroot-only --packager="$PACKAGER" "$HSH" > /dev/null 2>&1 &&
        retry hsh-install "$HSH" nyancat util-linux > i.log 2>&1 && ! grep -Eqi 'unmet|error' i.log &&
        cp "$CK/nyancat-test.sh" "$CK/nyancat-frame.expected" "$HSH/chroot/.in/" &&
        hsh-run --mountpoints=/dev/pts "$HSH" -- sh -c 'cd /tmp && sh /.in/nyancat-test.sh nyancat' | grep -qx 'nyancat-test: OK'
}

# --- Задание 8. Публикация ---
t8_readme() {
    for s in 'Задание 1' 'Задание 4' 'Лицензия' 'Зависимости' 'Патчи' 'Обновление' 'Выводы по курсу'; do
        grep -q "$s" "$LAB/README.md" || return 1
    done && grep -qF "${GEAR_URL%.git}" "$LAB/README.md" && [ -s "$PR/README.md" ]
}
t8_tags() {
    timeout 60 git ls-remote --tags "$REPO_URL" | grep -q 'refs/tags/lab10$' &&
        timeout 60 git ls-remote --tags "$GEAR_URL" | grep -q 'refs/tags/1.5.2-alt1$'
}

if have_net; then NET=true; else NET=false; fi
if have_hsh && $NET; then HN=true; else HN=false; fi
echo "Каталог работы: $LAB; сеть: $NET; hasher и сеть: $HN"
echo "== Задание 1. Форматы описания различий"
check "1.1 четыре формата: построчный, ed, контекстный, унифицированный" t1_formats
check "1.2 наложение two.diff даёт new.txt (cmp)" t1_apply
check "1.3 обратное наложение возвращает orig.txt (cmp)" t1_reverse
check "1.4 в описании двух изменений ровно два блока" t1_hunks
echo "== Задание 2. Наложение и неточный контекст"
check "2.1 на исходную версию - без неточности и смещения" t2_clean
check "2.2 на сдвинутый контекст - fuzz 1, offset 1" t2_fuzz
check "2.3 на разрушенный контекст - .rej и ненулевой код" t2_reject
check "2.4 ручное внесение по .rej даёт ожидаемый файл" t2_manual
check "2.5 --dry-run не меняет файл, -b сохраняет копию" t2_dryrun
echo "== Задание 3. Операции над патчами"
check "3.1 combinediff a+b = последовательное наложение" t3_combine
check "3.2 отменённое изменение не попало в объединение трёх" t3_cancel
check "3.3 испорченный патч отвергается, после rediff применяется" t3_rediff
check "3.4 перечень файлов патча; выделенная часть меняет один файл" t3_files
echo "== Задание 4. Патчи средствами git"
check "4.1 git-патч: diff --git, index, new file mode; в обычном их нет" t4_compare
check "4.2 откат и git apply дают дерево отменённого коммита" t4_roundtrip
check "4.3 git apply отклоняет сдвинутый контекст, patch - с fuzz" t4_strict
check "4.4 format-patch/am: те же коммиты, авторы, сообщения" t4_am
echo "== Задание 5. Патч в структуре пакета"
check "5.1 авторские исходники в gear не изменены, правила экспорта" t5_rule
check "5.2 -p1 не находит файлы, -p2 применяется; spec объявляет патч" t5_strip
check "5.3 в журналах: отказ при -p1, этап наложения при -p2" t5_logs
check "5.4 программа с патчем выводит эталон" t5_result
when $HN "5.5 пакет из gear: установка в hasher и вывод = эталону" t5_package
echo "== Задание 6. Итоговый проект: выбор и анализ"
check "6.1 nyancat отсутствует в репозитории дистрибутива" t6_absent
check "6.2 лицензия NCSA по тексту условий распространения" t6_license
check "6.3 пробная сборка: отказ install и места исправления" t6_trial
check "6.4 недостающие инструменты предоставляются пакетами" t6_providers
when $NET "6.5 gear-репозиторий: авторские исходники = архиву 1.5.2" t6_gear
echo "== Задание 7. Итоговый проект: адаптация и сборка"
when $NET "7.1 патчи объявлены по порядку, совпадают с gear" t7_order
when $NET "7.2 все патчи применяются к 1.5.2 без отвергнутых блоков" t7_patches
check "7.3 файлы пакета по иерархии каталогов" t7_fhs
check "7.4 сценарий функциональной проверки и протокол" t7_testscript
when $HN "7.5 сборка из клона gear: $NVR, sisyphus_check" t7_build
when $HN "7.6 установка в чистый chroot и функциональная проверка" t7_install
echo "== Задание 8. Публикация"
check "8.1 README: разделы отчёта и адрес gear-репозитория" t8_readme
when $NET "8.2 теги lab10 и 1.5.2-alt1 опубликованы" t8_tags
echo "ИТОГО: пройдено $pass, не пройдено $fail, пропущено $skip"
[ "$fail" -eq 0 ]
