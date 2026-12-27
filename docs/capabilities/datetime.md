# datetime / TZ / calendars (P2)

**Issues:** [#105](https://github.com/egao1980/cl-stack/issues/105)  
**Current (2026-12-27):** OCI **0.11.0**.  
**Status:** wave-1 **shipped**. It is a first-party CLOS protocol, an IANA data package, and holiday and trading calendars. It is **not** a `local-time` pin. Cookbook: [datetime.md](../cookbooks/datetime.md)

```text
cl-stack-calendars          ← holidays / business days / exchange sessions
        │
datetime-protocol           ← instant / duration / period / date / zone
datetime-protocol/calendars ← Easter, Hebrew, Islamic, Chinese, ritual times
        │
cl-stack-tzdata             ← IANA tzdb (TZif) — soft dep, listed by the application
```

Apps that only need “now + RFC 3339 + UTC” load `datetime-protocol`. Named zones need `cl-stack-tzdata`. Holiday and trading calendars are a **separate** facade.

Conventions: [API.md](../API.md). Gap: [STDLIB-GAP.md](../STDLIB-GAP.md). Localized date formats: [l10n.md](l10n.md). Sample app: [`cl-stack-calendar-l10n`](https://github.com/egao1980/cl-stack-calendar-l10n).

---

## Prior art

| Source | Took | Left |
|--------|------|------|
| `local-time` / tzdata | The IANA zone idea | Pinning it as the public API |
| `java.time` | The instant / duration / period split | `LocalDateTime`, `plusDays`, `atZone` |
| Python `datetime` / zoneinfo | RFC 3339, IANA ids | Naive-as-default, `tzinfo` soup |
| CPython / dateutil / pyluach / IANA | Gold vectors | Copying test source |

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | First-party CLOS protocol. No `local-time` in the public DX. |
| **Vocab** | `instant` / `duration` / `period` / `date` / `time-of-day` / `moment` / `zoned-moment`. Not Java names. |
| **Date** | Rata Die (`date-rd`). RD 1 is proleptic Gregorian 0001-01-01. |
| **Arithmetic** | Shadowed `+ - < …`. `date-add` is `(date-add date field n &key overflow)`. `field` is one of `:days :weeks :months :years`. `:overflow` is one of `:error` (default) `:clamp` `:carry`. `with-fields` is the wither. |
| **Zones** | `+utc+` and fixed offsets are always available. Named IANA zones come from `cl-stack-tzdata`: a system that needs them lists it in `:depends-on`; since 0.11.0 it is never loaded at run time. `moment-in-zone` defaults to `:on-gap :earlier` / `:on-overlap :earlier`: the offset before the change, as java.time and Python zoneinfo do. `:strict` signals. `(local-date-exists-p date zone)` (0.10.0) is false for a date the zone left out by crossing the date line: Samoa, 30 December 2011. |
| **tzdata ship** | Lisp-loadable TZif plus aliases, with **no** OS zoneinfo package. The OCI version tracks tzdb (`2026c` becomes `2026.3.0`). |
| **Calendars (computus)** | `datetime-protocol/calendars` covers Easter, Hebrew, Islamic and Chinese. That is enough to drive holiday rules. |
| **Recurrence** | `schedule` / `event-schedule` live in `datetime-protocol` and work at date level. RFC 5545 RECUR is the interchange format, checked against python-dateutil. A schedule ends at its COUNT / UNTIL or after 400 years without an occurrence. Sunrise and sunset need an `astro-location`. Holiday and business-day methods live on `cl-stack-calendars`. |
| **Week start** | `:week-start`, else the locale parameter `:first-day-of-week` ([locale](locale.md)), else Monday. `weekly` reads a locale only when given one: a stored rule must not change with the machine. |
| **Holiday / trading** | [`cl-stack-calendars`](https://github.com/egao1980/cl-stack-calendars): rule, data and composite calendars, `:authority` citations, exchange MIC hours. Since 0.54.0 observance runs as Datalog rule modules ([logic](logic.md)), since 0.55.0 for date-list and exchange calendars too; `explain-holiday` returns the proof and the statutes; `*calendar-engine* :legacy` was the one-release fallback, removed in 0.56.0. |
| **Windows** | Required. The tzdata and calendars data ship in-tree or as a zip. Nothing reads `/usr/share/zoneinfo`. |

---

## Repos

| Layer | Repo | OCI |
|-------|------|-----|
| Protocol (`stack-datetime`) | [`datetime-protocol`](https://github.com/egao1980/datetime-protocol) | **0.11.0** |
| Computus subsystem | `datetime-protocol/calendars` | (same) |
| IANA data (`stack-tzdata`) | [`cl-stack-tzdata`](https://github.com/egao1980/cl-stack-tzdata) | **2026.6.0.1** |
| Holidays / sessions (`stack-calendars`) | [`cl-stack-calendars`](https://github.com/egao1980/cl-stack-calendars) | **0.78.1** |
| l10n demo | [`cl-stack-calendar-l10n`](https://github.com/egao1980/cl-stack-calendar-l10n) | **0.1.3** |

---

## Protocol surface (sketch)

```lisp
(defgeneric date-add (date field n &key overflow))
(defgeneric date-diff (date1 date2 field))
(defgeneric with-field (date field value &key overflow))
(defgeneric with-fields (object &key &allow-other-keys))
(defun moment-in-zone (moment zone &key (on-gap :earlier) (on-overlap :earlier)))
(defun local-date-exists-p (date zone))
(defun instant-in-zone (instant zone))
(defun resolve-zone-id (id &optional repository))
(defgeneric clock-now (clock))
(defun now (&optional (clock *clock*)))
(defun today (&optional (zone +utc+) (clock *clock*)))
```

Parsing and printing:

- `parse-rfc3339` returns a `zoned-moment` and the RFC 9557 suffix tags, `((key value critical-p) …)`. `:strict t` is the RFC 3339 grammar only (T separator, `+HH:MM`). A `[Zone/Name]` suffix gives a named zone; an unknown one signals `zone-suffix-not-found` with restart `use-offset-zone`. A critical zone must agree with a numeric offset.
- `parse-rfc3339-time` reads a full-time: `(values time-of-day offset-seconds)`. `:leap-seconds nil` refuses `:60`.
- `parse-iso-duration` returns `(values period duration)`: Y M W D into the period, H M S into the exact duration. `:strict t` is RFC 3339 Appendix A (JSON Schema `duration`).
- `parse-moment` is zone-naive.
- `parse-http-date` / `print-http-date` work with an `instant` (IMF-fixdate).

Conditions: `datetime-error` is the parent of `datetime-parse-error` (and `zone-suffix-not-found`, also a `zone-not-found`), `datetime-arithmetic-error`, `zone-not-found`, `nonexistent-local-time` (signalled with `:on-gap :strict`) and `ambiguous-local-time` (signalled with `:on-overlap :strict`).

---

## Non-goals

- Pinning `local-time` as the facade
- Java `java.time` method names
- OS tzdata as the only source
- Holiday rules without a cited `:authority`
- Putting ICU `@calendar=` formatters in this package (that's `l10n-protocol`)
