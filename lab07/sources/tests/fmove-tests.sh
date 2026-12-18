#!/bin/bash
# Тесты fmove: для каждой ситуации - код возврата, сообщение (без путей) и состояние файлов.
# Запуск из каталога sources (make test). Строки формата:
#   <номер> <ситуация>: rc=<код> src=<есть|нет> dst=<есть|нет|=src> msg=<системное сообщение>
cd "$(dirname "$0")/.." || exit 2
F=$PWD/fmove
NU=$PWD/nounlink.so
export LC_ALL=C

setup() { rm -rf run && mkdir -p run/out && cd run && printf 'line 1\nline 2\n' > src.txt && cp src.txt orig.txt; }
state() {
    local s=no d=no
    [ -e src.txt ] && s=yes
    if [ -e out/dst.txt ]; then
        if cmp -s out/dst.txt orig.txt; then d='=src'; else d=yes; fi
    fi
    echo "src=$s dst=$d"
}
report() {
    local rc=$1 msg
    msg=$(sed -n 's/^fmove: [a-z]* [^:]*: //p' err | head -n 1)
    [ -z "$msg" ] && msg=$(head -n 1 err)
    printf '%s %s: rc=%s %s msg=%s\n' "$2" "$3" "$rc" "$(state)" "${msg:--}"
    cd ..
}

setup; "$F" > /dev/null 2> err; report $? 1 "no arguments"
setup; rm src.txt; "$F" src.txt out/dst.txt 2> err; report $? 2 "missing source"
setup; chmod 000 src.txt; "$F" src.txt out/dst.txt 2> err; r=$?; chmod 644 src.txt; report $r 3 "source not readable"
setup; chmod 555 out; "$F" src.txt out/dst.txt 2> err; r=$?; chmod 755 out; report $r 4 "target dir not writable"
setup; "$F" src.txt out/dst.txt 2> err; report $? 5 "success"
setup; echo old > out/dst.txt; "$F" src.txt out/dst.txt 2> err; report $? 6 "target exists, replaced"
setup; strace -o /dev/null -e inject=read:error=EIO:when=2 "$F" src.txt out/dst.txt 2> err; report $? 7 "read error (injected)"
setup; strace -o /dev/null -e inject=write:error=ENOSPC:when=1 "$F" src.txt out/dst.txt 2> err; report $? 8 "write error (injected)"
setup; strace -o /dev/null -e inject=close:error=EIO:when=4 "$F" src.txt out/dst.txt 2> err; report $? 9 "close error (injected)"
setup; strace -o /dev/null -e inject=unlink:error=EACCES "$F" src.txt out/dst.txt 2> err; report $? 10 "unlink error (injected)"
setup; mv src.txt keep-src.txt; cp keep-src.txt orig.txt
LD_PRELOAD=$NU "$F" keep-src.txt out/dst.txt 2> err; r=$?; mv keep-src.txt src.txt 2> /dev/null; report $r 11 "nounlink: name with keep"
setup; LD_PRELOAD=$NU "$F" src.txt out/dst.txt 2> err; report $? 12 "nounlink: other name"
rm -rf run
