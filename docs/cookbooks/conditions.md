# Cookbook: conditions + restarts

**Audience:** you want to map HTTP, filesystem and subprocess failures onto CLHS 9 conditions. Status codes and Java-style exceptions are not the model here.

Brief: [conditions.md](../capabilities/conditions.md) (#107).

The pattern has three parts. The code that detects a problem signals a condition. The lowest frame that can recover establishes **restarts**. Callers install **policy** with `handler-bind`.

```lisp
;; Policy — stack still live
(handler-bind ((stack-pathlib:path-not-found
                (lambda (c) (use-value #() c))))
  (stack-pathlib:read-bytes path))

;; Unwind / translate only
(handler-case (stack-schema:parse 'card source)
  (stack-schema:schema-validation-error (c)
    (translate c)))
```

---

## 1. Filesystem (`cl-stack-pathlib`, nick `stack-pathlib`)

This is the gold standard. Domain restarts are offered at the **signal** site, and `retry` at the **op** site (`with-path-restarts` / `call-with-path-restarts`).

| Condition | Typical recoveries |
|-----------|-------------------|
| `missing-parent` | `create-parents` then `retry` |
| `path-not-found` | `create-file` / `create-directory` / `ignore-missing` / `use-value` |
| `path-exists-error` | `overwrite` then `retry` |

```lisp
(asdf:load-system "cl-stack-pathlib")

(stack-pathlib:with-auto-create-parents
  (stack-pathlib:mkdir "/deep/nested" :parents nil))   ; CREATE-PARENTS + RETRY

(stack-pathlib:with-auto-create-file
  (stack-pathlib:read-bytes "/new.txt"))               ; empty file + RETRY

(handler-bind ((stack-pathlib:missing-parent
                (lambda (c)
                  (invoke-restart 'create-parents))))
  (stack-pathlib:with-path-restarts
    (stack-pathlib:mkdir "/x/y" :parents nil)))
```

`invoke-create-parents` and `with-auto-*` are sugar over `find-restart`. Call the CLHS `use-value` by name.

---

## 2. HTTP (`http-protocol` + `cl-stack-http`)

The condition taxonomy is the API. Bind on the **type**. The status lives in slots. The facade nickname is **`stack-http`** (or a local `http` nickname). There is no package named `http`.

| Condition | When |
|-----------|------|
| `http-status-error` → `http-client-error` / `http-server-error` | 4xx / 5xx (`http-status-error-status`, `http-status-error-response`) |
| `http-timeout-error` / `http-connection-error` / `http-tls-error` | Transport failures |
| `http-version-not-available` | `:http/2` is required and the peer or backend cannot do it |
| `http-redirect-error` / `http-canceled` | Redirect policy / cancel token |

`raise-for-status` (http-protocol) turns a 4xx/5xx **response** into `http-client-error` / `http-server-error`. On the facade, pass `:raise-for-status t` to `stack-http:get`.

Retry is an **`http-retry` policy object** on the client or request, in the urllib3 shape. It is **not** an ASDF `retry` restart. Don't write `handler-case` plus a recursive resend.

```lisp
(asdf:load-system "cl-stack-http")
(handler-case (stack-http:get url :raise-for-status t)
  (http-protocol:http-client-error (c)
    (format t "status ~A~%" (http-protocol:http-status-error-status c))))
```

For usocket and dexador condition types, bind **those** types. `http-error` has a `:message` slot. It does **not** have `:cause`.

---

## 3. Subprocess (`process-protocol`, nick `stack-process`)

| Condition | When |
|-----------|------|
| `process-error` | No backend, or a bad command shape |
| `process-timeout-error` | `:timeout` on `run` / `wait` |

```lisp
(asdf:load-system "process-backend-uiop")   ; binds *process-backend*
(handler-case (stack-process:run '("sleep" "5") :timeout 1)
  (stack-process:process-timeout-error (c)
    (declare (ignore c))
    :timed-out))
```

Do not invent a `retry` restart that re-spawns the process. Put that in the caller if you need it.

---

## 4. Schema / datetime

`schema-protocol`: the restarts `use-value` / `skip-field` / `use-default` are live **while that field is parsed**. `schema-fail` signals immediately, while the restart is still active. A collected `schema-issue` raises after the field's `restart-case`, which is too late for `use-value`. See [schema.md](schema.md).

`datetime-protocol`: `moment-in-zone` defaults to `:on-gap :later` / `:on-overlap :earlier`. Pass `:strict` to get `nonexistent-local-time` / `ambiguous-local-time`. See [datetime.md](datetime.md).

---

## What not to do

- Status codes / `(values nil err)` as the only failure channel
- `handler-case` + recursive retry instead of a `retry` restart (FS) or `http-retry` (HTTP)
- Shadowing `use-value` / `continue` with a different meaning
- Catch-all `error` in a backend
- Putting retry/skip policy inside the protocol GF default method
- Assuming `http:get` is `http-protocol`. It is `stack-http:get`
