# range.gdb - значения только для элементов последовательности с номерами 3..6 (count от 0).
set pagination off
set confirm off
define show-element
  printf "@@ element %d = %ld\n", count, value
end
break gen.c:11 if count >= 3 && count <= 6
commands
  silent
  show-element
  continue
end
run 0 20 2 > /dev/null
printf "@@ exit code %d\n", $_exitcode
quit
