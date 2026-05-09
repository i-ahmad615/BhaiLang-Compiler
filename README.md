# BhaiLang Compiler

A complete **Compiler Construction** term project: an interpreter-style compiler for **BhaiLang**, implemented in **C** with **Flex** (lexical analysis) and **Bison** (syntax analysis). The front end recognizes official-style wrappers and keywords; the middle/back end performs semantics, builds three-address code (TAC), applies lightweight optimizations, and executes the program in-process.

**Repository:** [github.com/i-ahmad615/BhaiLang-Compiler](https://github.com/i-ahmad615/BhaiLang-Compiler)

---

## Introduction

BhaiLang is a playful educational language (“bro speak”). This compiler accepts `.bhai` source files (or interactive input), validates the program between mandatory `hi bhai` … `bye bhai` markers, and reports structured phase outcomes (`Lexical` → `Syntax` → semantics/TAC → execution). Text outside the program wrapper is **ignored** by design.

---

## Features


| Area            | Capability                                                                                                                                                                           |
| --------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| **Lexer**       | Start states (`INITIAL` → `PROGRAM` → `AFTER_PROG`); line comments `//`; block comments `/* */`; identifiers; integers and floats; double- and single-quoted strings                 |
| **Parser**      | Full grammar for declarations, blocks, `agar` chains, `jab tak` loops, `bol bhai` with multiple comma-separated expressions                                                          |
| **Semantics**   | Symbol table; undeclared / duplicate declarations; use-before-init; typed `int` / `float` / `string` constraints where declared; `bas kar bhai` / `agla dekh bhai` only inside loops |
| **TAC**         | Temporaries and labels; constant folding; dead temporary elimination                                                                                                                 |
| **Execution**   | AST-style interpreter after successful parse                                                                                                                                         |
| **Diagnostics** | `--tokens` mode prints lexeme stream; semantic/syntax messages on stderr                                                                                                             |
| **Interactive** | REPL-style buffer until `basKarBhai`                                                                                                                                                 |


---

## Compiler phases (workflow)

Phases run in a single pipeline inside `parser.y` after `yyparse()` succeeds:

1. **Lexical analysis** — Flex tokenizes only the region between `hi bhai` and `bye bhai`.
2. **Syntax analysis** — Bison builds the statement list and expression trees.
3. **Semantic analysis** — Type checks, symbol binding, control-flow rules for break/continue.
4. **Symbol table display** — Dump of names, inferred/fixed types, and values after run (when successful).
5. **TAC generation** — Linear intermediate representation for expressions and control flow.
6. **Optimization** — Constant folding and removal of obviously dead temporaries.
7. **Execution** — Interpreter evaluates statements and collects `bol bhai` output.

```mermaid
flowchart LR
    A[Source .bhai] --> B[Flex lexer]
    B --> C[Bison parser]
    C --> D[Semantic checks]
    D --> E[TAC gen]
    E --> F[Optimize TAC]
    F --> G[Execute]
    G --> H[Stdout / phases]
```



If semantic errors occur during execution, the driver reports **Compilation Failed** (success is not claimed after failed semantics).

---

## Supported BhaiLang syntax (this implementation)

**Program shell**

- `hi bhai` — program start (required).
- `bye bhai` — program end (required).

**Variables & types**

- `bhai ye hai name = expr;` — declaration with initializer (dynamically typed unless constrained).
- Optional keywords: `int`, `float`, `string` before the name (course extensions with fixed-type checks).

**Literals & constants**

- Integers, floats, `"..."` and `'...'` strings.
- `nalla`, `sahi`, `galat`.

**I/O**

- `bol bhai(expr1, expr2, ...);` — print several values (space-separated parts).
- `le bhai(id);` — read stdin into `id` (**course extension**).

**Control flow**

- `agar bhai (cond) { ... }` with optional `nahi to bhai (cond) { ... }` chains and final `warna bhai { ... }`.
- `jab tak bhai (cond) { ... }`.
- `bas kar bhai` — break; `agla dekh bhai` — continue.

**Operators**

- Arithmetic: `+`, `-`, `*`, `/`, `%`, unary `-`, precedence as in grammar.
- Compound assignment: `+=`, `-=`, `*=`, `/=`.
- Comparison / logic: `==`, `!=`, `<`, `>`, `<=`, `>=`, `&&`, `||`.
- `!` logical negation where supported by grammar.

**Comments**

- `//` line comments and `/* ... */` block comments inside the program region.

---

## Project structure

```text
.
├── lexer.l                 # Flex specification
├── parser.y                # Bison grammar + semantics + TAC + interpreter + main()
├── Makefile                # flex / bison / gcc → bhaic
├── README.md
├── LICENSE
├── .gitattributes          # LF normalization for shell scripts
├── sample1.bhai
├── sample2_input_if_while.bhai
├── sample3_errors.bhai
├── sample4_doc_loop.bhai
└── tests/
    ├── README.md
    ├── run_tests.sh
    ├── pass/*.bhai         # Expect Compilation Successful
    └── fail/*.bhai         # Expect Compilation Failed
```

Generated files (`lex.yy.c`, `parser.tab.c`, `parser.tab.h`) are **not** tracked; they are recreated by `make`.

---

## Prerequisites (Linux)

Ubuntu / Debian example:

```bash
sudo apt update
sudo apt install -y flex bison gcc make build-essential
```

Comparable packages exist on Fedora (`flex`, `bison`, `gcc`, `make`) and Arch.

---

## Build

```bash
make
```

Clean rebuild (recommended after grammar/lexer edits):

```bash
make clean && make
```

**Note:** Use `&&`, not `&`. A trailing `&` runs `make clean` in the background and can race with `make`, leaving a stale or missing `bhaic`.

---

## Run

### Compile and run a file

```bash
./bhaic program.bhai
```

### Token trace (debug)

Prints each recognized token and lexeme between `hi bhai` and `bye bhai`:

```bash
./bhaic program.bhai --tokens
```

### Interactive mode

```bash
./bhaic
```

Type or paste a full program (including `hi bhai` / `bye bhai`), then enter `**basKarBhai**` on its own line to compile and run.

Example session:

```text
>> hi bhai
>> bhai ye hai a = 5;
>> bhai ye hai b = 10;
>> bol bhai(a + b);
>> bye bhai
>> basKarBhai
```

---

## Automated tests

```bash
make test
```

Runs `bash tests/run_tests.sh`. See [tests/README.md](tests/README.md) for pass/fail conventions and fixing CRLF issues on Linux.

---

## Sample programs

### `sample1.bhai`

Adds two integers and prints the sum.

```bhai
hi bhai

bhai ye hai a = 5;
bhai ye hai b = 15;
bol bhai(a + b);

bye bhai
```

**Typical stdout highlights:** `Program Output:` followed by `20`, phase banners ending with `Compilation Successful`.

### `sample2_input_if_while.bhai`

Uses `le bhai(n)`, a `jab tak` loop to accumulate `sum`, then branches with `agar` / `warna`. Output depends on stdin (e.g. entering `4` tends to print the numeric `sum`; larger inputs may hit the string branch).

### `sample3_errors.bhai` / `sample4_doc_loop.bhai`

Illustrate diagnostics and loop idioms respectively — inspect with `./bhaic sample3_errors.bhai` etc.

---

## Expected output shape

Successful runs generally print, in order:

1. `Lexical Analysis Successful`
2. `Syntax Analysis Successful`
3. `Program Output:` — lines from `bol bhai`
4. `Semantic Analysis Successful`
5. Symbol table banner and rows
6. `Three Address Code (TAC):` and `Optimized Code:` sections
7. `Compilation Successful`

Failures replace the success tail with `**Compilation Failed`** after semantic/syntax/lexical problems (see stderr for details).

---

## Technologies used


| Tool          | Role                                               |
| ------------- | -------------------------------------------------- |
| **Flex**      | Scanner generation                                 |
| **Bison**     | LALR parser generation                             |
| **GCC (C11)** | Compilation with `-Wall -Wextra -D_DEFAULT_SOURCE` |
| **GNU Make**  | Build orchestration                                |
| **Bash**      | Test harness                                       |


---

## Future improvements

- Richer error recovery and source-span reporting (line/column recovery beyond Bison defaults).
- Optional bytecode VM or LLVM IR backend instead of direct interpretation.
- Static scope refinements and clearer shadowing rules.
- Extended standard library (math, strings) while keeping the grammar teachable.
- CI workflow (GitHub Actions) on Ubuntu to run `make test` on every push.

---

## Authors & contributors


| Name               | Role                                                           |
| ------------------ | -------------------------------------------------------------- |
| **Ahmad Sharjeel** | Primary author — lexer, parser, semantics, TAC, tooling, tests |


- **GitHub:** [@i-ahmad615](https://github.com/i-ahmad615)
- **Email:** [ahmadsharjeel615@gmail.com](mailto:ahmadsharjeel615@gmail.com)

Course teammates or reviewers may be acknowledged here as your institution requires.

---

## License

This project is released under the [MIT License](LICENSE).