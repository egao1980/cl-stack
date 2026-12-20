# Rove gaps (dogfood)

The stack's test runner is [fukamachi/rove](https://github.com/fukamachi/rove). This page tracks what Rove lacks compared with pytest and JUnit.

Each gap is closed in the fork [`egao1980/rove`](https://github.com/egao1980/rove) and then sent upstream as a PR. The stack stays on Rove and does not hop to another framework. The fork is a published package: `rove` **0.14.0** on GHCR (`ghcr.io/egao1980/cl-systems/rove`). Every row below ships in it.

The design note is [ROVE-PARAMETRIZE.md](ROVE-PARAMETRIZE.md). The module backlog is [STDLIB-MODULES.md](STDLIB-MODULES.md).

| Gap (vs Py/Java) | Status | Issue / PR |
|------------------|--------|------------|
| Parametrize / data-driven | **fork**; upstream PR open (`deftest-parametrize`) | #7 · #27 · #28 · [fukamachi/rove#76](https://github.com/fukamachi/rove/pull/76) · [fork#1](https://github.com/egao1980/rove/pull/1) |
| Markers / subset select | **merged upstream** (`deftest` `:marks` + `run` `:marks`) | [fukamachi/rove#77](https://github.com/fukamachi/rove/pull/77) (merged) · fork 0.10.2 |
| Per-test timeout | **merged upstream** (`:timeout` / `*default-test-timeout*`) | [fukamachi/rove#77](https://github.com/fukamachi/rove/pull/77) (merged) · fork 0.10.2 |
| Parallel (or CI sharding first) | **merged upstream** (`:shard` / `:shards`); process-parallel still later | [fukamachi/rove#77](https://github.com/fukamachi/rove/pull/77) (merged) · fork 0.10.2 |
| JUnit XML / structured report | **fork**; upstream PR open (`:style :junit` + `:junit-file`) | [fukamachi/rove#78](https://github.com/fukamachi/rove/pull/78) · fork 0.10.2 |
| Pretty failure diffs | **fork**; upstream PR open (`equal` / `equalp` / `string=` / `=` / `eql`) | [fukamachi/rove#78](https://github.com/fukamachi/rove/pull/78) · fork 0.10.2 |
| Fixtures / scoped setup | **upstream hooks** (`suite-around` / `each-around` / `system-around` …, fork 0.14.0); named fixtures **pending** in `rove-fixtures` (fork dropped `deffixture` / `with-fixture`) | [fukamachi/rove#79](https://github.com/fukamachi/rove/pull/79) (closed) · [#119](https://github.com/fukamachi/rove/pull/119) · [#121](https://github.com/fukamachi/rove/pull/121) · [cl-stack#1000](https://github.com/egao1980/cl-stack/issues/1000) |
| Property tests + shrinking (Hypothesis) | **fork** 0.12.0 (`rove/property`, opt-in; 0.12.1 lowers equal choices together) | [cl-stack#589](https://github.com/egao1980/cl-stack/issues/589) · [fork#9](https://github.com/egao1980/rove/pull/9) · [brief](capabilities/testing.md) |

Still open: shared mocks ([cl-stack#590](https://github.com/egao1980/cl-stack/issues/590)) and coverage in `cl-repo test` ([cl-repository#320](https://github.com/egao1980/cl-repository/issues/320)).

Update this table when you file a Rove-gap issue.
