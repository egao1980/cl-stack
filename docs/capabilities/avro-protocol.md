# avro-protocol (P2)

**Status:** shipped. [`egao1980/avro-protocol`](https://github.com/egao1980/avro-protocol) is on OCI at **0.1.2** (`stack-avro`), together with `schema-protocol-avro` **0.1.2**.

This library covers the Avro binary encoding. A writer schema is required. A reader schema is optional and brings schema resolution and defaults.

- It implements [`serdes-protocol`](serdes.md) `:avro` (`application/avro`, `avro/binary`).
- `schema-protocol-avro` registers [`schema-protocol`](schema.md) `:avro` (`emit-schema` / `parse-schema`; `avro-schema` wraps emit).
- It soft-hooks `http-protocol` `:avro`.

The conventions are in [API.md](../API.md). The gap row is in [STDLIB-GAP.md](../STDLIB-GAP.md).

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | The format stack implements serdes. Schema emit is a sibling system |
| **Schema** | A JSON string, a hash-table or a compiled `avro-schema` |
| **Serdes** | Bind `*avro-schema*` or pass `(:schema SCH :octets OCTETS)` |
| **Mapping** | Same as json-protocol. Unions pick the first matching branch |
| **Floats** | every Lisp (avro-protocol 0.3.2), through binary-protocol `float-bits` |

## Non-goals

- Avro JSON encoding
- object-container files
- wrapping a QL Avro library
