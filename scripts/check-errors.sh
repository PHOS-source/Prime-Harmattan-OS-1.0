#!/usr/bin/env bash
# Prime OS error check: shell syntax, C/header/QML braces, preview JavaScript,
# JSON files and the offline voice files. Run: bash scripts/check-errors.sh
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FAILED=0

echo "== Shell scripts =="
while IFS= read -r f; do
    if bash -n "$f" 2>/dev/null; then
        echo "  ok   ${f#$ROOT/}"
    else
        echo "  FAIL ${f#$ROOT/}"
        bash -n "$f" || true
        FAILED=$((FAILED + 1))
    fi
done < <(find "$ROOT/scripts" "$ROOT/tests" "$ROOT/dualboot" \
    -type f \( -name '*.sh' -o -name 'prime-dualboot' -o -name 'init' \) \
    -not -path '*/node_modules/*' 2>/dev/null)

echo
BUN="${BUN:-}"
if [ -z "$BUN" ]; then
    if command -v bun >/dev/null 2>&1; then BUN="$(command -v bun)"
    elif [ -n "${FREEBUFF_BUN:-}" ] && [ -x "${FREEBUFF_BUN}" ]; then BUN="${FREEBUFF_BUN}"
    fi
fi

if [ -n "$BUN" ]; then
    if ! "$BUN" "$ROOT/scripts/check-errors.mjs"; then
        FAILED=$((FAILED + 1))
    fi
else
    echo "== bun not found: skipping C/QML/JS/voice checks =="
    FAILED=$((FAILED + 1))
fi

echo
if [ "$FAILED" -eq 0 ]; then
    echo "check-errors: all checks passed"
else
    echo "check-errors: $FAILED check group(s) failed"
    exit 1
fi
