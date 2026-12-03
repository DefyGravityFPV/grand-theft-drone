"""Check translated READMEs against the English source and maintain their language links."""

import argparse
import hashlib
from html import escape
from pathlib import Path
from posixpath import relpath
import re


TRANSLATION_DIR = Path("docs/readme")
LANGUAGES = {
    "README.md": ("English", "Languages"),
    "README.es.md": ("Español", "Idiomas"),
    "README.fr.md": ("Français", "Langues"),
    "README.de.md": ("Deutsch", "Sprachen"),
    "README.pt-BR.md": ("Português (Brasil)", "Idiomas"),
    "README.pl.md": ("Polski", "Języki"),
    "README.uk.md": ("Українська", "Мови"),
    "README.zh-CN.md": ("简体中文", "语言"),
    "README.zh-TW.md": ("繁體中文", "語言"),
    "README.ja.md": ("日本語", "言語"),
    "README.ko.md": ("한국어", "언어"),
    "README.hi.md": ("हिन्दी", "भाषाएँ"),
}
LANGUAGE_PICKER = re.compile(
    r'\A<!-- readme-language-picker:start -->\n.*?\n<!-- readme-language-picker:end -->\n*'
    r'|\A<p align="center">(?=[^\n]*href="README(?:\.[^"\n]+)?\.md")[^\n]*</p>\n\n',
    re.DOTALL,
)


def readme_path(file):
    return Path(file) if file == "README.md" else TRANSLATION_DIR / file


def language_picker(current):
    current_dir = readme_path(current).parent.as_posix()
    current_name, label = LANGUAGES[current]
    links = []
    for file, (name, _) in LANGUAGES.items():
        if file == current:
            links.append(f"<strong>{escape(name)}</strong>")
        else:
            target = relpath(readme_path(file).as_posix(), current_dir)
            links.append(f'<a href="{target}">{escape(name)}</a>')
    return "\n".join([
        "<!-- readme-language-picker:start -->",
        "<details>",
        f"<summary>🌐 {escape(label)} · <strong>{escape(current_name)}</strong></summary>",
        "",
        f'<p>{" · ".join(links)}</p>',
        "</details>",
        "<!-- readme-language-picker:end -->",
        "",
        "",
    ])


def readme_parts(document):
    marker = ""
    if document.startswith("<!-- Source README.md SHA256: "):
        line, _, document = document.partition("\n")
        marker = line + "\n\n"
        document = document.lstrip("\n")
    picker = LANGUAGE_PICKER.match(document)
    if picker:
        return marker, picker[0], document[picker.end():]
    return marker, "", document


def warn(file, message):
    print(f"::warning file={file},line=1::{message}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--source-hash", action="store_true", help="Print the hash for a reviewed translation.")
    mode.add_argument(
        "--strict", action="store_true", help="Return an error for missing or stale translations and links."
    )
    mode.add_argument(
        "--update-language-picker", action="store_true",
        help="Update the language links without changing translation hashes.",
    )
    args = parser.parse_args()

    root = Path(__file__).resolve().parents[1]
    english = (root / "README.md").read_text(encoding="utf-8")
    # Adding a language to the navigation should not mark unchanged translations stale.
    _, _, english_body = readme_parts(english)
    digest = hashlib.sha256(english_body.encode("utf-8")).hexdigest()
    if args.source_hash:
        print(digest)
        return 0

    files = LANGUAGES.keys()
    present = {path.name for path in (root / TRANSLATION_DIR).glob("README.*.md")} | {"README.md"}
    misplaced = sorted(root.glob("README.*.md"))
    for path in misplaced:
        warn(path.name, "Place translated READMEs in docs/readme/.")
    missing = files - present
    unlisted = present - files
    for file in sorted(missing):
        warn(readme_path(file).as_posix(), "Add the README linked in the language picker.")
    for file in sorted(unlisted):
        warn(readme_path(file).as_posix(), "Add this edition to LANGUAGES in tools/check-readme-translations.py.")
    if args.update_language_picker and (missing or unlisted or misplaced):
        return 1

    has_warnings = bool(missing or unlisted or misplaced)
    reviewed_marker = f"<!-- Source README.md SHA256: {digest} -->\n\n"
    for file in sorted(present):
        path = root / readme_path(file)
        document = path.read_text(encoding="utf-8")
        marker, picker, body = readme_parts(document)
        if args.update_language_picker:
            updated = marker + language_picker(file) + body
            if updated != document:
                path.write_text(updated, encoding="utf-8", newline="\n")
            continue
        if file in files and picker != language_picker(file):
            warn(readme_path(file).as_posix(), "Run python tools/check-readme-translations.py --update-language-picker to refresh the links.")
            has_warnings = True
        if file != "README.md" and marker != reviewed_marker:
            warn(readme_path(file).as_posix(), "Review this translation against the current README.md.")
            has_warnings = True
    return int(args.strict and has_warnings)


if __name__ == "__main__":
    raise SystemExit(main())
