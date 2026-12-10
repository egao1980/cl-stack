# Conditions / restarts (P2)

**Issues:** [#107](https://github.com/egao1980/cl-stack/issues/107)  
**Status:** cookbook **shipped**. The goal is to teach CLHS 9 and **not** to wrap it away. Cookbook: [conditions.md](../cookbooks/conditions.md)

For error handling the language is the library. First-party stack code signals conditions and offers restarts. Status-code returns and Java-style wrap-and-rethrow are not the failure path.

The conventions are in [API.md](../API.md). The gap is tracked in [STDLIB-GAP.md](../STDLIB-GAP.md).

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Signal** | `error` / `cerror` / `signal` / `warn`. The protocol owns the condition types. Backends signal them. |
| **Names** | CLHS names come first: `use-value`, `store-value`, `continue`, `abort`, `muffle-warning`. ASDF's `retry` goes at the **operation** boundary. |
| **Policy** | `handler-bind` above the primitive. `handler-case` only to unwind or translate. |
| **Wire codes** | They are slots on the condition. Bind on the **type**, not on integers. |
| **Sugar** | `invoke-*` / `with-auto-*` (pathlib, …) are optional `find-restart` wrappers. They are not a second protocol. |
| **No library** | There is no stack conditions utility. CLHS, Alexandria and UIOP are enough. |

When you add conditions, match the prior art:

- pathlib: domain restarts at the signal site, plus `retry` at the operation site.
- HTTP: a taxonomy, plus a urllib3-style retry **policy object**, not a restart.
- process: a timeout condition.
- schema: a per-field `use-value`.

---

## Non-goals

- A `cl-stack-conditions` ASDF system
- Replacing the CLHS restart functions with a private `invoke-use-value` as the advertised API
- A catch-all `error` handler in backends to “keep the server up”
