# Начальная настройка gdb для каталога проекта: загружается, только если каталог
# разрешён параметром auto-load safe-path (например, add-auto-load-safe-path в ~/.gdbinit).
set pagination off
define aprog-info
  echo aprog: arithmetic progression generator, sources gen.c aprog.c\n
  info breakpoints
end
document aprog-info
Print a short description of the project and the list of breakpoints.
end
