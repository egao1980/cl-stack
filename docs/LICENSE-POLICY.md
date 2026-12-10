# License policy

This page says which license cl-stack uses and which licenses its dependencies and test material may have.

**Project license: MIT.** It covers all original cl-stack code, docs and test ports.

## Inbound allowlist

The table lists what may come into the project, by kind of material.

| Kind | Allowed | Reject / isolate |
|------|---------|------------------|
| Runtime deps | MIT, BSD-2/3, Apache-2.0, Unlicense, 0BSD, CC0, zlib, public domain | GPL and AGPL in the default pin set |
| LGPL native `.so`/`.dylib` | Only as an overlay with a `NOTICE` file. The Lisp code stays MIT. | Static linking without a review |
| Test corpus from Py/Java/C++ | The same allowlist, plus a provenance entry | GPL, AGPL and LGPL suites, and anything with an unclear license |
| Dual-licensed | Take the MIT, BSD or Apache option only | — |

## Provenance

Any foreign test material that is vendored or ported needs an entry in [`tests/corpus/PROVENANCE.md`](../tests/corpus/PROVENANCE.md). The entry gives the source URL, the commit or tag, and the SPDX identifier.

The layout conventions are in [`tests/corpus/README.md`](../tests/corpus/README.md).
The smoke suite is `asdf:test-system "cl-stack/corpus-smoke"`.

Where you can, regenerate the material or re-express it under MIT. Copying copyrighted test sources is the last choice.

## Corpus license CI

[`scripts/check-corpus-license.py`](../scripts/check-corpus-license.py) runs in [`.github/workflows/corpus-license.yml`](../.github/workflows/corpus-license.yml). It checks four things:

1. Every fixture under `tests/corpus/<domain>/<slice>/` has a row in `PROVENANCE.md`.
2. The SPDX identifier in the provenance row is on the allowlist above.
3. Fixture contents must not carry strong GPL, AGPL or LGPL markers
   (`SPDX-License-Identifier: …GPL…`, `GNU … General Public License`, `GPL-N`, `License: GPL`).
4. `--self-test` injects deliberately bad fixtures and asserts that the scanner fails them.

```bash
python3 scripts/check-corpus-license.py
python3 scripts/check-corpus-license.py --self-test
```

### False positives

- Policy docs that say “No GPL” are not scanned. Only fixtures under `<domain>/<slice>/` are.
- The bare word `GPL` in a reject-policy vector is not enough to fail the check. Only the strong markers above fail it.
- A fixture rarely has to embed a strong marker. If one must, add its relative path to
  [`tests/corpus/LICENSE-SCAN-EXCEPTIONS`](../tests/corpus/LICENSE-SCAN-EXCEPTIONS) with a one-line comment giving the reason,
  keep the PROVENANCE row, and note the exception in the PR.

## Forks

Third-party forks keep their upstream license. Original facades remain MIT.
