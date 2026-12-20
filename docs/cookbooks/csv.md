# Cookbook: CSV (encode / decode / streams / dialects)

**Audience:** Python `csv` / `csv.DictReader` users who want one Lisp API.

**Package:** [`csv-protocol`](https://github.com/egao1980/csv-protocol) (`stack-csv`). It implements [serdes](serdes.md) `:csv` / `:tsv`.

Brief: [csv-protocol.md](../capabilities/csv-protocol.md).

```lisp
(cl-repo:load-system "csv-protocol" :version "0.3.0")
;; nick: stack-csv — registers serdes :csv and :tsv
```

---

## Value mapping

| Wire | Lisp |
|------|------|
| document | vector of rows |
| row, `:header t` | hash-table (`equal`), string keys |
| row, `:header nil` | vector of strings |
| field | string (`:quoting :nonnumeric` may yield numbers) |

`encode` takes a sequence of rows. For field values, it writes `nil` as an
empty field and other symbols using their exact `symbol-name`. For example,
`:|MiXeD|` becomes `MiXeD` and `t` becomes `T`. A double such as `1.5d0`
becomes `1.5`. Symbol keys in mapped rows still produce lowercase headers.

The reader skips blank lines by default. A quoted empty field (`""`) still
counts as a record. To keep blank lines, pass `:skip-blank-lines nil`.
For mapped rows, `csv-duplicate-header` and `csv-long-row` give you a chance
to correct the names or fields with `use-value`. Invoking `continue` accepts
the last column for a repeated name or drops extra fields.

---

## 1. Round-trip

```lisp
(stack-csv:decode "name,age
alice,30")
;; ⇒ #(#<hash-table "name"→"alice" "age"→"30">)

(stack-csv:encode '(#("a" "b") #("1" "2")) :header nil)
;; ⇒ "a,b\r\n1,2\r\n"
```

---

## 2. Dialects

Presets: `:rfc4180` (default), `:excel`, `:excel-tab` / `:tsv`, `:excel-eu` (`;`), `:unix`.

```lisp
(stack-csv:encode rows :dialect :excel-eu)
(stack-csv:encode rows :delimiter #\| :quoting :all)
(stack-csv:encode rows :dialect :excel :line-terminator (string #\Newline))
```

Keyword overrides given after `:dialect` win. An invalid combination signals `csv-error`: `:quoting :none` without an `escape-char`, or a delimiter equal to the quote-char.

The serdes façade does **not** take dialect keyword arguments. Bind the dialect variable or pick the format:

```lisp
(let ((csv-protocol:*csv-dialect* :tsv))
  (serdes-protocol:encode rows :format :csv))
(serdes-protocol:encode rows :format :tsv)
```

---

## 3. Streaming (one row)

Quoted fields may contain newlines, so do **not** use `read-line`.

```lisp
(let ((out (stack-csv:make-csv-output-stream s :header t :dialect :excel-eu)))
  (serdes-protocol:stream-encode-value out '(("name" . "alice"))))

(let ((in (stack-csv:make-csv-input-stream s :header t)))
  (loop for row = (serdes-protocol:stream-decode-value in)
        until (eq row :eof)
        do (print row)))
```

---

## 4. Event / pull

```lisp
(stack-serdes:with-event-parser (p source :format :csv)
  (loop
    (multiple-value-bind (event value) (serdes-protocol:parse-next-event p)
      (unless event (return))
      ;; :header :begin-row :field :end-row
      (print (list event value)))))
```

`parse-next-element` returns the next complete row. The macro closes the
parser even on an early exit. A stream you pass in remains yours to close.
Use `:max-string-length` to bound the number of characters in a field.
