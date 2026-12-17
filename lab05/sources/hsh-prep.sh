#!/bin/bash
# hsh-prep.sh - подготовка окружения hasher для отладки за один запуск:
#   создать окружение, если его нет; скопировать настройки разрешения имён;
#   установить недостающие пакеты; войти с монтированием /proc и /dev/pts.
#
#   hsh-prep.sh [-d КАТАЛОГ] [-p "ПАКЕТЫ"] [-r] [-n] [-c КОМАНДА]
#     -d, --dir      каталог окружения (по умолчанию ~/hasher)
#     -p, --packages дополнительные пакеты (к gdb), через пробел
#     -r, --rooter   войти от имени служебного суперпользователя
#     -n, --no-shell только подготовить, не входить
#     -c, --command  выполнить команду в окружении вместо интерактивной оболочки
set -eu

dir=$HOME/hasher
pkgs=gdb
rooter=
shell=yes
cmd=
mounts=/proc,/dev/pts

opts=$(getopt -o d:p:rnc:h -l dir:,packages:,rooter,no-shell,command:,help -n hsh-prep.sh -- "$@") || exit 2
eval set -- "$opts"
while :; do
    case "$1" in
        -d | --dir) dir=$2; shift 2 ;;
        -p | --packages) pkgs="$pkgs $2"; shift 2 ;;
        -r | --rooter) rooter=--rooter; shift ;;
        -n | --no-shell) shell=; shift ;;
        -c | --command) cmd=$2; shift 2 ;;
        -h | --help) sed -n '2,11s/^# \{0,1\}//p' "$0"; exit 0 ;;
        --) shift; break ;;
    esac
done

mkdir -p "$dir"
if [ -d "$dir/chroot/.host" ]; then
    echo "hsh-prep: окружение $dir уже есть, не пересоздаётся"
else
    echo "hsh-prep: создаю окружение $dir"
    hsh --initroot-only "$dir" > "$dir.log" 2>&1 || { echo "hsh-prep: ошибка, см. $dir.log" >&2; exit 1; }
fi

# разрешение имён: файлы хост-системы в /etc окружения
hsh-copy --rooter --workdir="$dir" /etc/resolv.conf /etc/hosts /etc/

# устанавливаются только отсутствующие пакеты
missing=
for p in $pkgs; do
    hsh-run "$dir" -- rpm -q "$p" > /dev/null 2>&1 || missing="$missing $p"
done
if [ -n "$missing" ]; then
    echo "hsh-prep: устанавливаю:$missing"
    # shellcheck disable=SC2086
    hsh-install "$dir" $missing > "$dir.log" 2>&1 || { echo "hsh-prep: ошибка, см. $dir.log" >&2; exit 1; }
else
    echo "hsh-prep: все пакеты уже установлены: $pkgs"
fi

[ -n "$shell" ] || exit 0
if [ -n "$cmd" ]; then
    # shellcheck disable=SC2086
    exec hsh-run $rooter --mountpoints="$mounts" "$dir" -- /bin/sh -c "$cmd"
fi
# shellcheck disable=SC2086
exec hsh-shell $rooter --mountpoints="$mounts" "$dir"
