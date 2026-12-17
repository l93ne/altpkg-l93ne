# Лабораторная работа № 6: программы rgrep, rgroups, rsubst и проверка по штатным grep -E и sed -E
CC      ?= cc
CFLAGS  ?= -O2 -g
override CFLAGS += -Wall -Wextra
PREFIX  ?= /usr
BINDIR  ?= $(PREFIX)/bin
DATA    ?= data.txt
PROGS   = rgrep rgroups rsubst

# выражения для сравнения rgrep с grep -E (по одному в строке)
EXPRS   = tests/grep.exprs
# случаи для сравнения rsubst с sed -E: строка "выражение<TAB>подстановка<TAB>исходная строка"
CASES   = tests/subst.cases

all: $(PROGS)

rgrep: rgrep.c
	$(CC) $(CFLAGS) -o $@ $<

rgroups: rgrep.c
	$(CC) $(CFLAGS) -DGROUPS -o $@ $<

rgrep-nofree: rgrep.c
	$(CC) $(CFLAGS) -DNOFREE -o $@ $<

rsubst: rsubst.c
	$(CC) $(CFLAGS) -o $@ $<

check: all
	@n=0; while IFS= read -r e; do \
	  n=$$((n + 1)); \
	  ./rgrep "$$e" < $(DATA) > rgrep.out; grep -E -- "$$e" $(DATA) > grep.out; \
	  diff rgrep.out grep.out > /dev/null || { echo "rgrep differs: $$e"; exit 1; }; \
	done < $(EXPRS); echo "rgrep = grep -E: $$n expressions"
	@n=0; while IFS='	' read -r e r s; do \
	  n=$$((n + 1)); \
	  a=$$(./rsubst "$$e" "$$r" "$$s"); b=$$(printf '%s\n' "$$s" | sed -E "s/$$e/$$r/"); \
	  [ "$$a" = "$$b" ] || { echo "rsubst differs: s/$$e/$$r/ on '$$s': '$$a' vs '$$b'"; exit 1; }; \
	done < $(CASES); echo "rsubst = sed -E: $$n cases"
	@rm -f rgrep.out grep.out

# в пакет устанавливаются две программы поиска; rsubst - учебная программа задания 6
install: rgrep rgroups
	install -D -m 755 rgrep $(DESTDIR)$(BINDIR)/rgrep
	install -D -m 755 rgroups $(DESTDIR)$(BINDIR)/rgroups

.PHONY: all check install clean
clean:
	rm -f $(PROGS) rgrep-nofree *.o *.out
