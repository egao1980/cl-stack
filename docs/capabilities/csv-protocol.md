# csv-protocol (P1)

**Status:** **shipped**. [`egao1980/csv-protocol`](https://github.com/egao1980/csv-protocol) is on OCI at **0.1.0** (`stack-csv`)  
**Cookbook:** [csv.md](../cookbooks/csv.md)

CLOS encoding and decoding for CSV in the RFC 4180 dialects. It implements [`serdes-protocol`](serdes.md) for `:csv` and `:tsv`. The codec is first-party and does not use `cl-csv`.

The conventions are in [API.md](../API.md). The gap row is in [STDLIB-GAP.md](../STDLIB-GAP.md).

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | The format stack implements serdes itself (not a `serdes-backend-csv` shim). |
| **Codec** | First-party and incremental, following RFC 4180, so quoted newlines work. It is not line-based. |
| **Document** | A vector of rows. |
| **Row (`:header t`)** | A hash-table (`equal`) with **string** keys. |
| **Row (`:header nil`)** | A vector of strings. |
| **Field** | A string. With `:quoting :nonnumeric`, decoding may yield numbers. |
| **Empty field** | `""` |
| **Dialect** | A `csv-dialect` CLOS object, shaped like Python's `csv.Dialect`. It is **not** `sql-query-csv:csv-dialect`, which belongs to the SQL catalog. |
| **Presets** | `:rfc4180` (default), `:excel`, `:excel-tab` / `:tsv`, `:excel-eu` (`;`), `:unix` |
| **Slots** | `delimiter` `quote-char` `escape-char` `double-quote` `skip-initial-space` `line-terminator` `quoting` (`:minimal` `:all` `:nonnumeric` `:none`) |
| **`:header`** | A reader option, not a dialect field. |
| **Serdes extras** | The façade does not forward keyword arguments. Use `*csv-dialect*`, a configured backend, or `:format :tsv`. |
| **Streams** | Specialize `stream-*-value` (not the default `read-line`). |
| **Events** | `:header` `:begin-row` `:field` `:end-row` |
| **Errors** | `csv-error` / `csv-encode-error` / `csv-parse-error`, with the restarts `use-value` / `continue`. |

---

## Non-goals

- Migrating `sql-query-csv` onto this codec
- An Excel dialect zoo beyond the presets
- A global number-coerce flag
- A `cl-csv` backend
- XML
