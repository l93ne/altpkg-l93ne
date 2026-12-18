# Профиль greet-l93ne: исходники в src/, переводы в po/ (gettext, внешняя библиотека libintl из glibc)
AC_PREREQ([2.71])
AC_INIT([greet-l93ne], [1.0], [https://github.com/l93ne/greet-l93ne/issues])
AM_INIT_AUTOMAKE([foreign -Wall])
AC_CONFIG_SRCDIR([src/greet.c])
AC_CONFIG_HEADERS([config.h])
AC_CONFIG_MACRO_DIRS([m4])
AC_PROG_CC

# поддержка переводов: внешняя система gettext, требуемая версия, перечень языков
AM_GNU_GETTEXT([external])
AM_GNU_GETTEXT_VERSION([0.21])
AM_GNU_GETTEXT_REQUIRE_VERSION([0.21])
ALL_LINGUAS="ru"
AC_DEFINE_UNQUOTED([GETTEXT_PACKAGE], ["$PACKAGE"], [Gettext domain name.])

# дополнительная функциональность: строка прощания
AC_ARG_ENABLE([farewell],
    AS_HELP_STRING([--enable-farewell], [print an extra farewell line]),
    [], [enable_farewell=no])
AS_IF([test "x$enable_farewell" = xyes],
      [AC_DEFINE([FAREWELL], [1], [Define to print the extra farewell line.])])

AC_CONFIG_FILES([Makefile src/Makefile po/Makefile.in])
AC_OUTPUT
