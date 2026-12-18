# fileops: программа и проверка с внедрением ошибок средствами strace
CC      ?= cc
CFLAGS  ?= -O2 -g
override CFLAGS += -Wall -Wextra
PREFIX  ?= /usr
BINDIR  ?= $(PREFIX)/bin
STRACE  ?= strace
T       = tests

all: fileops

fileops: fileops.c
	$(CC) $(CFLAGS) -o $@ $<

# Каждый тест: вывод программы (файл LOG) + код возврата; для теста 4 к нему добавляется
# признак завершения из протокола strace (программа погибает от сигнала).
check: fileops
	@rm -rf run && mkdir run
	@cd run && ../fileops 1.out 5; echo "rc=$$?" >> 1.out
	@cd run && $(STRACE) -o 2.trace -e inject=read:error=EIO:when=2 ../fileops 2.out 5; echo "rc=$$?" >> 2.out
	@cd run && $(STRACE) -o 3.trace -e inject=lseek:signal=SIGUSR1 -e inject=unlink:retval=0:signal=SIGUSR2 \
	    ../fileops 3.out 5; echo "rc=$$?" >> 3.out; ls op*.tmp >> 3.out
	@cd run && $(STRACE) -o 4.trace -e inject=rt_sigaction:error=EINVAL:when=2 -e inject=unlink:signal=SIGUSR2:when=2 \
	    ../fileops 4.out 5; echo "rc=$$?" >> 4.out; grep -o '+++ killed by SIG[A-Z0-9]* +++' 4.trace >> 4.out
	@for n in 1 2 3 4; do \
	  echo "test $$n:"; diff run/$$n.out $(T)/$$n.expected || exit 1; \
	done; echo "fileops check: 4 tests passed"

install: fileops
	install -D -m 755 fileops $(DESTDIR)$(BINDIR)/fileops

.PHONY: all check install clean
clean:
	rm -rf fileops run
