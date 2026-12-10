# mime-protocol (P2)

**Current (2026-12-08):** OCI **0.4.0**.  
**Status:** **shipped** as [`egao1980/mime-protocol`](https://github.com/egao1980/mime-protocol), OCI **0.3.3** (`stack-mime`)

A CLOS library for media types, Content-Disposition, content transfer encodings (CTE) and multipart bodies. It **implements** the [`serdes-protocol`](serdes.md) formats `:mime` and `:multipart`. When the `http-protocol` package is loaded, it also hooks into `*data-serializers*` there.

It does **not** handle HTTP `Content-Encoding` (gzip/br/zstd). That stays on [`http-protocol`](http-protocol.md). CTE bytes go through [`encoding-protocol`](encoding-protocol.md). It is **not** the LGPL `cl-mime` email fork.

Conventions: [API.md](../API.md). Gap row: [STDLIB-GAP.md](../STDLIB-GAP.md).

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | The format stack implements serdes itself. There is no `serdes-backend-mime` shim. |
| **`:mime`** | A whole RFC 2045 entity ↔ `mime-entity` |
| **`:multipart`** | An alist or hash-table ↔ `multipart/form-data` |
| **CTE** | `decode-content` / `encode-content` handle 7bit, 8bit, binary, base64 and quoted-printable. |
| **HTTP forms** | `http-protocol` still owns `:form-data` / `:files` streaming multipart. |
| **HTTP `:data`** | `:mime` / `:multipart` work through hooks. `:auto` uses them when they are registered. |
| **Multipart** | Any subtype, nested (`mixed(alternative(text, html), attachment)`). The CRLF before a delimiter belongs to the delimiter (RFC 2046 §5.1.1), so print and parse round-trip (0.3.0). |
| **Header names** | Stored lowercase, looked up case-insensitively, printed by `canonical-header-name` (`MIME-Version`, `Message-ID`) (0.3.0). |
| **Form-data names** | A header field that is valid UTF-8 is read as UTF-8. Any other is read as ISO-8859-1. In a `form-data` disposition, `name` / `filename` take a literal backslash and decode `%22 %0D %0A`, as browsers write them (RFC 7578, HTML form encoding). Everything else keeps RFC 822 quoted-pairs (0.3.1). |
| **Header fields** | `set-header` refuses CR, LF or NUL in a value, and a name that is not RFC 5322 ftext. It signals `mime-header-error` (a `mime-encode-error`; restart `use-value`), as Python's `EmailMessage` refuses them. `print-mime` checks every field again before it writes. A line over `:max-line-length` octets (default 998) folds before a space, so unfolding gives the value back (0.3.2). |
| **Header text** | `print-mime` writes one character per octet, with header text as UTF-8 (RFC 6532), so `parse-mime` reads back any header text. `print-mime-octets` (0.3.2). |
| **RFC 2047** | `encode-header-text` encodes only the words that need it. `encode-encoded-words` encodes a whole display name. `decode-header-text` decodes B and Q in any charset encoding-protocol knows (0.3.2). |
| **Boundaries** | The default multipart boundary is 96 OS-random bits. A part that holds its own delimiter line is refused with `mime-boundary-error`. The restart `use-value` takes another boundary (0.3.2). |
| **Continuations** | Outside form-data, a long `filename*` goes out as RFC 2231 continuations. `parse-content-disposition` joins them, as Python and Thunderbird write them (0.3.3). |
| **Relay** | A parsed field that was not UTF-8 is printed back as its octets (0.3.3). |
| **Serdes** | `:mime` / `:multipart` are binary formats: `encode` returns `print-mime-octets` (0.3.3). |
| **Default type** | A part with no Content-Type keeps `mime-content-type` NIL (print adds no field); `effective-content-type` gives `text/plain; charset=us-ascii`, or `message/rfc822` in `multipart/digest`, as Python's `get_content_type()` (0.4.0) |
| **Body entry point** | `(parse-mime-body media-type body &key decode transfer-encoding)`: a caller with the Content-Type already (HTTP server) parses the body without building a header block (0.4.0) |
| **filename\*** | form-data: decoded at parse time, restarts `continue` (drop it) / `use-value`. Mail: kept as it came so relays parse; `disposition-filename` signals with `continue` (plain `filename`) / `use-value` (0.4.0) |

## Non-goals

- Wrapping `cl-mime`
- HTTP Content-Encoding
- email MUA / IMAP

Demo: [cl-stack-demos `harness/mime-multipart`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/mime-multipart) (0.3.0, with a cross-read by Python's `email` package).
