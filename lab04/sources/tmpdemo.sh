#!/bin/bash
# tmpdemo.sh - временный файл с гарантированным удалением.
#   tmpdemo.sh ok        штатное завершение
#   tmpdemo.sh fail      завершение по ошибке (код 1)
#   tmpdemo.sh sleep N   работа N секунд: можно прервать ^C (SIGINT) или kill (SIGTERM)
# Имя временного файла записывается в ${TMPDEMO_NAME:-/tmp/tmpdemo.name}, чтобы проверить его отсутствие.
set -u

tmp=$(mktemp) || exit 1
# EXIT срабатывает при любом выходе из сценария; сигналы переводим в exit, чтобы сработал EXIT
trap 'rm -f -v "$tmp" >&2' EXIT
trap 'echo "SIGINT" >&2; exit 130' INT
trap 'echo "SIGTERM" >&2; exit 143' TERM

echo "$tmp" > "${TMPDEMO_NAME:-/tmp/tmpdemo.name}"
echo "pid $$, временный файл $tmp"
ls -l "$tmp"

date > "$tmp"
uname -a >> "$tmp"
echo "строк во временном файле: $(wc -l < "$tmp")"

case "${1:-ok}" in
    ok) echo "штатное завершение" ;;
    fail) echo "ошибка" >&2; false; exit 1 ;;
    sleep) sleep "${2:-60}" & wait $! ;;
esac
