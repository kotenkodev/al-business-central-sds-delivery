"""Bring the translated XLIFF file in line with the generated one.

    python -I scripts/agent/xlf_sync.py [translations.json]
    python -I scripts/agent/xlf_sync.py --generated <g.xlf> --translated <lt-LT.xlf> --language lt-LT [translations.json]

By default it syncs MSDS-Dispatch/Translations/MSDS-Dispatch.g.xlf (written by the build) into
MSDS-Dispatch.lt-LT.xlf. Units are matched by trans-unit id: existing targets are kept, new units are added, units no
longer generated are dropped, and a target written for an earlier English text is dropped. translations.json maps
source text to target text and fills the targets that are missing. Units still without a target are listed and the
exit code is 1, so they can be translated next.
"""
import argparse
import json
import re
import sys
from pathlib import Path
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parents[2]
TRANSLATIONS = ROOT / "MSDS-Dispatch/Translations"
UNIT_PATTERN = re.compile(r'(<trans-unit id="([^"]+)".*?</trans-unit>)', re.S)
SOURCE_PATTERN = re.compile(r"<source>(.*?)</source>", re.S)
TARGET_PATTERN = re.compile(r"<target[^>]*>(.*?)</target>", re.S)


def read_units(text):
    return {match.group(2): match.group(1) for match in UNIT_PATTERN.finditer(text)}


def unescape(value):
    return value.replace("&lt;", "<").replace("&gt;", ">").replace("&quot;", '"').replace("&apos;", "'").replace("&amp;", "&")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("translations", nargs="?")
    parser.add_argument("--generated", default=TRANSLATIONS / "MSDS-Dispatch.g.xlf", type=Path)
    parser.add_argument("--translated", default=TRANSLATIONS / "MSDS-Dispatch.lt-LT.xlf", type=Path)
    parser.add_argument("--language", default="lt-LT")
    args = parser.parse_args()
    translations = json.loads(Path(args.translations).read_text(encoding="utf-8")) if args.translations else {}

    generated = args.generated.read_text(encoding="utf-8-sig")
    existing = read_units(args.translated.read_text(encoding="utf-8-sig")) if args.translated.exists() else {}
    missing = []

    def merge(match):
        unit_id, unit = match.group(2), match.group(1)
        source = unescape(SOURCE_PATTERN.search(unit).group(1))
        old_unit = existing.get(unit_id, "")
        old_source = SOURCE_PATTERN.search(old_unit)
        old_target = TARGET_PATTERN.search(old_unit)
        if old_target and old_source and unescape(old_source.group(1)) == source and old_target.group(1):
            # Keep the existing target element as it is, state included.
            target_xml = old_target.group(0)
        elif source in translations:
            target_xml = '<target state="translated">%s</target>' % escape(translations[source])
        else:
            missing.append(source)
            return unit
        return unit.replace("</source>", "</source>\n          " + target_xml, 1)

    merged = UNIT_PATTERN.sub(merge, generated)
    merged = re.sub(r'target-language="[^"]*"', 'target-language="%s"' % args.language, merged, count=1)
    # The files are written with a BOM and the line endings of the generated file, like the AL tools do.
    with open(args.translated, "w", encoding="utf-8-sig", newline="") as file:
        file.write(merged)
    print("%s: %d units, %d without translation" % (args.translated.name, len(read_units(merged)), len(missing)))
    for source in missing:
        print("  missing: %s" % source)
    sys.exit(1 if missing else 0)


if __name__ == "__main__":
    main()
