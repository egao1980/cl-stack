# Cookbook: Config (env + TOML / INI)

**Audience:** apps that read settings from a file and lay environment variables over it (12-factor-ish).

**Package:** [`cl-stack-config`](https://github.com/egao1980/cl-stack-config) (`stack-config`)  
**Brief:** [config.md](../capabilities/config.md)

```lisp
(cl-repo:load-system "cl-stack-config" :version "0.2.0")
```

---

## 1. `config.toml`

```toml
features = ["auth", "cache"]

[database]
host = "localhost"
port = 5432
enabled = true
```

```lisp
(defvar *cfg*
  (stack-config:load #p"config.toml" :prefix "APP"))

(stack-config:get-string *cfg* "database.host")     ; => "localhost"
(stack-config:get-integer *cfg* "database.port")    ; => 5432
(stack-config:get-boolean *cfg* "database.enabled") ; => T
(stack-config:get-list *cfg* "features")            ; => ("auth" "cache")
```

---

## 2. Env overlay

Environment variables with the prefix map to config paths:

| Env | Path |
|-----|------|
| `APP_DEBUG=true` | `debug` |
| `APP_DATABASE__HOST=db` | `database.host` |

Later sources win: **file < env < `:overrides`**.

```lisp
;; APP_DATABASE__HOST=db.example already in the process env:
(stack-config:load #p"config.toml" :prefix "APP" :env t
                   :overrides '(("debug" . t)))
```

---

## 3. Typed defaults / sections

```lisp
(stack-config:get *cfg* "cache.ttl" :default 60)
(let ((db (stack-config:section *cfg* "database")))
  (stack-config:get db "host"))
```

---

## 4. INI

Files ending in `.ini`, `.cfg` or `.conf` are detected automatically. You can also pass `:format :ini`. There is no interpolation.

From 0.3.1 the file is read as Python's `configparser.RawConfigParser()` reads it (botocore's `~/.aws` reader):

- Comments are whole lines only.
- Option names are lowercased.
- Section names and quotes are kept.
- Indented lines continue a value.

`parse-ini` keywords bring back inline comments (`:inline-comments t`) and case-kept names (`:key-case :preserve`). See the [README](https://github.com/egao1980/cl-stack-config#ini-files).

```ini
[database]
host = localhost
port = 5432
```

```lisp
(stack-config:load #p"config.ini" :prefix "APP")
(stack-config:get-integer *cfg* "database.port")
```
