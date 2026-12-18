#!/bin/sh
# nyancat-test.sh [ПРОГРАММА] - функциональная проверка nyancat:
#   версия 1.5.2 и первый кадр в режиме VT220 на экране 80x24 совпадает с эталоном.
# Не зависит от каталога запуска; нужен script (util-linux) и псевдотерминал.
P=${1:-nyancat}
d=$(cd "$(dirname "$0")" && pwd)
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
"$P" --version | grep -qx 'nyancat 1.5.2' || { echo "nyancat-test: wrong version" >&2; exit 1; }
TERM=vt220 script -qec "stty rows 24 cols 80; $P -f 1 -n -s -e" "$t/s" > /dev/null < /dev/null
sed '1d;$d' "$t/s" | tr -d '\r' > "$t/frame"
if cmp -s "$t/frame" "$d/nyancat-frame.expected"; then
    echo "nyancat-test: OK"
else
    echo "nyancat-test: frame differs from the reference" >&2
    exit 1
fi
