# secrets-protocol (P2)

**Issues:** [#104](https://github.com/egao1980/cl-stack/issues/104)  
**Status:** brief **locked**. A CLOS protocol plus backends, covering **CSPRNG / tokens / compare / UUID / password hashes**

This covers what Python `secrets`, Java `SecureRandom` and the password KDFs do: secure random bytes, tokens, constant-time comparison, UUIDs and password hashing. Digests and AEAD are **not** here. They live in [`crypto-protocol`](crypto.md).

Conventions: [API.md](../API.md). Crypto: [crypto.md](crypto.md).

---

## Prior art

| Ecosystem | Surface | Steal |
|-----------|---------|-------|
| **Python** | `secrets` (`token_*`, `compare_digest`) | App-facing CSPRNG helpers and constant-time compare |
| **Python** | `uuid` | v4 is required, v7 if cheap |
| **Java** | `SecureRandom`, `MessageDigest.isEqual` | A strong RNG and constant-time equality |
| **CL** | OS randomness and UUID helpers | Available on loading `secrets-protocol` |

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Shape** | CLOS protocol plus backends | The RNG is swappable (OS for real use, deterministic for tests) |
| **Default backend** | OS CSPRNG | Tokens and UUIDs work without a separate crypto backend |
| **Tokens** | `token-bytes` / `token-hex` / `token-urlsafe` | Python `secrets` DX |
| **Compare** | `constant-time-equal` on octet vectors and strings (as UTF-8, 0.5.0) | Timing-safe MAC and password checks |
| **UUID** | v4 is required. v7 when the backend supports it. | The uuid library gives v4. `make-uuid-v7` (RFC 9562) is in secrets-protocol. ironclad 0.2.1. |
| **Password hashing** | **Argon2id** by default | Requires a password backend such as `crypto-backend-ironclad` |
| **Not here** | AEAD / digests / HMAC | These belong to crypto-protocol |
| **One-time passwords** | System `secrets-protocol/otp` (0.5.0), HMACs from crypto-protocol | The core stays without a crypto dependency |
| **OS secret store** | System `secrets-protocol/os-store` (0.6.0): Keychain, Credential Manager, libsecret | One class, `os-secret-store`; the platform picks the methods |
| **Windows** | Required | Pure Lisp path |

---

## Protocol surface

Package nickname: `stack-secrets`.

In 0.4.0, random bytes, tokens and UUIDs use the backend passed to the call,
then the dynamic binding of `*secrets-backend*`. If the binding is `nil`,
the OS supplies randomness. An explicit `:backend nil` disables generation.
Requesting random bytes in that case signals `secrets-error`. Password
operations have no OS fallback.

```lisp
(defclass secrets-backend () ())
(defvar *secrets-backend*)  ; initialized to the built-in OS backend

(defgeneric backend-random-bytes (backend n) → octets)
(defun random-bytes (n &key backend))
(defun token-bytes (n &key backend))
(defun token-hex (n &key backend))      ; n = entropy bytes
(defun token-urlsafe (n &key backend))

(defun constant-time-equal (a b) → boolean)  ; protocol helper; backend may override

(defgeneric backend-uuid (backend &key version) → string)  ; default :v4
(defun uuid (&key (version :v4) backend))

;;; Password hashing (slow KDF)
(defgeneric backend-password-hash (backend password &key algorithm))
(defgeneric backend-password-verify (backend password hash))
(defgeneric backend-password-needs-rehash (backend hash &key algorithm))  ; 0.2.0
(defun hash-password (password &key (algorithm :argon2id) (backend *secrets-backend*)))
(defun verify-password (password hash &key (backend *secrets-backend*)))
(defun password-needs-rehash (hash &key (algorithm :argon2id) (backend *secrets-backend*)))

;;; UUID helpers for backends (0.2.0)
(defun uuid-string (octets))        ; 16 octets → 8-4-4-4-12
(defun make-uuid-v4 (&key random-bytes backend))
(defun make-uuid-v7 (&key unix-ms random-bytes backend))
```

0.2.0 (secrets-protocol#19, #20, #22):

- `hash-password` defaults to Argon2id (RFC 9106); old Argon2i / PBKDF2 hashes still verify. After a successful verify, `password-needs-rehash` says whether to store a fresh hash. A malformed stored hash is `secrets-error`; backends cap the cost parameters they read.
- UUID v7 timestamps come from one clock (`datetime-protocol:now`) and never go below one already issued (RFC 9562 6.2).
- `backend-uuid` has a default method built on `backend-random-bytes`.

`password` accepts a string (taken as UTF-8 octets) or octets. Never log passwords or hashes at info level.

---

## Secret stores

`secret-ref` names a secret and never holds it. A store has methods on four generic functions; `resolve-secret` works on top of `find-secret` and has the `use-value` restart.

```lisp
(defgeneric find-secret (store name key))          ; → string or NIL
(defgeneric put-secret (store name key material))  ; → material
(defgeneric delete-secret (store name key))        ; → T if there was one
(defgeneric list-secrets (store name))             ; → secret-refs sorted by key
(defgeneric resolve-secret (store ref))            ; → string, or secrets-error

(make-in-memory-secret-store &key secrets)         ; tests
(make-os-secret-store &key (prompt t))             ; secrets-protocol/os-store
```

- In the OS store the name is the service and the key the account, as other tools write them.
- `:prompt nil` never opens a dialog. `secret-store-unavailable` (a `secrets-error`) means locked, no session, not installed, or the user would have to be asked.
- `list-secrets` is per name: a program does not read the names of everyone else's entries.
- Next: a file store sealed with crypto-protocol, in its own repo ([secrets-protocol#34](https://github.com/egao1980/secrets-protocol/issues/34)).

## One-time passwords

```lisp
(make-otp-secret &key algorithm)                                  ; → base32
(hotp secret counter &key digits algorithm)                       ; → string
(totp secret &key time period digits algorithm)                   ; → string
(verify-hotp secret code counter &key look-ahead digits algorithm)         ; → counter or NIL
(verify-totp secret code &key time period window after digits algorithm)   ; → step or NIL
(otpauth-uri secret &key type account issuer algorithm digits period counter)
(parse-otpauth-uri uri)                                           ; → octets, plist
```

- RFC 4226 and RFC 6238; SHA-1 (default), SHA-256, SHA-512; 6 to 8 digits.
- The caller stores what `verify-*` returns. `:after` refuses a step already used (RFC 6238 5.2). Limiting the attempts is up to the caller.
- A malformed code is NIL. A malformed secret or URI is `secrets-error`, and its text does not quote the URI.

---

## Non-goals

- Vault / KMS product
- Deterministic test RNG as default (test-only backend OK)

---

## Implementation tasks

- [x] Brief lock: this doc
- [x] `secrets-protocol` + `secrets-backend-os` (+ uuid) + Rove
- [x] Cookbook section in [crypto.md](../cookbooks/crypto.md)
- [x] OCI publish `secrets-protocol` **0.1.0**
- [x] UUID v7 (`make-uuid-v7` + ironclad `backend-uuid`)
- [x] TOTP / HOTP (0.5.0)
- [x] OS secret store (0.6.0)
