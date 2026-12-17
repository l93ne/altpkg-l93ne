# trace.gdb - условная точка останова в цикле generate(): при каждом срабатывании
# стек вызовов и значения переменных, затем продолжение. Значимые строки начинаются с @@.
set pagination off
set confirm off
break gen.c:11 if value % 3 == 0
commands
  silent
  backtrace
  printf "@@ value=%ld count=%d step=%ld\n", value, count, step
  continue
end
run 0 20 2 > /dev/null
printf "@@ exit code %d\n", $_exitcode
quit
