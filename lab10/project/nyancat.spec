Name: nyancat
Version: 1.5.2
Release: alt1
Summary: Nyan Cat animation in the terminal
License: NCSA
Group: Games/Other
Url: https://github.com/klange/nyancat
Source: %name-%version.tar
# Patches are applied in order: build, file placement, functional change.
# They were made by git format-patch in a repository where the sources live
# in nyancat/, so paths like a/nyancat/src/Makefile need two components stripped (-p2).
Patch1: 0001-src-Makefile-keep-project-warnings-with-distribution.patch
Patch2: 0002-Makefile-install-into-DESTDIR-using-standard-directo.patch
Patch3: 0003-Add-v-version-option.patch

%description
nyancat renders the classic Nyan Cat animation in the terminal using
ANSI colors (or plain characters for VT220 and similar terminals).
It can also serve the animation over telnet.

%prep
%setup
%autopatch -p2

%build
%make_build CFLAGS="%optflags"

%install
%makeinstall_std prefix=%_prefix mandir=%_mandir

%check
./src/nyancat --version | grep -qx 'nyancat %version'

%files
%doc README.md CHANGELOG
%_bindir/nyancat
%_man1dir/nyancat.1*

%changelog
* Fri Dec 18 2026 l93ne <l93ne@altlinux.org> 1.5.2-alt1
- Initial build for ALT.
- Keep upstream warning flags together with distribution CFLAGS.
- Install into DESTDIR using standard directories, leave man page compression to rpm.
- Add -v/--version option.
