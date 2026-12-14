#!/bin/bash
# Compiles the export's reader and CSV writer with the tests in Tests/TagTableTests
# and runs them on synthetic DICOM files the tests write. No DICOM file is kept.
#
#   Tests/run-tests.sh [--python <python3 with pydicom and pandas>]
#
# With a Python that has pydicom, pandas and tqdm (--python, or
# DCMTAG2TABLE_PYTHON, or the environment the former plugin made in
# ~/Library/Application Support/dcmtag2tableIsiXPlugin/PythonEnvironment), the
# CSV is also compared with the one the former Python pipeline writes for the
# same files; without one, that comparison is skipped.
set -euo pipefail
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPOSITORY="$(cd "$PROJECT_DIR/.." && pwd)"
PYTHON="${DCMTAG2TABLE_PYTHON:-}"
while [[ $# -gt 0 ]]; do
    case "$1" in
        --python) PYTHON="$2"; shift 2 ;;
        -h|--help) sed -n '2,11p' "$0"; exit 0 ;;
        *) echo "unknown option $1" >&2; exit 2 ;;
    esac
done
if [[ -z "$PYTHON" ]]; then
    FORMER="$HOME/Library/Application Support/dcmtag2tableIsiXPlugin/PythonEnvironment/bin/python3"
    for candidate in "$FORMER" "$(command -v python3 || true)"; do
        if [[ -n "$candidate" && -x "$candidate" ]] && "$candidate" -c 'import pydicom, pandas, tqdm' 2>/dev/null; then
            PYTHON="$candidate"
            break
        fi
    done
fi

BUILD="$PROJECT_DIR/build/tests"
mkdir -p "$BUILD"
xcrun swiftc -swift-version 6 -O -target "$(uname -m)-apple-macos15.0" \
    "$PROJECT_DIR/Dcmtag2table/Sources/DicomHeaderReader.swift" \
    "$PROJECT_DIR/Dcmtag2table/Sources/TagTable.swift" \
    "$PROJECT_DIR/Dcmtag2table/Sources/TagSelection.swift" \
    "$PROJECT_DIR/Tests/TagTableTests/main.swift" \
    -o "$BUILD/TagTableTests"
ARGUMENTS=(--repository "$REPOSITORY")
[[ -n "$PYTHON" ]] && ARGUMENTS+=(--python "$PYTHON")
exec "$BUILD/TagTableTests" "${ARGUMENTS[@]}"
