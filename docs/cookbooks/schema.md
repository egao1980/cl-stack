# Cookbook: CLOS schemas

**Audience:** you know Pydantic or dataclasses and want interchange models, not an ORM.

| Piece | Package | OCI |
|-------|---------|-----|
| Protocol (`stack-schema`) | [`schema-protocol`](https://github.com/egao1980/schema-protocol) | **0.2.2** |
| JSON Schema (`stack-schema-json`) | [`schema-protocol-json`](https://github.com/egao1980/schema-protocol-json) | **0.1.3** |
| XSD (`stack-schema-xsd`) | [`schema-protocol-xsd`](https://github.com/egao1980/schema-protocol-xsd) | **0.1.4** |
| Arrow (`stack-schema-arrow`) | [`schema-protocol-arrow`](https://github.com/egao1980/schema-protocol-arrow) | **0.1.2** |
| Avro (`stack-schema-avro`) | [`schema-protocol-avro`](https://github.com/egao1980/avro-protocol) | **0.1.2** |

The brief is [schema.md](../capabilities/schema.md). For persistence see [sql.md](sql.md), for settings see [config.md](config.md), and for field recoveries see [conditions.md](conditions.md).

```lisp
(cl-repo:load-system "schema-protocol" :version "0.2.2")
(cl-repo:load-system "schema-protocol-json" :version "0.1.3")  ; optional :json
(cl-repo:load-system "schema-protocol-xsd" :version "0.1.4")   ; optional :xsd
(cl-repo:load-system "schema-protocol-arrow" :version "0.1.2") ; optional :arrow
(cl-repo:load-system "schema-protocol-avro" :version "0.1.2")  ; optional :avro
```

---

## 1. `defschema` / parse / dump

The default slot accessor is the slot name. `:default` implies `:optional t`. JSON null is `:null`, and Lisp `nil` is JSON **false**. Coercion is opt-in (`:coerce t`).

```lisp
(stack-schema:defschema address ()
  (city string)
  (country string :default "GB"))

(stack-schema:defschema user ()
  "API user."
  (name string :min-length 1)
  (age (integer 0) :optional t)
  (email string :format :email :optional t)
  (address address)
  (tags (vector string))
  (:compute display-name (self)
    (format nil "~A" (name self)))
  (:extra :forbid))

(let ((u (stack-schema:parse 'user '(:name "Ada"
                                     :address (:city "London")
                                     :tags #("lisp" "clos")))))
  (stack-schema:dump u))
```

`:extra` is inherited: `nil` on the subclass takes the parent's value, and with no parent value it is `:forbid`. `:key-style` is **not** inherited. When omitted it means `:downcase`.

---

## 2. Enums + tagged unions

```lisp
(stack-schema:defenum color
  (:red 1)
  (:blue 2)
  (:azure 2))                       ; proto allow_alias — number 2 still maps to :blue

(stack-schema:defschema shape ()
  (kind color)
  (:tag kind)
  (:key-style :camel))              ; repeat on every subclass that needs camel

(stack-schema:defschema circ (shape)
  (kind (eql :red) :default :red)
  (r number)
  (:key-style :camel))

(stack-schema:parse 'shape '(:kind "COLOR_RED" :r 1.5))  ; => circ
```

On the wire an enum value may be the keyword, the symbol name (in any case), the proto name `COLOR_RED` or the integer.

---

## 3. Schema documents (`emit-schema` / `parse-schema`)

Dispatch works the same way as in serdes. Load a format implementor, then:

```lisp
(stack-schema:emit-schema 'user :format :json)
(stack-schema:emit-schema 'user :format :xsd :version :1.1)
(stack-schema:emit-schema 'user :format :arrow)
(stack-schema:emit-schema 'user :format :avro)

(stack-schema:parse-schema json-schema-ht :format :json)   ; → schema-class
(stack-schema:parse-schema xsd-string :format :xsd)
(stack-schema:parse-schema avro-json :format :avro)
```

`json-schema` / `xsd-schema` / `arrow-schema` / `avro-schema` wrap `emit-schema`. The `:format` argument of `parse` / `dump` is still **instance** serdes. It does not handle schema documents.

```lisp
(asdf:load-system "schema-protocol-json")
(stack-schema:emit-schema 'user :format :json)   ; draft-07
(stack-schema:json-schema 'user)                 ; same
(stack-schema-json:compile-schema
 '(:type "object" :required #("name")
   :properties (:name (:type "string"))))
```

In wave 1 only local `$ref` (`#/$defs/…`) is supported. JSON Schema `pattern` strings are ignored on compile, because the protocol's `:pattern` is a function designator.

---

## 4. XSD

- The `xsd-schema` generic function lives on the protocol. Its methods are in `schema-protocol-xsd`.
- Trees are `xml-protocol` `xml-element` objects (`xml-elem` is gone).
- The default emit is XSD 1.0. `:version :1.1` writes `xs:alternative` / `xs:openContent` / `vc:minVersion`.
- Parse and `validate-instance` accept 1.1 (`xs:assert`, a closed XPath subset).
- `decode-validating` does a well-formed decode and then `validate-instance`.
- It uses no cxml and no libxml2.
- A streaming content-model validator comes later.

```lisp
(asdf:load-system "schema-protocol-xsd")   ; pulls xml-protocol + xml-backend-native
(stack-schema:xsd-schema 'user)                 ; 1.0 XML string
(stack-schema-xsd:emit 'user :version :1.1)
(stack-schema-xsd:compile-schema xml)            ; → schema-class
(stack-schema-xsd:validate-instance schema ht-or-xml-document)
(stack-schema-xsd:decode-validating "<person/>" schema)
```

---

## 5. Field restarts

Restarts are established **around each field** inside `parse`. They are live when something **signals** during that field (`schema-fail` in `:validate-field`). Collected `schema-issue` and type failures raise `schema-validation-error` **after** the field's `restart-case` exits. By then `use-value` is gone.

```lisp
(stack-schema:defschema person ()
  (name string)
  (:validate-field name (value)
    (if (equal value "bad")
        (stack-schema:schema-fail 'name "bad")
        value)))

(handler-bind ((schema-validation-error
                (lambda (c)
                  (declare (ignore c))
                  (invoke-restart 'use-value "ada"))))
  (stack-schema:parse 'person '(:name "bad")))
```

The other field restarts are `skip-field` and `use-default`.

On a `list`, `vector` or `sequence` slot the hook runs once with the whole parsed container, `()` included, never per element (0.9.0, schema-protocol#41). It is skipped when the field already has an issue.

---

## What not to do

- Don't clone Pydantic `BaseModel` / `model_validate`.
- Don't use `defschema` for tables. Use `sql-orm:defmodel` for those.
- Don't treat Lisp `nil` as JSON null.
- Don't expect `:key-style` to inherit onto subclasses.
- Don't `handler-bind` `use-value` on a collected `schema-validation-error` from `schema-issue`. That restart is already gone.
