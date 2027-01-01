# unicode-protocol

**Status:** protocol surface **locked** · backends **shipped** (cl-unicode, SBCL, ICU4C, ICU4J) · OCI live  
**Repos:** [`egao1980/unicode-protocol`](https://github.com/egao1980/unicode-protocol) (`stack-unicode`) **0.4.0** · [`egao1980/cl-stack-unicode`](https://github.com/egao1980/cl-stack-unicode) **0.1.0**  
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
| Default backend | Registry with tiers `:cl-stack` → `:native` → `:pure-lisp` (0.2.0, [#932](https://github.com/egao1980/cl-stack/issues/932)). Libraries depend on `cl-stack-unicode`, never on a backend directly |
| Property API | `binary-property-p` / `int-property` (ICU `hasBinaryProperty` / `getIntPropertyValue`) plus sugar predicates |
| Property names | Keywords close to the PropertyAliases long names (`:alphabetic`, `:general-category`) |
| Normalize forms | `:nfc` `:nfd` `:nfkc` `:nfkd`, plus optional `:nfkc-casefold` |
| Case | Locale-**independent** here. Locale-aware case belongs to `l10n-protocol`. |
| IDNA | UTS #46 mapping in the protocol (`idna-map`). The checks (hyphens, Bidi, ContextJ, A-labels, DNS length, opt-in CONTEXTO) live in [`cl-stack-idna`](https://github.com/egao1980/cl-stack-idna). **Do not** mutate the Ultralisp [`cl-idna`](https://github.com/egao1980/cl-idna). |
| Breaks | `:grapheme` `:word` `:line` `:sentence`; `(backend-break-kinds backend)` lists the ones a backend has (0.4.0) |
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
| [`unicode-backend-icu`](https://github.com/egao1980/unicode-backend-icu) **0.3.0** | Tier `:cl-stack`. ICU4C + [`cl-stack-icu`](https://github.com/egao1980/cl-stack-icu) **79.1.3** (linux/darwin/**windows**; `asdf-native` components, keg-only Homebrew `icu4c` fallback) | Full, including `:breaks :uset :joining-type` |
| [`unicode-backend-icu4j`](https://github.com/egao1980/unicode-backend-icu4j) **0.3.0** | Tier `:cl-stack` on ABCL. ICU4J + [`cl-stack-icu4j`](https://github.com/egao1980/cl-stack-icu4j) **79.1.0** | Full on ABCL |
| [`unicode-backend-sbcl`](https://github.com/egao1980/unicode-backend-sbcl) **0.3.0** | Tier `:native`. SBCL `sb-unicode` | `:properties :normalize :casefold :script :char-name` (no `:idna`, no `:joining-type`) |
| [`unicode-backend-cl-unicode`](https://github.com/egao1980/unicode-backend-cl-unicode) **0.8.0** | Tier `:pure-lisp`. Portable tables (Unicode 18.0) | `:properties :normalize :casefold :idna :script :char-name :emoji :joining-type :breaks` (`:grapheme` and `:word`, by the rules of UAX #29 without ICU's dictionaries; `:line` and `:sentence` are [#50](https://github.com/egao1980/unicode-backend-cl-unicode/issues/50)) |

### Joining_Type (0.3.0)

- `(joining-type #x628)` gives `:d`; also `(int-property cp :joining-type)`. Values: `:l :d :r :c :t`, else `:u`.
- It has its own capability, `:joining-type`: `sb-unicode` has no such data, so there the call goes to the next backend.
- Data: DerivedJoiningType.txt 18.0.0. Users: `cl-stack-idna` for the ZWNJ rule.

### Choosing a backend (0.2.0)

- Loading a backend registers it (`register-unicode-backend`); nothing sets `*unicode-backend*`.
- With `*unicode-backend*` NIL, each call goes to `(default-unicode-backend capability)`: the first available backend that has the capability, ordered by `*unicode-backend-preference*`, then tier (`*unicode-backend-tier-order*`), then load order. Deterministic: load order only breaks ties within a tier.
- An explicit backend (`*unicode-backend*`, `with-unicode-backend`, `:backend`) never falls through: a missing capability signals `unicode-unsupported`.
- [`cl-stack-unicode`](https://github.com/egao1980/cl-stack-unicode) picks what to load with `.asd` feature gates: ICU on SBCL/CCL/ECL where cl-stack-icu ships natives, ICU4J on ABCL, else the SBCL backend on SBCL, else cl-unicode. Only one backend is loaded. With cl-repository the gates resolve for the client's Lisp (cl-repository#469).
- Costs on SBCL 2.6.11 darwin-arm64, cl-stack-pathlib + backend (warm): ICU +0.1 s, +2.3 MB heap, +2.4 MB executable, plus 76 MB of natives reopened by path at startup; cl-unicode +0.2 s, +12 MB heap, +13 MB executable.

### Breaks without ICU (unicode-backend-cl-unicode 0.8.0)

`:grapheme` and `:word` by UAX #29, Unicode 18.0.0: every line of GraphemeBreakTest.txt (853) and WordBreakTest.txt (1944) passes. Clusters were the same as ICU's on 40000 random strings. Words differ from ICU in Han, Hiragana, Katakana, Hangul and the scripts of South East Asia only, where ICU cuts with dictionaries.

`map-breaks` in milliseconds, 2027-01-01, Windows x64 (SBCL 2.6.11; Miser `123eb7f` in WebAssembly, Node.js):

| Characters | SBCL | WebAssembly, whole world | WebAssembly, stripped (level 3) |
|---|---|---|---|
| 1024 mixed, clusters / words | 0.06 / 0.05 | 5.4 / 3.7 | 2.1 / 1.5 |
| 102400 mixed, clusters / words | 5.3 / 4.6 | 465 / 361 | 199 / 149 |
| 1024 ASCII, clusters / words | 0.05 / 0.04 | 3.6 / 2.7 | 1.5 / 1.2 |
| 102400 ASCII, clusters / words | 4.9 / 4.5 | 324 / 264 | 150 / 113 |

`layout-text` of 600 mixed characters with canvas-protocol's fixed measurer: 0.06 ms on SBCL, 2.2 ms in the stripped world. The world of the [canvas demo](canvas-backend-html.md) grows by 10.5 kB (brotli, 1.116 to 1.127 MB).

The shared conformance suite is `unicode-protocol/conformance` (Rove). A backend sets `*test-backend-maker*` and then calls `(rove:run …)`.

---

## DX

```lisp
(asdf:load-system "cl-stack-unicode")   ; the best backend for this Lisp
(stack-unicode:normalize "é" :form :nfc)
(stack-unicode:alphabetic-p #\A)

(asdf:load-system "cl-stack-idna")
(stack-idna:to-ascii "bücher.de")
```

### cl-stack-idna 0.5.0

UTS #46 (revision 33) ToASCII / ToUnicode as ICU `nameToASCII` / `nameToUnicode` do, on `idna-map`, `normalize`, `general-category`, `bidi-class`, `combining-class` and `script`. Depends on `cl-stack-unicode` (0.4.0); counts below are the same with ICU and with cl-unicode.

- Options: `:transitional-processing-p`, `:use-std3-ascii-rules-p`, `:check-hyphens-p`, `:check-bidi-p`, `:check-joiners-p` (on), `:verify-dns-length-p` (on, `to-ascii`), `:check-contexto-p` (off, ICU `CHECK_CONTEXTO`).
- STD3 is checked on each NFC label (`:u1`: `b@c.org`, `exa/mple.com` fail). An A-label that decodes to ASCII only fails (`:p4`: `xn--paypal-.com`).
- Errors: `idna-error` with `idna-error-code` (IdnaTestV2 status: `:p1`, `:u1`, `:p4`, `:v2`, `:b1`, `:c1`, `:a4-2`, …, `:contexto`) and `idna-error-label`. Restarts `continue` (record and go on) and `use-value`.
- Strict IDNA2008 (0.5.0): `:check-idna2008-p` (off) refuses each code point that RFC 5892 does not allow after the mapping (`:idna2008`), with the CONTEXTJ and CONTEXTO rules. `idna2008-category` gives `:pvalid :contextj :contexto :disallowed :unassigned`.
- ZWNJ (0.5.0): RFC 5892 A.1 in full, after a virama or between letters that join.
- Conformance: IdnaTestV2 18.0.0, Idna2008.txt 18.0.0 (every code point) and ICU4J 79.1 (every row) in its tests. A trailing root label passes as in ICU, where IdnaTestV2 reports A4_2.
