#!/bin/sh -e
# Формирует архив исходных текстов params-l93ne-1.0.tar.gz в каталоге $1 (по умолчанию - текущий).
name=params-l93ne-1.0
src=$(cd "$(dirname "$0")" && pwd)
out=$(cd "${1:-.}" && pwd)
tmp=$(mktemp -d)
mkdir "$tmp/$name"
cp "$src/main.c" "$src/output.c" "$src/counter.c" "$src/project.h" "$src/Makefile" "$tmp/$name/"
tar -C "$tmp" -czf "$out/$name.tar.gz" "$name"
rm -rf "$tmp"
echo "$out/$name.tar.gz"
