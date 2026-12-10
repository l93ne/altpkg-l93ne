Name: params-l93ne
Version: 1.0
Release: alt1
Summary: Print command line parameters (multi-file project with libraries)
License: GPL-3.0-or-later
Group: Development/Other
Source: %name-%version.tar.gz

%description
Educational multi-file project. The program prints its command line
parameters, one per line with a number. The package contains two variants
of the program: params-static is linked with the static library of the
project, params-shared uses the shared library libparams.so.1.

%prep
%setup

%build
%make_build CFLAGS="%optflags -Wall"

%install
install -D -m 755 params-static %buildroot%_bindir/params-static
install -D -m 755 params-shared %buildroot%_bindir/params-shared
install -D -m 755 libparams.so.1 %buildroot%_libdir/libparams.so.1

%check
make test

%files
%_bindir/params-static
%_bindir/params-shared
%_libdir/libparams.so.1

%changelog
* Thu Dec 10 2026 l93ne <l93ne@altlinux.org> 1.0-alt1
- Initial build.
