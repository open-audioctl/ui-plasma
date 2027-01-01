#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
QMLLINT_BIN="${QMLLINT:-/usr/lib/qt6/bin/qmllint}"
QT_QML_DIR="$(qtpaths6 --query QT_INSTALL_QML 2>/dev/null || echo /usr/lib/qt6/qml)"
VOLUME_MODULE_DIR="${QT_QML_DIR}/org/kde/plasma/private/volume"

if [[ ! -x "${QMLLINT_BIN}" ]]; then
    echo "lint-qml.sh: qmllint not found or not executable: ${QMLLINT_BIN}" >&2
    exit 1
fi

shopt -s nullglob
QML_FILES=("${REPO_ROOT}"/plasmoid/contents/ui/*.qml)
shopt -u nullglob

if [[ ${#QML_FILES[@]} -eq 0 ]]; then
    echo "lint-qml.sh: no QML files found under ${REPO_ROOT}/plasmoid/contents/ui" >&2
    exit 1
fi

tmp_import_root=""
cleanup() {
    if [[ -n "${tmp_import_root}" && -d "${tmp_import_root}" ]]; then
        rm -rf "${tmp_import_root}"
    fi
}
trap cleanup EXIT

run_qmllint() {
    local -a extra_args=("$@")
    LC_ALL=C "${QMLLINT_BIN}" \
        --max-warnings 0 \
        --unused-imports warning \
        "${extra_args[@]}" \
        "${QML_FILES[@]}" 2>&1
}

set +e
output="$(run_qmllint)"
status=$?
set -e

if [[ ${status} -ne 0 ]] \
    && grep -q 'GlobalConfigSkeleton was not found' <<<"${output}" \
    && [[ -f "${VOLUME_MODULE_DIR}/plasma-volume-declarative.qmltypes" ]]; then
    tmp_import_root="$(mktemp -d)"
    dst_dir="${tmp_import_root}/org/kde/plasma/private/volume"
    mkdir -p "${dst_dir}"
    cp -a "${VOLUME_MODULE_DIR}/." "${dst_dir}/"

    if python3 - "${dst_dir}/plasma-volume-declarative.qmltypes" <<'PY'
import re
import sys
from pathlib import Path

qmltypes_path = Path(sys.argv[1])
text = qmltypes_path.read_text(encoding="utf-8")

if re.search(r'name:\s*"GlobalConfigSkeleton"', text):
    sys.exit(2)

comp_header_re = re.compile(r'(Component\s*\{[^{}]*?name:\s*"GlobalConfig"\n)([^{}]*)', re.S)
matches = list(comp_header_re.finditer(text))
if len(matches) != 1:
    sys.exit(3)

m = matches[0]
proto_re = re.compile(r'^[ \t]*prototype:\s*"GlobalConfigSkeleton"\n', re.M)
proto_matches = list(proto_re.finditer(m.group(2)))
if len(proto_matches) != 1:
    sys.exit(4)

patched_header = proto_re.sub("", m.group(2), count=1)
patched = text[:m.start(2)] + patched_header + text[m.end(2):]
qmltypes_path.write_text(patched, encoding="utf-8")
PY
    then
        echo "lint-qml.sh: applied lint-only workaround for missing GlobalConfigSkeleton prototype in system plasma-volume-declarative.qmltypes" >&2
        set +e
        output="$(run_qmllint --bare -I "${tmp_import_root}" -I "${QT_QML_DIR}" -I "${REPO_ROOT}/plasmoid/contents/ui")"
        status=$?
        set -e
    fi
fi

if [[ -n "${output}" ]]; then
    printf '%s\n' "${output}" >&2
fi

if [[ ${status} -ne 0 ]]; then
    exit "${status}"
fi

if grep -Eq '^(Warning|Error):|\[unused-imports\]' <<<"${output}"; then
    exit 1
fi

python3 - "${REPO_ROOT}" <<'PY'
import json
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1]) / "plasmoid" / "contents" / "ui"
source_keys = {}
for path in sorted(root.rglob("*.qml")):
    text = path.read_text(encoding="utf-8")
    for match in re.finditer(r'\btr1?\s*\(\s*"((?:[^"\\]|\\.)*)"\s*,', text):
        try:
            key = json.loads('"' + match.group(1) + '"')
        except json.JSONDecodeError:
            continue
        source_keys.setdefault(key, set()).add(path.name)
translations = (root / "Translations.js").read_text(encoding="utf-8")
blocks = {}
for match in re.finditer(
    r'^    "([a-z]{2}(?:-[A-Z]{2})?)": \{\n(.*?)^    \},?$',
    translations,
    re.M | re.S,
):
    locale, body = match.groups()
    keys = set()
    for entry in re.finditer(r'^\s{8}"((?:[^"\\]|\\.)*)":', body, re.M):
        keys.add(json.loads('"' + entry.group(1) + '"'))
    blocks[locale] = keys
if not blocks:
    print("lint-qml.sh: no translation catalogs found", file=sys.stderr)
    sys.exit(1)
all_keys = set().union(*blocks.values())
failed = False
for locale, keys in sorted(blocks.items()):
    missing = sorted(all_keys - keys)
    if missing:
        print(f"lint-qml.sh: {locale} misses {len(missing)} translation(s)", file=sys.stderr)
        failed = True
untranslated = sorted(key for key in source_keys if key not in all_keys)
if untranslated:
    print("lint-qml.sh: UI strings missing from Translations.js:", file=sys.stderr)
    for key in untranslated:
        files = ", ".join(sorted(source_keys[key]))
        print(f"  {key!r} ({files})", file=sys.stderr)
    failed = True
if failed:
    sys.exit(1)
print(f"lint-qml.sh: checked {len(source_keys)} UI strings in {len(blocks)} locales")
PY
