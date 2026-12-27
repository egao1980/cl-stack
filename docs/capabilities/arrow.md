# arrow-protocol

**Status:** wave-1 is **shipped**: native Lisp Arrow IPC and Parquet, with the serdes formats `:arrow` and `:parquet`.

arrow-protocol is a CLOS library for Apache Arrow and Parquet data. It is written in Lisp. It is **not** a CFFI wrap of Arrow C++.

The diagram shows where it sits: it builds on serdes-protocol and registers two formats there.

```text
serdes-protocol
       ▲
arrow-protocol   (schema/table + IPC + parquet)
       ▲ registers
:arrow    IPC file (encode) / IPC stream (stream-*-value)
:parquet  parquet file (encode only)

schema-protocol-arrow   defschema → arrow-schema + parse-schema + table↔objects
```

The cookbook is [serdes.md](../cookbooks/serdes.md). Emitting schemas is covered in [schema.md](schema.md).

---

## Repos

| Layer | Repo | OCI |
|-------|------|-----|
| Codec + serdes (`stack-arrow`) | [`arrow-protocol`](https://github.com/egao1980/arrow-protocol) | **0.1.1** |
| Schema emit/parse (`stack-schema-arrow`) | [`schema-protocol-arrow`](https://github.com/egao1980/schema-protocol-arrow) | **0.1.2** |

## Surface

The types are scalars (`:int8`–`:64`, `:utf8`, `:bool`, dates and times, `(:decimal p s)`), `(:list)`, `(:struct)` and `(:map)`. A missing value is `:null`.

```lisp
(stack-arrow:table-from-rows rows :schema schema)
(stack-arrow:encode table :format :arrow)     ; IPC file
(stack-arrow:encode table :format :parquet)   ; snappy+dict if loaded
(stack-arrow:decode octets :format :parquet)
```

Notes on Parquet:

- Writing produces the compliant 3-level LIST. Reading accepts the compliant form **and** the Spark 2-level bag.
- Compressors are soft: `cl-stack-snappy`, zstd, brotli and gzip.
- Encryption is `AES_GCM_V1` through `crypto-protocol` (`:footer-key`).

Floats keep every bit through IPC and Parquet, float16 NaN and infinities too (0.7.1); a value too large for float16 is written as infinity. In Parquet, float16 is the FLOAT16 logical type (0.8.0).

Metadata (0.7.0, [arrow-protocol#22](https://github.com/egao1980/arrow-protocol/issues/22)): alists of strings, where pyarrow has them.

- Field and schema: `:metadata` of `make-arrow-field` and `make-arrow-schema`. Kept in IPC files and streams, Parquet and the C Data Interface.
- File: `:key-value-metadata` of `encode`; read with `parquet-key-value-metadata` and `ipc-key-value-metadata`, which decode no data.
- The schema's list is in the Parquet footer too, so other readers (DuckDB's `parquet_kv_metadata`) see it.
- `ARROW:schema` is the library's; `ARROW:extension:*` belongs on a field. Elsewhere both are refused.
- Demo: [cl-stack-demos `harness/data`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/data), demo 8.

## Non-goals

These are out of scope:

- `arrow-backend-*` / nanoarrow / Arrow C++ / Flight / C Data Interface / compute
- `AES_GCM_CTR_V1`, KMS, INTERVAL
- Compiling an Arrow schema into a `defschema`
