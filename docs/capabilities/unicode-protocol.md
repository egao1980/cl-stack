# unicode-protocol

**Status:** protocol surface **locked** · backends **shipped** (cl-unicode, SBCL, ICU4C, ICU4J) · OCI live  
**Repos:** [`egao1980/unicode-protocol`](https://github.com/egao1980/unicode-protocol) (`stack-unicode`) **0.1.2**  
**Related:** Babel octets↔string in [text-unicode.md](text-unicode.md); i18n and l10n in [i18n.md](i18n.md) / [l10n.md](l10n.md); cookbook [unicode.md](../cookbooks/unicode.md); [#151](https://github.com/egao1980/cl-stack/issues/151)

A **CLOS** Unicode protocol shaped after ICU. It covers character properties, Normalizer2, root case mapping, IDNA/UTS#46, BreakIterator and UnicodeSet. It is **not** a mirror of the cl-unicode API. It does **not** include MessageFormat, collation or number formatting.

---

## Prior art

| Ecosystem | Analogue |
|-----------|----------|
| **ICU4C/J** | `uchar` / `UCharacter`, `Normalizer2`, `IDNA`, `BreakIterator`, `UnicodeSet` |
| **Python** | `unicodedata` + `idna` (separate) |
| **Java SE** | `Character` + `Normalizer` + `IDN` (IDNA2003!) + `BreakIterator` |

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| Shape | Protocol generic functions, `*unicode-backend*` and capability keywords |
| Property API | `binary-property-p` / `int-property` (ICU `hasBinaryProperty` / `getIntPropertyValue`) plus sugar predicates |
| Property names | Keywords close to the PropertyAliases long names (`:alphabetic`, `:general-category`) |
| Normalize forms | `:nfc` `:nfd` `:nfkc` `:nfkd`, plus optional `:nfkc-casefold` |
| Case | Locale-**independent** here. Locale-aware case belongs to `l10n-protocol`. |
| IDNA | UTS #46 mapping in the protocol (`idna-map`). The checks (hyphens, Bidi, ContextJ, A-labels, DNS length, opt-in CONTEXTO) live in [`cl-stack-idna`](https://github.com/egao1980/cl-stack-idna). **Do not** mutate the Ultralisp [`cl-idna`](https://github.com/egao1980/cl-idna). |
| Breaks | `:grapheme` `:word` `:line` `:sentence` |
| Octets↔string | **Out**. That is Babel (#94). |
| MF2 / locale / collate / numfmt | **Out**. Those are the i18n / l10n protocols. |

---

## Layering

```text
babel                 ← octets ↔ string (UTF-8)
unicode-protocol      ← UCD + normalize + case + IDNA + breaks + UnicodeSet
cl-stack-idna         ← to-ascii / to-unicode facade (stack apps)
i18n-protocol         ← locale + MF2 templating + plural + catalogs
l10n-protocol         ← collate + number/date/currency/list + locale case
```

---

## Backends

| Backend | Role | Caps (wave-1) |
|---------|------|----------------|
| [`unicode-backend-cl-unicode`](https://github.com/egao1980/unicode-backend-cl-unicode) **0.4.0** | Portable tables (Unicode 18.0); property keywords hyphenated as in the sbcl backend (`:basic-latin`) | `:properties :normalize :casefold :idna :script :char-name :emoji` |
| [`unicode-backend-sbcl`](https://github.com/egao1980/unicode-backend-sbcl) **0.1.0** | SBCL `sb-unicode` | `:properties :normalize :casefold :script :char-name` (no `:idna`) |
| [`unicode-backend-icu`](https://github.com/egao1980/unicode-backend-icu) **0.1.1** | ICU4C + [`cl-stack-icu`](https://github.com/egao1980/cl-stack-icu) **79.1.2** (linux/darwin/**windows**; `asdf-native` components, keg-only Homebrew `icu4c` fallback) | Full, including `:breaks :uset` |
| [`unicode-backend-icu4j`](https://github.com/egao1980/unicode-backend-icu4j) **0.1.2** | ICU4J + [`cl-stack-icu4j`](https://github.com/egao1980/cl-stack-icu4j) **79.1.0** | Full on ABCL. `use-icu4j-backend` runs automatically on `#+abcl`. |

The shared conformance suite is `unicode-protocol/conformance` (Rove). A backend sets `*test-backend-maker*` and then calls `(rove:run …)`.

---

## DX

```lisp
(asdf:load-system "unicode-backend-cl-unicode")
(stack-unicode:normalize "é" :form :nfc)
(stack-unicode:alphabetic-p #\A)

(asdf:load-system "cl-stack-idna")
(stack-idna:to-ascii "bücher.de")
```

### cl-stack-idna 0.3.0

UTS #46 (revision 33) ToASCII / ToUnicode as ICU `nameToASCII` / `nameToUnicode` do, on `idna-map`, `normalize`, `general-category`, `bidi-class`, `combining-class` and `script`. Needs unicode-backend-cl-unicode 0.4.0 (`idna-map` signals for disallowed code points, as the ICU backends do).

- Options: `:transitional-processing-p`, `:use-std3-ascii-rules-p`, `:check-hyphens-p`, `:check-bidi-p`, `:check-joiners-p` (on), `:verify-dns-length-p` (on, `to-ascii`), `:check-contexto-p` (off, ICU `CHECK_CONTEXTO`).
- STD3 is checked on each NFC label (`:u1`: `b@c.org`, `exa/mple.com` fail). An A-label that decodes to ASCII only fails (`:p4`: `xn--paypal-.com`).
- Errors: `idna-error` with `idna-error-code` (IdnaTestV2 status: `:p1`, `:u1`, `:p4`, `:v2`, `:b1`, `:c1`, `:a4-2`, …, `:contexto`) and `idna-error-label`. Restarts `continue` (record and go on) and `use-value`.
- Conformance: IdnaTestV2 18.0.0 and ICU4J 79.1 in its tests (ICU4J toAsciiN 6456 of 6469). Gaps: no Joining_Type in the protocol yet (unicode-protocol#9), so a ZWNJ outside a virama is rejected; a trailing root label passes as in ICU, where IdnaTestV2 reports A4_2.
- Not IDNA2008 strict: RFC 5892 DISALLOWED code points that UTS #46 allows pass (cl-stack-idna#7).
