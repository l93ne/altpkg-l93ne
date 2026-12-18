#!/usr/bin/python3
"""fill-po.py [--force] DICT PO - заполнить пустые переводы файла PO по словарю, сохранив комментарии и заголовок.

Словарь: строки "msgid<TAB>msgstr" (для форм множественного числа "msgid<TAB>форма0|форма1|форма2"),
перевод строки внутри значений записывается как \\n. Заполняются только пустые msgstr;
пометки fuzzy не трогаются. С --force перезаписываются и непустые переводы записей из словаря
(например, «угаданные» msgmerge неточные), а пометка fuzzy у таких записей снимается.
"""
import re
import sys


def unq(s):
    return s.encode().decode("unicode_escape").encode("latin-1").decode("utf-8")


def q(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


force = "--force" in sys.argv
args = [a for a in sys.argv[1:] if a != "--force"]
tr = {}
for line in open(args[0], encoding="utf-8"):
    if "\t" in line:
        k, v = line.rstrip("\n").split("\t", 1)
        tr[unq(k)] = [unq(x) for x in v.split("|")]

lines = open(args[1], encoding="utf-8").read().split("\n")
out, msgid, i = [], None, 0
while i < len(lines):
    ln = lines[i]
    m = re.match(r'^msgid "(.*)"$', ln)
    if m:
        msgid = unq(m.group(1))
        j = i + 1
        while j < len(lines) and lines[j].startswith('"'):      # продолжение msgid
            msgid += unq(lines[j][1:-1])
            j += 1
        out.extend(lines[i:j])
        i = j
        continue
    if force and msgid is None and ln.startswith("#,") and "fuzzy" in ln:
        # заглянуть вперёд: относится ли пометка к записи из словаря
        k = i + 1
        while k < len(lines) and not lines[k].startswith("msgid "):
            k += 1
        mm = re.match(r'^msgid "(.*)"$', lines[k]) if k < len(lines) else None
        if mm and unq(mm.group(1)) in tr:
            ln = ln.replace("fuzzy, ", "").replace(", fuzzy", "").replace("fuzzy", "")
            if ln.strip() == "#,":
                i += 1
                continue
    if ln == "":
        msgid = None
    m = re.match(r'^msgstr(\[(\d)\])? "(.*)"$', ln) if force else re.match(r'^msgstr(\[(\d)\])? ""$', ln)
    if m and msgid and msgid in tr and (i + 1 >= len(lines) or not lines[i + 1].startswith('"')):
        n = int(m.group(2) or 0)
        forms = tr[msgid]
        if n < len(forms):
            ln = ln[:ln.index('"')] + q(forms[n])
    out.append(ln)
    i += 1
open(args[1], "w", encoding="utf-8").write("\n".join(out))
