# Rove `deftest-parametrize` design

`deftest-parametrize` adds data-driven tests to Rove. This note records its design and where it lives.

**Upstream PR:** [fukamachi/rove#76](https://github.com/fukamachi/rove/pull/76) (open)  
**Fork:** [egao1980/rove](https://github.com/egao1980/rove), merged ([fork#1](https://github.com/egao1980/rove/pull/1)); published as `rove` **0.12.1** on GHCR  
**Issues:** cl-stack #7 / #27 / #28

## Goal

Run one test body over many input rows, in the shape of pytest and JUnit parametrize. Rove's runner model stays as it is: the feature does not fork it.

## Contribution constraints (kept for upstream)

- The macro expands to plain `deftest` only. It uses no private Rove APIs.
- The code is a package-inferred file, `rove/core/parametrize`, reexported from `rove/main`. This matches the existing layout.
- The PR has no version bump. The maintainer chooses the version.
- The README documents the API without coupling it to cl-stack.

## API

```lisp
(deftest-parametrize name
    ((var*) [:ids ids] [:rows form] row*)
  body…)
```

| Piece | Meaning |
|-------|---------|
| `var*` | The symbols bound in `body`. |
| `row` | A list of values, or a bare atom when there is a single var. |
| `:ids` | Name suffixes, one per row. The test is named `NAME/ID`. Without them the names are `NAME/0` and so on. |
| `:rows` | A form evaluated at load time that returns the list of rows. The tests still register through `deftest`. |

Hooks, reporters and `run-test` see normal tests, one per row.

## Non-goals (later gaps)

Nested parametrize is out of scope. Fixtures, markers, JUnit output, timeouts, diffs and sharding are tracked in [ROVE-GAPS.md](ROVE-GAPS.md). They have shipped on the fork since 0.10.2, and marks, timeout and shard were merged upstream in fukamachi/rove#77.

## Pin

Load the published fork with `(cl-repo:load-system "rove" :version "0.13.3")`. Or list `rove` in the test system's `:depends-on` and let `cl-repo test` install it. No git pin is needed.