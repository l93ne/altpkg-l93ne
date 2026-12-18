%def_disable farewell

Name: greet-l93ne
Version: 1.0
Release: alt1
Summary: Internationalized greeting program with Russian translation
License: GPL-3.0-or-later
Group: Text tools
Url: https://github.com/l93ne/greet-l93ne
Source: %name-%version.tar

BuildRequires: gettext-tools

%description
greet prints a few lines of text and the number of found files using
the correct plural forms. All messages are translated with gettext;
the package contains the Russian translation.

%prep
%setup

%build
%autoreconf
%configure %{subst_enable farewell}
%make_build

%install
%makeinstall_std

%files
%_bindir/greet
%_datadir/locale/*/LC_MESSAGES/%name.mo

%changelog
* Fri Dec 18 2026 l93ne <l93ne@altlinux.org> 1.0-alt1
- Initial build.
