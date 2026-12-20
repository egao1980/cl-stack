# csv-protocol (P1)

**Status:** [`egao1980/csv-protocol`](https://github.com/egao1980/csv-protocol) ships as `csv-protocol` (nickname `stack-csv`).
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

## CSV 0.3.0 contract

[Issue #7](https://github.com/egao1980/csv-protocol/issues/7) covers writer interoperability, row mapping and event parser ownership.

### Writer

Use Python's `csv.writer` as the reference for quoting and escaping. These rules apply to both `encode` and `stream-encode-value`.

- Write finite floats as portable decimals (`1.5d0` becomes `1.5`). Scientific notation may use `e` or `E` when needed. Retain enough precision to read the value back. Omit Lisp float type markers.
- A symbol value contributes its exact `symbol-name`, independent of printer case. `NIL` is an empty field. Symbol header keys still become lowercase strings.
- Double a literal escape character in quoted and unquoted fields when the dialect defines one. Honor `double-quote` for embedded quote characters.
- A record with just one empty field must survive blank-line skipping. Write it as `""`, or signal `csv-encode-error` if quoting is disabled.

### Reader

`decode`, `make-csv-input-stream` and `make-csv-event-parser` accept `:skip-blank-lines` (default `t`). Ignore empty physical records terminated by CR, LF or CRLF, including before the header. Keep quoted empty strings, spaces, delimited empty fields and newlines inside quotes. With `nil`, a blank record supplies one empty field.

Mapping to hash tables in `decode`, `stream-decode-value` and `parse-next-element` must signal an error before losing data. Export these subclasses of `csv-parse-error` with explanatory `csv-error-message` values. Offer both CL restarts at the point of mapping.

| Error | `use-value` | `continue` |
|---|---|---|
| `csv-long-row` when a record has more fields than names | Supply a replacement list of field values for this row | Explicitly discard surplus fields for this row |
| `csv-duplicate-header` when names repeat under `equal` after key conversion | Supply a replacement list of header strings for this and following rows | Explicitly accept the last value for each repeated key |

Check replacements again. Apply the same rules to inferred and explicit headers. Preserve existing short rows, positional rows (`:header nil`) and lossless raw events.

### Event parsers

Implement `serdes-protocol:close-event-parser` for CSV. Release the parser's own input exactly once, including pathname sources closed before the first pull. Delegate to the next method and return `nil`. Leave caller streams open. Reading from a closed pathname input signals a stream error.

Honor `:max-string-length` through both `make-csv-event-parser` and the serdes event parser factory. The default `nil` leaves field size unlimited. Count decoded characters per field, including header fields, before numeric coercion. At the first character beyond the limit, signal `csv-parse-error` before extending the buffer or delivering events for that record.

## Non-goals

- Migrating `sql-query-csv` onto this codec
- An Excel dialect zoo beyond the presets
- A global number-coerce flag
- A `cl-csv` backend
- XML
