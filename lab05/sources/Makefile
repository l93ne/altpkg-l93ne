# Лабораторная работа № 5: сборка с отладочными ключами и проверка сценариями gdb
CC       = cc
CFLAGS   = -O0 -g -Wall -Wextra
GDB      = gdb --batch --quiet -nx
CHECKDIR = ../check
OUT      = trace.out range.out

all: aprog bug

aprog: aprog.c gen.c gen.h
	$(CC) $(CFLAGS) -o $@ aprog.c gen.c

bug: bug.c
	$(CC) $(CFLAGS) -o $@ bug.c

bug-fixed: bug.c
	$(CC) $(CFLAGS) -DFIXED -o $@ bug.c

# Сценарии отладчика: значимые строки помечены префиксом @@, остальное - служебный вывод gdb.
# Параметры программы и перенаправление её вывода в /dev/null заданы в сценарии (run 0 20 2 > /dev/null).
%.out: gdb/%.gdb aprog
	$(GDB) -x $< ./aprog > $*.log 2>&1
	grep '^@@' $*.log > $@

check: $(OUT)
	diff trace.out $(CHECKDIR)/trace.expected
	diff range.out $(CHECKDIR)/range.expected
	@echo "gdb check: OK"

.PHONY: all check clean
clean:
	rm -f aprog bug bug-fixed *.o *.so *.out *.log
