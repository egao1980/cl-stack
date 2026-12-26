# Cookbook: JSON (encode / decode / HTTP)

**Audience:** Python `json` / httpx `r.json()` users who want one Lisp API.

**Packages:**

| Layer | Role |
|-------|------|
| [`json-protocol`](https://github.com/egao1980/json-protocol) (`stack-json`) | The encode / decode contract and the **default** backend, built in |
| `json-backend-jzon` | Optional, on [jzon](https://github.com/Zulu-Inuoe/jzon) |
| `json-backend-yason` | Optional, on [yason](https://github.com/phmarek/yason) |
| [`cl-stack-http`](https://github.com/egao1980/cl-stack-http) | `:json` / `response-json` (uses the protocol) |

Brief: [json-protocol.md](../capabilities/json-protocol.md).

```lisp
(cl-repo:load-system "json-protocol" :version "0.22.0")
;; nick: stack-json — also registers serdes :json (see [serdes cookbook](serdes.md))
```

---

## Value mapping

| JSON | Lisp |
|------|------|
| object | hash-table (`equal`), **string** keys |
| array | vector |
| `null` | `:null` |
| `false` / `true` | `nil` / `t` |

Encoding `nil` gives JSON `false`. Pass `:null` for JSON null.

---

## 1. Round-trip

```lisp
(asdf:load-system "json-protocol")   ; the built-in backend

(stack-json:encode '(("a" . 1) ("b" . :null) ("ok" . t)))
;; => "{\"a\":1,\"b\":null,\"ok\":true}"

(let ((v (stack-json:decode "{\"a\":false,\"xs\":[1,2]}")))
  (list (gethash "a" v)                 ; => NIL
        (stack-json:null-p (gethash "missing" v)) ; missing key → NIL, not :null
        (aref (gethash "xs" v) 0)))     ; => 1
```

For octets, as in HTTP bodies:

```lisp
(stack-json:encode-to-octets ht)
(stack-json:decode-octets octets)
```

---

## 2. HTTP JSON body

With [`cl-stack-http`](https://github.com/egao1980/cl-stack-http) **0.4.3+**, which uses json-protocol and whatever backend is selected:

```lisp
(cl-repo:load-system "cl-stack-http" :version "0.1.11")
(stack-http:with-backend (:async)       ; or :dexador / :auto
  (let ((res (stack-http:post "https://httpbingo.org/post"
                              :json '(("q" . "hi")))))
    (stack-http:response-json res)))    ; hash-table; null → :null
```

Plain `http-protocol` takes `:json` bodies once `json-protocol/http` is loaded (json-protocol 0.8.0): it registers `:json` with `http-protocol:register-data-codec`, and the codec follows `*json-backend*`. As an escape hatch you can bind yason:

```lisp
(asdf:load-system "json-protocol/http")
(asdf:load-system "json-backend-yason")
(let ((stack-json:*json-backend* (json-backend-yason:make-yason-backend)))
  …)                                     ; or (json-backend-yason:use-yason-backend)
```

---

## 3. Via serdes (JSONL / events / `:format :json`)

```lisp
(asdf:load-system "json-backend-jzon")   ; only the event parser below needs jzon

(stack-serdes:encode ht :format :json)
(stack-serdes:map-jsonl #'print jsonl-source :format :json)

(let ((p (stack-serdes:make-event-parser huge-json :format :json)))
  (loop (multiple-value-bind (ev val) (stack-serdes:parse-next-event p)
          (unless ev (return))
          …)))
```

Full recipes: [serdes.md](serdes.md).

---

## 4. Errors

```lisp
(handler-case (stack-json:decode "{")
  (stack-json:json-parse-error (e)
    (stack-json:json-error-message e)))
```
