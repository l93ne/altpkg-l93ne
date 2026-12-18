# Профиль конфигурации hashsum
AC_PREREQ([2.71])
AC_INIT([hashsum-l93ne], [1.0], [https://github.com/l93ne/altpkg-l93ne/issues])
AM_INIT_AUTOMAKE([foreign -Wall])
AC_CONFIG_SRCDIR([hashsum.c])
AC_CONFIG_HEADERS([config.h])
AC_PROG_CC

# обязательная зависимость: библиотека хеш-сумм
AC_CHECK_LIB([rhash], [rhash_msg], [],
             [AC_MSG_ERROR([library rhash not found, install librhash-devel])])
AC_CHECK_HEADER([rhash.h], [], [AC_MSG_ERROR([rhash.h not found, install librhash-devel])])

# необязательная зависимость: readline; --without-readline отключает её даже при наличии
AC_ARG_WITH([readline],
    AS_HELP_STRING([--without-readline], [read commands with getline instead of readline]),
    [], [with_readline=check])
AS_IF([test "x$with_readline" != xno],
      [AC_CHECK_LIB([readline], [readline],
                    [LIBS="-lreadline $LIBS"
                     AC_DEFINE([HAVE_LIBREADLINE], [1], [Define if readline is used.])],
                    [AS_IF([test "x$with_readline" = xyes],
                           [AC_MSG_ERROR([--with-readline given, but readline not found])])])])

AC_CONFIG_FILES([Makefile])
AC_OUTPUT
