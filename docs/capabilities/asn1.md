# asn1-protocol (P2)

**Status:** **shipped** as [`egao1980/asn1-protocol`](https://github.com/egao1980/asn1-protocol), OCI **0.1.0** (package `asn1`, schemas in `asn1-pkix`)

This library reads and writes ASN.1 BER / DER in pure Lisp. It is step 1 of moving X.509 / PKCS #8 / PKCS #12 format handling into [`crypto-protocol`](crypto.md), so that the default Ironclad backend gets certificates too. Today only `crypto-backend-openssl` has them (crypto-protocol#16, #18).

Conventions: [API.md](../API.md). Errors: [conditions.md](conditions.md).

---

## Prior art (what we steal)

| Ecosystem | Surface | Steal |
|-----------|---------|-------|
| **Python** | `asn1crypto` (core + x509 / keys / cms) | The universal value mapping. Schema classes per RFC structure. `.dump()` keeps the parsed bytes. |
| **Python** | `pyasn1` | Type specs as data, with explicit / implicit tags |
| **Go** | `encoding/asn1`, `x/crypto/cryptobyte` | Strict DER by default. `RawContent` for signed parts. |
| **Java** | Bouncy Castle `ASN1InputStream` | The `ASN1Primitive` tree, BER reading, DER writing |
| **CL** | `fukamachi/asn1` (decode only, 2022) | Not imported: it has no encoder and no limits |

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Tree** | A `node` has a class, tag, type, constructed flag and value. Parsed nodes keep the input: `node-der` returns the exact bytes. |
| **Values** | INTEGER maps to an integer, BIT STRING to a `bit-string`, OCTET STRING to octets, OID to a dotted string, strings to a string, times to a universal time (fractions are rational) and NULL to `nil`. |
| **Modes** | Decoding runs in `:der` mode (the default, strict) or `:ber` mode (indefinite lengths, constructed strings, lax forms). Encoding is always DER. |
| **Schemas** | `define-asn1-type` takes the schema as data and checks it at macroexpansion. The forms are `:sequence` `:set` `:sequence-of` `:set-of` `:choice` `:explicit` `:implicit` `:named-bits` `:octet-string-containing` `:bit-string-containing` `:captured` `:any`. |
| **Signed parts** | `(:captured type)` gives `captured-value` and `captured-der`. It is used for TBSCertificate and CertificationRequestInfo. |
| **OIDs** | A registry with `oid-name` / `oid-from-name`. The post-quantum sets come from NIST CSOR (ML-DSA, ML-KEM, SLH-DSA, HashML-DSA, HashSLH-DSA). |
| **Limits** | `*max-input-length*` is 16 MiB, `*max-depth*` is 64 and `*max-elements*` is 200000. Lengths are checked before allocation. |
| **Conditions** | `asn1-error` is the root. Under it, `asn1-parse-error` (offset, path) has the children `asn1-truncated`, `asn1-der-violation` (restart `continue`) and `asn1-schema-mismatch` (restart `use-value`). The others are `asn1-limit-exceeded` (restart `continue`), `asn1-encode-error`, and `asn1-unknown-oid-name` / `asn1-unknown-type` (restart `use-value`). |
| **Text** | UTF-8, BMP and UniversalString go through `encoding-protocol`. T61String is read as ISO 8859-1. |

```lisp
(asn1:decode-der der)                          ; → node, end
(asn1:encode-der (asn1:make-node :sequence (list (asn1:make-node :oid :ml-dsa-65))))
(asn1:decode-asn1 'asn1-pkix:certificate der)  ; → plist; :tbs-certificate is captured
(asn1:encode-asn1 'asn1-pkix:certificate cert) ; → byte-identical DER
```

`asn1-pkix` ships these schemas:

- RFC 5280: certificate, name, extensions, general names, basic constraints, key usage, EKU, key identifiers.
- RFC 5958 / 8018: one-asymmetric-key, encrypted-private-key-info, PBES2 / PBKDF2 params.
- RFC 5915 / 8017: key structures.
- RFC 2986: CSR.
- RFC 5652 / 7292: content-info, encrypted-data, PFX, safe bags.

## Tests

- Gold files come from Python `asn1crypto` and PyCA `cryptography` (`tests/fixtures/gen-fixtures.py`). They cover RSA / EC / Ed25519 / ML-DSA-44/65/87 / ML-KEM-768 certificates, PKCS #8 (plain, encrypted, ML-DSA, ML-KEM, SLH-DSA), CSR, PKCS #12 and 113 Mozilla roots. The tests expect the same tree, the same fields and a byte-identical re-encode.
- The post-quantum OIDs are checked against `openssl list` (OpenSSL 3.5+).
- Property fuzzing (rove/property) sends mutated fixtures and random bytes through every decoder. The decoders only ever signal `asn1-error`, and each example runs under a deadline.

## Next (step 2, not started)

- crypto-protocol parses and builds certificates, CSRs, PKCS #8 and PKCS #12 on `asn1-protocol`. Backends only do the math (sign, verify, PBKDF2, AES-CBC).
- PEM stays in crypto-protocol (base64 via `encoding-protocol`).

## Non-goals

- ASN.1 module compiler (text `.asn` → Lisp)
- PER / XER / OER encodings
- Real numbers, EXTERNAL, EMBEDDED PDV
