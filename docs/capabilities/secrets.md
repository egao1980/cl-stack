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
| **CL** | Ironclad OS PRNG + `uuid` | The default, via `crypto-backend-ironclad` |

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Shape** | CLOS protocol plus backends | The RNG is swappable (OS for real use, deterministic for tests) |
| **Default backend (A)** | OS CSPRNG via the **Ironclad** `:os` PRNG | Same entropy source as crypto |
| **Tokens** | `token-bytes` / `token-hex` / `token-urlsafe` | Python `secrets` DX |
| **Compare** | `constant-time-equal` on octet vectors | Timing-safe MAC and password checks |
| **UUID** | v4 is required. v7 when the backend supports it. | The uuid library gives v4. `make-uuid-v7` (RFC 9562) is in secrets-protocol. ironclad 0.2.1. |
| **Password hashing** | **Argon2id** preferred. bcrypt and PBKDF2 are allowed. | Ironclad has argon2i/d, bcrypt and pbkdf2. The default is **argon2i** until argon2id lands. |
| **Not here** | AEAD / digests / HMAC | These belong to crypto-protocol |
| **Windows** | Required | Pure Lisp path |

---

## Protocol surface

Package nickname: `stack-secrets`.

```lisp
(defclass secrets-backend () ())
(defvar *secrets-backend* nil)

(defgeneric backend-random-bytes (backend n) → octets)
(defun random-bytes (n &key (backend *secrets-backend*)))
(defun token-bytes (n &key (backend *secrets-backend*)))
(defun token-hex (n &key (backend *secrets-backend*)))      ; n = entropy bytes
(defun token-urlsafe (n &key (backend *secrets-backend*)))

(defun constant-time-equal (a b) → boolean)  ; protocol helper; backend may override

(defgeneric backend-uuid (backend &key version) → string)  ; default :v4
(defun uuid (&key (version :v4) (backend *secrets-backend*)))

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

## Non-goals

- Vault / KMS / keyring product
- TOTP/HOTP (follow-on)
- Deterministic test RNG as default (test-only backend OK)

---

## Implementation tasks

- [x] Brief lock: this doc
- [x] `secrets-protocol` + `secrets-backend-os` (+ uuid) + Rove
- [x] Cookbook section in [crypto.md](../cookbooks/crypto.md)
- [x] OCI publish `secrets-protocol` **0.1.0**
- [x] UUID v7 (`make-uuid-v7` + ironclad `backend-uuid`)
