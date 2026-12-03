"""Bundle the common UI catalog and the native fallback font subset."""

import base64
import csv
import os
import re
import struct
import subprocess
from pathlib import Path

HINDI = re.compile(r"[\u0900-\u097f]")
FORMATS = re.compile(r"%(?:%|[diufs]|\.\d+f)")


def native_catalogs(registry, translations):
    for index, language in enumerate(registry[1:], 1):
        code = language["code"]
        phrases = translations[code]
        rows = []
        for key, value in phrases.items():
            if any(ord(char) < 32 for char in key + value) or not key:
                raise ValueError(f"Invalid radio locale field for {code} / {key}")
            row = f"{key}\t{value}\n".encode("utf-8")
            if len(row) > 1536:
                raise ValueError(f"Radio locale row exceeds its read limit for {code} / {key}")
            rows.append(row)
        body = b"".join(rows)
        if len(body) > 96 * 1024 or len(rows) > 1024:
            raise ValueError(f"Radio locale exceeds its read limit for {code}")
        header = f"GTD LOCALE 1\t{code}\t{len(body)}\t{len(rows)}\n".encode("ascii")
        yield f"gtd-locale-{index:02d}.tsv", header + body


def languages(root):
    with (root / "tools/languages.tsv").open(encoding="utf-8", newline="") as handle:
        rows = list(csv.DictReader(handle, delimiter="|"))
    result, codes, aliases = [], set(), set()
    for row in rows:
        code, name, radio, family = (row[key] for key in ("Code", "Name", "Radio aliases", "Font"))
        radio = radio.split(",") if radio else []
        if (not re.fullmatch(r"[a-z][a-z0-9_]*", code) or code in codes or not name or not family
                or len(radio) != len(set(radio)) or aliases.intersection(radio)
                or any(not re.fullmatch(r"[a-z][a-z0-9_]*", alias) for alias in radio)):
            raise ValueError(f"Invalid or duplicate language registry entry for {code}")
        result.append({"code": code, "name": name, "radio": radio, "family": family})
        codes.add(code)
        aliases.update(radio)
    if not result or result[0]["code"] != "en" or len(result) > 100:
        raise ValueError("The language registry starts with English and supports up to 100 entries.")
    return result


def catalog(root, registry):
    with (root / "tools/locales.tsv").open(encoding="utf-8", newline="") as handle:
        reader = csv.reader(handle, delimiter="|")
        _, *codes = next(reader)
        if codes != [language["code"] for language in registry[1:]]:
            raise ValueError("Translation columns must match tools/languages.tsv in order.")
        translations = {locale: {} for locale in codes}
        keys = set()
        for key, *values in reader:
            if len(values) != len(codes):
                raise ValueError(f"Translation columns for {key}")
            lower = key.lower()
            if lower in keys:
                raise ValueError(f"Duplicate translation key for {key}")
            keys.add(lower)
            for locale, value in zip(codes, values):
                if not value:
                    continue
                if FORMATS.findall(key) != FORMATS.findall(value):
                    raise ValueError(f"Mismatched format for {locale} / {key}")
                translations[locale][lower] = value
    return translations


def native_font(root, build, font_cache, registry, translations):
    common = {chr(char) for char in range(32, 127)} | set("‘’“”–—…«»·×°éñ+")
    latin = registry[0]["family"]
    tokens = {token: latin for token in common}
    for language in registry:
        for word in language["name"].split():
            for token in ([word] if HINDI.search(word) else word):
                tokens.setdefault(token, language["family"])
    packs = [set(tokens) for _ in registry]
    for name in ("spanish.lua", *sorted(path.name for path in (root / "src/data").glob("*_es.lua"))):
        for char in (root / "src/data" / name).read_text(encoding="utf-8"):
            if ord(char) >= 128:
                tokens.setdefault(char, latin)
                packs[1].add(char)
    for index, language in enumerate(registry[1:], 1):
        locale, family = language["code"], language["family"]
        texts = list(translations[locale].values())
        if locale == "uk":
            texts.append((root / "src/data/uk_story.lua").read_text(encoding="utf-8"))
        for value in texts:
            for word in value.split():
                if HINDI.search(word):
                    tokens[word] = family
                    packs[index].add(word)
                else:
                    for char in word:
                        if ord(char) >= 128:
                            tokens.setdefault(char, family)
                            packs[index].add(char)
    request = build / "font-tokens.tsv"
    request.write_text("".join(f"{family}\t{token}\n" for token, family in sorted(tokens.items())), encoding="utf-8")
    csc = Path(os.environ["WINDIR"]) / "Microsoft.NET/Framework64/v4.0.30319/csc.exe"
    program = build / "gtd-fonts.exe"
    subprocess.run([str(csc), "/nologo", "/optimize+", "/reference:System.Drawing.dll", f"/out:{program}",
                    str(root / "tools/FontGlyphs.cs")], check=True)
    output = build / "font-glyphs.tsv"
    subprocess.run([str(program), str(request), str(output), str(font_cache)], check=True)
    glyphs = {}
    with output.open(encoding="utf-8") as handle:
        for row in handle:
            token, encoded = row.rstrip("\n").split("\t", 1)
            glyphs[token] = base64.b64decode(encoded)
    for index, keys in enumerate(packs):
        payload = bytearray()
        for token in sorted(keys):
            packed = glyphs[token]
            key = token.encode("utf-8")
            payload.extend(struct.pack("<BH", len(key), len(packed)))
            payload.extend(key)
            payload.extend(packed)
        if len(payload) > 96 * 1024:
            raise ValueError(f"Native font pack exceeds its read limit for {registry[index]['name']}")
        yield f"gtd-font-{index:02d}.bin", b"GTF1" + struct.pack("<IH", len(payload), len(keys)) + payload
