# web-worker-storage: files that outlive the web worker

**Issue:** [#1480](https://github.com/egao1980/cl-stack/issues/1480). Study: [wasm-pwa.md](wasm-pwa.md).
**Status:** **published**. [`egao1980/web-worker-storage`](https://github.com/egao1980/web-worker-storage) OCI **0.1.1**, package `web-worker-storage`. Demo: [cl-stack-demos `harness/web-worker-storage/`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/web-worker-storage).
**Used by:** the facade [`cl-stack-web-worker`](web-worker.md) (≥ 0.3.0), `start-app` with `:storage t`.

One directory of the image's file system is kept in the browser: in the origin private file system (OPFS), or in IndexedDB where a browser has no OPFS. Below it `open`, `with-open-file`, `cl-stack-pathlib` and `cl-stack-config` work with no backend of their own.

Conventions: [API.md](../API.md). Conditions: [conditions.md](conditions.md).

---

## Decisions

| Decision | Choice | Reason |
|---|---|---|
| **Not a protocol** | One system over [`js-bridge-protocol`](js-bridge.md) | The interface to files exists: the file functions of the Lisp. What is added is a mount and a flush |
| **How the bytes get there** | A plain JavaScript copy between the VM's in-memory files and the store | It needs no build option of the VM. The alternatives do (next section) |
| **First choice, fallback** | OPFS, then IndexedDB | A worker reads and writes OPFS synchronously, so a flush is finished when it returns and a full quota is a condition where the flush was asked for. IndexedDB can only answer later |
| **When the fallback is taken** | OPFS is missing, or refused with `SecurityError` | After any other failure the files may be in OPFS. An empty IndexedDB would hide them |
| **What a flush is** | What changed since the last one, as one unit | A crash leaves the directory as a flush left it, never half of one |
| **Automatic flush** | After each message that changed something | A forgotten flush loses nothing in ordinary use. Its failure has no caller, so an explicit `flush` is what tells |
| **Two tabs** | The second is refused, by a Web Lock | Measured below: without it, tabs overwrite each other's files silently |

### What else was looked at

Emscripten 4.0.20, single-threaded wasm32, measured in Edge 159.

| Route | Finding |
|---|---|
| Emscripten's OPFS support | It is a backend of WasmFS (`-sWASMFS`), and without pthreads each of its operations is a promise. A single-threaded build aborts on the first `open` ("invalid handle"); with `-sJSPI` it works in a worker. That is a different VM build, whose calls of Lisp become asynchronous |
| Emscripten's [IDBFS](https://emscripten.org/docs/api_reference/Filesystem-API.html) | Has to be linked in (`-lidbfs.js`), stores through the asynchronous `FS.syncfs`, and is refused together with WasmFS |
| [`createSyncAccessHandle`](https://developer.mozilla.org/en-US/docs/Web/API/FileSystemFileHandle/createSyncAccessHandle) | Dedicated workers and secure contexts only. Getting the handle is asynchronous; reading, writing and [flushing](https://developer.mozilla.org/en-US/docs/Web/API/FileSystemSyncAccessHandle) are not. So the handles are opened before Lisp starts |

## API

```lisp
(mount-storage &key (mount #p"/data/") (kind "opfs"))   ; → storage; sets *storage*
(flush &key storage callback error-callback)            ; → :stored, :pending, :memory or :unsaved
(clear-storage &key storage callback error-callback)    ; → the same; deletes everything, on the disk too
(storage-status &key storage)                           ; → (:kind :mount :files :bytes :unsaved :failure)
(storage-kind storage)                                  ; → "opfs", "idbfs" or "memory"
(storage-mount storage)                                 ; → the directory pathname
```

| `flush` returns | |
|---|---|
| `:stored` | it is on the disk (OPFS) |
| `:pending` | it will be: CALLBACK gets `:stored` in a later message (IndexedDB) |
| `:memory` | nothing is persistent here: the mount is an ordinary directory in memory, and `clear-storage` deletes nothing |
| `:unsaved` | it failed, and the restart `continue` was used |

- KIND `"opfs"` accepts the fallback: `storage-kind` says which it is. `"idbfs"` has to be known to the worker's script, so it is set in the page's configuration (`storage.kind`), not only in the app's file.
- A stream's own buffer is not in its file: close it or call `finish-output` before the flush.

### Conditions

| Condition | Parent | When | Restarts |
|---|---|---|---|
| `storage-error` (`-cause`, a `js-call-error`) | `error` | root; any other failure | `retry`, `continue` |
| `storage-full` | `storage-error` | the quota is reached | `retry` after deleting files, `continue`: the files stay in memory |
| `storage-unavailable` | `storage-error` | no store, or nothing is mounted | from `mount-storage`: `retry`, `continue`: files in memory only |
| `storage-in-use` | `storage-unavailable` | another tab or worker has it | the same |

A flush on IndexedDB that fails later passes the condition to ERROR-CALLBACK, or signals it in that message.

## The worker's script

```js
const [miser] = await Promise.all([createMiser({ hostFunctions: jsBridge.hostFunctions }),
                                   webWorkerStorage.prepare()]);   // { kind, name, wait }
webWorkerStorage.attach(miser.FS);
miser.boot(world);
```

`prepare` takes the lock, opens the store and reads it. It does not fail: `mount-storage` signals what went wrong. A store belongs to the directory of the worker's URL, so two applications on one origin have two (`name` changes that). JavaScript functions: `storage.mount`, `storage.flush`, `storage.clear`, `storage.status`.

**On OPFS** the store is a log in two files, one of them in use. A flush appends the changed files with a checksum; when most of the log is outdated, the next flush writes the directory into the other file and empties this one. So the store takes up to twice the size of the files, and 1 MiB.

## What a crash loses

What was written after the last flush, and nothing else. Tested by cutting the log at positions all through a flush (Node.js), and by killing the browser right after one (Edge, both kinds).

## Two tabs

Measured in headless Edge 159:

| | Second tab |
|---|---|
| OPFS, default mode | refused while the first has the file open (`NoModificationAllowedError`) |
| OPFS, mode `readwrite-unsafe` | both write: the file held bytes of both |
| IndexedDB | both write: the last one wins, without a word |
| A [Web Lock](https://developer.mozilla.org/en-US/docs/Web/API/LockManager/request) | waits; granted when the first tab is closed or reloaded (0.5 to 45 ms after a reload) |

The rule: one worker has the storage, and holds a Web Lock for as long as it runs. The second waits a second for it (`wait`) and then gets `storage-in-use`. An application goes on in memory with `continue` and says so, or asks the person to use the other tab. After that one is closed, a reload gets the storage. One worker for all tabs (a SharedWorker) is not done.

## Limits

- All files are in memory while the application runs, are read at the start, and a changed file is written whole.
- No locks between tabs beyond the one above, no watching (`fs-backend-*`), no persistent home directory: `/home/web_user`, `/tmp` and everything outside the mount are in memory.
- Renaming into the mount from another directory fails: that is another file system.
- The browser may [evict](https://developer.mozilla.org/en-US/docs/Web/API/Storage_API/Storage_quotas_and_eviction_criteria) a site's storage when the disk is full, unless the page was granted `navigator.storage.persist()`, which [a worker cannot call](https://developer.mozilla.org/en-US/docs/Web/API/StorageManager/persist).
- Tested in Edge only. Not in Firefox or Safari.

## Non-goals

- SQLite: `sql-backend-sqlite3` in a worker is a question of its own.
- Synchronising between devices or with a server.
