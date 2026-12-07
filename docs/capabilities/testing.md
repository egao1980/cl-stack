# testing (Rove fork)

**Status:** **published**: [`egao1980/rove`](https://github.com/egao1980/rove) OCI **0.13.3** (`ghcr.io/egao1980/cl-systems/rove`). Property tests with shrinking (`rove/property`) shipped in 0.12.0 ([rove#9](https://github.com/egao1980/rove/pull/9), [cl-stack#589](https://github.com/egao1980/cl-stack/issues/589)); 0.12.1 lowers equal choices together. Function and method mocks (`rove/mock`) shipped in 0.13.0 ([rove#12](https://github.com/egao1980/rove/pull/12), [cl-stack#590](https://github.com/egao1980/cl-stack/issues/590)); 0.13.1 puts `closer-mop` in the package metadata; 0.13.2 writes that entry so qlot reads it ([cl-repository#345](https://github.com/egao1980/cl-repository/issues/345)).

Stack test runner is Rove. The fork carries what pytest / JUnit users expect; each piece is also an upstream PR. Gap table: [ROVE-GAPS.md](../ROVE-GAPS.md). Parametrize design: [ROVE-PARAMETRIZE.md](../ROVE-PARAMETRIZE.md).

## What the fork adds over upstream

| Python / Java | Rove fork | Upstream PR |
|---|---|---|
| `@pytest.mark.parametrize` | `deftest-parametrize` (`:ids`, `:rows`) | [fukamachi/rove#76](https://github.com/fukamachi/rove/pull/76) |
| `@pytest.mark.slow`, `-m` | `deftest` `:marks`, `run` `:marks` | [#77](https://github.com/fukamachi/rove/pull/77) |
| `pytest-timeout` | `deftest` `:timeout`, `*default-test-timeout*` | #77 |
| `pytest-xdist` sharding | `run` `:shard` / `:shards` | #77 |
| JUnit XML | `:style :junit`, `:junit-file` | [#78](https://github.com/fukamachi/rove/pull/78) |
| assertion diffs | expected / actual diff for `equal` `equalp` `string=` `=` `eql` | #78 |
| pytest fixtures | `deffixture` / `with-fixture` (`:test` `:suite` `:session`) | [#79](https://github.com/fukamachi/rove/pull/79) |
| — | `rove:run` inside an ASDF action skips the nested load (0.11.2) | — |

## Property tests (`rove/property`) — Hypothesis role

**Gap:** no property testing with shrinking in the stack. `rove/property` is an opt-in secondary system of the fork: depend on `"rove/property"`; plain `"rove"` users load nothing new.

API (package `rove/property`):

- Generators: `gen-integer (&key min max)`, `gen-float (&key min max)`, `gen-boolean ()`, `gen-character (&key alphabet)`, `gen-string (&key alphabet min-length max-length)`, `gen-list (element &key min-length max-length)`, `gen-alist (key value &key min-length max-length)`, `gen-instance (class &rest initarg-generators)`, `gen-constant (value)`, `gen-element (sequence)`
- Combinators: `gen-map (fn gen &rest gens)`, `gen-bind (gen fn)`, `gen-such-that (pred gen &key max-tries)` (alias `gen-filter`), `gen-one-of (gen &rest gens)`, `gen-tuple (&rest gens)`, `gen-frequency (&rest (weight gen))`; `sample (gen &key count seed)`
- Running: `(for-all ((var gen)*) [:seed :examples :deadline :max-shrinks] body*)` inside `deftest`; `(defproperty name bindings . body)` = `deftest` + `for-all`; `check-property (gens fn &key seed examples deadline max-shrinks)` → `property-result` (`passed-p` `seed` `examples-run` `original` `counterexample` `shrinks` `condition`)
- Settings: `*property-seed*` (NIL = fresh), `*property-examples*` (100), `*property-deadline*` (seconds or NIL, default NIL), `*property-max-shrinks*` (1000)

Conditions and restarts: `property-error` → `generator-exhausted` (`gen-such-that` gave up; runner restart `skip-example` discards the example), `property-unsatisfiable` (`skipped`; every example skipped), `deadline-exceeded` (`elapsed`, `deadline`; counts as a failing example and is shrunk).

## Mocks (`rove/mock`) — unittest.mock role

**Gap:** each repo hand-rolled stubs. `rove/mock` is an opt-in secondary system: depend on `"rove/mock"`. Needs `closer-mop` (method specializers) and `bordeaux-threads`.

```lisp
(with-mocked-functions ((fetch-url :returns "<html/>" :as m))
  (crawl "https://example.com")
  (ok (mock-called-once-with-p m "https://example.com")))

(with-mocked-methods (((area :as m) :around ((s square)) (* 10 (call-next-method))))
  (ok (= 40 (area (make-instance 'square :side 2)))))
```

- `with-mocked-functions ((name [replacement] &key as returns wraps create)*)`: global `fdefinition` swap; `replacement` (side_effect), `:returns` (return_value, evaluated once, multiple values kept), `:wraps t` (spy on the original), `:create t` (undefined name, unbound again after)
- `with-mocked-methods ((name-or-(name :as var) {qualifier}* lambda-list . body)*)`: a `defmethod` for the extent; a method with the same qualifiers and specializers is put back, a new generic function is unbound again; `call-next-method` works; `&key` arguments recorded through an added `&rest`
- Records (`mock-call`: `args` `values` `returned-p` `thread`) under a lock: `mock-calls` `mock-call-count` `mock-called-p` `mock-call-args-list` `mock-last-call-args` `mock-called-with-p` `mock-called-once-with-p` `mock-any-call-p` `mock-reset`; `make-mock` + `mock-function` for a standalone callback
- Conditions: `mock-error` (macro, special operator, `COMMON-LISP` function, plain function given to `with-mocked-methods`), `mock-undefined-function` (restart `create-function`), warning `mock-inline-warning` (declaimed inline, compiler macro, SBCL source transform)

| Decision | Choice |
|---|---|
| **Restore** | `unwind-protect` cleanup in the thread that set the mock up; nested mocks of one name restore in order |
| **Threads** | Global like `patch`: all threads see the mock and are recorded; one name is not mocked from two threads at once |
| **Compiled-in calls** | Documented, not worked around: inlined / compiler-macro / source-transform callers keep the original (warning), also code compiled while the mock runs (SBCL still inlines; a constant `(funcall 'accessor x)` is a direct call). A `notinline` call, the symbol in a variable or `fdefinition` see the mock; SBCL may trust a same-file function's derived return type (CLHS 3.2.2.3) |
| **Matching** | Arguments compare with `equal`; no matchers (`ANY`) or auto-specced attribute mocks in v1 |

## Coverage (`cl-repo test --coverage`) — coverage.py / JaCoCo role

Shipped in cl-repository-client **0.28.0** ([cl-repository#320](https://github.com/egao1980/cl-repository/issues/320)). Works with any test runner; SBCL 2.6.0+ (sb-cover).

```sh
cl-repo test --coverage
cl-repo test --coverage-min 80 --coverage-html coverage/html --coverage-lcov coverage/lcov.info
```

- Instruments the project's own systems in the checkout (the system under test and what its test systems load); test systems and dependencies stay plain
- Prints expressions (sb-cover), branches and lines per file and in total; `--coverage-min` checks total expressions (condition `coverage-below-minimum`, restart `continue`)
- Other Lisps, older SBCL, `CL_REPO_TEST_IN_PROCESS=1`: `coverage-unsupported`, exit 1
- CI: `test-system.yml` `with: { coverage: "true", coverage-min: "80" }` → summary in the log, `coverage-<os>` artifact (LCOV + HTML)

## Locked decisions

| Decision | Choice |
|---|---|
| **Packaging** | Secondary system `rove/property` of the fork (package-inferred `property.lisp`); not reexported from `rove` |
| **Dependencies** | None beyond rove. Rove sits under every stack test system, so it cannot depend on cl-stack libraries; the seeded PRNG lives inside `rove/property` |
| **Failure** | An example fails when the body returns NIL, signals an `error`, a Rove assertion in it fails, or it passes the deadline |
| **Reporting** | Search and shrink assertions stay silent. `for-all` records one assertion; on failure it reruns the shrunk example with assertions shown and prints the counterexample and the seed |
| **Seed** | Always printed on failure; same seed, same first counterexample (`*property-seed*` or `:seed`) |
| **Shrinking** | Integrated: values from `gen-map` / `gen-such-that` / `gen-bind` shrink through the combinator; tuples, instances and lists shrink left to right |
| **Low-level protocol** | Generation and shrink internals are not exported in v1; custom generators come from combinators |

## Out of scope (v1)

Example database (replay of past failures from disk), stateful / rule-based testing, `assume` in the body, coverage-guided search, health checks beyond `property-unsatisfiable`, targeted search.

## Parity

Gold minima from Hypothesis (`find`), frozen in the fork: `scripts/property-gold.py` (`uv run --with hypothesis`) → `tests/data/property-gold.sexp`. Cases: integers (< 1000 → 1000, bounded min), floats (≥ 1.5 → 2.0, > 0 → 1.0), strings (no `#\a` → `"a"`), lists (length < 3 → `(0 0 0)`, sum, min-length), alists, CLOS instances (`builds`), map, such-that, one-of, tuple; equal values that shrink together (equal pair ≥ 5 → `(5 5)`, run of 3 over `"ab"` → `"aaa"`, run-length bug → `"aaaaaaaaaa"`, seeds 1-10, rove 0.12.1). `rove/tests/property` must shrink to the same values.
