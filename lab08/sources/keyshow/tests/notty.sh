#!/bin/sh
# Тест: при стандартном вводе не с терминала keyshow выдаёт диагностику и код 1.
out=$(./keyshow < /dev/null 2>&1)
rc=$?
[ "$rc" -eq 1 ] && echo "$out" | grep -q 'standard input is not a terminal'
