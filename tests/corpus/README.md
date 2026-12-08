# Test corpus layout

This directory holds test fixtures for the stack libraries (HTTP, WS, …). The hub owns them, and their licenses are clean.
Sibling repos may vendor a copy, or point here through a git submodule or a CI checkout.

## Layout

```
tests/corpus/
  README.md                 ← this file
  PROVENANCE.md             ← required row for every non-original file
  <domain>/                 ← http | ws | …
    <slice>/                ← short kebab name (e.g. redirect-policy)
      *                     ← vectors (JSON, Lisp sexps, binary, …)
```

Rules:

1. Prefer regenerating a fixture under MIT over copying upstream test sources.
2. Every path that is not original MIT code or data needs a row in **PROVENANCE.md**
   (source URL, commit/tag, SPDX). See [docs/LICENSE-POLICY.md](../../docs/LICENSE-POLICY.md).
3. Only allowlisted licenses: MIT, BSD-2/3, Apache-2.0, Unlicense, 0BSD, CC0.
   **No GPL / AGPL / LGPL** corpus material.
4. Keep slices small and purposeful: one behavioral area per directory.
5. Name files so a reader test can discover them without a registry
   (`vectors.lisp`, `manifest.json`, stable extensions).
6. CI runs `python3 scripts/check-corpus-license.py`, which checks provenance and license markers.
   The process for false positives is in [docs/LICENSE-POLICY.md](../../docs/LICENSE-POLICY.md).

## Adding a slice

1. Create `tests/corpus/<domain>/<slice>/`.
2. Put the vectors there. Add a one-line note in that directory if their purpose is not obvious.
3. Update `PROVENANCE.md` (use `original MIT` for synthetic data).
4. Extend `cl-stack/corpus-smoke` (or the owning lib’s Rove suite) to read them.
5. In the PR, link `Refs egao1980/cl-stack#32` (or the parent epic) as appropriate.
