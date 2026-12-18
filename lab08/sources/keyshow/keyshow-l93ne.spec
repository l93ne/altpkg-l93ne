%def_enable keypad

Name: keyshow-l93ne
Version: 1.0
Release: alt1
Summary: Show the code and the name of a pressed key in a curses window
License: GPL-3.0-or-later
Group: Terminals
Url: https://github.com/l93ne/keyshow-l93ne
Source: %name-%version.tar

BuildRequires: libncursesw-devel

%description
keyshow draws a framed curses window and shows the code and the name of
every pressed key. With keypad mode enabled (default) function keys are
recognized and shown by name; without it the ESC byte of a function key
sequence ends the program.

%prep
%setup

%build
%autoreconf
%configure %{subst_enable keypad}
%make_build

%install
%makeinstall_std

%check
%make_build check

%files
%_bindir/keyshow

%changelog
* Fri Dec 18 2026 l93ne <l93ne@altlinux.org> 1.0-alt1
- Initial build.
