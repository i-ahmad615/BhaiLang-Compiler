#!/usr/bin/env bash
# Run all BhaiLang compiler tests (Linux / macOS / Git Bash with flex+bison+gcc).
# File must use LF line endings only (Unix). If you see $'\r' errors, run:
#   sed -i 's/\r$//' tests/run_tests.sh
set -eu
set -o pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "== Building =="
make clean >/dev/null 2>&1 || true
make

BHAI="$ROOT/bhaic"
PASS_DIR="$ROOT/tests/pass"
FAIL_DIR="$ROOT/tests/fail"

passed=0
failed=0

check_success_banner() {
  local label="$1"
  if grep -q "Compilation Successful" /tmp/bhai_out.$$ && \
     ! grep -q "Compilation Failed" /tmp/bhai_out.$$; then
    echo "OK: $label"
    passed=$((passed + 1))
  else
    echo "FAIL: $label"
    cat /tmp/bhai_err.$$ >&2 || true
    cat /tmp/bhai_out.$$ >&2 || true
    failed=$((failed + 1))
  fi
}

echo ""
echo "== Pass tests (must compile successfully) =="
for f in "$PASS_DIR"/*.bhai; do
  [ -e "$f" ] || continue
  label=$(basename "$f")
  rm -f /tmp/bhai_err.$$ /tmp/bhai_out.$$
  if [ "$label" = "stdin_sum.bhai" ]; then
    printf '5\n' | "$BHAI" "$f" 2>/tmp/bhai_err.$$ >/tmp/bhai_out.$$
  else
    "$BHAI" "$f" 2>/tmp/bhai_err.$$ >/tmp/bhai_out.$$
  fi
  check_success_banner "$label"
done

echo ""
echo "== Fail tests (must report Compilation Failed) =="
for f in "$FAIL_DIR"/*.bhai; do
  [ -e "$f" ] || continue
  label=$(basename "$f")
  rm -f /tmp/bhai_err.$$ /tmp/bhai_out.$$
  "$BHAI" "$f" 2>/tmp/bhai_err.$$ >/tmp/bhai_out.$$
  if grep -q "Compilation Failed" /tmp/bhai_out.$$; then
    echo "OK (expect fail): $label"
    passed=$((passed + 1))
  else
    echo "FAIL (expected Compilation Failed): $label"
    cat /tmp/bhai_err.$$ >&2 || true
    cat /tmp/bhai_out.$$ >&2 || true
    failed=$((failed + 1))
  fi
done

rm -f /tmp/bhai_err.$$ /tmp/bhai_out.$$
echo ""
echo "========== Summary =========="
echo "PASSED: $passed"
echo "FAILED: $failed"
if [ "$failed" -ne 0 ]; then
  exit 1
fi
