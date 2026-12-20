# mail-protocol (P1)

**Current (2026-12-13):** `mail-protocol` / `mail-backend-smtp` **0.5.0**.  
**Status:** **shipped**. [`egao1980/mail-protocol`](https://github.com/egao1980/mail-protocol) is on OCI at **0.3.0** (`stack-mail`), with `mail-backend-memory` / `mail-backend-smtp` **0.3.0** ([mail-protocol#6](https://github.com/egao1980/mail-protocol/pull/6), [#10](https://github.com/egao1980/mail-protocol/pull/10)), on [`mime-protocol`](mime-protocol.md) 0.3.3.

This protocol composes, parses and sends email. The wire format is [`mime-protocol`](mime-protocol.md). It is not a mail user agent (MUA). The protocol does have an IMAP client (`imap-connect` / `imap-login` / `imap-select` / `imap-search` / `imap-fetch` / `imap-idle`, 0.2.0).

## Shipped (0.3.0)

| Python | cl-stack |
|---|---|
| `EmailMessage()` + `msg["From"]` … | `make-message :from :to :cc :bcc :subject :body`. It writes `Date` and `Message-ID`, uses canonical header names, and keeps Bcc in the envelope only. |
| `email.utils.formatdate()` / `make_msgid()` | `format-message-date` / `make-message-id` (fork- and thread-safe) |
| `email.utils.getaddresses()` | `address-list` / `parse-address` / `address-mailboxes` (quoted names, comments, groups) |
| `msg.add_alternative(html, subtype="html")` | `add-alternative msg html` |
| `msg.add_attachment(data, filename=…)` | `add-attachment msg data :filename … [:content-type …]` |
| `msg.get_body()` / `iter_attachments()` | `message-body [:subtype]` / `message-attachments` |
| `smtplib.SMTP(host, 587).starttls(); login()` | `make-smtp-backend :host :port 587 :starttls t :username :password` |
| `smtplib.SMTP_SSL(host)` | `make-smtp-backend :host :tls t` (port 465) |
| `smtplib.SMTP.send_message(msg)` | `send msg`. The envelope is the addr-specs from `envelope-sender` / `envelope-recipients`. |

Headers and bodies go out as Python's `EmailMessage` writes them:

- Non-ASCII Subject words, display names, group names and comments go out as RFC 2047 encoded-words and are read back decoded.
- Lines are folded at 78.
- Text goes out in its charset, and as quoted-printable when a line is over 998.
- A long non-ASCII filename goes out as RFC 2231 continuations (mime-protocol 0.3.3).

## Strict addr-spec check (0.5.0)

`parse-address` reads an address as smtplib does. To validate one (a form field, JSON Schema `email` / `idn-email`), use the strict check ([mail-protocol#25](https://github.com/egao1980/mail-protocol/issues/25)):

```lisp
(mail-protocol:valid-addr-spec-p "a@[]")                      ; => NIL
(mail-protocol:valid-addr-spec-p "δοκιμή@example.com" :idn nil) ; => NIL (ASCII only)
(mail-protocol:parse-addr-spec "joe@[IPv6:2001:db8::1]")      ; => "joe", "[IPv6:2001:db8::1]"
```

- RFC 5321 Mailbox: dot-atom or quoted local part (at most 64 octets), `@`, then a domain or an address literal; at most 254 octets. RFC 6531 non-ASCII with `:idn t` (the default).
- Domain labels go through cl-stack-idna UTS #46 ToASCII; `[IPv4]` / `[IPv6:…]` through ip-protocol.
- Failure: `mail-address-error`; `mail-address-error-cause` is the `idna-error` or `ip-parse-error` under it. Restart `use-value` checks another address.
- Python `email-validator` 2.3.0 agrees on 108 of 119 test rows; the differences are listed in the tests (quoted empty local part, C1 / noncharacters, octets versus characters, UTS #46 versus IDNA2008).

CR, LF or NUL in an address is a `mail-address-error`. In another header it is mime-protocol's `mime-header-error`. No SMTP command is written with CR or LF ([mail-protocol#8](https://github.com/egao1980/mail-protocol/issues/8)).

The SMTP backend speaks:

- EHLO.
- STARTTLS, followed by EHLO again. A server without STARTTLS is an error, never a plain send.
- AUTH PLAIN / LOGIN.
- MAIL / RCPT / DATA / QUIT over ISO-8859-1 streams, so the message's octets go out once.
- `BODY=8BITMIME` / `SMTPUTF8` when needed.
- The null reverse-path `MAIL FROM:<>`.

Once the server took the message, a lost QUIT reply is not a failed send. TLS is cl+ssl through [`cl-stack-ssl`](https://github.com/egao1980/cl-stack-ssl).

Conditions: `mail-send-error` (`code`, `cause`; a refused connect signals it too), `mail-auth-error` and `mail-address-error`. For IMAP: `imap-error` and `imap-auth-error`.

## Open

- [mail-protocol#9](https://github.com/egao1980/mail-protocol/issues/9): CR LF in an IMAP argument (login, select, search) ends the command
