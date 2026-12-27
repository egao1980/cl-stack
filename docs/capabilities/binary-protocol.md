# binary-protocol (P1)

**Status:** shipped. [`egao1980/binary-protocol`](https://github.com/egao1980/binary-protocol) is published as OCI **0.3.0** (`stack-binary`). It is pure Lisp; its one dependency is `float-features`.

This library packs Lisp values into octets and unpacks them again, the way Python's [`struct`](https://docs.python.org/3/library/struct.html) module does. The functions are `calcsize`, `pack`, `unpack`, `pack-into` and `unpack-from`.

The byte-order characters are `<` `>` `!` `=` `@`. Sizes are always the **standard** ones, with no C alignment. The format codes are `x c b B ? h H i I l L q Q f d s`. The codes `e` `n` `N` `P` `p` are not supported.

IEEE special values work as in Python (0.1.1). On SBCL, `unpack` of `f` / `d` gives infinity and NaN, where a float trap would otherwise fire (on other Lisps, `binary-unpack-error`). `pack` of a NaN writes Python's quiet NaN (`7ff8000000000000` / `7fc00000`).

Fields that `struct` has no code for are functions of their own (0.2.0), so the format language stays Python's:

- `(pack-integer value width &key (endian :big) signed)` and `(unpack-integer octets width &key (offset 0) (endian :big) signed)`: integers of any width in bytes, such as the 24-bit tempo of a MIDI file or a 24-bit PCM sample.
- `(encode-vlq integer)` and `(decode-vlq octets &key (offset 0) end (max-bytes 4))`: the variable-length quantity of Standard MIDI Files (big-endian base 128). `decode-vlq` returns the integer and the next offset, reads nothing at or after `end`, and refuses more than `max-bytes` bytes (`nil`: no limit). LEB128, the little-endian kind, is in `encoding-protocol`.

- `(float-bits value size)` and `(bits-float bits size)` (0.3.0): the IEEE 754 bits of a half, single or double as an integer and back, on every Lisp. NaN sign and payload are kept. For formats that carry floats, such as CBOR and Avro.

RFC 4648 / QP stay in [`encoding-protocol`](encoding-protocol.md).
