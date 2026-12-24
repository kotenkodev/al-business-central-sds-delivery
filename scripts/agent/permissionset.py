"""Regenerate the MSDS ADMIN, MSDS USER and MSDS VIEW permission sets from every table, page, codeunit, query and
report under MSDS-Dispatch/src.

ADMIN changes everything. USER works with dispatches (posting creates them, Retry and Process Now change them) but only
reads the setup and the documents. VIEW only reads. Every set may run all objects of the app, except NOT_IN_VIEW. A table that is not in
TABLE_DATA gets RIMD in ADMIN and R in USER and VIEW, so a new table is never writable by mistake. Temporary tables
need no permissions and are left out.

    python -I scripts/agent/permissionset.py
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "MSDS-Dispatch/src"
PERMISSIONS = SRC / "Permissions"
NAMESPACE = "MsdsDispatch.Permissions"

# Table data per set: (ADMIN, USER, VIEW).
TABLE_DATA = {
    "MSDS Setup": ("RIMD", "R", "R"),
    "MSDS SDS": ("RIMD", "R", "R"),
    "MSDS Item SDS": ("RIMD", "R", "R"),
    "MSDS SDS Version": ("RIMD", "R", "R"),
    "MSDS Dispatch": ("RIMD", "RIM", "R"),
    # Retry replaces the lines of an item whose SDS have changed: only the code of the app may delete them.
    "MSDS Dispatch Line": ("RIMD", "RIMd", "R"),
    # The role center inserts its cue record on first open.
    "MSDS Activities Cue": ("RIMD", "RI", "RI"),
}
# Without the dialogs a user of VIEW cannot start sending by hand or adding a file.
NOT_IN_VIEW = {"MSDS Send Dialog", "MSDS Add File Dialog"}
DEFAULT_TABLE_DATA = ("RIMD", "R", "R")
SETS = [
    (50540, "MSDS ADMIN", "MSDS Admin", "MSDSAdmin.PermissionSet.al"),
    (50542, "MSDS USER", "MSDS User", "MSDSUser.PermissionSet.al"),
    (50541, "MSDS VIEW", "MSDS View", "MSDSView.PermissionSet.al"),
]
OBJECT_PATTERN = re.compile(r'^(table|page|codeunit|query|report) \d+ "([^"]+)"', re.M)
NAMESPACE_PATTERN = re.compile(r"^namespace ([\w.]+);", re.M)
TEMPORARY_PATTERN = re.compile(r"^\s*TableType\s*=\s*Temporary\s*;", re.M | re.I)
TYPE_ORDER = ["table", "page", "codeunit", "query", "report"]


def read_objects():
    objects = []
    namespaces = set()
    for path in sorted(SRC.rglob("*.al")):
        text = path.read_text(encoding="utf-8-sig")
        found = OBJECT_PATTERN.findall(text)
        if TEMPORARY_PATTERN.search(text):
            found = [item for item in found if item[0] != "table"]
        if not found:
            continue
        namespace = NAMESPACE_PATTERN.search(text)
        if namespace and namespace.group(1) != NAMESPACE:
            namespaces.add(namespace.group(1))
        objects += found
    objects.sort(key=lambda item: (TYPE_ORDER.index(item[0]), item[1]))
    return objects, sorted(namespaces)


def build_lines(objects, set_index):
    lines = []
    for object_type, name in objects:
        if object_type == "table":
            lines.append('        tabledata "%s" = %s,' % (name, TABLE_DATA.get(name, DEFAULT_TABLE_DATA)[set_index]))
    for object_type, name in objects:
        if name in NOT_IN_VIEW and SETS[set_index][1] == "MSDS VIEW":
            continue
        lines.append('        %s "%s" = X,' % (object_type, name))
    lines[-1] = lines[-1].rstrip(",") + ";"
    return lines


def main():
    objects, namespaces = read_objects()
    unknown = sorted(name for object_type, name in objects if object_type == "table" and name not in TABLE_DATA)
    usings = "".join("using %s;\n" % namespace for namespace in namespaces)
    for set_index, (object_id, name, caption, file_name) in enumerate(SETS):
        text = (
            "namespace %s;\n\n%s\npermissionset %d \"%s\"\n{\n    Assignable = true;\n    Caption = '%s';\n\n"
            "    Permissions =\n%s\n}\n" % (NAMESPACE, usings, object_id, name, caption, "\n".join(build_lines(objects, set_index)))
        )
        (PERMISSIONS / file_name).write_text(text, encoding="utf-8")
    print("%d objects in %s" % (len(objects), ", ".join(item[1] for item in SETS)))
    for name in unknown:
        print("  not in TABLE_DATA, default %s: %s" % ("/".join(DEFAULT_TABLE_DATA), name))


if __name__ == "__main__":
    main()
