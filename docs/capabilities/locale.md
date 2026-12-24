# locale-protocol

**Status:** **0.1.0** shipped (OCI) · pure Lisp, `uiop` only  
**Repo:** [`egao1980/locale-protocol`](https://github.com/egao1980/locale-protocol) (`stack-locale`) · full API: [docs/BRIEF.md](https://github.com/egao1980/locale-protocol/blob/main/docs/BRIEF.md)  
**Issue:** [#1083](https://github.com/egao1980/cl-stack/issues/1083)  
**Peers:** [i18n.md](i18n.md) · [l10n.md](l10n.md) · [datetime.md](datetime.md)

Locale identity shared by i18n (messages), l10n (formatting) and datetime (calendar, week start). No locale data: per-locale defaults come from l10n and its ICU backends through `locale-default` methods.

---

## Prior art

| Ecosystem | Analogue |
|-----------|----------|
| **Java** | `java.util.Locale`, `Locale.Builder`, `Locale.lookupTag` / `filterTags` (the reference for canonical form, JDK 27 fixtures) |
| **Python** | Babel `Locale`, `locale.getlocale` |
| **ICU** | `icu::Locale` |

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| Identity | Immutable `locale` class; designators are a locale or a BCP 47 string. `locale=` on the canonical tag plus overrides. |
| Canonical form | Java `Locale.Builder` + `toLanguageTag`, except: variants lowercase, repeated variants / singletons malformed, `""` malformed. |
| Parents | Truncation: extensions → variants → region → script → root. No CLDR `parentLocales`. |
| Current locale | `*locale*`, global NIL = the OS locale, read on every `current-locale` call. `with-locale` only, no setter. |
| OS discovery | `LC_ALL` > `LC_<cat>` > `LANG` > `platform-locale-name` GF > root. macOS / Windows user settings: locale-protocol#1. |
| Negotiation | RFC 4647 Lookup, then basic filtering (Java `lookupTag` / `filterTags`). |
| Parameters | The locale supplies defaults to explicit l10n arguments: override > `-u-` keyword > `locale-default` up the parents > registered default > `missing-locale-parameter`. Names and data belong to l10n (l10n-protocol#8). |
| Encoding, line ending | Will be locale parameters (locale-protocol#2). |

---

## DX

```lisp
(stack-locale:locale-tag "zh-hant-tw")                          ; => "zh-Hant-TW"
(stack-locale:locale-parents "de-AT")                           ; => (de-AT de und)
(stack-locale:negotiate-locale "de-AT,de;q=0.9,en;q=0.8" '("en" "de")) ; => #<LOCALE de>
(stack-locale:parse-posix-locale "de_DE.UTF-8@euro")            ; => #<LOCALE de-DE-u-cu-eur>

(stack-locale:define-locale-parameter :calendar :unicode-key "ca"
  :parse (lambda (s) (intern (string-upcase s) :keyword)) :default :gregory)
(stack-locale:locale-parameter :calendar "th-TH-u-ca-buddhist") ; => :BUDDHIST, :EXTENSION
(stack-locale:with-locale-parameters (:calendar :iso8601)
  (stack-locale:locale-parameter :calendar))                    ; => :ISO8601, :OVERRIDE
```

Conditions: `malformed-locale-tag` (string, position), `unknown-locale-parameter`, `missing-locale-parameter`; all offer `use-value`.

---

## Adoption

- i18n-protocol drops its own locale: i18n-protocol#9, i18n-backend-icu#7, i18n-backend-icu4j#8.
- l10n names and data: l10n-protocol#8. datetime accepts a locale: datetime-protocol#37.
