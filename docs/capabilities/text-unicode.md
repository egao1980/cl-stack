# Text / Unicode (Babel pin)

**Issues:** [#94](https://github.com/egao1980/cl-stack/issues/94)  
**Status:** policy **locked**. Babel is on GHCR via [`cl-stack-systems`](https://github.com/egao1980/cl-stack-systems)

This is the stack policy for converting between octets and strings, and nothing more. The neighbouring topics have their own briefs:

- Character properties, normalization and IDNA: [`unicode-protocol`](unicode-protocol.md).
- Locales, MF2 and catalogs: [`i18n`](i18n.md).
- Collation and number formatting: [`l10n`](l10n.md) ([#151](https://github.com/egao1980/cl-stack/issues/151)).

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| Default encoding | **UTF-8** |
| Encode/decode pin | **[Babel](https://github.com/cl-babel/babel)**, OCI `babel:0.5.0` |
| Unicode properties / IDNA | **[`unicode-protocol`](unicode-protocol.md)** (backends: ICU / sb-unicode / cl-unicode, chosen by tier; an application depends on `cl-stack-unicode`, a library on `unicode-protocol` only). `cl-idna` (via quri) still pulls cl-unicode: [cl-idna#11](https://github.com/egao1980/cl-idna/issues/11). |
| Streams | flexi-streams where needed. Prefer Babel for whole-buffer conversion. |
| Non-goal (this brief) | ICU wrapping, collation, gettext / MF2 and locale-aware formatting. See the unicode / i18n / l10n protocols. |

---

## Follow-on: i18n / l10n

Text/Unicode (#94) locked UTF-8 and Babel only. The rest is split into protocols under [#151](https://github.com/egao1980/cl-stack/issues/151):

- [`unicode-protocol`](unicode-protocol.md): UCD, normalize, case, IDNA, breaks, UnicodeSet  
- [`i18n-protocol`](i18n.md): locale, MessageFormat 2 templating, plural, catalogs  
- [`l10n-protocol`](l10n.md): collation, number/date/currency/list, locale case  

---

## DX

```lisp
(babel:string-to-octets s :encoding :utf-8)
(babel:octets-to-string octets :encoding :utf-8)
```

The HTTP and JSON paths already assume UTF-8 (`json-protocol:encode-to-octets`, `stack-http:response-text`).

---

## Dual-load caveat

Loading Babel from both OCI and Quicklisp in one image can trip `defconstant` clashes (`sb-ext:defconstant-uneql`). Use **one** source: the GHCR pin through `cl-repo`. Continuing past the uneql error in CI is a last resort (see meta-e2e).

Pins: [`pins/stable.pins`](../../pins/stable.pins) · Import: `cl-stack-systems/imports/babel`.
