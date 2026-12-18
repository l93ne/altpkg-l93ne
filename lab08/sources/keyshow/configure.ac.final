#                                               -*- Autoconf -*-
# Process this file with autoconf to produce a configure script.

AC_PREREQ([2.71])
AC_INIT([keyshow-l93ne], [1.0], [https://github.com/l93ne/keyshow-l93ne/issues])
AM_INIT_AUTOMAKE([foreign -Wall])
AC_CONFIG_SRCDIR([keyshow.c])
AC_CONFIG_HEADERS([config.h])

# Checks for programs.
AC_PROG_CC

# Checks for libraries.
# обязательная: при отсутствии конфигурация прерывается
AC_CHECK_LIB([ncursesw], [initscr], [],
             [AC_MSG_ERROR([library ncursesw not found, install libncursesw-devel])])
# необязательная: заведомо отсутствует, результат только фиксируется
AC_CHECK_LIB([nosuch_l93ne], [nosuch_function])

# Checks for header files.
AC_CHECK_HEADERS([unistd.h error.h])
AC_CHECK_HEADER([ncurses.h], [],
                [AC_MSG_ERROR([header ncurses.h not found, install libncursesw-devel])])

# Checks for library functions.
AC_FUNC_ERROR_AT_LINE

# Параметры сборки
AC_ARG_ENABLE([keypad],
    AS_HELP_STRING([--enable-keypad], [recognize function key sequences (keypad mode)]),
    [], [enable_keypad=no])
AS_IF([test "x$enable_keypad" = xyes],
      [AC_DEFINE([KEYPAD], [1], [Define to recognize function key sequences.])])
AC_ARG_WITH([margin],
    AS_HELP_STRING([--with-margin=N], [window margin from the screen edge (default 2)]),
    [margin=$withval], [margin=2])
AC_DEFINE_UNQUOTED([MARGIN], [$margin], [Window margin from the screen edge.])

AC_CONFIG_FILES([Makefile])
AC_OUTPUT
