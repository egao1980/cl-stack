# Cookbook: date / time / TZ / calendars

**Audience:** you know Python `datetime` + `zoneinfo` or Java `java.time`. The stack covers the same ground under its own names.

| Piece | Package | OCI |
|-------|---------|-----|
| Protocol (`stack-datetime`) | [`datetime-protocol`](https://github.com/egao1980/datetime-protocol) | **0.11.0** |
| Easter / Hebrew / Islamic / Chinese | `datetime-protocol/calendars` | (same) |
| IANA tzdb (`stack-tzdata`) | [`cl-stack-tzdata`](https://github.com/egao1980/cl-stack-tzdata) | **2026.6.0.1** |
| Holidays / sessions (`stack-calendars`) | [`cl-stack-calendars`](https://github.com/egao1980/cl-stack-calendars) | **0.78.1** |

The brief is [datetime.md](../capabilities/datetime.md) (#105). For localized printing see [unicode.md](unicode.md) (`l10n-protocol`).

```lisp
(cl-repo:load-system "datetime-protocol" :version "0.11.0")
(cl-repo:load-system "cl-stack-tzdata" :version "2026.6.0.1")   ; named IANA zones
```

---

## 1. Dates and arithmetic

`date-add` is `(date-add date field n &key overflow)`. `field` is `:days` / `:weeks` / `:months` / `:years`. `:overflow` is `:error` (default) / `:clamp` / `:carry`.

```lisp
(use-package :stack-datetime)

(+ (make-date 2024 1 31) (months 1))   ; DATETIME-ARITHMETIC-ERROR (plus → date-add, :overflow :error)
(date-add (make-date 2024 1 31) :months 1 :overflow :clamp)  ; => #<DATE 2024-02-29>
(- (make-date 2024 1 11) (make-date 2024 1 1))               ; => 10 (days)
(with-fields (make-date 2024 2 29) :year 2023 :overflow :clamp)  ; => #<DATE 2023-02-28>
```

Use `date+` / `date-` if you don't want the shadowed package. `+` on a date and an integer adds days. A date plus a `period` walks years, months and days via `date-add`.

---

## 2. RFC 3339 / HTTP-date

`parse-rfc3339` returns a `zoned-moment`. `parse-http-date` / `print-http-date` work with an `instant` (IMF-fixdate only).

```lisp
(print-rfc3339 (parse-rfc3339 "2024-10-27T08:00:00-04:00"))
(print-http-date (parse-http-date "Sun, 06 Nov 1994 08:49:37 GMT"))
(now)                      ; instant from *clock* (system-clock)
(today)                    ; date in +UTC+ (pass a zone as the first arg)
(today (resolve-zone-id "America/New_York"))
```

---

## 3. IANA zones (needs tzdata)

`+utc+` and `make-fixed-offset-zone` work without the data package. Named zones work once `cl-stack-tzdata` is loaded (`tzdata-available-p`): put it in the `:depends-on` of your system.

`moment-in-zone` defaults are **`:on-gap :earlier`** and **`:on-overlap :earlier`** (the offset before the change). `:strict` signals `nonexistent-local-time` / `ambiguous-local-time`.

```lisp
(asdf:load-system "cl-stack-tzdata")
(moment-in-zone (parse-moment "2024-03-10T02:30:00")
                (resolve-zone-id "America/New_York"))
;; default :on-gap :earlier: resolves the spring-forward hole, does not signal

(moment-in-zone (parse-moment "2024-03-10T02:30:00")
                (resolve-zone-id "America/New_York")
                :on-gap :strict)
;; => NONEXISTENT-LOCAL-TIME

(tzdata:find-zone "Europe/Kiev")   ; → canonical Europe/Kyiv
```

`parse-moment` is zone-naive (`YYYY-MM-DDTHH:MM:SS`). To go from an instant to a wall clock, use `instant-in-zone`, which is always defined.

Nothing reads `/usr/share/zoneinfo`. Windows is a first-class consumer.

---

## 4. Computus / festivals

```lisp
(asdf:load-system "datetime-protocol/calendars")
(easter-western 2024)    ; => #<DATE 2024-03-31>
(easter-orthodox 2024)   ; => #<DATE 2024-05-05>
(rosh-hashanah 5785)     ; => #<DATE 2024-10-03>
(passover 5785)
```

---

## 5. Recurrence / solar events

The Lisp interface is `schedule`. It does not use the dateutil names. RFC 5545 RECUR is the interchange format (`parse-rrule` / `print-rrule`). Query windows are half-open: `[from, to)`. A rule takes COUNT or UNTIL, never both. `FREQ=YEARLY;BYDAY=2FR` is the 2nd Friday of the **year**.

```lisp
(weekly :on '(:monday :wednesday) :every 2 :from (make-date 2024 1 1))
(yearly :on '(:month 11 :weekday :thursday :nth 4))   ; Thanksgiving
(parse-rrule "FREQ=WEEKLY;BYDAY=MO,WE;INTERVAL=2" :from (make-date 2024 1 1))
(weekly :on :tuesday :every 2 :locale "en-US")          ; weeks start on the locale's first day
(parse-time-range "last week" :week-start :sunday)      ; an explicit day wins

(next-occurrence (event-schedule +tokyo+ :sunset) (today))
(event-schedule +tokyo+ :dawn :depression 12d0)
(event-schedule +jerusalem+ :jewish-sunset)
(event-schedule +mecca+ :islamic-fajr)
(event-schedule :computus :easter-western)
(offset-schedule (event-schedule :computus :easter-western) -2)  ; Good Friday
(next-occurrence (event-schedule (us-federal-holidays-calendar) :holiday)
                 (make-date 2024 5 1) :inclusive t)
```

Solar events yield `moment`s in the location's standard zone. Polar night is skipped. `:holiday` / `:business-day` / `:weekend` are on `cl-stack-calendars`.

---

## 6. Holiday + trading calendars

```lisp
(asdf:load-system "cl-stack-calendars")
(use-package :stack-calendars)

(holiday-p (country-calendar "DE") (make-date 2024 10 3))
(let ((cal (us-federal-holidays-calendar)))
  (business-day-p cal (make-date 2024 7 4))
  (add-business-days cal (make-date 2024 7 3) 1))

(exchange-session-bounds "XNYS" (make-date 2024 6 3))
(exchange-open-p "XHKG" some-instant)   ; lunch excluded
```

`set-data-root` points the sexp corpus at a directory, a zip, or a `zip://` URI.

A demo that also uses ICU l10n: [`cl-stack-calendar-l10n`](https://github.com/egao1980/cl-stack-calendar-l10n).

---

## What not to do

- Don't teach `local-time` as the stack API.
- Don't copy `java.time` names (`LocalDateTime`, `plusDays`).
- Don't write `(date-add d :months 1)` as keyword-only. `field` and `n` are positional.
- Don't claim DST gaps signal by default. Pass `:on-gap :strict` for that.
- Don't depend on OS tzdata for CI / Windows.
- Don't put holiday observance hacks in `datetime-protocol`. They belong in `cl-stack-calendars`.
- Don't clone dateutil names (`between`, `byweekday`, `rrulestr`). Use `schedule` / `event-schedule` / `parse-rrule`.
