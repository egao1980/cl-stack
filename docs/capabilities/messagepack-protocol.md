# messagepack-protocol (P2)

**Status:** shipped. [`egao1980/messagepack-protocol`](https://github.com/egao1980/messagepack-protocol) is published as OCI **0.1.0** (`stack-messagepack`).

This library reads and writes MessagePack. It uses the same Lisp mapping as [`json-protocol`](json-protocol.md) and adds `bin` and `ext`. It implements [`serdes-protocol`](serdes.md) for `:messagepack` and `:msgpack` (binary, `application/msgpack`). Soft-hooks `http-protocol`.

The conventions are in [API.md](../API.md). The gap row is in [STDLIB-GAP.md](../STDLIB-GAP.md).

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | Format stack implements serdes |
| **Canonical keyword** | `:messagepack` (media-type lookup). `:msgpack` is an alias |
| **Null / false** | `:null` → 0xc0. Lisp `nil` → false (0xc2) |
| **Timestamp** | ext type `-1` → `msgpack-timestamp` |
| **Floats** | SBCL in 0.1.0 |

## Non-goals

- wrapping `cl-messagepack`
