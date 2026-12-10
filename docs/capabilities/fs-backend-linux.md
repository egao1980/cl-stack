# fs-backend-linux — the inotify change journal (R4b-1)

**Repo:** [`egao1980/fs-backend-linux`](https://github.com/egao1980/fs-backend-linux) (nick `stack-fs-linux`). **Plan:** the harness plan (not public), R4 detail, rung R4b. The protocol brief is [pathlib.md, R4b-0](pathlib.md#r4b-0--locked).
**Status:** **published**: [`egao1980/fs-backend-linux`](https://github.com/egao1980/fs-backend-linux) OCI **0.2.0**. It holds the R4b-1 inotify change journal and the R4c-2 clones (`:ficlone`). The slice details are below.

This is the first OS mechanism for cl-stack-pathlib's change journals. Loading `fs-backend-linux` registers `:inotify` with `register-watch-mechanism`. From then on, on Linux and for a directory on a `local-filesystem`, `fs-watch … :mechanism :auto` (and so `fs-open-area … :journal :auto`) gets an inotify journal where it would otherwise get `:poll`, and `fs-area-changes` re-examines only the paths it drains. The result never changes (the R4b law). Only the cost does.

---

## R4b-1 — locked

### Decisions

| Decision | Choice |
|----------|--------|
| **Package** | `fs-backend-linux`, nickname `stack-fs-linux`, local nickname `pathlib` for `cl-stack-pathlib`. |
| **Dependencies** | `cl-stack-pathlib` ≥ 0.9.0, `cffi` (0.24.1 from GHCR) and `uiop`. Tests use `rove` and `cl-stack-pathlib/journal-suite`. No new third-party code. |
| **FFI** | **CFFI**, the stack's FFI (cl-stack-ssl, pty-backend-native, event-backend-libuv). `sb-alien` is not used, so the backend is not SBCL-only. The calls are all in libc: `inotify_init1`, `inotify_add_watch`, `inotify_rm_watch`, `read`, `close`, `__errno_location` (glibc and musl). Every Lisp image already has libc open, so there is **no foreign library to load or ship** and no overlay. The CFFI rule in AGENTS.md (natives at ASDF load) is met trivially. The constants (`IN_*`, the 16-byte `inotify_event` header, errno values) are the generic Linux ABI, the same on x86-64, arm64 and riscv, so there is no grovel step. `IN_NONBLOCK` / `IN_CLOEXEC` are `O_NONBLOCK` / `O_CLOEXEC`, which differ on alpha, sparc, mips and parisc. Those are not supported. |
| **Every OS loads it** | Off Linux, the bindings are Lisp functions that signal `inotify-error`. So the system loads everywhere (no undefined-alien warnings) and registers `:inotify` everywhere. The probe makes it unavailable off Linux, so `:auto` never picks it there. |
| **Registration** | At load time: `(register-watch-mechanism :inotify '%make-inotify-journal :rank +inotify-rank+ :available-p 'inotify-available-p)`, with `+inotify-rank+` = 20. That is above the default rank 0, and `:poll` is always last. |
| **Availability** | `inotify-available-p fs directory` is true when the OS is Linux, the FS is a `local-filesystem`, and `inotify_init1` succeeds **now**: the probe opens an instance and closes it. Once `fs.inotify.max_user_instances` (default 128) is used up, `:auto` falls back to `:poll` and areas still open. Network filesystems are not detected in 0.1.0 (see Out of scope). |
| **One instance per journal** | `inotify_init1 (IN_NONBLOCK \| IN_CLOEXEC)`, one fd per journal. So `journal-close` frees exactly what one journal holds, and a child process never inherits it. |
| **Watches** | One watch per directory: the root and every real (not a symlink), **non-ignored** directory below it. Directories are found by listing, with `lstat` semantics, so symlinks are never followed. A directory the ignore matcher drops is not watched: its whole subtree is ignored in git semantics, and the drain `:around` drops those paths anyway. The mask is at least `IN_CREATE IN_DELETE IN_MODIFY IN_ATTRIB IN_MOVED_FROM IN_MOVED_TO IN_DELETE_SELF IN_MOVE_SELF`, with `IN_ONLYDIR IN_DONT_FOLLOW IN_EXCL_UNLINK`. Adding a watch on a directory that is already watched (same inode, so `inotify_add_watch` returns the same wd) updates the path of that wd. |
| **No thread** | Events wait in the **kernel** queue between drains. `journal-drain` reads them all with non-blocking `read` until `EAGAIN`. There is no reader thread, no locks and no finalizers. A journal is used by one thread at a time (the area's owner), like an area. |
| **Settle** | The kernel queues an inotify event inside the system call that made the change, before the call returns. So every write that returned before the drain is already in the queue. The drain never sleeps: `:settle` is accepted and not waited on, and `:settle 0` gives the same answers. |
| **Paths** | An event named N on the watch of directory D reports `D/N` (`N` at the root). Name-less events are about a watched directory itself (`IN_ATTRIB`, `IN_MOVE_SELF` of a subdirectory, …). They report nothing, because the parent's watch reports the entry by name. In particular the root's own events never report `""`, which would mean "rescan everything". Names are decoded as UTF-8. A name that does not decode makes the drain incomplete. |
| **The add-watch race** | A directory that appears (`IN_CREATE` with `IN_ISDIR`, or an unpaired `IN_MOVED_TO` with `IN_ISDIR`) is reported **by its own path**. That path covers its subtree, so anything written into it before its watch existed is covered. Then it is watched first and listed second, recursively, so that a subdirectory created during the listing is either listed or reported by the new watch. |
| **Moves** | **Within the root:** `IN_MOVED_FROM` and `IN_MOVED_TO` with the same cookie, both under the root. Both paths are reported, and the watches at and below the old path are renamed to the new one. The wds stay valid, because the kernel moved the directory. **Move out:** an `IN_MOVED_FROM` with no `IN_MOVED_TO` once the queue is empty is a move out of the root. Its path is reported, and every watch at or below it is removed with `inotify_rm_watch`. Otherwise the moved tree would report events outside the root under stale paths. **Move in:** an unpaired `IN_MOVED_TO` is handled as a create. A pair split across two `read` calls is still paired, and pending pairs are resolved only when the queue is empty. |
| **Lost track (recoverable)** | The causes: `IN_Q_OVERFLOW`; a watch that cannot be added (`ENOSPC`: `fs.inotify.max_user_watches`; `EACCES`; the soft cap `*inotify-max-watches*`); a name that is not UTF-8. That drain answers `(values nil nil)`, so the caller rescans. It throws away the events it read and **resyncs**: it walks the tree, adds a watch to every directory that lacks one, renames the wds whose directory moved, and removes the watches of directories that are gone. `ENOENT` / `ENOTDIR` on add (the directory vanished) is not a failure, since its parent reports its removal. Later drains answer NIL for as long as some directory still lacks a watch, and each one retries the resync. The first drain after a complete resync is complete again. |
| **Lost track (for good)** | The root was deleted, moved or unmounted (`IN_DELETE_SELF`, `IN_MOVE_SELF`, `IN_UNMOUNT` or `IN_IGNORED` on the root's watch). Every later drain answers `(values nil nil)` until `journal-close`, even if a directory of the same name comes back. The area's full rescan then reports what is actually there. |
| **Watch cap** | `*inotify-max-watches*` is the most watches one journal holds. It is NIL or a positive integer, read when the journal is made. One watch past it fails as if the kernel returned `ENOSPC`. This keeps a huge tree from eating the user's watch budget, and it is how the tests reach "the watch limit" deterministically. |
| **Test hook** | `(inject-inotify-event journal mask &key (wd :root) (cookie 0) name)` queues a synthetic event that the next drain handles before the kernel's events, through the same code path. It is exported, documented "for tests", and used to make `IN_Q_OVERFLOW` and `IN_IGNORED` on the root deterministic. A real overflow is tested too, when `fs.inotify.max_queued_events` ≤ 100000. |
| **Close** | `journal-close` (once, through the `:around` on `journal`) removes the watches, closes the fd and empties the tables. It never signals for a root or watches the kernel has already dropped. Afterwards `inotify-journal-fd` is NIL, `inotify-journal-watch-count` is 0 and `inotify-journal-watched-directories` is NIL. A constructor that fails after `inotify_init1` closes the fd before it signals. |
| **Errors** | `inotify-error` is a `pathlib:journal-error` with the readers `inotify-error-operation` and `inotify-error-errno`. It is signalled only where no answer can say "rescan": `inotify_init1` failing inside `fs-watch` (`EMFILE` between the probe and the open), or a binding called off Linux. Everything that happens after the journal exists is COMPLETE-P NIL, never a condition. |

### Surface

```lisp
;;; The mechanism (registered at load time)
+inotify-rank+                         ; 20
(inotify-available-p &optional fs directory) → generalized boolean   ; the registry probe
*inotify-max-watches*                  ; NIL | positive integer, read by FS-WATCH

;;; The journal (made by PATHLIB:FS-WATCH … :MECHANISM :INOTIFY or :AUTO)
inotify-journal                        ; a PATHLIB:JOURNAL, JOURNAL-MECHANISM = :INOTIFY
(inotify-journal-p x)
(inotify-journal-fd journal) → fd | NIL                  ; NIL once closed
(inotify-journal-watch-count journal) → integer          ; 0 once closed
(inotify-journal-watched-directories journal) → ("" "src" "src/deep" …) | NIL
    ; relative POSIX paths, sorted STRING<, "" = the root
(inject-inotify-event journal mask &key (wd :root) (cookie 0) name) → journal   ; for tests
;; PATHLIB:JOURNAL-DRAIN and PATHLIB:JOURNAL-CLOSE are specialized on INOTIFY-JOURNAL

;;; Conditions
inotify-error (pathlib:journal-error): inotify-error-operation inotify-error-errno

;;; inotify(7) bits
+in-access+ +in-modify+ +in-attrib+ +in-close-write+ +in-close-nowrite+ +in-open+
+in-moved-from+ +in-moved-to+ +in-create+ +in-delete+ +in-delete-self+ +in-move-self+
+in-unmount+ +in-q-overflow+ +in-ignored+ +in-onlydir+ +in-dont-follow+ +in-excl-unlink+
+in-mask-add+ +in-isdir+ +in-oneshot+
```

**Given in the contract (shape locked):** the package and exports, `src/ffi.lisp` (constants, `inotify-error`, the libc bindings and their off-Linux stand-ins), the `inotify-journal` class and its slots, `inotify-journal-p`, `inotify-journal-fd`, `+inotify-rank+`, `*inotify-max-watches*`, the registration, and the off-Linux / non-local branches of `inotify-available-p`.

**Stubbed:** the Linux branch of `inotify-available-p`, `%make-inotify-journal`, `journal-drain` and `journal-close` on `inotify-journal`, `inotify-journal-watch-count`, `inotify-journal-watched-directories` and `inject-inotify-event`.

### Semantics, by example

| Edit before the drain | Drain |
|-----------------------|-------|
| write `a.txt`, `src/deep/b.lisp`; delete `gone.txt`; `chmod run.sh` (all watched) | `(("a.txt" "gone.txt" "run.sh" "src/deep/b.lisp" "src/deep/new.lisp") t)`: exact paths |
| `chmod` of the root itself | `(nil t)` |
| `mkdir -p d/e/f/g`, files in `d` and `d/e` | complete, with every new path covered (by `"d"`). Afterwards `d`, `d/e`, `d/e/f`, `d/e/f/g` are watched and `d/e/f/g/3.txt` is reported exactly |
| `mv a b` (a directory, inside the root) | `"a"` and `"b"`. The watches are now under `b`, and `b/sub/y.txt` is reported as such |
| `mv root/out ../outside/out` | `"out"`. No watch is left at or below `out`, and edits under `outside/out` report nothing |
| `mv ../outside/tree root/tree` | `"tree"`. `tree` and its subdirectories are watched |
| `IN_Q_OVERFLOW` (real or injected) | `(nil nil)`. The next drain is complete. Directories made meanwhile are watched, and vanished ones are forgotten |
| a watch past `*inotify-max-watches*` | `(nil nil)` at that drain and at every drain while a directory lacks a watch. Complete again once all fit |
| root deleted / moved / `IN_IGNORED` on it | `(nil nil)` for good |

### Contract (tests)

The test system is `fs-backend-linux/tests` (Rove). Tests that need inotify are `deflinux`: on another OS each one is a single `skip` with the note "inotify is Linux only: skipped on this OS (CI runs it on ubuntu-latest)". CI is the canned `test-system.yml` (ubuntu in the ci-base container, macOS, Windows) plus `publish-checkout.yml`.

| File | Covers |
|------|--------|
| `registry-test.lisp` | Registered at load, ranked above `:poll`, `let` scoping. Unavailable on a memory filesystem (`unsupported-operation`). Off Linux: unavailable for a local directory, and `:auto` does not pick it. On Linux: available, `:auto` gives an `inotify-journal` with an fd, and the readers work. `open-area` with `:journal :auto` attaches it |
| `suite-test.lisp` | `(run-journal-suite :inotify)` with no failures and every applicable step run (the R4b law on the whole corpus, including the 2000-file burst and the child-process edits). The same with `:settle 0` and with `:auto` |
| `inotify-test.lisp` | Exact paths and the kernel's watch count (`/proc/self/fdinfo`). Root self-events report nothing. Child-process edits. **The add-watch race**: a directory created and filled at once, 40 `mkdir -p` + write in a child process, a new subdirectory of a watched directory. **Overflow**: injected (recovery on the next drain), resync adds and drops watches, a real overflow of `fs.inotify.max_queued_events`. **Watch limit**: at open and on new directories, retry, recovery. **The root**: deleted, moved, `IN_IGNORED`, sticky NIL. **Moves**: in, out (watches removed, kernel agrees), within, across directories. Ignored and symlinked directories are not watched |
| `lifecycle-test.lisp` | `journal-close` closes the fd (`/proc/self/fd` → `anon_inode:inotify`) and drops the watches, and is idempotent. Drain and inject after close signal `journal-error`. `close-area` closes it. **No inotify fd is left after 50 open/close cycles**, with drains and overflows, after 50 lost roots, and after 50 `fs-watch` calls on missing directories |
| `support.lisp` | Helpers (scratch trees by truename, `sh`, `mv`, `/proc` readers) |

**Verdict:** the contract must be graded **on Linux**. On macOS every inotify test is a skip, so a macOS `cl-repo test` passes vacuously. Either run `check-feature.sh` in the ci-base container (`ghcr.io/egao1980/cl-repository/ci-base:latest`, checkout mounted, `cl-repo test --system fs-backend-linux`), or read the ubuntu job of the PR's CI.

### Out of scope (later)

These are left for later:

- fanotify (`FAN_REPORT_DFID_NAME`, whole-filesystem marks, needs `CAP_SYS_ADMIN`).
- Detecting network and FUSE filesystems for the availability probe (`statfs` magic: NFS, SMB/CIFS and FUSE do not report remote changes).
- Changes inotify never sees: writes through `mmap`, and edits on another host of a network filesystem. A journal cannot report them and the law cannot test them.
- `FICLONE` / reflink copy areas on Linux (an R4a `:mechanism` for fs-backend-linux).
- A reader thread to keep the kernel queue short.
- ECL / CCL CI jobs. The CFFI bindings are portable, but 0.1.0 is tested on SBCL.

---

## R4c-2 — locked

This slice adds reflink clones for the R4c-0 clone protocol ([pathlib.md § R4c-0](pathlib.md#r4c-0--locked), `cl-stack-pathlib` 0.10.0). It ships in **fs-backend-linux 0.2.0**. Loading the system also registers `:ficlone`. On btrfs, XFS with reflink and bcachefs, `clone-tree … :mechanism :auto` and `open-area` (default `:auto`) then clone with no consumer change. On ext4, tmpfs and the like, the probe says `:unsupported-volume` and `:auto` copies. The verdict: `cl-stack-pathlib/clone-suite` passes with `:ficlone` on a real btrfs **and** a real XFS volume in CI.

**Overlayfs is not in R4c-2.** The plan puts "overlayfs in a user namespace" in R4c, but it moves to R4d, next to `compute-backend-landlock`, for these reasons:

- **Visibility.** The overlay mount exists only inside the new mount namespace. The harness image cannot join it, because `unshare(CLONE_NEWUSER)` fails with `EINVAL` in a multithreaded process and an SBCL image always has threads. So a pathlib area can never read the merged tree.
- **Who uses it.** Only a process spawned inside the namespace sees the overlay, and spawning confined processes is R4d's job: user + mount namespaces, Landlock, bubblewrap.
- **CI.** The ubuntu-24.04 runners block unprivileged user namespaces through AppArmor. R4d has to handle that anyway.
- **The verdict.** R4c's verdict (equivalence with `:copy`) needs only clones.

R4d then specifies `:overlay` areas. The lower layer is the base, read-only. The upper layer is the area. The area's changes are read from the upper directory, including whiteouts (0/0 character devices) and opaque directories (`user.overlay.opaque` with `userxattr`). Until then `:overlay` stays `unsupported-operation`.

### Decisions

| Decision | Choice |
|----------|--------|
| **Dependencies** | `cl-stack-pathlib` ≥ 0.10.0, `cffi` and `uiop`, as in 0.1.0. Only new libc calls are added (`open`, `ioctl`, `close`, `unlink`, `__errno_location`), so there is no library to load. Off Linux the bindings are stand-ins that signal `ficlone-error`. |
| **Registration** | `(register-clone-mechanism :ficlone 'ficlone-file :rank +ficlone-rank+ :available-p 'ficlone-available-p)`, with `+ficlone-rank+` = 100. There is no tree hook, because there is no tree-level reflink call. |
| **ioctl** | `FICLONE` = `_IOW(0x94, 9, int)` = #x40049409. This is the generic Linux ABI, the same on x86-64, arm64 and riscv64, so there is no grovel step. powerpc, mips, sparc and alpha encode `_IOW` differently and are not supported (as in R4b-1). `ioctl` is variadic. It is called through `cffi:foreign-funcall-varargs` with the fixed arguments `(:int fd :unsigned-long request)` and the variadic `(:int src-fd)`. |
| **Per file** | `ficlone-file fs source destination` works in these steps. Open SOURCE `O_RDONLY\|O_CLOEXEC\|O_NOFOLLOW`. Create DESTINATION `O_WRONLY\|O_CREAT\|O_EXCL\|O_CLOEXEC`, mode #o600 (pathlib sets the bits afterwards). Call `ioctl(dst, FICLONE, src)`. Both fds are always closed. A result of 0 gives T. On any other result DESTINATION is unlinked first, and then the errno decides. `EOPNOTSUPP` / `ENOTTY` / `ENOSYS` give `(nil :unsupported-volume)`. `EXDEV` gives `(nil :cross-volume)`. `EINVAL` / `EPERM` / `ETXTBSY` / `EBUSY` give `(nil :clone-failed)` (btrfs NOCOW against COW files, immutable or append-only files, swap files). Anything else (`EACCES`, `ENOSPC`, `EDQUOT`, `EIO`, `EROFS`, a failing `open`) signals **`ficlone-error`**, a `cl-stack-pathlib:clone-error` (operation "ioctl FICLONE" / "open", code = errno), so `use-copy` applies. |
| **Detection by a probe clone** | `ficlone-available-p fs source-dir destination-dir`. Off Linux it answers `(nil :unavailable)`. When the FS is not a `local-filesystem` it answers `(nil :unsupported-filesystem)`. Otherwise the probe really clones, on the target volume, and maps the errno as per file. It picks an existing regular file in SOURCE-DIR: the first one found while listing at most 1000 entries, at most two levels down, preferring a non-empty one. The file is opened read-only, so **the source tree is never written**. The probe clones that file into a fresh temp file `.cl-stack-ficlone-probe-<hex>` in DESTINATION-DIR, then unlinks the temp file. Success gives T. `EXDEV` gives `:cross-volume`. Unsupported errnos give `:unsupported-volume`. A temp file that cannot be created (`EACCES`, `EROFS`) gives `:unavailable`. When SOURCE-DIR has no regular file to borrow, the probe writes 4096 octets into a temp file in DESTINATION-DIR and clones it to a second temp file there. That tests only the destination volume. A cross-volume tree then falls back per file (`:cross-volume` in the fallbacks), which is honest and rare (an empty tree). There is no cache: the probe is one open, one create, one ioctl and one unlink, and `st_dev` is not a reliable key (btrfs subvolumes have their own devices but share extents). A journal watching DESTINATION-DIR sees the probe file come and go, which is no change. |
| **Sharing check (tests)** | `file-extents-shared-p pathname` returns T when every extent of a non-empty file has `FIEMAP_EXTENT_SHARED` (#x2000). It asks through `FS_IOC_FIEMAP` (#xC020660B, the generic `struct fiemap` layout). It is exported for tests and documented as such. It proves that the ioctl really reflinked, which matching content alone does not show. |
| **Stubs** | The contract calls `%r4c2-pending` (internal, `src/clone.lisp`). The implementation removes it and every call. |

### Surface

```lisp
+ficlone-rank+                                   ; 100
+ficlone+ +fs-ioc-fiemap+ +fiemap-extent-shared+
(ficlone-available-p fs source-dir destination-dir) → (values available-p reason)
(ficlone-file fs source destination) → T | (values nil reason)    ; signals FICLONE-ERROR
(file-extents-shared-p pathname) → boolean       ; for tests
ficlone-error (cl-stack-pathlib:clone-error)
```

### CI: a job that really calls the ioctl

The canned ubuntu job runs in the ci-base container, on ext4, and cannot mount anything. It grades detection (`/tmp` gives `:unsupported-volume`, memory gives `:unsupported-filesystem`), the errno mapping, and loading. Real reflinks get a **second job**, `reflink`, in `.github/workflows/test.yml`. It runs on the `ubuntu-latest` **host**, which has passwordless sudo:

```yaml
  reflink:
    runs-on: ubuntu-latest
    permissions: { contents: read, packages: read }
    steps:
      - uses: actions/checkout@v5
      - shell: bash
        run: |
          sudo apt-get install -y btrfs-progs xfsprogs
          for fs in btrfs xfs; do
            truncate -s 1G "$RUNNER_TEMP/$fs.img"
          done
          mkfs.btrfs -q "$RUNNER_TEMP/btrfs.img"
          mkfs.xfs -q -m reflink=1 "$RUNNER_TEMP/xfs.img"
          for fs in btrfs xfs; do
            sudo mkdir -p /mnt/$fs
            sudo mount -o loop "$RUNNER_TEMP/$fs.img" /mnt/$fs
            sudo chown "$(id -u):$(id -g)" /mnt/$fs
          done
      - uses: egao1980/cl-repository/.github/actions/setup-lisp@main
      - uses: egao1980/cl-repository/.github/actions/ci@main
        with: { phase: install }
      - uses: egao1980/cl-repository/.github/actions/ci@main
        with: { phase: test }
        env:
          FS_BACKEND_LINUX_REFLINK_DIRS: /mnt/btrfs:/mnt/xfs
          FS_BACKEND_LINUX_REQUIRE_REFLINK: "1"
```

The tests read `FS_BACKEND_LINUX_REFLINK_DIRS`. Without it, each reflink test is one skip with the note "FICLONE needs a reflink volume: set FS_BACKEND_LINUX_REFLINK_DIRS (CI job `reflink`)". With `FS_BACKEND_LINUX_REQUIRE_REFLINK=1`, a missing variable, a missing directory or a directory without reflink support **fails**, so the job can never go green by skipping. Locally, the same works in Docker: `docker run --privileged` with the ci-base image, the same `mkfs` and `mount -o loop`, and `cl-repo test`.

**Verdict:** the `reflink` job of the contract PR's CI, read with `gh run view --log`. A macOS `check-feature.sh` passes vacuously, as in R4b-1.

### Contract (tests)

| File | Covers |
|------|--------|
| `clone-registry-test.lisp` | All OS: `:ficlone` is registered with rank 100, ahead of `:copy` and beside `:inotify`. The constants. Memory gives `:unsupported-filesystem`. Off Linux: `(nil :unavailable)`, and `unsupported-operation` by name |
| `clone-detect-test.lisp` | Linux (canned job). The temp directory (ext4 / overlay in the container) gives `(nil :unsupported-volume)`, and `:auto` copies with that reason. The probe leaves no file behind and never writes SOURCE (its snapshot and its mtime are unchanged). An empty source directory takes the destination-only probe. `ficlone-file` on ext4 gives `(nil :unsupported-volume)`, with DESTINATION gone. `EACCES` on the destination directory signals `ficlone-error` (errno 13), with `use-copy` offered |
| `clone-reflink-test.lisp` | For each reflink dir (btrfs, XFS): detection is T. Within the volume: content, mode, mtime, and **`file-extents-shared-p` true for the clone, false for a `:copy`**. After an in-place write to the clone, the source's hash is unchanged. btrfs → XFS gives `(nil :cross-volume)` by the probe and `EXDEV` per file. Reflink dir → `/tmp` (ext4) gives `:cross-volume`. A btrfs `chattr +C` (NOCOW) source gives `(nil :clone-failed)` per file and the tree is still whole. Areas: `open-area` on btrfs is `:clone` with `:ficlone` |
| `clone-suite-test.lisp` | For each reflink dir: `(run-clone-suite :ficlone :directory dir :other-volume other)`, with the other reflink dir as OTHER-VOLUME (every step, `:cross-volume` included), and `(run-clone-suite :ficlone :directory dir)` |

### Out of scope

- Overlay areas (R4d, above).
- `FICLONERANGE` / `FIDEDUPERANGE` (partial clones, dedup).
- `copy_file_range`. It may reflink, but it can silently copy, so it cannot be told apart from a copy.
- btrfs subvolume snapshots.
- ZFS block cloning. OpenZFS 2.2 `FICLONE` works through the same ioctl and should just pass the probe, but it is not tested in CI.
- bcachefs in CI (no packaged mkfs on the runners).
- Architectures with another `_IOW` encoding.
