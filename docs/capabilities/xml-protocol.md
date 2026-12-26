# xml-protocol (wave-2 data)

[`xml-protocol` and `xml-backend-native`](https://github.com/egao1980/xml-protocol) **0.9.0** · [XML cookbook](../cookbooks/xml.md)

A CLOS **XML Infoset** with pull events and a streaming writer. It hard-implements [`serdes-protocol`](serdes.md) `:xml`. It checks well-formed syntax only. XSD validation is in [`schema-protocol-xsd`](https://github.com/egao1980/schema-protocol-xsd) **0.1.4**, where `decode-validating` decodes and then calls `validate-instance`.

Conventions: [API.md](../API.md). Pins: [pins.md](../pins.md). Gap row: [STDLIB-GAP.md](../STDLIB-GAP.md).

---

## External DTD subsets

An external subset in a `SYSTEM` or `PUBLIC` doctype signals
`xml-protocol:xml-external-dtd-refused`, a subclass of `xml-entity-error`.
The native parser never fetches the subset. Invoke the existing `continue`
restart to keep the doctype and its identifiers and parse the document.

```lisp
(handler-bind ((xml-protocol:xml-external-dtd-refused #'continue))
  (xml-protocol:decode "<!DOCTYPE r SYSTEM 'r.dtd'><r/>"))
```

The condition inherits the message and location readers. Unknown entities
and external entity declarations still signal their own `xml-entity-error`
and bypass this handler. These distinctions are part of the contract.

## Writing a doctype

`(make-xml-doctype name &key public-id system-id)` (0.9.0) makes the DOCTYPE node. A name, public id or
system id that cannot be written is an `xml-encode-error`; a public id needs a system id. The native
writer runs the same check on a node made with `make-instance`.

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Backend** | First-party `xml-backend-native` (Lisp). No CXML / libxml2. Windows-primary. |
| **XSD** | Zero XSD dep on `xml-protocol`. No `:schema` on `decode`. |
| **`:xml` serdes** | Well-formed only. |
| **Writer GFs** | They stay on `xml-protocol` (do not bump serdes-protocol). |
| **XXE** | No external DTD and no general entities. Only predefined and numeric references. The `continue` restart skips a bad declaration. |
| **Events** | Klacks-shaped: `:start-document` `:end-document` `:dtd` `:start-element` `:end-element` `:characters` `:comment` `:processing-instruction`. CDATA arrives as an `xml-cdata` on `:characters`. |
| **Streaming XSD** | Later. Do not stub a content-model validator on `parse-next-event`. |

## Repos

| Layer | Repo | OCI |
|-------|------|-----|
| Protocol (`stack-xml`) | [`xml-protocol`](https://github.com/egao1980/xml-protocol) | **0.1.0** |
| Native backend | same repo (`xml-backend-native`) | **0.1.0** |
| XSD compose | [`schema-protocol-xsd`](https://github.com/egao1980/schema-protocol-xsd) | **0.1.4** |
