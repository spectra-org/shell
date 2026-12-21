"""The QML plugin api's reference from its QML files: every property and
function of the `Spectra` singleton and of the `plugin` object, with the
comment right above it. Members whose comment starts with "Internal:" are
the shell's own and left out; any other member without a comment fails.

    python3 tools/plugin-api/gen.py shell/modules/plugins > plugin-qml-api.json
"""

import json
import os
import re
import sys

# (the name a plugin uses, the file, how it gets it)
OBJECTS = [
    ("Spectra", "api/Spectra.qml", "import Spectra"),
    ("plugin", "PluginContext.qml", "property var plugin"),
]

PROP = re.compile(r"^    (?:readonly )?property (\w+) (\w+)")
FUNC = re.compile(r"^    function (\w+)\(([^)]*)\)(?:: *(\w+))?")


def members(path):
    out, doc, errors = [], [], []
    with open(path, encoding="utf-8") as f:
        for n, line in enumerate(f, 1):
            if line.startswith("    // "):
                doc.append(line[7:].rstrip())
                continue
            p, fn = PROP.match(line), FUNC.match(line)
            text = " ".join(doc)
            doc = []
            if not (p or fn) or text.startswith("Internal:"):
                continue
            if not text:
                errors.append(f"{path}:{n}: {line.strip()} has no comment")
                continue
            if p:
                out.append({"name": p.group(2), "kind": "property", "type": p.group(1), "doc": text})
            else:
                args = [a.split(":")[0].strip() for a in fn.group(2).split(",") if a.strip()]
                out.append({"name": fn.group(1), "kind": "function", "signature": f"{fn.group(1)}({', '.join(args)})",
                            "returns": fn.group(3) or "", "doc": text})
    return out, errors


def main():
    root = sys.argv[1]
    objects, errors = [], []
    for name, rel, use in OBJECTS:
        ms, errs = members(os.path.join(root, rel))
        objects.append({"name": name, "use": use, "members": ms})
        errors += errs
    if errors:
        sys.exit("\n".join(errors))
    json.dump({"objects": objects}, sys.stdout, indent=1, ensure_ascii=False)
    print()


if __name__ == "__main__":
    main()
