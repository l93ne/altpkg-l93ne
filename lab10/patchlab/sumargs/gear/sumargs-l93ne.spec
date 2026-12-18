Name: sumargs-l93ne
Version: 1.0
Release: alt1
Summary: Sum of integer command line arguments (patch demo)
License: GPL-3.0-or-later
Group: Development/Other
Source: %name-%version.tar
Patch1: sumargs-l93ne-1.0-stats.patch

%description
sumargs prints the sum of integer command line arguments. The package
applies a patch that adds the number of arguments and their mean value.

%prep
%setup
%autopatch -p2

%build
%make_build CFLAGS="%optflags"

%install
%makeinstall_std

%files
%_bindir/sumargs

%changelog
* Fri Dec 18 2026 l93ne <l93ne@altlinux.org> 1.0-alt1
- Initial build with the stats patch.
