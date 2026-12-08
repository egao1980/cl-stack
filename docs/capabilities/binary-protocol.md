# binary-protocol (P1)

**Status:** shipped. [`egao1980/binary-protocol`](https://github.com/egao1980/binary-protocol) is published as OCI **0.1.1** (`stack-binary`). It is pure Lisp and has no dependencies.

This library packs Lisp values into octets and unpacks them again, the way Python's [`struct`](https://docs.python.org/3/library/struct.html) module does. The functions are `calcsize`, `pack`, `unpack`, `pack-into` and `unpack-from`.

The byte-order characters are `<` `>` `!` `=` `@`. Sizes are always the **standard** ones, with no C alignment. The format codes are `x c b B ? h H i I l L q Q f d s`. The codes `e` `n` `N` `P` `p` are not supported.

IEEE special values work as in Python (0.1.1). On SBCL, `unpack` of `f` / `d` gives infinity and NaN, where a float trap would otherwise fire (on other Lisps, `binary-unpack-error`). `pack` of a NaN writes Python's quiet NaN (`7ff8000000000000` / `7fc00000`).

RFC 4648 / QP stay in [`encoding-protocol`](encoding-protocol.md).
