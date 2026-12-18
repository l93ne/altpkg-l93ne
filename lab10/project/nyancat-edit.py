#!/usr/bin/python3
"""nyancat-edit.py STEP DIR - внести одно из изменений сопровождающего в дерево nyancat-1.5.2.

  build    src/Makefile: флаги дистрибутива (CFLAGS) дополняют, а не заменяют флаги проекта
  install  Makefile: установка в $(DESTDIR) по стандартным каталогам, без ручного gzip man-страницы
  version  nyancat.c, nyancat.1: ключ -v/--version
"""
import sys
from pathlib import Path

step, d = sys.argv[1], Path(sys.argv[2])


def sub(path, old, new):
    p = d / path
    s = p.read_text(encoding="utf-8")
    if old not in s:
        sys.exit(f"{path}: pattern not found: {old[:40]!r}")
    p.write_text(s.replace(old, new, 1), encoding="utf-8")


if step == "build":
    sub("src/Makefile", "CFLAGS\t ?= -g -Wall -Wextra -std=c99 -pedantic -Wwrite-strings\n",
        "CFLAGS\t ?= -g\n# project warnings are kept when the build system passes its own CFLAGS\n"
        "override CFLAGS += -Wall -Wextra -std=c99 -pedantic -Wwrite-strings\n")
elif step == "install":
    sub("Makefile", "distdir = $(tarname)-$(version)\n",
        "distdir = $(tarname)-$(version)\nprefix ?= /usr\nbindir ?= $(prefix)/bin\nmandir ?= $(prefix)/share/man\n")
    sub("Makefile", "install: all\n\tinstall src/nyancat /usr/bin/${package}\n\tgzip -9 -c < nyancat.1 > /usr/share/man/man1/nyancat.1.gz\n",
        "install: all\n\tinstall -D -m 755 src/nyancat $(DESTDIR)$(bindir)/$(package)\n"
        "\tinstall -D -m 644 nyancat.1 $(DESTDIR)$(mandir)/man1/nyancat.1\n")
elif step == "version":
    sub("src/nyancat.c", "void usage(char * argv[]) {",
        "#ifndef NYANCAT_VERSION\n#define NYANCAT_VERSION \"1.5.2\"\n#endif\n\nvoid usage(char * argv[]) {")
    sub("src/nyancat.c", '"usage: %s [-hitn] [-f \\033[3mframes\\033[0m]\\n"',
        '"usage: %s [-hitnv] [-f \\033[3mframes\\033[0m]\\n"')
    sub("src/nyancat.c", '\t\t\t" -h --help       \\033[3mShow this help message.\\033[0m\\n",',
        '\t\t\t" -v --version    \\033[3mShow the program version and exit.\\033[0m\\n"\n'
        '\t\t\t" -h --help       \\033[3mShow this help message.\\033[0m\\n",')
    sub("src/nyancat.c", '\t\t{"help",       no_argument,       0, \'h\'},',
        '\t\t{"help",       no_argument,       0, \'h\'},\n\t\t{"version",    no_argument,       0, \'v\'},')
    sub("src/nyancat.c", '"eshiItnf:r:R:c:C:W:H:"', '"eshiItnvf:r:R:c:C:W:H:"')
    sub("src/nyancat.c", "\t\t\tcase 'n':", "\t\t\tcase 'v': /* Show version and exit */\n"
        "\t\t\t\tprintf(\"nyancat %s\\n\", NYANCAT_VERSION);\n\t\t\t\texit(0);\n\t\t\tcase 'n':")
    sub("nyancat.1", ".B nyancat [ \\-hitn ]", ".B nyancat [ \\-hitnv ]")
    man = (d / "nyancat.1").read_text(encoding="utf-8")
    i = man.index(".B \\-h, \\-\\-help")
    j = man.rfind(".TP", 0, i)
    man = man[:j] + ".TP\n.B \\-v, \\-\\-version\nShow the program version and exit.\n" + man[j:]
    (d / "nyancat.1").write_text(man, encoding="utf-8")
else:
    sys.exit(__doc__)
