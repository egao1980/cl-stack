# Cookbook: XML (Infoset / events / writer)

**Audience:** people working with well-formed XML 1.0 and Namespaces. XSD is a separate topic: see [schema](schema.md).

**Packages:**

| Layer | Role | OCI |
|-------|------|-----|
| [`xml-protocol`](https://github.com/egao1980/xml-protocol) (`stack-xml`) | Infoset, encode/decode, writer GFs, serdes `:xml` | **0.1.0** |
| `xml-backend-native` | The default. A Lisp pull parser and sink (XXE-safe). | **0.1.0** |

Brief: [xml-protocol.md](../capabilities/xml-protocol.md). Generic façade: [serdes](serdes.md).

```lisp
(cl-repo:load-system "xml-backend-native" :version "0.1.0")
;; nick: stack-xml — also registers serdes :xml
```

`:xml` checks well-formed syntax only. `xml-protocol:decode` takes no `:schema`.

---

## 1. Document round-trip

```lisp
(asdf:load-system "xml-backend-native")

(let* ((doc (stack-xml:decode "<root xmlns='urn:x'><n a='1'>hi</n></root>"))
       (n (stack-xml:xml-child (stack-xml:document-root-element doc) "n")))
  (list (stack-xml:xml-element-text n)
        (stack-xml:xml-attr n "a")))
;; => ("hi" "1")

(stack-xml:encode (stack-xml:make-xml-element "n" '(("a" . "1")) "hi")
                  :pretty nil :declaration nil)
(stack-serdes:encode doc :format :xml)
```

The helpers that the XSD layer uses: `make-xml-element`, `xml-qname`, `xml-local-name`, `xml-attr`, `xml-child`, `xml-children-named`, `xml-element-text`, `xml-named-p`, `document-root-element`.

---

## 2. Pull events

The events are Klacks-shaped: `:start-document` `:end-document` `:dtd` `:start-element` `:end-element` `:characters` `:comment` `:processing-instruction`. CDATA arrives as `xml-cdata` on `:characters`.

```lisp
(let ((p (stack-serdes:make-event-parser "<a><b>x</b></a>" :format :xml)))
  (loop
    (multiple-value-bind (ev val) (stack-serdes:parse-next-event p)
      (unless ev (return))
      (print (list ev val)))))

(stack-serdes:parse-next-element
 (stack-serdes:make-event-parser "<!--c--><root><n>z</n></root>" :format :xml))
```

---

## 3. Event writer

```lisp
(with-output-to-string (s)
  (stack-xml:with-event-writer (w s :pretty nil)
    (let ((a (stack-xml:make-xml-element "a" nil)))
      (stack-xml:write-event w :start-document)
      (stack-xml:write-event w :start-element a)
      (stack-xml:write-event w :characters "hi")
      (stack-xml:write-event w :end-element a)
      (stack-xml:write-event w :end-document))))
```

---

## 4. Validating compose

Layer 2 is [`schema-protocol-xsd`](https://github.com/egao1980/schema-protocol-xsd) **0.1.4**. `decode-validating` does a well-formed decode and then calls `validate-instance`. A streaming content-model validator comes later.

```lisp
(asdf:load-system "schema-protocol-xsd")
(stack-schema-xsd:decode-validating "<person><msg>ok</msg></person>" schema)
```

The parser is XXE-safe: no external subset and no general entities. Only predefined and numeric references are allowed. The `continue` restart skips a bad declaration.

## What not to do

- Don't pass `:schema` to `xml-protocol:decode`.
- Don't expect XSD on `parse-next-event`.
- Don't treat this as CXML / libxml2 / plump.
