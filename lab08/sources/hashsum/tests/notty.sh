#!/bin/sh
# Тест: команды не с терминала - обрабатывается весь поток до конца ввода, вывод = эталону.
d=$(dirname "$0")
./hashsum < "$d/commands" > notty.out 2> notty.err
cat notty.err >> notty.out
diff notty.out "$d/notty.expected"
