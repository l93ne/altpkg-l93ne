# Лабораторная работа № 7: rnd + fakerand.so (LD_PRELOAD), fmove, nounlink.so, тесты fmove
CC      ?= cc
CFLAGS  ?= -O2 -g
override CFLAGS += -Wall -Wextra

all: rnd fakerand.so fmove nounlink.so

rnd: rnd.c
	$(CC) $(CFLAGS) -o $@ $<

rnd-static: rnd.c
	$(CC) $(CFLAGS) -static -o $@ $<

fakerand.so: fakerand.c
	$(CC) $(CFLAGS) -shared -fPIC -o $@ $<

fmove: fmove.c
	$(CC) $(CFLAGS) -o $@ $<

nounlink.so: nounlink.c
	$(CC) $(CFLAGS) -shared -fPIC -o $@ $< -ldl

# Тесты fmove по таблице "ситуация - код возврата - состояние файлов" (tests/fmove.cases).
# Каждый тест выполняется в чистом каталоге run/; вывод сверяется с tests/fmove.expected.
test: fmove nounlink.so
	@./tests/fmove-tests.sh > fmove.out 2>&1; diff fmove.out tests/fmove.expected && echo "fmove tests: all passed"

.PHONY: all test clean
clean:
	rm -rf rnd rnd-static fakerand.so fmove nounlink.so run fmove.out
