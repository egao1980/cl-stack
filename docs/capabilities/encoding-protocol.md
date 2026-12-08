# encoding-protocol (P2)

**Current (2026-12-06):** OCI **0.6.2**.  
**Status:** **shipped**. [`egao1980/encoding-protocol`](https://github.com/egao1980/encoding-protocol) is on OCI at **0.3.0** (`stack-encoding`)

Binary-to-text and related encodings in one library:

- RFC 4648 (Base16/32/64)
- RFC 2045 quoted-printable
- classic byte RLE
- RFC 3986 percent-encoding (0.3.0)
- strict UTF-8 decoding (0.3.0)

The core depends only on Babel. Load `encoding-protocol/serdes` to register these [`serdes-protocol`](serdes.md) formats: `:base64` / `:base64url` / `:base32` / `:base32hex` / `:base16` (`:hex`) / `:quoted-printable` / `:rle`.

Two things are out of scope. HTTP `Content-Encoding` (gzip/br/zstd/snappy) stays on [`http-protocol`](http-protocol.md). MIME parsing and printing belongs to [`mime-protocol`](mime-protocol.md), which uses this library for the content transfer encoding (CTE).

First-party consumers (http / ws / mime / secrets / jwt / oauth2 / arrow / http-parity) use this library where they used `cl-base64` before.

The conventions are in [API.md](../API.md). The gap row is in [STDLIB-GAP.md](../STDLIB-GAP.md).

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | Its own `encode` / `decode`, with an optional serdes implementor system. |
| **Pad** | `:pad t` is RFC-canonical. Decoding ignores `SP` / `HT` / `CR` / `LF` unless `:strict t` is given. |
| **QP / MIME CTE** | `:columns 76` on encode. |
| **RLE** | count,value pairs (count 1–255). Parquet hybrid RLE stays in [`arrow-protocol`](arrow.md). |
| **Percent-encoding** | `percent-encode` / `percent-decode` / `percent-decode-octets` (0.3.0). They follow RFC 3986 §2.1 over UTF-8 octets, with the ASCII unreserved set and upper-case hex. `:safe` adds extra characters, and `+` for space is optional. A malformed escape or non-ASCII input is an `encoding-decode-error`. |
| **Strict UTF-8** | `decode-utf-8-strict`, and `decode … :strict t` for `:utf-8` (0.3.0). Overlong forms, surrogates, code points above U+10FFFF, stray continuation bytes and truncated sequences are an `encoding-decode-error` (RFC 3629). |
| **Errors** | `encoding-decode-error`, with the restarts `continue` (skip) / `use-value`. |

## Non-goals

- HTTP Content-Encoding
- Wrapping `cl-base64` / `cl-qprint`
- URI parsing (quri)
- An email MUA
