# testing (Rove fork)

**Status:** **published**. [`egao1980/rove`](https://github.com/egao1980/rove) is at OCI **0.16.0** (`ghcr.io/egao1980/cl-systems/rove`).

- Property tests with shrinking (`rove/property`) shipped in 0.12.0 ([rove#9](https://github.com/egao1980/rove/pull/9), [cl-stack#589](https://github.com/egao1980/cl-stack/issues/589)). 0.12.1 lowers equal choices together.
- Function and method mocks (`rove/mock`) shipped in 0.13.0 ([rove#12](https://github.com/egao1980/rove/pull/12), [cl-stack#590](https://github.com/egao1980/cl-stack/issues/590)). 0.13.1 puts `closer-mop` in the package metadata. 0.13.2 writes that entry so qlot reads it ([cl-repository#345](https://github.com/egao1980/cl-repository/issues/345)).
- 0.14.0 merges upstream master (hooks, new result model, CLI) and drops the built-in fixtures ([rove#19](https://github.com/egao1980/rove/pull/19), [cl-stack#999](https://github.com/egao1980/cl-stack/issues/999)). Fork additions: [docs/fork.md](https://github.com/egao1980/rove/blob/master/docs/fork.md).
- 0.16.0 depends on no cl-stack system ([rove#23](https://github.com/egao1980/rove/pull/23), [cl-stack#1281](https://github.com/egao1980/cl-stack/issues/1281)). `with-local-envs` and `run :env` change variables through `rove:*environment-setter*`; ABCL has no way of its own, and there [`cl-stack-rove`](https://github.com/egao1980/cl-stack-rove) 0.1.0 fills the hook when it is loaded. Demo: `harness/rove-env`. `rove/mock` uses `bordeaux-threads`.
- Named fixtures: [`rove-fixtures`](https://github.com/egao1980/rove-fixtures) **0.1.1** on GHCR ([rove-fixtures#2](https://github.com/egao1980/rove-fixtures/pull/2), [#4](https://github.com/egao1980/rove-fixtures/pull/4), [cl-stack#1000](https://github.com/egao1980/cl-stack/issues/1000)); demo [harness/fixtures](https://github.com/egao1980/cl-stack-demos/tree/main/harness/fixtures).

The stack's test runner is Rove. The fork carries what pytest and JUnit users expect, and each piece is also an upstream PR. The gap table is in [ROVE-GAPS.md](../ROVE-GAPS.md). The parametrize design is in [ROVE-PARAMETRIZE.md](../ROVE-PARAMETRIZE.md).

## What the fork adds over upstream

| Python / Java | Rove fork | Upstream PR |
|---|---|---|
| `@pytest.mark.parametrize` | `deftest-parametrize` (`:ids`, `:rows`) | [fukamachi/rove#76](https://github.com/fukamachi/rove/pull/76) |
| `@pytest.mark.slow`, `-m` | `deftest` `:marks`, `run` `:marks` | [#77](https://github.com/fukamachi/rove/pull/77) |
| `pytest-timeout` | `deftest` `:timeout`, `*default-test-timeout*` | #77 |
| `pytest-xdist` sharding | `run` `:shard` / `:shards` | #77 |
| JUnit XML | `:style :junit`, `:junit-file` | [#78](https://github.com/fukamachi/rove/pull/78) |
| assertion diffs | A diff of expected and actual for `equal` `equalp` `string=` `=` `eql` | #78 |
| pytest fixtures | Upstream hooks: `suite-around`, `each-around`, `each-setup` / `each-teardown`, `system-around` / `-setup` / `-teardown` (0.14.0). Named fixtures (`deffixture` / `with-fixture`) were dropped from the fork; they live in [`rove-fixtures`](#named-fixtures-rove-fixtures--pytest-fixtures-role) ([cl-stack#1000](https://github.com/egao1980/cl-stack/issues/1000)) | [#79](https://github.com/fukamachi/rove/pull/79) closed for hooks ([#119](https://github.com/fukamachi/rove/pull/119), [#121](https://github.com/fukamachi/rove/pull/121)) |
| — | `rove:run` inside an ASDF action skips the nested load (0.11.2) | — |

## Property tests (`rove/property`) — Hypothesis role

**Gap:** the stack had no property testing with shrinking. `rove/property` is an opt-in secondary system of the fork. To use it, depend on `"rove/property"`. Users of plain `"rove"` load nothing new.

The API is in the package `rove/property`:

- Generators: `gen-integer (&key min max)`, `gen-float (&key min max)`, `gen-boolean ()`, `gen-character (&key alphabet)`, `gen-string (&key alphabet min-length max-length)`, `gen-list (element &key min-length max-length)`, `gen-alist (key value &key min-length max-length)`, `gen-instance (class &rest initarg-generators)`, `gen-constant (value)`, `gen-element (sequence)`
- Combinators: `gen-map (fn gen &rest gens)`, `gen-bind (gen fn)`, `gen-such-that (pred gen &key max-tries)` (alias `gen-filter`), `gen-one-of (gen &rest gens)`, `gen-tuple (&rest gens)`, `gen-frequency (&rest (weight gen))`. There is also `sample (gen &key count seed)`
- Running:
  - `(for-all ((var gen)*) [:seed :examples :deadline :max-shrinks] body*)` goes inside a `deftest`.
  - `(defproperty name bindings . body)` is `deftest` plus `for-all`.
  - `check-property (gens fn &key seed examples deadline max-shrinks)` returns a `property-result` (`passed-p` `seed` `examples-run` `original` `counterexample` `shrinks` `condition`).
- Settings: `*property-seed*` (NIL means a fresh seed), `*property-examples*` (100), `*property-deadline*` (seconds or NIL, default NIL), `*property-max-shrinks*` (1000)

Conditions and restarts, all under `property-error`:

- `generator-exhausted`: `gen-such-that` gave up. The runner's restart `skip-example` discards the example.
- `property-unsatisfiable` (`skipped`): every example was skipped.
- `deadline-exceeded` (`elapsed`, `deadline`): it counts as a failing example and is shrunk.

## Mocks (`rove/mock`) — unittest.mock role

**Gap:** each repo hand-rolled its own stubs. `rove/mock` is an opt-in secondary system. To use it, depend on `"rove/mock"`. It needs `closer-mop` (for method specializers) and `bordeaux-threads`.

```lisp
(with-mocked-functions ((fetch-url :returns "<html/>" :as m))
  (crawl "https://example.com")
  (ok (mock-called-once-with-p m "https://example.com")))

(with-mocked-methods (((area :as m) :around ((s square)) (* 10 (call-next-method))))
  (ok (= 40 (area (make-instance 'square :side 2)))))
```

- `with-mocked-functions ((name [replacement] &key as returns wraps create)*)` swaps the global `fdefinition`. Its options:
  - `replacement` plays the role of side_effect.
  - `:returns` plays the role of return_value. It is evaluated once, and multiple values are kept.
  - `:wraps t` spies on the original.
  - `:create t` is for an undefined name, which is unbound again afterwards.
- `with-mocked-methods ((name-or-(name :as var) {qualifier}* lambda-list . body)*)` is a `defmethod` that lasts for the extent of the form. A method with the same qualifiers and specializers is put back afterwards, and a new generic function is unbound again. `call-next-method` works. `&key` arguments are recorded through an added `&rest`.
- Calls are recorded under a lock as `mock-call` records (`args` `values` `returned-p` `thread`). The readers are `mock-calls` `mock-call-count` `mock-called-p` `mock-call-args-list` `mock-last-call-args` `mock-called-with-p` `mock-called-once-with-p` `mock-any-call-p` `mock-reset`. Use `make-mock` with `mock-function` for a standalone callback.
- Conditions:
  - `mock-error`: the name is a macro, a special operator or a `COMMON-LISP` function, or a plain function was given to `with-mocked-methods`.
  - `mock-undefined-function`, with the restart `create-function`.
  - The warning `mock-inline-warning`: the function is declaimed inline, or has a compiler macro or an SBCL source transform.

| Decision | Choice |
|---|---|
| **Restore** | Cleanup runs in `unwind-protect`, in the thread that set the mock up. Nested mocks of one name restore in order |
| **Threads** | Global, like `patch`: all threads see the mock and are recorded. One name is not mocked from two threads at once |
| **Compiled-in calls** | Documented, not worked around. Callers that were inlined, or that use a compiler macro or a source transform, keep the original (with a warning). So does code compiled while the mock runs: SBCL still inlines, and a constant `(funcall 'accessor x)` is a direct call. A `notinline` call, the symbol in a variable, or `fdefinition` see the mock. SBCL may trust a same-file function's derived return type (CLHS 3.2.2.3) |
| **Matching** | Arguments compare with `equal`. No matchers (`ANY`) or auto-specced attribute mocks in v1 |

## Named fixtures (`rove-fixtures`) — pytest fixtures role

**Gap:** Rove's hooks wrap a whole system, package or test. They give no named, reusable fixture with a value and a teardown. Upstream closed the fixtures PR ([fukamachi/rove#79](https://github.com/fukamachi/rove/pull/79)) to keep Rove small, so fixtures are a separate library: [`egao1980/rove-fixtures`](https://github.com/egao1980/rove-fixtures), system `rove-fixtures`, package `rove-fixtures` ([cl-stack#1000](https://github.com/egao1980/cl-stack/issues/1000)). It works with plain upstream Rove as well.

```lisp
(deffixture tmp-dir ()
  (let ((dir (make-temp-dir)))
    (yield dir)                       ; the value WITH-FIXTURE binds
    (delete-directory-tree dir)))     ; teardown: runs on any exit

(deffixture repo (tmp-dir)            ; depends on TMP-DIR; the variable holds its value
  (yield (init-repo tmp-dir)))

(deftest writes-file
  (with-fixture (dir tmp-dir)
    (ok (probe-file dir))))

(with-fixtures ((dir tmp-dir) (r repo)) ...)

(use-fixtures :each tmp-dir)                  ; rove:each-around of this package
(use-fixtures :suite test-db)                 ; rove:suite-around of this package
(use-system-fixtures "myapp/tests" test-db)   ; rove:system-around of that system

(fixture-value 'test-db)                      ; innermost active value
(rove:each-around (run)                       ; combine with a hand-written hook
  (let ((*mode* :strict))
    (call-with-fixtures '(tmp-dir) run)))
```

API (all exported from `rove-fixtures`):

- `deffixture name (dependency*) [docstring] form*`: defines or replaces the fixture NAME (a symbol) and returns NAME. The body calls `(yield [value])` exactly once, as a top-level form of the body or inside `let`, `let*`, `progn` or `locally` (nested). Forms before `yield` are setup; the forms after it are teardown. Each dependency is a fixture name; the variable of the same name holds that fixture's value in setup and teardown (declared ignorable).
- `yield`: only valid inside a `deffixture` body.
- `with-fixture (var name) form*`, `with-fixtures ((var name)*) form*`: set up, bind VAR to the value, run the forms, tear down. The forms may start with declarations about the variables. Return the forms' values. `with-fixtures` sets up left to right (one after the other, like `let*`) and tears down right to left.
- `call-with-fixtures names thunk`: the function behind them. Sets up the fixtures named in the list NAMES (evaluated), left to right, calls THUNK with no arguments inside them, tears down, returns THUNK's values.
- `fixture-value name`: the value of the innermost active instance of NAME.
- `use-fixtures scope name*` (macro, names not evaluated): `:each` defines the current package's `rove:each-around`, `:suite` its `rove:suite-around`, to run the tests inside `call-with-fixtures`.
- `use-system-fixtures system name*` (macro): defines `rove:system-around` for SYSTEM the same way. Rove's rule holds: the form must sit in a file of that system.

Conditions, all under `fixture-error` (an `error`; reader `fixture-error-name`, the fixture name or NIL):

- `fixture-definition-error`: a malformed `deffixture` (`yield` nested anywhere else, a non-symbol name or dependency), `yield` outside `deffixture`, or a `use-fixtures` scope other than `:each` / `:suite`. Signalled at macroexpansion time. Subclasses: `fixture-did-not-yield` (no `yield` in the body), `fixture-yielded-twice` (more than one).
- `undefined-fixture`: a name with no `deffixture`, signalled when it is set up. Restart `use-value` (a fixture name to set up instead).
- `fixture-not-active`: `fixture-value` outside every active instance of the name. Restart `use-value` (the value to return).
- A dependency cycle signals a plain `fixture-error` when it is set up.

| Decision | Choice |
|---|---|
| **Yield** | Split at macroexpansion time (the #79 shape): the forms after `yield` become a teardown closure that runs under `unwind-protect`, so it keeps the setup's lexical bindings and runs on errors, `throw` and `return-from` too. Hence the yield placement rule and the macroexpansion-time conditions |
| **Active** | An instance is active from its `yield` until the wrapped code exits; not during its own setup or teardown. The active set is a dynamic binding: per thread, visible in Rove hooks and `:timeout` tests on SBCL, not in threads a test makes itself |
| **Fresh vs reused** | `with-fixture`, `with-fixtures`, `call-with-fixtures` and `use-fixtures` always set up a new instance; the innermost one wins for `fixture-value`. A dependency reuses the innermost active instance of its name, otherwise one is set up for the dependent's extent and torn down after it |
| **Teardown** | Reverse order of setup. Every instance that yielded is torn down, also when setup of a later one or an inner teardown signals. A fixture whose setup signals is not torn down (it never yielded) |
| **Scopes** | No scope argument on `deffixture`: the scope is where it is used. `:each` = a fresh instance per `deftest`, `:suite` = one per package run, `use-system-fixtures` = one per system run |
| **One hook per package** | Rove keeps one `each-around` and one `suite-around` per package (and one `system-around` per system). `use-fixtures` replaces an earlier hook of that scope, a hand-written one included, and a later one replaces it. To combine, write the hook by hand around `call-with-fixtures` |
| **Rove interface** | Only Rove's exported hooks (`suite-around`, `each-around`, `system-around`). No runner internals |
| **Dependencies** | `rove` only |

Out of scope (v1): parametrized fixtures, autouse, fixture introspection (`fixture-active-p`, listing), a session scope beyond `use-system-fixtures`.

## Coverage (`cl-repo test --coverage`) — coverage.py / JaCoCo role

Coverage shipped in cl-repository-client **0.28.0** ([cl-repository#320](https://github.com/egao1980/cl-repository/issues/320)). It works with any test runner. It needs SBCL 2.6.0+ (sb-cover).

```sh
cl-repo test --coverage
cl-repo test --coverage-min 80 --coverage-html coverage/html --coverage-lcov coverage/lcov.info
```

- It instruments the project's own systems in the checkout: the system under test and what its test systems load. Test systems and dependencies stay plain.
- It prints expressions (sb-cover), branches and lines, per file and in total. `--coverage-min` checks the total for expressions (condition `coverage-below-minimum`, restart `continue`).
- On other Lisps, on older SBCL, or with `CL_REPO_TEST_IN_PROCESS=1`, it signals `coverage-unsupported` and exits with 1.
- In CI, `test-system.yml` takes `with: { coverage: "true", coverage-min: "80" }`. That puts a summary in the log and uploads a `coverage-<os>` artifact (LCOV and HTML).

## Locked decisions

| Decision | Choice |
|---|---|
| **Packaging** | `rove/property` is a secondary system of the fork (package-inferred `property.lisp`). It is not reexported from `rove` |
| **Dependencies** | None beyond rove. Rove sits under every stack test system, so it cannot depend on cl-stack libraries. The seeded PRNG lives inside `rove/property` |
| **Failure** | An example fails when the body returns NIL, signals an `error`, a Rove assertion in it fails, or it passes the deadline |
| **Reporting** | Assertions stay silent during search and shrinking. `for-all` records one assertion. On failure it reruns the shrunk example with assertions shown and prints the counterexample and the seed |
| **Seed** | Always printed on failure. The same seed gives the same first counterexample (`*property-seed*` or `:seed`) |
| **Shrinking** | Integrated: values from `gen-map` / `gen-such-that` / `gen-bind` shrink through the combinator. Tuples, instances and lists shrink left to right |
| **Low-level protocol** | Generation and shrink internals are not exported in v1. Custom generators come from combinators |

## Out of scope (v1)

- An example database (replay of past failures from disk)
- Stateful or rule-based testing
- `assume` in the body
- Coverage-guided search
- Health checks beyond `property-unsatisfiable`
- Targeted search

## Parity

The gold minima come from Hypothesis (`find`) and are frozen in the fork. `scripts/property-gold.py` (`uv run --with hypothesis`) writes `tests/data/property-gold.sexp`. `rove/tests/property` must shrink to the same values.

The cases:

- integers (< 1000 → 1000, bounded min)
- floats (≥ 1.5 → 2.0, > 0 → 1.0)
- strings (no `#\a` → `"a"`)
- lists (length < 3 → `(0 0 0)`, sum, min-length)
- alists, CLOS instances (`builds`), map, such-that, one-of, tuple
- equal values that shrink together (equal pair ≥ 5 → `(5 5)`, run of 3 over `"ab"` → `"aaa"`, run-length bug → `"aaaaaaaaaa"`, seeds 1-10, rove 0.12.1)
