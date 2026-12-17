Name: todo-l93ne
Version: 1.0
Release: alt1
Summary: Simple task list kept in the user's configuration directory
License: GPL-3.0-or-later
Group: Text tools
BuildArch: noarch
Source0: todo-l93ne

%description
todo-l93ne keeps a task list in ~/.config/todo-l93ne/tasks. Without
arguments it shows a dialog-based menu; with arguments (add, list, done)
it works non-interactively and prints the result to standard output.

%install
install -D -m755 %SOURCE0 %buildroot%_bindir/todo-l93ne

%files
%_bindir/todo-l93ne

%changelog
* Thu Dec 17 2026 l93ne <l93ne@altlinux.org> 1.0-alt1
- Initial build.
