#!/bin/sh
# Тест: суммы hashsum для файла и строки совпадают с md5sum, sha1sum, sha256sum (hex и base64).
set -e
d=$(dirname "$0")
f=$d/commands
for a in md5 sha1 sha256; do
    want=$(${a}sum < "$f" | cut -d' ' -f1)
    got=$(echo "$a $f" | ./hashsum)
    [ "$got" = "$want" ]
    want64=$(${a}sum < "$f" | cut -d' ' -f1 | xxd -r -p | base64)
    A=$(echo "$a" | tr 'a-z' 'A-Z')
    got64=$(echo "$A $f" | ./hashsum)
    [ "$got64" = "$want64" ]
    want_s=$(printf '%s' 'hello world' | ${a}sum | cut -d' ' -f1)
    got_s=$(printf '%s "hello world\n' "$a" | ./hashsum)
    [ "$got_s" = "$want_s" ]
done
