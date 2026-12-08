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

## Non-goals

These are out of scope:

- `arrow-backend-*` / nanoarrow / Arrow C++ / Flight / C Data Interface / compute
- `AES_GCM_CTR_V1`, KMS, INTERVAL
- Compiling an Arrow schema into a `defschema`
