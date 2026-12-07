# Rove `deftest-parametrize` design

**Upstream PR:** [fukamachi/rove#76](https://github.com/fukamachi/rove/pull/76) (open)  
**Fork:** [egao1980/rove](https://github.com/egao1980/rove), merged ([fork#1](https://github.com/egao1980/rove/pull/1)); published as `rove` **0.12.1** on GHCR  
**Issues:** cl-stack #7 / #27 / #28

## Goal

One test body × many input rows (pytest/JUnit parametrize shape), without forking Rove's runner model.

## Contribution constraints (kept for upstream)

- Expands to plain `deftest` only — no private Rove APIs.
- Package-inferred file `rove/core/parametrize` + reexport from `rove/main` (matches existing layout).
- No version bump in the PR (maintainer chooses).
- README documents the API without coupling to cl-stack.

## API

```lisp
(deftest-parametrize name
    ((var*) [:ids ids] [:rows form] row*)
  body…)
```

| Piece | Meaning |
|-------|---------|
| `var*` | symbols bound in `body` |
| `row` | value list (or bare atom for a single var) |
| `:ids` | per-row name suffixes → `NAME/ID` (else `NAME/0`…) |
| `:rows` | load-time form → list of rows (still registers via `deftest`) |

Hooks, reporters, and `run-test` see normal per-row tests.

## Non-goals (later gaps)

Nested parametrize. Fixtures / markers / JUnit / timeout / diffs / shard → [ROVE-GAPS.md](ROVE-GAPS.md) (shipped on the fork since 0.10.2; marks, timeout and shard merged upstream in fukamachi/rove#77).

## Pin

Load the published fork: `(cl-repo:load-system "rove" :version "0.13.3")`, or list `rove` in the test system's `:depends-on` and let `cl-repo test` install it. No git pin.