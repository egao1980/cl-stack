# image-protocol (P2) — image decoding and encoding

**Issues:** [#275](https://github.com/egao1980/cl-stack/issues/275) · terminal [#264](https://github.com/egao1980/cl-stack/issues/264)
**Current (2026-12-31):** `image-protocol` **0.5.0**, `image-backend-stb` **0.3.2**, `image-backend-lisp` **0.2.0**.  
**Status:** the brief is **locked**.

- Shipped first: [`image-protocol`](https://github.com/egao1980/image-protocol) 0.1.0 (`stack-image`: `decode-image` / `probe-image` / `encode-image` / `convert-image`, with header limits checked before any backend) and [`image-backend-stb`](https://github.com/egao1980/image-backend-stb) 0.2.1 (stb_image with Fedora's patch set, through `asdf-native`).
- Editing operations (the image-ops wave) came in `image-protocol` **0.2.0** ([image-protocol#2](https://github.com/egao1980/image-protocol/issues/2)). See [Editing operations](#editing-operations-020).
- Current: `image-protocol` **0.3.1** and `image-backend-stb` **0.3.0** (the stb_image_resize2 fast path). 0.3.0 added the `backend-resize` hook. In 0.3.1 the `:reducing-gap` box pre-reduce is faster than none for 4× and larger reductions ([image-protocol#9](https://github.com/egao1980/image-protocol/issues/9)).
- Demos: [harness/documents](https://github.com/egao1980/cl-stack-demos/tree/main/harness/documents) (Pillow cross-read) and [harness/image-ops](https://github.com/egao1980/cl-stack-demos/tree/main/harness/image-ops) (pure Lisp vs stb vs Pillow).
- There is no cookbook yet. See the repo READMEs. Research: [image-libraries.md](../research/image-libraries.md).

`image-protocol` decodes PNG, JPEG, GIF, BMP and friends into pixels and encodes pixels back. It is one CLOS API over several backends that are active at once. Each backend declares the formats it handles and with what priority. Inputs are untrusted by default: limits are checked before pixels are allocated, unusual formats must be enabled explicitly, and both backends are fuzzed.

First consumers:
- **Kitty graphics:** libghostty-vt asks its embedder for a PNG decoder (`GHOSTTY_SYS_OPT_DECODE_PNG`), and `terminal-backend-lisp` needs the same decoder for `f=100`.
- Agent tools that read screenshots and attachments.
- `doc-extract-*`.

---

## Prior art (intersection, not a clone)

The table lists what the design took from each library and what it left out. Details and sources are in the [research notes](../research/image-libraries.md).

| Source | Took | Left |
|--------|------|------|
| stb_image / stb_image_write | One C codec set (PNG, JPEG, GIF with composited frames, BMP, TGA, PSD, HDR, PNM), cross-built like our other natives | Its process-wide flags. Its unpatched upstream: GHSL-2023 CVE-2023-45661…-45675 are still open, so **we vendor it with patches** |
| Pillow | The `formats=` restriction. Orientation that is read and left unapplied. Save options validated per format | The global `LOAD_TRUNCATED_IMAGES`. Silently ignored options |
| libvips / sharp | Pixel / byte limits. A `failOn`-style truncation policy. An "untrusted" set of loaders | Lazy pipelines (wave 1 is eager) |
| Rust `image` | `Limits`. `DynamicImage` → `to_rgba8`. Streaming frames | Generic pixel traits |
| Go `image` | A registry of masked magic signatures. `DecodeConfig` (probe before allocating) | Premultiplied `image.RGBA` as the default |
| Java ImageIO | Provider **priority ordering** | `read` returning NULL on failure |
| Skia `SkCodec` | The `Result` split (incomplete vs corrupt input). `FrameInfo` (rect, disposal, blend) | Incremental decoding (wave 1) |
| CL: zpng, cl-jpeg, skippy | Imported unmodified (`cl-stack-systems`) | opticl (heavy), imago (LLGPL), pngload (cffi/mmap/static-vectors, `safety 0`, no APNG), png-read (unmaintained) |

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Shape** | CLOS protocol + several backends active at once | No one library does every format well |
| **Pixels** | `image`: `width` `height` `format` (`:gray :gray-alpha :rgb :rgba`) `depth` (`8` in wave 1; `16` / `:float` reserved) `pixels`. Pixels are a simple octet vector: interleaved, row-major, top-left first, no stride, **straight (non-premultiplied) alpha**. | The PNG / Pillow / Go `NRGBA` layout. It matches `terminal-protocol:terminal-image`, and the slot is ready for wider depths. |
| **Conversion in the protocol** | Backends return their native layout. The protocol does every conversion: 16→8 as `(round (* v 255) 65535)`, gray as BT.601 with integer rounding, palette expanded at decode, cl-jpeg's BGR→RGB. | Lossless formats decode **bit-identically** on both backends (stb's own `>>8` / approximate luma are not used) |
| **Metadata** | Read and expose, **don't apply**: `orientation` 1–8 (our own small EXIF reader: JPEG APP1, PNG `eXIf`), raw `icc-profile` octets, PNG `gamma`, `color-space` (`:srgb`). `apply-orientation`, plus `:orient t` on decode. No colour management. Encoders write no metadata in wave 1. | What Pillow / Rust / Skia / sharp do by default. stb parses no metadata |
| **Limits** | `image-limits`: `max-width` / `max-height` 16384, `max-pixels` 2²⁸, `max-frames` 1000, `max-bytes` 512 MiB (all frames), `max-input-bytes` 256 MiB. Set through `*image-limits*`, or per call with `:limits`. `(make-image-limits :unlimited t)` turns them off. Checked **after a header probe, before allocating**. | Decompression bombs. Rust / Skia / sharp / Pillow all have limits |
| **Enabled formats** | `*enabled-formats*` / `:formats`. The default decode set is `:png :jpeg :gif :bmp`. `:psd :hdr :pnm :tga` are opt-in. TGA (no magic) needs an explicit `:format`. | stb's GHSL bugs sit in its PSD / TGA / GIF / HDR loaders. ImageMagick's history |
| **Detection** | `sniff-format` uses a masked-signature table that backends can extend: PNG, JPEG, GIF, BMP, PSD, HDR, PNM, TIFF, QOI, ICO, WebP (`RIFF????WEBP`), AVIF / HEIC (`ftyp` brands), JXL. A `:format` that disagrees with the magic bytes signals the warning `image-format-mismatch`. | Content-Type headers and file names lie |
| **Dispatch** | `backend-formats` → `(format operation priority)` entries. `*backend-preference*` overrides priority. Ties go to registration order. Re-registering a backend replaces its entry. **No silent fallback after a decode error**: `try-next-backend` and `use-value` are restarts. | Deterministic, and independent of ASDF load order |
| **Animation** | Frames are **composited canvases** at logical-screen size, each with `delay-ms` (raw, unclamped), `frame-rect`, `disposal` and `blend`. The sequence has a `loop-count` (NIL if unknown). `decode-frames` returns a list, and `map-frames` streams. Both respect `max-frames` / `max-bytes`. | What stb, Rust and libvips give consumers |
| **Encoding** | `encode-image image format &key quality compression-level subsampling progressive backend-options`. The protocol sets the defaults (JPEG 90, 4:2:0; PNG level 6) and maps them per backend. A key the backend can't honour gives `image-unsupported-option` (a warning; an error under `*strict-options*`). | Backends agree on defaults. Nothing is silently ignored |
| **Truncation** | Per call: `image-truncated` with the restart `use-partial-image` when the backend has a partial result | sharp's `failOn`, not Pillow's global flag |
| **Timeouts** | None in-process, because C decoders can't be interrupted safely. Callers decoding hostile input under a deadline do it in a subprocess (`process-protocol` / `agent-runtime`). | stb has had infinite loops |

---

## Repo layout

| Repo / system | Role |
|---------------|------|
| [`image-protocol`](https://github.com/egao1980/image-protocol) (`stack-image`) | Types, generics, limits, sniffing, conversion, EXIF orientation, dispatch and conditions. Editing operations in pure Lisp (0.2.0) |
| [`image-backend-stb`](https://github.com/egao1980/image-backend-stb) | Native. **Vendored, pinned stb with the Fedora / Debian GHSL patches.** A small C ABI built with `STBI_NO_STDIO`, `STBI_ONLY_PNG/JPEG/GIF/BMP` (the rest opt-in at runtime through `*enabled-formats*`) and a lower `STBI_MAX_DIMENSIONS`. It never calls stb's process-wide setters at decode time. The write globals are set once at init. Probes with `stbi_info_from_memory`. GIF is decoded frame by frame through `stbi__gif_load_next` with a frame and byte budget (to be prototyped). The result is copied into Lisp and freed in `unwind-protect`. APNG gives the default image plus `image-unsupported-feature` for frames. CI runs the OSS-Fuzz `stbi_read_fuzzer` under ASan / UBSan. Zig overlays: linux amd64/arm64, darwin arm64, windows amd64. |
| [`image-backend-lisp`](https://github.com/egao1980/image-backend-lisp) | Pure CL: **our own PNG + APNG and BMP codecs** over `compression-protocol` (needs a bounded inflate), imported `zpng` (PNG encode), `cl-jpeg` (JPEG, pinned after its PR #44; BGR→RGB; quality → q-factor), and `skippy` (GIF plus our own compositor). GIF *encode* waits for a quantiser. On SBCL the imports load under `(sb-ext:restrict-compiler-policy 'safety 1)`, because cl-jpeg compiles its codec at `safety 0`. |
| `terminal-backend-ghostty/images` | Registers `stack-image` as libghostty-vt's PNG decoder. The pixel buffer is allocated with `ghostty_alloc` and the allocator libghostty-vt passes in. libghostty-vt then owns and frees it (`sys.h`). |
| `terminal-backend-lisp` | Kitty `f=100` through `stack-image` when `image-protocol` is loaded |

---

## Protocol surface

```lisp
(defstruct image width height format depth pixels
           orientation icc-profile gamma (color-space :srgb))
(defstruct (image-frame (:include image)) delay-ms frame-rect disposal blend)
(defstruct image-sequence frames loop-count)
(defstruct image-info format width height pixel-format depth animated-p frame-count
           orientation icc-p)
(defstruct image-limits max-width max-height max-pixels max-frames max-bytes max-input-bytes)

(defvar *image-limits*) (defvar *enabled-formats*) (defvar *backend-preference*)
(defvar *strict-options* nil)

(defclass image-backend () ())
(defgeneric backend-formats (backend))                    ; → ((:png :decode 50) (:png :encode 50) …)
(defgeneric backend-probe (backend format octets))        ; → image-info, no pixels
(defgeneric backend-decode (backend format octets &key limits frames scale))
(defgeneric backend-encode (backend image format &key quality compression-level
                                     subsampling progressive backend-options))
(defun register-image-backend (backend))

(defun sniff-format (octets))
(defun probe-image (source &key format formats))
(defun decode-image (source &key format formats limits orient backend))   ; → image (first frame)
(defun decode-frames (source &key format formats limits backend))         ; → image-sequence
(defun map-frames (function source &key format formats limits backend))
(defun encode-image (image format &rest options &key backend &allow-other-keys)) ; → octets
(defun convert-image (image format))
(defun apply-orientation (image))
(defun supported-formats (&key (operation :decode)))
```

`source` is an octet vector, a pathname, or a binary input stream (read up to `max-input-bytes`).

### Conditions

```text
image-error (error)
├── image-unknown-format            ; sniffing failed and no :format given
├── image-unsupported-format        ; no backend for format+operation — restarts use-value (backend), try-next-backend
├── image-unsupported-feature       ; e.g. APNG frames on stb, arithmetic JPEG
├── image-unsupported-option        ; (also signalled as a warning; see Encoding)
├── image-limit-exceeded            ; slots: limit, allowed, actual
├── image-decode-error              ; slots: format, backend, cause
│   ├── image-truncated             ; restart use-partial-image when available
│   └── image-corrupt
├── image-encode-error
└── image-native-unavailable
image-warning (warning)
├── image-format-mismatch
└── image-crc-mismatch              ; restart continue
```

In fuzzing, any condition other than an `image-error` escaping a backend is a bug.

---

## Editing operations (0.2.0)

[image-protocol#2](https://github.com/egao1980/image-protocol/issues/2), with the API of [#3](https://github.com/egao1980/image-protocol/issues/3). These are Pillow's most used calls, done in the protocol in pure Lisp, so they work with any backend. They are eager and functional: the input is never changed, and comes back as is when there is nothing to do. They take 8-bit images of every pixel format and keep the format and metadata.

```lisp
(resize-image image w h &key (filter :lanczos3) reducing-gap linear)  ; :nearest :box :bilinear :bicubic :lanczos3
(thumbnail image max-w max-h &key filter (reducing-gap 2))            ; Pillow's sizes; never enlarges
(fit-image image &key max-width max-height enlarge filter)            ; one or both bounds
(crop-image image x y w h)
(rotate-image image degrees)                                          ; multiples of 90, counter-clockwise
(flip-image image :horizontal)                                        ; or :vertical
(composite-image dst src &key x y (operator :over))                   ; Pillow's alpha_composite
```

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Resampling** | Pillow 11.3's own steps: separable convolution (support widened by the reduction factor, kernels clipped at the edges and normalised) in 22-bit fixed point, with each pass rounded to 8 bits. NEAREST uses Pillow's stepped coordinates | Samples equal Pillow's byte for byte (a generated parity fixture plus a random stress mode in the tests). People porting Pillow code get the same pixels |
| **Alpha** | Premultiplied in 8 bits during resize, as Pillow's RGBa / La. Composite is Pillow's 7-bit fixed-point Porter-Duff over | No colour bleed from transparent pixels. Resize and composite equal Pillow's |
| **Linear light** | Opt-in with `:linear t`, in floats | Pillow resamples in sRGB, and the default here is the same. Linear light has no Pillow equivalent, so there is no parity claim |
| **Pre-reduce** | `:reducing-gap`: Pillow's integer box reduce first. The default is 2 in `thumbnail` / `fit-image` and off in `resize-image` (as in Pillow). It is never used for images with alpha (Pillow drops it for them). A float gap counts as the decimal it prints as, so `1.7` (a single float) is Python's `1.7` | Faster large reductions. The same factor as Pillow for the gap a user writes |
| **Where** | Protocol, pure Lisp, typed fixnum loops (12 MP Lanczos3 reduction in about 0.25 s on SBCL) | No native dependency. A backend fast path (`stb_image_resize2`, #3) can come later behind the same functions |
| **Errors** | `image-invalid-argument` (operation, argument, value, reason). Depth 16 is `image-unsupported-feature`. The output size is checked against `*image-limits*` | Typed, like the rest of `image-error` |

---

## Icon files (0.5.0)

[image-protocol#19](https://github.com/egao1980/image-protocol/issues/19), codecs in `image-backend-lisp` 0.2.0 ([#3](https://github.com/egao1980/image-backend-lisp/issues/3)). A Windows `.ico` and a macOS `.icns` hold several sizes of one picture, so `encode-image` takes a list of images (or an `image-sequence`) for these two formats.

```lisp
(img:encode-image (img:icon-images logo :ico) :ico)                ; 16 24 32 48 64 256
(img:encode-image (img:icon-images logo :icns) :icns :retina t)    ; 16 32 64 128 256 512 1024
```

- `icon-images image format &key sizes filter backend` resizes one square image to the sizes of the format. It never enlarges.
- `encode-image` sorts by size, so the order given does not change the file. Two images of one size, or several images for another format, are errors.
- `:retina t` (`:icns` only) also stores an image as the 2x version of the size half as large.
- **ICO:** every entry is a PNG, which Windows reads at any size since Vista. Reading also takes the uncompressed entries of older files, 1 to 32 bits with the AND mask.
- **ICNS:** the chunk types `iconutil` writes: ARGB for 16 (`ic04`) and 32 (`ic05`), PNG for the rest. A PNG in `icp4` or `icp5` is read, not written: `iconutil` takes it for packed RGB and extracts noise. The packed types from before 10.5 signal `image-unsupported-feature`; the restart `continue` leaves that image out.
- Both formats are off for decoding until `:formats` or `*enabled-formats*` names them. `decode-frames` gives every size, `decode-image` the largest.
- Checked for every pixel in CI: Windows `LoadImage` and Pillow on ICO, macOS `sips` and Pillow on ICNS (Pillow does not read `ic04` and `ic05`), and files `iconutil` makes read here. `iconutil -c iconset` changes the colours of `ic04` and `ic05`, those of its own files too; it extracts ours as it extracts its own.
- Demo: [harness/image-icons](https://github.com/egao1980/cl-stack-demos/tree/main/harness/image-icons).

---

## Non-goals (wave 1)

- Editing (the image-ops wave) shipped in 0.2.0 with the defaults recorded here: Lanczos3, an integer box pre-reduce (`:reducing-gap`, on by default in `thumbnail` and `fit-image`), premultiplied alpha during resize and composite, optional linear light, eager functional operations, no global state, Porter-Duff `over`. See [Editing operations](#editing-operations-020). Still out: arbitrary-angle rotation, other Porter-Duff operators, drawing and text, and editing at depth 16 or float.
- Colour management, and writing metadata.
- WebP / AVIF / HEIC / TIFF / QOI decoding. They are sniffed, then reported as unsupported. Later native backends: libwebp, libavif, turbojpeg.
- In-process timeouts.

---

## Implementation tasks

- [x] Brief lock: this doc
- [ ] `compression-protocol`: bounded inflate (`:max-output`)
- [ ] `image-protocol` + Rove: mock backend, sniffing, limits, conversions, EXIF orientation, dispatch / restarts
- [ ] `image-backend-stb`: vendored and patched stb, C ABI, Zig overlays, Rove, ASan/UBSan fuzz job
- [ ] `cl-stack-systems` imports: `zpng`, `cl-jpeg`, `skippy`
- [x] `image-backend-lisp`: own PNG/APNG and BMP, cl-jpeg / skippy / zpng glue, safety-1 profile, Rove, mutational fuzz ([image-backend-lisp](https://github.com/egao1980/image-backend-lisp) 0.1.0; APNG OVER follows the spec, not Pillow's alpha-blending paste)
- [ ] Parity fixtures for both backends: PngSuite, GIF disposal / transparency, EXIF orientation 1–8, truncated files, bombs (50000² PNG header, zlib bomb). JPEG compared by PSNR, never by bytes.
- [ ] `terminal-backend-ghostty/images` + parity `kitty-png` fixtures; `terminal-backend-lisp` Kitty `f=100`
- [ ] Cookbook `cookbooks/image.md`
