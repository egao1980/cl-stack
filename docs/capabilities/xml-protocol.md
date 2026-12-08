# xml-protocol (wave-2 data)

**Current (2026-12-06):** `xml-protocol` **0.1.0**, `xml-backend-native` **0.1.1**.  
**Status:** **done**. [`egao1980/xml-protocol`](https://github.com/egao1980/xml-protocol) `0.1.0` and `xml-backend-native` `0.1.0` are on GHCR; cookbook [xml.md](../cookbooks/xml.md)

A CLOS **XML Infoset** with pull events and a streaming writer. It hard-implements [`serdes-protocol`](serdes.md) `:xml`. It checks well-formed syntax only. XSD validation is in [`schema-protocol-xsd`](https://github.com/egao1980/schema-protocol-xsd) **0.1.4**, where `decode-validating` decodes and then calls `validate-instance`.

Conventions: [API.md](../API.md). Pins: [pins.md](../pins.md). Gap row: [STDLIB-GAP.md](../STDLIB-GAP.md).

---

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
