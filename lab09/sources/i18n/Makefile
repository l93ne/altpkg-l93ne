# Цепочка: исходный текст -> шаблон -> файл перевода -> скомпилированный перевод
DOMAIN    = greet-l93ne
LOCALEDIR = $(CURDIR)/locale
CFLAGS    = -Wall -DDOMAIN=\"$(DOMAIN)\" -DLOCALEDIR=\"$(LOCALEDIR)\"
MO        = locale/ru/LC_MESSAGES/$(DOMAIN).mo

all: greet $(MO)

greet: greet.c
	$(CC) $(CFLAGS) -o $@ $<

$(DOMAIN).pot: greet.c
	xgettext --keyword=_ --keyword=ngettext:1,2 --add-comments=TRANSLATORS --package-name=$(DOMAIN) -o $@ $<

ru.po: $(DOMAIN).pot
	msgmerge -U $@ $<
	touch $@

$(MO): ru.po
	mkdir -p $(dir $@)
	msgfmt --check -o $@ $<

.PHONY: all clean
clean:
	rm -rf greet locale $(DOMAIN).pot ru.po~
