CFLAGS ?= -O2 -g
override CFLAGS += -Wall
PREFIX ?= /usr
BINDIR ?= $(PREFIX)/bin

all: sumargs

sumargs: main.c
	$(CC) $(CFLAGS) -o $@ $^

install: sumargs
	install -D -m 755 sumargs $(DESTDIR)$(BINDIR)/sumargs

clean:
	rm -f sumargs

.PHONY: all install clean
