# encoding-protocol (P2)

[`egao1980/encoding-protocol`](https://github.com/egao1980/encoding-protocol) ships on OCI as **0.24.0** (package `stack-encoding`).

For a PEM body, wrap Base64 at 64 columns with LF between lines.

```lisp
(stack-encoding:encode bytes :encoding :base64 :columns 64 :line-break :lf)
```

For MIME, use `:columns 76` and the default `:crlf`. Both `encode` and
`encode-to-octets` omit the final line break. Without `:columns`, RFC 4648
output stays on one line.

For a legacy ZIP entry name in CP437, call
`(stack-encoding:decode bytes :encoding :cp437)`.
The aliases `:ibm437`, `"437"` and `"cspc8codepage437"` select the same codec.
The [encoding demo](https://github.com/egao1980/cl-stack-demos/tree/main/harness/encoding)
checks that re-encoding the name reproduces every byte.

Binary-to-text and related encodings in one library:

- RFC 4648 (Base16/32/64)
- RFC 2045 quoted-printable
- classic byte RLE
- RFC 3986 percent-encoding (0.3.0)
- strict UTF-8 decoding (0.3.0)
- lenient and incremental UTF-8 decoding (0.8.0)
- RFC 7541 Huffman code (`:hpack-huffman`) and prefixed integers (0.7.0)
- HTTP header compression in secondary systems (0.7.0): `encoding-protocol/hpack` (RFC 7541, HTTP/2) and `encoding-protocol/qpack` (RFC 9204, HTTP/3)
- a character stream over a binary stream in `encoding-protocol/text-stream` (0.19.0; multi-octet charsets, UTF-16 / UTF-32 0.21.0)
- decoding a buffer cut mid-character, every text encoding (0.20.0)
- replacement characters for ill-formed input, every text encoding (0.24.0)

The core depends only on Babel. Load `serdes-protocol/encoding` (serdes-protocol 0.7.0; `encoding-protocol/serdes` before) to register these [`serdes-protocol`](serdes.md) formats: `:base64` / `:base64url` / `:base32` / `:base32hex` / `:base16` (`:hex`) / `:quoted-printable` / `:rle`.

Two things are out of scope. HTTP `Content-Encoding` (gzip/br/zstd/snappy) stays on [`http-protocol`](http-protocol.md). MIME parsing and printing belongs to [`mime-protocol`](mime-protocol.md), which uses this library for the content transfer encoding (CTE).

First-party consumers (http / ws / mime / secrets / jwt / oauth2 / arrow / http-parity) use this library where they used `cl-base64` before.

The conventions are in [API.md](../API.md). The gap row is in [STDLIB-GAP.md](../STDLIB-GAP.md).

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | Its own `encode` / `decode`, with an optional serdes implementor system. |
| **Pad** | `:pad t` is RFC-canonical. Decoding ignores `SP` / `HT` / `CR` / `LF` unless `:strict t` is given. |
| **QP / MIME CTE** | `:columns 76` on encode. Decode follows RFC 2045 §6.7 (0.13.0): 8-bit octets pass through, trailing blanks on a line are deleted, `=` + blanks + line break (or the end) is a soft break; a bad `=` escape is `encoding-decode-error` with `continue` (keep the `=`). |
| **RLE** | count,value pairs (count 1–255). Parquet hybrid RLE stays in [`arrow-protocol`](arrow.md). |
| **Percent-encoding** | `percent-encode` / `percent-decode` / `percent-decode-octets` (0.3.0). They follow RFC 3986 §2.1 over UTF-8 octets, with the ASCII unreserved set and upper-case hex. `:safe` adds extra characters, and `+` for space is optional. A malformed escape or non-ASCII input is an `encoding-decode-error`. |
| **Strict UTF-8** | `decode-utf-8-strict`, and `decode … :strict t` for `:utf-8` (0.3.0). Overlong forms, surrogates, code points above U+10FFFF, stray continuation bytes and truncated sequences are an `encoding-decode-error` (RFC 3629). |
| **Lenient UTF-8** | `decode-utf-8-lenient`, `decode-utf-8-chunk` → `(values string consumed-end)`, and a decoder object for streams: `make-utf-8-decoder`, `utf-8-decoder-feed`, `utf-8-decoder-finish`, plus `utf-8-decoder-byte` / `utf-8-decoder-flush` for byte-at-a-time parsers (0.8.0). WHATWG decoder: one U+FFFD per maximal subpart, the same as Python `errors="replace"`; `:replacement nil` drops them. A character cut by a chunk boundary completes in the next chunk. The stack's one UTF-8 decoder: supervisor-protocol, terminal-backend-lisp and cl-stack-pathlib's `utf8-decode` (0.11.1) call it. 0.8.1 loads on ABCL. |
| **Replacement** | `decode … :replacement char` and `decode-octets` (0.24.0), any text charset: CHAR for each ill-formed unit, NIL drops it, left out is strict. Units split as in Python's `errors="replace"`; in ISO-2022-JP an `ESC` after a lone lead still switches mode (WHATWG). With a transfer encoding or `:html`: `encoding-error`. |
| **Base16** | `encode` / `decode` `:base16` run a typed fast path (0.9.0): about 57 ns for 32 octets on SBCL. `encode-base16` (`:start` / `:end`, `:case :lower` as Python's `bytes.hex()`) and `decode-base16` (`:start` / `:end`, `:strict`). cl-stack-pathlib's digest hex uses it (0.12.2). |
| **HPACK / QPACK** | Backend objects with a dynamic table: `hpack-backend`, `qpack-encoder` / `qpack-decoder`, one per connection and direction, never shared (0.7.0). A field line is `(name value &key index huffman)`; `:index :never` round-trips. QPACK stream octets go in and out through the caller. The `egao1980/http2` fork uses `hpack-backend` (2.2.0). |
| **LEB128** | `encode-uleb128` / `encode-sleb128` `(value &key bits into)` append the minimal encoding to INTO (an octet vector with a fill pointer; a fresh one when NIL) and return it; VALUE outside `(unsigned-byte BITS)` / `(signed-byte BITS)` (or negative for unsigned) is `encoding-encode-error` and appends nothing. `decode-uleb128` / `decode-sleb128` `(octets start &key end bits)` → `(values integer next-index)`. BITS NIL is unbounded (DWARF, protobuf); with BITS the WebAssembly rules apply: at most ceil(BITS/7) octets, non-minimal padding inside that is accepted. Conditions, all `leb128-decode-error` (an `encoding-decode-error`; readers `leb128-decode-error-position` = index of the first octet, `leb128-decode-error-bits`): `leb128-too-long` (octet ceil(BITS/7) still has the continuation bit), `leb128-too-large` (unused bits of the last octet are not zero / sign bits), `leb128-truncated` (also `encoding-truncated-input`: END reached inside the integer). wasm-protocol uses it (0.16.0, #57). |
| **HTML character references** | `:html` / `:html-attribute` on `encode` / `decode`, string to string (0.10.0, moved from html-protocol 0.4.0). Decode: WHATWG tokenizer rules, the full named table (legacy names without `;`), decimal, hex, C1 remapped; `:html-attribute` keeps a legacy name before `=` or an alphanumeric. Encode: `& < >` in text, `& " <` in a double-quoted attribute. `decode-html` (`:start` / `:end` / `:attribute`), `encode-html` (`:attribute` / `:stream`; `:quotes t` = markupsafe `&#34;` 0.11.0, `:quotes :entity` = mustache `&quot;` 0.13.0), `html-character-reference-at`, `html-named-character-reference`. Parse errors are `html-parse-issue` (code keyword + position), a plain `condition` that is signalled, not an error. Serdes formats `:html` / `:html-attribute`. 2231 of 2231 `entities.json` entries, 4626 of 4626 html5lib cases. html-protocol 0.5.0 wraps it. |
| **Charset names** | `normalize-encoding`, `encode` and `decode` never intern (0.13.0): an unknown name is its existing keyword or the upcased string, carried by `encoding-unknown-encoding`. `find-encoding` gives NIL for one. Japanese and Chinese names are one encoding per Python codec (0.18.0, #8): `:shift-jis`, `:cp932`, `:euc-jp` (JIS X 0212 after `8F`), `:gb2312`, `:gbk`, each equal to Python on every BMP code point and octet sequence. The WHATWG label mapping (`shift_jis` → Windows-31J, `gb2312` → GBK) is the caller's: mime-protocol's `charset-superset` (0.6.0). |
| **Text stream** | `encoding-protocol/text-stream` (0.19.0; multi-octet charsets and UTF-16 / UTF-32 0.21.0; Gray streams via trivial-gray-streams; the core stays Babel-only). `(make-text-stream binary &key encoding line-end replacement)` → `text-stream`, input, output or both as BINARY is; `text-stream-underlying`, `text-stream-encoding`. Left out or NIL, ENCODING and LINE-END are the current locale's `:encoding` / `:line-end` ([locale](locale.md)), read when the stream is made (0.23.0); the string codecs stay UTF-8. UTF-8, single-octet charsets, UTF-16 / UTF-32 LE / BE and the multi-octet charsets Shift_JIS, CP932, EUC-JP, GBK, GB2312, GB18030, Big5, EUC-KR, CP949 (characters as `decode` gives them; ill-formed input one error per U+FFFD of Python `errors="replace"`; a bad multi-octet unit may be reported one octet late). BOM forms `:utf-16` / `:utf-32` (0.22.0): the first character read takes a BOM (big-endian without one), the first written comes after `FF FE` (`FF FE 00 00`), little-endian, as `decode` / `encode`. A transfer encoding or ISO-2022-JP is `encoding-error`. `read-char-no-hang` asks BINARY's `listen` and reads nothing when it says no (0.22.0). `:crlf` line ends are encoded in the charset (UTF-16LE `0D 00 0A 00`). `:crlf` writes `#\Newline` as CR LF and reads CR LF or a lone LF as `#\Newline`. Bivalent: `read-byte` / `write-byte` / octet `write-sequence` keep order with characters. Undecodable or unencodable input is `encoding-transcode-error` with `use-value` / `continue`, also a `stream-error` with that stream (0.24.0). `:replacement` (0.26.0) reads CHAR for each bad unit, as `decode` does, and writes it for each character the encoding lacks; NIL drops both, left out is strict; writing stays strict when the encoding lacks CHAR too. `finish-output` and `close :abort` reach BINARY. [Demo](https://github.com/egao1980/cl-stack-demos/tree/main/harness/encoding). |
| **Cut buffers** | `(incomplete-tail-length octets &key encoding (start 0) end)` → octets at the end that begin a well-formed character (or ISO-2022-JP escape) END cuts short, 0 on a boundary. `decode-octets … :incomplete :drop` → `(values string dropped)`; `:error` (default) as before, other values `type-error`; the generic `decode` keeps its lambda list. Every text encoding: single-octet 0, UTF-8 as `utf-8-incomplete-tail-length`, UTF-16 odd octet / lone high surrogate, UTF-32 mod 4, CJK from the charset's decoder scanned from START. An ill-formed tail counts 0, so `:drop` still signals `encoding-transcode-error`. Unknown name `encoding-unknown-encoding`, transfer encoding `encoding-error` (0.20.0, #79). [Demo](https://github.com/egao1980/cl-stack-demos/tree/main/harness/encoding). |
| **Errors** | `encoding-decode-error`, with the restarts `continue` (skip) / `use-value`. `encode` of a character the charset cannot hold (a lone surrogate in UTF-8 / 16 / 32 too, as Python) is `encoding-transcode-error` with `use-value` (a string in its place) / `continue` (drop it) (0.22.0). Header compression signals `field-compression-error` subtypes carrying the wire code (0x9, 0x200–0x202); the connection has to close. |

## Non-goals

- HTTP Content-Encoding
- Wrapping `cl-base64` / `cl-qprint`
- URI parsing (quri)
- An email MUA
