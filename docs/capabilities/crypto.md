# crypto-protocol (P2)

**Issues:** [#104](https://github.com/egao1980/cl-stack/issues/104)  
**Status:** the brief is **locked**. It is a CLOS protocol with **separate backend repos**, and it puts recipes first and hazmat second.

`crypto-protocol` gives applications one interface for digests, MACs and authenticated encryption. Libraries depend on the protocol, and each application picks a crypto backend (the default is **Ironclad**). The design mirrors PyCA cryptography (recipes plus hazmat), Java JCA (MessageDigest / Mac / Cipher) and OpenSSL 3 EVP (high-level AEAD). Boost is not a model here, because there is no first-party Boost.Crypto.

**Repos:** the protocol is [`egao1980/crypto-protocol`](https://github.com/egao1980/crypto-protocol). The backends are [`egao1980/crypto-backend-ironclad`](https://github.com/egao1980/crypto-backend-ironclad) and [`egao1980/crypto-backend-openssl`](https://github.com/egao1980/crypto-backend-openssl) (X.509 and key files). Each backend is its own project, the same pattern as `sql-query-*` and `event-backend-*`.

**Related:** [`asn1-protocol`](asn1.md) covers DER / BER and the X.509 schemas. [`secrets-protocol`](secrets.md) owns the CSPRNG, tokens, constant-time compare, UUID and password hashing.

Conventions are in [API.md](../API.md). The gap list is in [STDLIB-GAP.md](../STDLIB-GAP.md).

---

## Prior art (what we steal)

| Ecosystem | Surface | Steal |
|-----------|---------|-------|
| **Python** | `cryptography` recipes (`Fernet`) and hazmat AEAD (`AESGCM`) | Safe defaults for app encryption, and explicit AEAD when you need AAD or streaming |
| **Python** | `hashlib` / `hmac` | One-shot calls and incremental update objects |
| **Java** | JCA `MessageDigest` / `Mac` / `Cipher` | Separate primitives. **Never** default to bare `AES` (which means ECB) |
| **OpenSSL 3** | EVP digest / MAC / AEAD | The high-level EVP layer, in preference to the low-level `AES_*` calls |
| **CL** | **Ironclad** | The default backend (pure Lisp, works well on Windows) |

**What we do not take:** Java's transformation strings (`"AES/GCM/NoPadding"`), and showing CBC/ECB as the cookbook path.

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Shape** | CLOS protocol plus backends | Same as log/cli/sql |
| **Tiers** | **Recipes** (safe) and **hazmat** (explicit) | The PyCA lesson: most apps should never pick a mode or an IV |
| **Default recipe** | `seal` / `unseal` produce and open an **AES-256-GCM** sealed blob | It is AEAD. The secrets backend generates the nonce |
| **Default digest** | `:sha256` | The modern floor. SHA-1 is not in the recipe API |
| **Default MAC** | HMAC-SHA256 | The default strength in JCA and Python |
| **Hazmat AEAD** | `:aes-gcm` is required for wave-1; `:eax` is optional | Ironclad supports GCM/EAX/ETM |
| **Bare CBC/ECB/CTR** | **Not** in the public recipe API | A hazmat escape hatch, and only if the backend exposes it. The cookbook warns about it |
| **Keys / nonces** | `(simple-array (unsigned-byte 8) (*))` | No strings as keys |
| **RNG** | Through **secrets-protocol** | One CSPRNG for the whole stack |
| **Password hashing** | **secrets-protocol** | It is not a Cipher |
| **Signatures / PKI** | **Shipped** `sign`/`verify` | Algorithms: `:ed25519` `:rsa-pss-sha256` `:ecdsa-p256-sha256` `:ecdsa-p384-sha384` `:ecdsa-p521-sha512`, and the PQ ones `:ml-dsa-*` `:slh-dsa-*` (0.4.0). `:rsa-pkcs1-sha256` is for JWT RS256 only. Keys are thin octets (raw Ed25519). No CA/OCSP/PKCS#11. Test vectors: RFC 8032 and a Wycheproof excerpt (Ed25519 / ECDSA P-256 P1363) in `crypto-backend-ironclad` |
| **Default backend (A)** | **Ironclad** through `crypto-backend-ironclad` (which also implements secrets-protocol) | Already imported, and pure Lisp |
| **Watchlist (B)** | OpenSSL through cl+ssl or a custom EVP binding | For when hardware AES or FIPS matters |
| **Windows** | Required | Ironclad needs no native overlay |

## Algorithm defaults (2026-12)

Reviewed on 7 December 2026, after a week of news about AI-found attacks on
lattice crypto. What we read, in short:

- 30 Nov: Anthropic published papers on AI-found attacks against lattice
  schemes. Singapore's CSA said they do "not currently pose a practical threat
  to the existing PQC standards" and advised to keep moving to ML-KEM and
  ML-DSA ([AD-2026-020](https://www.csa.gov.sg/alerts-and-advisories/advisories/ad-2026-020/)).
  Confidence in structured lattices dropped a little; hash-based signatures
  (SLH-DSA) are the conservative hedge.
- 2 Dec: the NSA suite did not change: ML-KEM-1024 and ML-DSA-87 for national
  security systems (CNSA 2.0); RSA 3072+ and P-384 are fine as the classical
  interim (CNSA 1.0). It urges moving to PQ now.
- NCSC and BSI kept their guidance and raised the urgency (NCSC: priority
  systems by 2031, all by 2035).
- 3 Dec: the large vendors backed the NIST PQC standards again; Cloudflare
  moved its full-PQ target to 2027.
- Practitioners ([symbolic.software, 2 Dec](https://symbolic.software/blog/2026-12-02-post-quantum-transition/)):
  hybrid key exchange (X25519MLKEM768 in TLS) as the default during the
  move, ML-DSA as the default PQ signature, AES-256 as the careful choice for
  long-lived data. No public practical break of P-256, X25519 or Ed25519, but
  less margin than before: plan to retire classical-only paths in about 2–3
  years.
- Claims that AI factored RSA-2048 have nothing behind them (no paper, code or
  factors) ([CoinDesk, 29 Nov](https://www.coindesk.com/tech/2026/11/29/top-cryptographers-form-review-group-as-rumors-swirl-over-ai-breakthroughs-in-encryption)).
- Nothing we read weakens AES-256-GCM, SHA-256 / SHA-384, HMAC or
  ChaCha20-Poly1305.

Other coverage: [Al Jazeera, 1 Dec](https://www.aljazeera.com/economy/2026/12/1/anthropic-unveils-algorithm-that-could-theoretically-break-post-quantum-enc),
[i10x analysis](https://i10x.ai/news/analysis-post-quantum-migration-ai-cryptanalysis-nsa-ncsc-bsi)
(secondary; some claims there are unverified).

What the stack does about it:

| What | Before | Now | Where |
|------|--------|-----|-------|
| `seal` / `digest` / `hmac` | AES-256-GCM / SHA-256 / HMAC-SHA256 | same | crypto-protocol |
| New EC key (`generate-key-pair :ec`) | P-256 | **P-384** | crypto-protocol 0.4.0 (`*default-ec-curve*`), both backends |
| New RSA key | 2048 bits | **3072 bits** (`*default-rsa-bits*`) | crypto-protocol 0.4.0, both backends |
| RSA under 2048 bits | ironclad: error; openssl: allowed | `crypto-weak-key`; restart `continue` makes it anyway, `use-value` picks other bits | crypto-protocol 0.4.0 |
| `sign` without `:algorithm` | error | from the key: P-384 → ECDSA-SHA384, RSA → PSS-SHA256, Ed25519, ML-DSA, SLH-DSA | crypto-protocol 0.4.0 |
| Certificate hash | SHA-256 always | matches the key: SHA-384 for P-384, SHA-512 for P-521 | crypto-protocol 0.4.0 |
| Ed25519 | allowed | still allowed; classical only, so pair it with a PQ path for anything that lives past 2029 | — |
| KEM | none | ML-KEM-512/768/1024 and hybrid X25519 + ML-KEM-768 (`*default-kem-algorithm*`) | crypto-protocol 0.4.0, crypto-backend-openssl 0.2.0 |
| PQ signatures | none | ML-DSA-44/65/87 (`*default-pq-signature-algorithm*` = ML-DSA-65), SLH-DSA (all 12 sets); keys, PKCS#8, X.509 | crypto-protocol 0.4.0, crypto-backend-openssl 0.2.0 |
| TLS key exchange | OpenSSL 3.5 default | same, checked: X25519MLKEM768 first (a stack-to-stack handshake uses it) | cl-stack-ssl 3.5.9.9 |
| TLS versions and suites | OpenSSL default (DEFAULT still had RSA key exchange and CBC) | TLS 1.2 minimum, TLS 1.2 suites ECDHE + AES-GCM / ChaCha20 only; opt out with `*tls-defaults*` / `CL_STACK_SSL_NO_TLS_DEFAULTS` | cl-stack-ssl 3.5.9.9 |

The Ironclad backend has no post-quantum algorithms: those calls signal
`crypto-unsupported` and name crypto-backend-openssl. A class mixing both
backends gets AEAD from Ironclad and PQ from OpenSSL.

```lisp
(multiple-value-bind (sk pk) (stack-crypto:generate-kem-key-pair :x25519-ml-kem-768)
  (multiple-value-bind (secret ciphertext) (stack-crypto:kem-encapsulate pk)
    (equalp secret (stack-crypto:kem-decapsulate sk ciphertext))))        ; → T

(let ((key (stack-crypto:generate-key-pair :ml-dsa-65)))
  (stack-crypto:verify msg (stack-crypto:sign msg :key key)
                       :key (stack-crypto:private-key-public-key key)))
```

Still to come: classical `sign` with OpenSSL key objects (crypto-protocol#18),
hybrid certificates / composite signatures once the IETF drafts settle, a PQ
JWT / JOSE story in cl-stack-jwt, and the HTTP clients reporting the TLS group
they got. When the next review moves a default, it changes here first.

---

### Sealed blob (recipe wire format)

The blob is raw octets. If you need base64, encode it at the boundary with serdes/`cl-base64`.

| Offset | Size | Field |
|--------|------|-------|
| 0 | 7 | magic `CLSEAL1` |
| 7 | 12 | nonce |
| 19 | N | ciphertext |
| 19+N | 16 | GCM tag |

The key for `seal` must be **32 octets** long (AES-256). A key of the wrong size signals `crypto-key-error`.

---

## Protocol surface

Package nick: `stack-crypto`.

```lisp
(defclass crypto-backend () ())
(defvar *crypto-backend* nil)

;;; --- Recipes (prefer these) ---
(defun digest (data &key (algorithm :sha256) (backend *crypto-backend*)) → octets)
(defun hmac (key data &key (algorithm :sha256) (backend *crypto-backend*)) → octets)
(defun seal (plaintext &key key aad (backend *crypto-backend*)) → sealed-octets)
(defun unseal (sealed &key key aad (backend *crypto-backend*)) → plaintext-octets)
(defun generate-key (&key (nbytes 32)) → octets)  ; delegates to secrets

;;; --- Hazmat (explicit algorithms) ---
(defgeneric backend-digest (backend algorithm data &key start end))
(defgeneric backend-hmac (backend algorithm key data &key start end))
(defgeneric backend-aead-encrypt (backend algorithm key plaintext
                                 &key nonce aad))  ; → (values ciphertext nonce tag)
(defgeneric backend-aead-decrypt (backend algorithm key ciphertext
                                 &key nonce tag aad))  ; → plaintext or signal

;;; Incremental digests / MACs
(defgeneric make-hasher (backend algorithm))
(defgeneric update! (ctx data &key start end))
(defgeneric finalize (ctx) → octets)
(defgeneric make-mac-ctx (backend algorithm key))

;;; Conditions
(define-condition crypto-error (error) …)
(define-condition crypto-authentication-error (crypto-error) …)  ; bad tag
(define-condition crypto-key-error (crypto-error) …)
(define-condition crypto-unsupported (crypto-error) …)
```

**Recipe rule:** `seal` always generates a fresh nonce through secrets, and callers never supply one. `unseal` fails closed on a bad magic or a bad tag (`crypto-authentication-error`). `seal` without `:key` signals `crypto-key-error` (0.11.0, crypto-protocol#34).

**Tag rule (0.11.0, crypto-protocol#36):** `aead-decrypt` / `backend-aead-decrypt` take a 16-octet tag only, for every algorithm and backend. Any other length, or none, is `crypto-authentication-error`; an `:around` method on `crypto-backend` checks it before the backend runs, so a cipher that compares only the octets it is given cannot accept a truncated tag.

### JWK import (0.11.0, crypto-protocol#37)

```lisp
(defun jwk-public-key (jwk) → public-key)   ; hash-table or string-keyed alist
(define-condition crypto-jwk-error (crypto-format-error) …)          ; crypto-jwk-error-member
(define-condition crypto-jwk-unsupported (crypto-jwk-error crypto-unsupported) …)
```

- `kty` RSA (`n`, `e`), EC (`crv` P-256 / P-384 / P-521 / secp256k1, full-length `x` / `y`, point checked on the curve), OKP (Ed25519, Ed448, X25519, X448). base64url without padding (RFC 7517 / 7518 / 8037).
- Private members and `use` / `key_ops` / `alg` / `kid` are ignored; choosing a key from a JWKS is the caller's job. Unsupported `kty` / `crv` → skip the key; malformed → `crypto-jwk-error`, which names the member, never its value.
- Tests: RFC 7517 A.1, RFC 7520 3.1 / 3.3, RFC 8037 A.2 / A.6 / A.7 + generated keys; SPKI equal to JCA + Bouncy Castle and PyCA, 10 of 10. Demo: cl-stack-demos `harness/jwk`. Users: cl-stack-oauth2 (#15), cl-stack-jwt.

### Built-in SHA-256 and HMAC-SHA256 (0.6.0, crypto-protocol#23)

`digest`, `hmac`, `make-hasher` and `make-mac-ctx` handle `:sha256` with no backend loaded. The code is pure Lisp with `(unsigned-byte 32)` arithmetic, and CI runs it on SBCL, CCL, ECL and ABCL.

- **Precedence:** a backend in `*crypto-backend*` (or passed as `:backend`) always does the work. The built-in code runs only when the backend is NIL, so loading `crypto-backend-ironclad` or `-openssl` switches to it.
- `make-hasher nil :sha256` and `make-mac-ctx nil :sha256 key` give the built-in incremental contexts.
- SHA-512, SHA-1 and MD5 (digest only) are built in too. Other algorithms need a backend and signal `crypto-error` without one.
- `crypto-protocol/digest` (0.12.0, crypto-protocol#40) is this part alone: protocol, conditions, digests and HMACs, no asn1-protocol. 0.56 MB of heap; the rest of crypto-protocol is 1.35 MB (SBCL arm64).
- Tests: all NIST CAVP SHA-256 vectors (short, long, Monte Carlo) and HMAC `[L=32]`, a JDK + Bouncy Castle gold on random inputs (Python `hashlib` agrees), and a crypto-backend-ironclad test that both paths give the same octets.
- Users: cl-stack-pathlib (content hashes), doc-extract-protocol (block ids) and object-store-backend-s3 (SigV4) use it with no crypto backend dependency.


---

## X.509 and key files (0.3.0, crypto-protocol#16)

Certificates and keys are plain data: the DER bytes plus the parsed fields. `crypto-backend-openssl` (libcrypto from cl-stack-ssl) parses, builds and encodes them. The API follows PyCA `x509` / `serialization`, Java `CertificateFactory` / `KeyStore` and Node `X509Certificate` / `KeyObject`.

```lisp
(defclass certificate () …)   ; certificate-der -subject -subject-string -issuer
                              ; -serial-number -not-before -not-after
                              ; -subject-alt-names -key-usage -extended-key-usage
                              ; -ca-p -path-length -signature-algorithm -public-key
(defclass private-key (crypto-key) …)  ; key-der = PKCS#8; private-key-public-key
(defclass public-key (crypto-key) …)   ; key-der = SubjectPublicKeyInfo

(decode-pem data) → ((label . der) …)      (encode-pem label der) → string
(load-certificate data &key format) / (load-certificates data)  ; PEM bundle or DER
(encode-certificate cert &key (encoding :pem))
(certificate-fingerprint cert &key (algorithm :sha256))
(verify-certificate-signature cert issuer)  ; T or crypto-authentication-error
(make-certificate &key subject issuer public-key signing-key serial-number
                       not-before days not-after subject-alt-names key-usage
                       extended-key-usage ca path-length hash key-identifiers)
(make-self-signed-certificate private-key &key subject …)
(load-private-key data &key password format)   ; PKCS#8 plain/encrypted, PKCS#1, SEC1
(encode-private-key key &key encoding format password)  ; :pkcs8 / :traditional
(load-public-key data) / (encode-public-key key &key encoding)
(load-pkcs12 data &key password) → (values key cert extra-certs)
(encode-pkcs12 &key private-key certificate ca-certificates password name)

;;; Conditions: crypto-format-error, crypto-password-required, crypto-bad-password
;;; Restart: use-password (load-private-key, load-pkcs12)
```

Parity: Java (JDK plus Bouncy Castle) is the main reference and PyCA `cryptography` is the second. Both read back the certificates, keys and PKCS#12 files made in Lisp. Next come JWK and chain building.

### In Lisp on asn1-protocol (crypto-protocol 0.5, crypto-protocol#20)

Since 0.5.0 crypto-protocol parses and builds certificates, CSRs (PKCS#10), PKCS#8 and PKCS#12 itself. It does so on [`asn1-protocol`](asn1.md) with the `asn1-pkix` schemas, and handles PEM on encoding-protocol. Backends keep the math: sign and verify chosen from the algorithm OID (the protocol converts ECDSA r‖s ↔ DER), digest, HMAC, PBKDF2, AES / 3DES CBC, random bytes and key generation.

```lisp
(make-csr key &key subject subject-alt-names key-usage extended-key-usage hash)
(load-csr data) (encode-csr csr) (verify-csr-signature csr)
(make-certificate :request csr :issuer ca-cert :signing-key ca-key)
(make-private-key :ec :curve :p-384 :d d :point q) (key-components key)
(ecdsa-raw-to-der raw) (ecdsa-der-to-raw der size)
;; backend math: backend-pbkdf2 backend-cbc-encrypt backend-cbc-decrypt
;;   backend-random-bytes backend-pkcs12-kdf backend-derive-public-key
```

- **Untrusted input:** the asn1 limits apply (input length, depth, elements), and so does `*max-kdf-iterations*` (1 000 000, with a `continue` restart). asn1 and base64 errors become `crypto-format-error` with `crypto-error-cause`. A fuzz test (6000 mutants of certs, CSRs, keys and PKCS#12) sees only `crypto-error`s.
- **crypto-backend-ironclad 0.4.0:** certificates, key files and PKCS#12 work on every OS with no native library. `generate-key-pair` returns protocol key objects (RSA e = 65537). Ironclad RSA and ECDSA are **not constant-time**. That is fine for loading and verifying certificates. Servers that sign under load use crypto-backend-openssl. PQ stays OpenSSL-only (`crypto-unsupported`).
- **crypto-backend-openssl 0.3.0:** RSA and ECDSA with key objects (crypto-protocol#18). `*use-openssl-x509*` chooses the builder: T means native building, NIL means the protocol's code. The tests run both ways.
- **0.5.1:** ECDSA certificates may pair any curve with any SHA hash (`:ecdsa-p384-sha256`).
- Keywords: `certificate-signature-algorithm` is the asn1 OID name (`:sha256-with-rsa-encryption`, `:ecdsa-with-sha384`, `:ml-dsa-65`).

---

## Bakeoff

| Criterion | Ironclad | OpenSSL EVP (cl+ssl) | TweetNaCl-style |
|-----------|----------|----------------------|-----------------|
| Pure Lisp / Windows CI | **5** | 2 (overlay) | 4 |
| AEAD GCM | **4** | 5 | 3 (XSalsa only) |
| Digest / HMAC breadth | **5** | 5 | 1 |
| Already in stack | **5** | 3 | 1 |
| **Wave-1 role** | **Default** | watchlist | reject |

---

## Non-goals (wave-1)

- Full PKI (chain building, CRL / OCSP) and TLS, which belongs to cl-stack-ssl. X.509 and key files shipped in 0.3.0, see below
- A homegrown CBC+HMAC “Fernet clone” when GCM works
- Algorithm agility negotiation protocols
- HSM / PKCS#11

---

## Implementation tasks

- [x] Brief lock: this doc and the #104 update
- [x] `crypto-protocol` (own repo) with Rove tests
- [x] `crypto-backend-ironclad` in a **separate repo**, with Rove tests
- [x] Cookbook [crypto.md](../cookbooks/crypto.md)
- [x] OCI publish of `crypto-protocol` **0.1.1** and `crypto-backend-ironclad` **0.1.1** (crypto and secrets)
- [x] Pin Ironclad through `cl-stack-systems` (already imported)
- [x] X.509 / PEM / PKCS#8 / PKCS#12: `crypto-protocol` **0.3.0** and `crypto-backend-openssl` **0.1.0** (crypto-protocol#16)
- [x] Algorithm defaults (2026-12) and PQ KEM / signatures: `crypto-protocol` **0.4.0**, `crypto-backend-openssl` **0.2.0**, `crypto-backend-ironclad` **0.3.0**, `cl-stack-ssl` **3.5.9.9**
