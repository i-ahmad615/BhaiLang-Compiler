# BhaiLang automated tests

Run on Linux or macOS (requires `flex`, `bison`, `gcc`, `make`, `bash`):

```bash
make test
```

**Build:** use `make clean && make` (sequential). Avoid `make clean & make` — the `&` runs clean in the background, so `make` may run before `bhaic` is removed or before clean finishes, and you can end up with no `./bhaic`.

**CRLF / `$'\r'` errors:** If `make test` fails with `invalid option name` or `$'\r': command not found`, the script has Windows line endings. `make test` runs `sed -i 's/\r$//' tests/run_tests.sh` first to fix that on Linux. Or manually: `sed -i 's/\r$//' tests/run_tests.sh` or `dos2unix tests/run_tests.sh`.

Or directly:

```bash
chmod +x tests/run_tests.sh   # once
./tests/run_tests.sh
```

- **`tests/pass/*.bhai`** — must end with `Compilation Successful` on stdout.
- **`tests/fail/*.bhai`** — must report `Compilation Failed` on stdout.

`tests/pass/stdin_sum.bhai` feeds `5\n` on stdin for `le bhai`.

If `make test` fails on an individual case, run:

```bash
./bhaic tests/pass/<name>.bhai
```

and inspect stderr for semantic/lex/syntax messages.
