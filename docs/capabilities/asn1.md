# asn1-protocol (P2)

**Status:** **shipped** — [`egao1980/asn1-protocol`](https://github.com/egao1980/asn1-protocol) OCI **0.1.0** (`asn1`, schemas in `asn1-pkix`)

ASN.1 BER / DER in pure Lisp. Step 1 of moving X.509 / PKCS #8 / PKCS #12 format handling into [`crypto-protocol`](crypto.md), so the default Ironclad backend gets certificates too (today only `crypto-backend-openssl` has them; crypto-protocol#16, #18).

Conventions: [API.md](../API.md). Errors: [conditions.md](conditions.md).

---

## Prior art (what we steal)

| Ecosystem | Surface | Steal |
|-----------|---------|-------|
| **Python** | `asn1crypto` (core + x509 / keys / cms) | Universal value mapping; schema classes per RFC structure; `.dump()` keeps the parsed bytes |
| **Python** | `pyasn1` | Type specs as data, explicit / implicit tags |
| **Go** | `encoding/asn1`, `x/crypto/cryptobyte` | Strict DER by default; `RawContent` for signed parts |
| **Java** | Bouncy Castle `ASN1InputStream` | `ASN1Primitive` tree, BER reading, DER writing |
| **CL** | `fukamachi/asn1` (decode only, 2022) | Not imported: no encoder, no limits |

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Tree** | `node`: class, tag, type, constructed, value; parsed nodes keep the input (`node-der` = exact bytes) |
| **Values** | INTEGER → integer; BIT STRING → `bit-string`; OCTET STRING → octets; OID → dotted string; strings → string; times → universal time (fractions rational); NULL → `nil` |
| **Modes** | decode `:der` (default, strict) or `:ber` (indefinite lengths, constructed strings, lax forms); encode is always DER |
| **Schemas** | `define-asn1-type` (data, checked at macroexpansion): `:sequence` `:set` `:sequence-of` `:set-of` `:choice` `:explicit` `:implicit` `:named-bits` `:octet-string-containing` `:bit-string-containing` `:captured` `:any` |
| **Signed parts** | `(:captured type)` → `captured-value` + `captured-der` (TBSCertificate, CertificationRequestInfo) |
| **OIDs** | registry `oid-name` / `oid-from-name`; PQ sets from NIST CSOR (ML-DSA, ML-KEM, SLH-DSA, HashML-DSA, HashSLH-DSA) |
| **Limits** | `*max-input-length*` 16 MiB, `*max-depth*` 64, `*max-elements*` 200000; lengths checked before allocation |
| **Conditions** | `asn1-error` > `asn1-parse-error` (offset, path) > `asn1-truncated` / `asn1-der-violation` (`continue`) / `asn1-schema-mismatch` (`use-value`); `asn1-limit-exceeded` (`continue`); `asn1-encode-error`; `asn1-unknown-oid-name` / `asn1-unknown-type` (`use-value`) |
| **Text** | UTF-8 / BMP / UniversalString via `encoding-protocol`; T61String read as ISO 8859-1 |

```lisp
(asn1:decode-der der)                          ; → node, end
(asn1:encode-der (asn1:make-node :sequence (list (asn1:make-node :oid :ml-dsa-65))))
(asn1:decode-asn1 'asn1-pkix:certificate der)  ; → plist; :tbs-certificate is captured
(asn1:encode-asn1 'asn1-pkix:certificate cert) ; → byte-identical DER
```

`asn1-pkix` ships RFC 5280 (certificate, name, extensions, general names, basic constraints, key usage, EKU, key identifiers), RFC 5958 / 8018 (one-asymmetric-key, encrypted-private-key-info, PBES2 / PBKDF2 params), RFC 5915 / 8017 key structures, RFC 2986 (CSR), RFC 5652 / 7292 (content-info, encrypted-data, PFX, safe bags).

## Tests

- Gold from Python `asn1crypto` + PyCA `cryptography` (`tests/fixtures/gen-fixtures.py`): RSA / EC / Ed25519 / ML-DSA-44/65/87 / ML-KEM-768 certificates, PKCS #8 (plain, encrypted, ML-DSA, ML-KEM, SLH-DSA), CSR, PKCS #12, 113 Mozilla roots. Same tree, same fields, byte-identical re-encode.
- PQ OIDs against `openssl list` (OpenSSL 3.5+).
- Property fuzz (rove/property): mutated fixtures and random bytes through every decoder only ever signal `asn1-error`, under a per-example deadline.

## Next (step 2, not started)

- crypto-protocol parses / builds certificates, CSRs, PKCS #8 and PKCS #12 on `asn1-protocol`; backends only do the math (sign, verify, PBKDF2, AES-CBC).
- PEM stays in crypto-protocol (base64 via `encoding-protocol`).

## Non-goals

- ASN.1 module compiler (text `.asn` → Lisp)
- PER / XER / OER encodings
- Real numbers, EXTERNAL, EMBEDDED PDV
