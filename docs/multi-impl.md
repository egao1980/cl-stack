# Multi-implementation CI matrix

Tracked in [cl-stack#42](https://github.com/egao1980/cl-stack/issues/42).

The README names SBCL, ECL and ABCL as supported implementations. In wave-1 CI only **SBCL** is required. This document sets the policy for the test matrix and collects local smoke-test notes as the other implementations land. CCL is strongly recommended and has now been proven locally.

## Tiers

| Tier | Impl | Role | OS (first) |
|------|------|------|------------|
| **Required gate** | **SBCL** | The full suite. Blocks a merge | linux, darwin and windows (as each package claims) |
| **Required smoke** (README) | **ECL** | Load the system and run the core Rove tests. Catches `#+` / FFI / pathname gaps | linux/amd64 first |
| **Required smoke** (README) | **ABCL** | The same, plus JVM pathname and classpath edge cases | linux/amd64 first |
| **Strongly recommended** | **CCL** | A cheap binary through Roswell `ccl-bin` on linux/amd64 | linux/amd64 |
| **Stretch (blocked)** | **CLISP** | The distro CLISP has no `:mt`, and the MT source bootstrap is broken on clean Ubuntu 24.04 | — |
| **Stretch** | Clasp, … | Optional, with `continue-on-error` until promoted | opportunistic |

Native overlays stay keyed by **OS/arch**. Use `lisp` / `dev.common-lisp.implementation` only for compiled artifacts that are specific to one implementation ([overlays.md](overlays.md)).

## Local smoke order (maintainer machine)

For a fast local probe, prefer Homebrew bottles when a native one exists. Use Roswell for installs shaped like CI.

| Impl | Local (darwin/arm64, 2026-08) | Notes |
|------|-------------------------------|--------|
| **ECL** | `brew install ecl` → **26.5.5** | Ships ASDF **3.1.8.11**. Call `require :asdf` before any `asdf:…` is read. Non-interactive run: `ecl --norc --nodebug -q --load script.lisp`. |
| **CCL** | **No native arm64.** The official 1.13 is x86_64 only. | Locally: download `ccl-1.13-darwinx86.tar.gz` and run `arch -x86_64 ./dx86cl64 --no-init --batch -l script.lisp`. Roswell `ccl-bin` **refuses arm64**. Homebrew `clozure-cl` is deprecated (disabled on 2026-09-25). In CI: `ros install ccl-bin` on **linux/amd64**. |
| **CLISP** | Brew and clean Ubuntu both fail on the Ironclad path | See **CLISP blocker** below (linux container results). |
| **ABCL** | `brew install abcl` → **1.9.2** (pulls OpenJDK) | Green locally and on clean Ubuntu. The Roswell name is `abcl-bin`. `(quit)` takes **no** status argument. |

### ECL pitfalls (agents / CI)

1. **Read-time packages:** `(asdf:…)` in the same `-eval` as `(require :asdf)` fails. Split it into two evals or use `--load` scripts.
2. **Debugger hang:** always pass `--nodebug` and set `*debugger-hook*` to call `si:quit 1` (the same idea as SBCL `--disable-debugger`).
3. **Compile cost:** Ironclad on ECL compiles slowly (it goes through the C backend). The first smoke run takes minutes. Cached FASLs help locally. Give ECL jobs long GHA timeouts.
4. **Comma in quoted lists:** `'(("x" :ql), ("y" :ql))` is a reader error (`Comma not inside a backquote`). Never paste JSON-style commas into `:sources`.

### CCL pitfalls (agents / CI)

1. **The Roswell name is `ccl-bin`**, not `ccl`. `ros install ccl` fails. `ros install ccl-bin` works on **linux/amd64** and **darwin/x86_64** only: the install script stops with an error on `arm64`.
2. **No Apple Silicon port** (upstream 1.13 release notes). A local smoke test on Darwin runs under **Rosetta** (`arch -x86_64`) with Clozure’s `darwinx86` tarball (`dx86cl64`).
3. **Non-interactive:** run `dx86cl64 --no-init --batch -l script.lisp` and quit with `(quit n)`. Set `*debugger-hook*` to call `(quit 1)`.
4. **Rosetta cost:** each PBKDF2 verify takes about 2 min under Rosetta on M-series. Native linux/amd64 CI should be far cheaper. Keep a generous `timeout-minutes` anyway.
5. ASDF on CCL 1.13 through the QL path was **3.3.7** (healthier than the 3.1.8 bundled with brew ECL).

### CLISP blocker (clean Linux + Darwin) — 2026-08-07

**Why this matters for anything that uses Ironclad:** `ironclad` depends on `bordeaux-threads`, and the BT `.asd` signals `"This implementation is unsupported."` unless CLISP has the feature **`:mt`** (`#+ (and clisp mt)`).

The configure flag is **`--with-threads=POSIX_THREADS`** (not `POSIX`). Upstream marks it **“highly experimental”**.

| Environment | Result |
|-------------|--------|
| Homebrew CLISP 2.49.92 (darwin/arm64) | It runs, but **`MT=NIL`**, so BT refuses |
| **Clean `ubuntu:24.04` container, linux/arm64** | The distro `clisp` has **`PACKAGED_MT=NIL`**. Built from source with `POSIX_THREADS` and `-DNO_GENERATIONAL_GC` (aarch64 has no fast spinlocks): **`lisp.run` links**, then the **`interpreted.mem` bootstrap hangs** (0% CPU; killed after 180s). |
| **Clean `ubuntu:24.04` container, linux/amd64** | The distro package has **`PACKAGED_MT=NIL`**. Built from source with `POSIX_THREADS` (x86 fast spinlocks): **`lisp.run` links**, the bootstrap prints its banner and then gets a **`SIGSEGV`** in GC (`handle_fault … Fault address = 0xa8`) while saving `interpreted.mem`. |

**Decision:** there is no `test-clisp` CI row. It is also not a red `continue-on-error` job: this is a known upstream bootstrap failure, not our code. Revisit only if a maintained MT-capable CLISP binary appears, or if Ironclad drops the hard BT dependency.

### ABCL pitfalls (agents / CI)

1. **It needs a JDK.** Homebrew `abcl` pulls OpenJDK. In CI use `actions/setup-java` (Temurin 21), then `ros install abcl-bin` / `ros use abcl-bin`.
2. **JNA for CFFI.** `cffi-abcl` needs `com.sun.jna.*` on the JVM classpath. Without it you get `Class not found: com.sun.jna.Pointer`. Put the `jna` and `jna-platform` jars on `CLASSPATH` (5.14.0 from Maven Central works). Optional JVM flags: `--enable-native-access=ALL-UNNAMED` and `--add-opens=java.base/java.io=ALL-UNNAMED`. They quiet the Java 21+ warnings from JNA / cl+ssl.
3. **Quit arity:** `(quit)` takes **no** arguments on ABCL 1.9.2, and `(quit 0)` signals `PROGRAM-ERROR`. Prefer `uiop:quit` in CI scripts, because it handles the status. A bare `(quit)` has no status argument.
4. **Non-interactive:** `abcl --batch --noinform --load script.lisp` (or `ros -l … -q` after `ros use abcl-bin`).
5. **Java 21+ noise:** `Failed to introspect virtual threading methods: InaccessibleObjectException` is cosmetic. The `--add-opens` flag above covers it.
6. **chipz Gray streams:** upstream chipz does **not** enable `chipz-system:gray-streams` on ABCL, so `make-decompressing-stream` signals an error. cl-repository-client **≥0.14.0** gunzips through `chipz:decompress` (the buffer API).
7. **PBKDF2 cost:** about 55–60s per verify on ABCL 1.9.2 (local and Linux). Keep `timeout-minutes: 60` on `test-abcl`.

## Proven green (local)

### ECL 26.5.5 (Homebrew, native arm64) — 2026-08-07

| System | Result |
|--------|--------|
| `crypto-protocol` (protocol-only tests) | pass |
| `crypto-backend-ironclad` (full recipe/hazmat suite) | pass |
| `secrets-protocol` / `secrets-backend-os` | pass |

Method: Homebrew ECL with `~/quicklisp/setup.lisp` and `asdf:load-asd`.

### CCL 1.13 DarwinX8664 (Rosetta on arm64 host) — 2026-08-07

| System | Result |
|--------|--------|
| `crypto-protocol` | pass |
| `crypto-backend-ironclad` (incl. dual-backend / KDF) | pass |
| `secrets-protocol` | pass |

Method: the Clozure release tarball with `arch -x86_64 ./dx86cl64 --no-init --batch`, and the same QL and `load-asd` path. A re-load shows duplicate-definition compile warnings. The tests are still green.

### ABCL 1.9.2 — 2026-08-07

| Host | Result |
|------|--------|
| Homebrew + OpenJDK 26 (darwin/arm64) | crypto-protocol, crypto-backend-ironclad and secrets-protocol **pass** |
| Clean `ubuntu:24.04` linux/arm64 (Temurin-style OpenJDK 21, abcl-bin 1.9.2 tarball) | The same suites **pass** |

Method: QL with `asdf:load-asd`. Modern JDKs print a virtual-thread introspection warning. It is harmless.

## CI recipe (sibling libs)

Keep the existing **SBCL × OS** job. Add **separate** smoke jobs on linux/amd64:

| Job | Install | Notes |
|-----|---------|--------|
| `test-ecl` | `ros install ecl` | Needs a C toolchain (`build-essential`, libffi/gc/gmp). |
| `test-ccl` | `ros install ccl-bin` && `ros use ccl-bin` | Prebuilt. **ubuntu-latest (amd64) only**. |
| `test-abcl` | `setup-java`, the JNA jars on `CLASSPATH`, then `ros install abcl-bin` | A JDK and JNA are required. Needs client **≥0.14.0** to extract OCI packages. PBKDF2 is slow, so use a 60m timeout. |

Both reuse the same oras client pull, `scripts/ci-install.lisp` and `scripts/ci-test.lisp`.

Do **not** fold ECL/CCL into the Windows/macOS SBCL matrix until those runners are known to work for that implementation.

Policy while this ramps up: once green, the ECL, CCL and ABCL smoke jobs are merge signals for crypto/secrets. Other libraries copy the fragment after their SBCL gate is solid. Track failures that come from upstream separately (fail closed on *our* code only).

## Copyable workflow fragments

```yaml
  test-ecl:
    runs-on: ubuntu-latest
    permissions:
      contents: read
      packages: read
    timeout-minutes: 90
    steps:
      - uses: actions/checkout@v5
      - uses: oras-project/setup-oras@v2
        with:
          version: 1.2.3
      - name: Install Roswell
        shell: bash
        run: |
          curl -sL https://raw.githubusercontent.com/roswell/roswell/master/scripts/install-for-ci.sh | bash
          echo "$HOME/.roswell/bin" >> "$GITHUB_PATH"
      - name: Install ECL
        shell: bash
        run: |
          sudo apt-get update -qq
          sudo apt-get install -y --no-install-recommends build-essential libffi-dev libgc-dev libgmp-dev
          ros install ecl
          ros use ecl
      # … same oras pull / QL client bootstrap / ci-install / ci-test as SBCL job …

  test-ccl:
    runs-on: ubuntu-latest
    permissions:
      contents: read
      packages: read
    timeout-minutes: 60
    steps:
      - uses: actions/checkout@v5
      - uses: oras-project/setup-oras@v2
        with:
          version: 1.2.3
      - name: Install Roswell
        shell: bash
        run: |
          curl -sL https://raw.githubusercontent.com/roswell/roswell/master/scripts/install-for-ci.sh | bash
          echo "$HOME/.roswell/bin" >> "$GITHUB_PATH"
      - name: Install CCL
        shell: bash
        run: |
          ros install ccl-bin
          ros use ccl-bin
      # … same oras pull / QL client bootstrap / ci-install / ci-test as SBCL job …

  test-abcl:
    runs-on: ubuntu-latest
    permissions:
      contents: read
      packages: read
    timeout-minutes: 60
    steps:
      - uses: actions/checkout@v5
      - uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: "21"
      - uses: oras-project/setup-oras@v2
        with:
          version: 1.2.3
      - name: Install Roswell
        shell: bash
        run: |
          curl -sL https://raw.githubusercontent.com/roswell/roswell/master/scripts/install-for-ci.sh | bash
          echo "$HOME/.roswell/bin" >> "$GITHUB_PATH"
      - name: Install ABCL
        shell: bash
        run: |
          ros install abcl-bin
          ros use abcl-bin
      - name: Install JNA (CFFI on ABCL)
        shell: bash
        run: |
          JNA_VER=5.14.0
          mkdir -p "$HOME/jna"
          curl -fsSL -o "$HOME/jna/jna-${JNA_VER}.jar" \
            "https://repo1.maven.org/maven2/net/java/dev/jna/jna/${JNA_VER}/jna-${JNA_VER}.jar"
          curl -fsSL -o "$HOME/jna/jna-platform-${JNA_VER}.jar" \
            "https://repo1.maven.org/maven2/net/java/dev/jna/jna-platform/${JNA_VER}/jna-platform-${JNA_VER}.jar"
          {
            echo "CLASSPATH=$HOME/jna/jna-${JNA_VER}.jar:$HOME/jna/jna-platform-${JNA_VER}.jar${CLASSPATH:+:$CLASSPATH}"
            echo "JAVA_TOOL_OPTIONS=--enable-native-access=ALL-UNNAMED --add-opens=java.base/java.lang=ALL-UNNAMED --add-opens=java.base/java.io=ALL-UNNAMED ${JAVA_TOOL_OPTIONS:-}"
          } >> "$GITHUB_ENV"
      # … same oras pull / QL client bootstrap / ci-install / ci-test as SBCL job …
      # Requires cl-repository-client ≥0.14.0 (buffer gunzip for ABCL).
```

## Done-when (from #42)

- [x] The implementation matrix is documented (this file) and linked from overlays / README
- [x] Hub or sibling CI runs Rove on **SBCL + ECL + ABCL** on linux/amd64. ECL: crypto-protocol#4. ABCL: crypto-protocol#8 / secrets#6 / backend#6 merged. Client **0.14.0** is published (current 0.27.77). CCL PRs are in flight
- [x] A CCL job is present (strongly recommended; linux/`ccl-bin`). Local Rosetta run is green, and the GHA fragment is above
- [x] Known implementation-specific failures are tracked. **CLISP**: on clean Ubuntu the MT bootstrap hangs (arm64) or gets a SIGSEGV (amd64); the packaged build has `MT=NIL`
- [x] Guidance for sibling libraries can be copied (fragments above)
- [x] The README names SBCL / ECL / ABCL as supported implementations. The metapackage CI contract is **SBCL** only (`Metapackage E2E` is an SBCL lane). ECL and ABCL are not metapackage CI lanes, and this checkbox does not add any.
