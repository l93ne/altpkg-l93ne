bin_PROGRAMS = keyshow
keyshow_SOURCES = keyshow.c
AM_CFLAGS = -Wall

# Тест - произвольный исполняемый файл; ненулевой код возврата - тест не пройден.
TESTS = tests/notty.sh
EXTRA_DIST = tests/notty.sh

# Очистка рабочего дерева средствами git: удаляет все файлы, попадающие под .gitignore
# (порождённые autotools, configure и make), в отличие от clean/distclean, которые не трогают
# файлы, созданные autoreconf (configure, Makefile.in, aclocal.m4...).
gitclean:
	cd $(top_srcdir) && git clean -dfX .

.PHONY: gitclean
