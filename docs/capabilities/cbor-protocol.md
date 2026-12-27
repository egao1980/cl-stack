# cbor-protocol (P2)

**Status:** shipped. [`egao1980/cbor-protocol`](https://github.com/egao1980/cbor-protocol) OCI **0.2.1** (`stack-cbor`)

cbor-protocol reads and writes CBOR, the binary data format of RFC 8949. It maps values to Lisp the same way [`json-protocol`](json-protocol.md) does, and adds byte strings and tags. It implements [`serdes-protocol`](serdes.md) as the `:cbor` format (binary, `application/cbor`). It also soft-hooks `http-protocol` `:cbor`.

Conventions are in [API.md](../API.md). The gap row is in [STDLIB-GAP.md](../STDLIB-GAP.md).

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | Format stack implements serdes |
| **Mapping** | An object becomes an equal hash-table with string keys. An array becomes a vector. null → `:null`; false → `nil`; true → `t` |
| **Bytes** | `(vector (unsigned-byte 8))` |
| **Tags** | `cbor-tag`. Tags 2/3 decode to bignums |
| **Lengths** | Definite lengths on encode. Indefinite lengths on decode |
| **Floats** | every Lisp (cbor-protocol 0.2.1), through binary-protocol `float-bits` |

## Non-goals

- CDDL
- Wrapping a QL CBOR library
