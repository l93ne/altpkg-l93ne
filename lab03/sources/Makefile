# Проект params: три варианта исполняемого файла
#   params        - компоновка непосредственно из объектных файлов
#   params-static - со статической библиотекой libparams.a
#   params-shared - с динамической библиотекой libparams.so.1
CFLAGS     = -Wall -O2
# U - настоящие даты членов архива (ar в ALT по умолчанию детерминированный, D)
ARFLAGS    = -rvU
SHELL      = /bin/bash

OBJS       = main.o output.o counter.o
LIBOBJS    = output.o counter.o
PICOBJS    = $(LIBOBJS:.o=.pic.o)
SONAME     = libparams.so.1
PROGS      = params params-static params-shared
LIBS       = libparams.a $(SONAME) libparams.so
TESTOUT    = $(foreach p,$(PROGS),$(p)-0.out $(p)-1.out $(p)-3.out)
CLEANFILES = $(OBJS) $(PICOBJS)
DISTFILES  = $(CLEANFILES) $(LIBS) $(PROGS) $(TESTOUT)

all: $(PROGS)

params: $(OBJS)
	$(CC) $(LDFLAGS) -o $@ $^ $(LDLIBS)

# --- статическая библиотека: встроенное правило для членов архива (a(m): m) ---
libparams.a: libparams.a($(LIBOBJS))
# объектные файлы членов архива make считает промежуточными и удаляет; они нужны для params
.SECONDARY: $(LIBOBJS)

params-static: main.o libparams.a
	$(CC) $(LDFLAGS) -o $@ main.o -L. -Wl,-Bstatic -lparams -Wl,-Bdynamic $(LDLIBS)

# --- динамическая библиотека: модули перекомпилируются с -fPIC ---
%.pic.o: %.c
	$(CC) $(CFLAGS) -fPIC -c -o $@ $<

$(SONAME): $(PICOBJS)
	$(CC) $(LDFLAGS) -shared -Wl,-soname,$(SONAME) -o $@ $^

libparams.so: $(SONAME)
	ln -sf $< $@

params-shared: main.o libparams.so
	$(CC) $(LDFLAGS) -o $@ main.o -L. -lparams $(LDLIBS)

# все модули включают project.h
$(OBJS) $(PICOBJS): project.h

# запуск варианта с динамической библиотекой без установки
run-shared: params-shared
	LD_LIBRARY_PATH=. ./params-shared one two three

# --- функциональный тест ---
# каждый вариант запускается без параметров, с одним и с тремя параметрами;
# оба потока и код возврата пишутся в свой файл; exec -a params подставляет
# одинаковое argv[0], чтобы имя файла не влияло на текст справки.
# Цель не пересобирает варианты, а проверяет их в том виде, в каком они есть:
# так видно расхождение, если после правки модуля пересобран только один вариант.
test:
	@for p in $(PROGS); do [ -x $$p ] || { echo "test: $$p is not built, run make first" >&2; exit 2; }; done; \
	export LD_LIBRARY_PATH=.; \
	for p in $(PROGS); do \
	  (exec -a params ./$$p) > $$p-0.out 2>&1; echo "rc=$$?" >> $$p-0.out; \
	  (exec -a params ./$$p one) > $$p-1.out 2>&1; echo "rc=$$?" >> $$p-1.out; \
	  (exec -a params ./$$p one two three) > $$p-3.out 2>&1; echo "rc=$$?" >> $$p-3.out; \
	done; \
	rc=0; \
	for n in 0 1 3; do \
	  cmp params-$$n.out params-static-$$n.out || rc=1; \
	  cmp params-$$n.out params-shared-$$n.out || rc=1; \
	  cmp params-static-$$n.out params-shared-$$n.out || rc=1; \
	done; \
	if [ $$rc = 0 ]; then echo "test: 9 outputs, all pairs match"; else echo "test: outputs differ"; fi; \
	exit $$rc

.PHONY: all test run-shared clean distclean
clean:
	rm -f $(CLEANFILES)

distclean: clean
	rm -f $(DISTFILES)
