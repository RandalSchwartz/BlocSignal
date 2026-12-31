# StoreString as a Storage & Journal Representation for `bloc_signals_hydrate` RFC

**Status:** Research complete; recommendation ready for `1.x` / `2.0` prioritization  
**Originating Research Issue:** [#616](https://github.com/RandalSchwartz/BlocSignal/issues/616) (`research(bloc_signals_hydrate): Investigate StoreString as a storage / journal representation`)  
**Related Epic & Blockers:** Part of Epic [#632](https://github.com/RandalSchwartz/BlocSignal/issues/632); informs `2.0` Stage 4 cleanup ([#636](https://github.com/RandalSchwartz/BlocSignal/issues/636))  
**External Reference:** [`RandalSchwartz/StoreString`](https://github.com/RandalSchwartz/StoreString) @ `10b0ae1698599004be38a17361aacd3042f559c9` (`v0.1.0`, `SPEC.md` v0.1 Draft)

---

## 1. Executive Summary

`bloc_signals_hydrate` currently persists state as JSON-encodable values behind the synchronous-read `HydratedStorage` contract (`bloc_signals_hydrate/lib/src/hydrated_storage.dart:71-99`). This RFC evaluates **StoreString** — a cross-language, sandbox-safe subset of Smalltalk-80 `#storeString` expressions with optional `!`-delimited chunk framing — as an alternative snapshot and append-only journal representation.

Zero-dependency Dart microbenchmarks (`dart run`, Dart `3.14.4` stable on `macos_arm64`) and code inspection of both repositories show a clear split between **snapshot replacement** and **append-only journaling**:

- **Snapshot replacement (status quo):** `dart:convert` JSON is **1.6×–18× faster** to encode/decode and **1.1×–2.68× smaller** than StoreString v0.1 across small flat states, medium nested lists, and binary `Uint8List` payloads (`#[...]` decimal byte arrays are dramatically larger and slower than base64 in JSON).
- **Append-only journaling (StoreString's strength):** Smalltalk-80 `!`-delimited chunk framing enables `O(1)`-per-emit appends with embedded metadata headers (`!Snapshot version: 1 seq: 1!`), avoiding `O(N²)` full-snapshot rewrites (`398.75 µs` for 200 sequential chunk appends versus `16,841.80 µs` for 200 full JSON-array rewrites — **42.2× faster**).
- **Zero impact on `bloc_signals_hydrate`'s core contract or `#636`:** Adopting StoreString does not require modifying `HydratedStorage`, `HydratedMixin`, or `BlocSignalBase`.

### Corrections to Issue #616

1. **Container naming:** The hydrated container classes in `bloc_signals_hydrate` are `HydratedCubitSignal` (`hydrated_bloc_signal.dart:563`) and `HydratedBlocSignal` (`hydrated_bloc_signal.dart:600`), both mixing in `HydratedMixin` (`hydrated_bloc_signal.dart:12`).
2. **Current `StoreString` SDK constraint:** `StoreString/dart/pubspec.yaml` specifies `sdk: ^3.6.0`, whereas `bloc_signals_hydrate/pubspec.yaml` strictly targets `sdk: ^3.5.0`. `storestring` cannot be added as a direct dependency of `bloc_signals_hydrate` without either bumping `bloc_signals_hydrate`'s minimum SDK or isolating the integration in a companion package (see Section 4 Q4 for `AGENTS.md` SDK-policy reconciliation).
3. **Current truncation-recovery behavior:** Although `StoreString/SPEC.md` Section 5.5 mandates preserving prior complete frames on EOF inside a truncated chunk, the v0.1 Dart implementation (`parseStoreStringChunks`, `storestring.dart:828-883`) throws `StoreStringException` and discards the local `frames` list. A journal reader built on StoreString would need a partial-recovery API (returning completed frames plus an optional trailing error) before it could be used for crash recovery.

### Recommendation: **No-Go for Replacing JSON in `bloc_signals_hydrate`; Conditional GO for an Opt-In Companion Journal Package (`bloc_signals_hydrate_storestring`)**

1. **Keep JSON as the default representation in `bloc_signals_hydrate` (`1.x` and `2.0`).** `dart:convert` is faster, smaller, VM-intrinsified, and already aligned with `MemoryHydratedStorage`, `SecureHydratedStorage`, and `SharedPreferencesHydratedStorage`.
2. **Do not make `storestring` a hard dependency of `bloc_signals_hydrate`.** Doing so would raise the minimum SDK from `^3.5.0` to `^3.6.0` and pull a `v0.1.0` format into every consumer's dependency graph.
3. **If append-only crash-recoverable journaling is needed, ship an opt-in companion package (`bloc_signals_hydrate_storestring`)** targeting `dart:io` (mobile/desktop) first, once `StoreString` adds a non-throwing partial-frame reader and `StoreRecord` value equality.

---

## 2. Current `bloc_signals_hydrate` Architecture & Invariants

Every alternative storage representation must preserve the existing invariants enforced by `bloc_signals_hydrate` (`sdk: ^3.5.0`):

| Component | File & Lines | Contract / Invariant |
| :--- | :--- | :--- |
| `HydratedStorage` | `bloc_signals_hydrate/lib/src/hydrated_storage.dart:71-99` | Synchronous `read(String key)` (line `89`) for frame-1 constructor hydration; `FutureOr<void>` `write` (line `92`), `delete` (line `95`), and `clear` (line `98`). |
| `HydratedCipher` | `hydrated_storage.dart:50-59` | Synchronous `encrypt` / `decrypt` contract matching synchronous `read()`. |
| `kDefaultHydratedStoragePrefix` | `hydrated_storage.dart:30` | `'bloc_signals_hydrate_'` default namespace prefix preventing adapters from reading or wiping unrelated host-app keys. |
| `cloneHydratedJsonValue` | `hydrated_storage.dart:9-22` | `@internal` deep-copy helper isolating cached `Map`/`List` instances from in-place caller mutation (hidden from public barrel export in `lib/bloc_signals_hydrate.dart:5`). |
| `MemoryHydratedStorage` | `hydrated_storage.dart:109-131` | Deep-clones on `read()` (line `115`); round-trips `jsonDecode(jsonEncode(value))` on `write()` (line `119`) to guarantee JSON fidelity and cache isolation. |
| `SecureHydratedStorage` | `bloc_signals_hydrate/lib/src/secure_hydrated_storage.dart:31-139` | Pre-loads `prefix`-matching keys in async `build()` (lines `62-98`) for synchronous frame-1 `read()` (lines `101-107`). Writes are **disk-first** (`await _secureStorage.write(...)` at line `114` before updating `_cache[key]` at line `116`) and serialized with `Mutex`. Corrupt JSON records a redacted `FormatException` with `source: null` (lines `81-88`). |
| `SharedPreferencesHydratedStorage` | `bloc_signals_hydrate/lib/src/shared_preferences_hydrated_storage.dart:38-176` | Preserves a `const` constructor while serializing I/O per underlying client via `Expando<Mutex>` (lines `50-68`). Rejects `SharedPreferencesAsync` with `UnsupportedError` (lines `77-97`) because `read()` must be synchronous. Strips raw `source` and parser `message` on `FormatException` (lines `139-143`). |
| `HydratedMixin.storageToken` | `bloc_signals_hydrate/lib/src/hydrated_bloc_signal.dart:37-39` | Always percent-encodes `storagePrefix` (and optional `id`) via `Uri.encodeComponent` to prevent key collisions between un-identified and identified instances. |
| `HydratedMixin` write pipeline | `hydrated_bloc_signal.dart:296-404` | Strict ordering: `toJson(state)` (line `310`) → optional version envelope (`__bloc_signals_version__` / `__bloc_signals_data__`, lines `317-322`) → optional `cipher.encrypt` (lines `324-331`) → optional `maxPayloadBytes` UTF-8 check on the JSON/cipher payload before `storage.write()` (lines `333-347`) → `_storageGeneration` bump (line `349`) + `_SyncFastPathMutex` FIFO serialization. Stale queued writes are skipped when `targetGen != _storageGeneration || isClosed` (line `386`). |
| `HydratedMixin` read pipeline | `hydrated_bloc_signal.dart:208-273` | Strict reverse ordering: `storage.read(storageToken)` (line `221`) → `cipher.decrypt` (line `225`) → version unwrap & `migrate(data, fromVersion)` (lines `227-246`) → `fromJson(json)` (line `248`). When `fromJson` returns `null`, a `FormatException` is reported (line `253`). Recoverable failures route to `onError` and fall back to `initialState`. Note that `HydratedMixin` does **not** redact exceptions thrown by `storage.read()`; redaction currently lives inside the storage adapters (`SecureHydratedStorage` and `SharedPreferencesHydratedStorage`). |
| `ReplayMixin` coordination | `hydrated_bloc_signal.dart:416-450, 452-464, 492-499` | `hydrate()` (lines `492-499`) suppresses history via `_runWithoutHistory` (`HistorySuppressionHost` check at line `454`, call at line `497`). `clear()` (lines `416-450`) bumps `_storageGeneration` synchronously (line `417`), deletes storage under mutex, then runs `onReset()` (`ResettableContainer`, lines `438-446`) and resets state inside `batch()` (line `436`) with history suppressed (line `448`). |

Any StoreString storage adapter that implements `HydratedStorage` and returns JSON-compatible structures automatically inherits `storageToken` framing, `Mutex` + `_storageGeneration` concurrency safety, and `ReplayMixin` coordination from `HydratedMixin`. However, several responsibilities remain at the adapter layer:
1. **Final encoded byte limits:** `HydratedMixin.maxPayloadBytes` (`hydrated_bloc_signal.dart:333-347`) measures UTF-8 bytes of the JSON/cipher payload *before* `storage.write()` is called, so a StoreString adapter must enforce byte limits on the final encoded StoreString bytes itself.
2. **Error redaction:** `HydratedMixin` does **not** redact exceptions thrown by `storage.read()`; redaction currently lives inside `SecureHydratedStorage` and `SharedPreferencesHydratedStorage`, which replace `FormatException.message` with a static string and set `source: null`. `storestring.dart` throws `StoreStringException` (which has no `source` field and interpolates raw offending input into `message`) **and** calls unguarded `int.parse(...)` (unlike radix-digit parsing's `int.tryParse` at `storestring.dart:350`) at three sites: `storestring.dart:273` (byte literal inside `#[...]`), `storestring.dart:338` (radix prefix, which throws raw `FormatException` on 64-bit radix overflow such as `99999999999999999999r10`), and `storestring.dart:386` (decimal integers) — each throwing raw Dart `FormatException` embedding offending input in both `source` and `message` on 64-bit integer overflow. Any StoreString adapter must therefore catch and redact **both** `StoreStringException` and `FormatException` (returning a sanitized static message, and `source: null` for `FormatException`).
3. **Cache isolation & disk-first commit ordering:** `cloneHydratedJsonValue` (`hydrated_storage.dart:9-22`) is `@internal` and only deep-copies `Map`/`List` values, so a StoreString adapter supporting richer types (such as `Set`, `Uint8List`, or `StoreRecord`) must provide its own defensive cloning on cache reads/writes. Following `SecureHydratedStorage`, writes must commit **disk-first** (awaiting persistence before updating any in-memory cache) so failed writes never diverge cache from durable state.

A separate `StoreString` mixin (not extending or reusing `HydratedMixin`) would **not** automatically inherit any `HydratedMixin` invariants; it would need to re-implement or extract and share `storageToken` framing, `Mutex` + `_storageGeneration` concurrency safety, `maxPayloadBytes` enforcement, error redaction, and `ReplayMixin` coordination.

---

## 3. StoreString v0.1 Dart Implementation Findings

Inspected commit: `10b0ae1698599004be38a17361aacd3042f559c9` (`StoreString/dart/lib/storestring.dart`, 897 lines, zero dependencies).

### Verified API & Constraints
- **Package metadata:** `name: storestring`, `version: 0.1.0`, `sdk: ^3.6.0`, zero runtime dependencies (`dev_dependencies: test: ^1.25.0`).
- **Top-level functions:**
  - `parseStoreString(String input, {int maxDepth = 64}) -> Object?` (`storestring.dart:737`)
  - `stringifyStoreString(Object? v) -> String` (`storestring.dart:770`)
  - `parseStoreStringChunks(String input, {int maxDepth = 64}) -> List<StoreChunk>` (`storestring.dart:828-883`)
  - `stringifyStoreStringChunks(List<StoreChunk> chunks) -> String` (`storestring.dart:888`)
- **Value types:** `null`, `bool`, `int` (decimal and `<base>r<digits>` radix `2..36`), finite `double`, `String` (`'...'` with `''` escaping), `StoreSymbol` (`#ident` / `#'...'`), `StoreChar` (`$a`), `Uint8List` (`#[0 1 255]`), `List<Object?>` (`#(...)` or `OrderedCollection`), `Set<Object?>`, `Map<Object?, Object?>` (`Dictionary` / `IdentityDictionary` — note that `IdentityDictionary` collapses to a regular Dart `Map` rather than an identity map), `StoreAssociation` (`->`), `StorePoint` (`@`), `StoreRecord` (tagged domain records), and `StoreChunk(value, {header})`.
- **Sandbox & limits:** Rejects blocks (`[...]`), assignments (`:=`, `_`), returns (`^`), temporaries (`|...|`), brace arrays (`{...}`), and non-allowlisted selectors. Default nesting limit is `maxDepth: 64`. `stringifyStoreString` explicitly rejects non-finite doubles (`storestring.dart:774-778`), and bare `NaN`/`Infinity` identifiers fail as disallowed bare class references (`storestring.dart:456-461`, message at line `458`). However, overflowing float literals such as `1e309` call unchecked `double.parse(raw)` at `storestring.dart:385` with no `.isFinite` guard and silently return `double.infinity`; enforcing `.isFinite` on parsed doubles is an upstream/adapter gap if finite-only numbers are required.

### Identified Gaps & Risks in v0.1
1. **No partial-frame recovery on truncation:** Running `parseStoreStringChunks` on 200 valid frames followed by an unterminated trailing frame throws `StoreStringException: Truncated chunk: missing terminating ! (at offset 29048)` and drops the 200 already-parsed frames. Similarly, EOF between a header chunk and its payload chunk throws `Dangling header chunk without payload` (`storestring.dart:879-881`). Note also that a bare trailing `!` (`storestring.dart:856-862`) silently exits without throwing only when `pendingHeader == null`.
2. **Missing/shallow value equality on `StoreRecord`, `StoreChunk`, `StoreAssociation`, `StorePoint`, and collection values:** `StoreSymbol` and `StoreChar` override `==` and `hashCode`, and `StoreAssociation` (`storestring.dart:52-57`) and `StorePoint` (`storestring.dart:66-71`) implement shallow `==`, while `StoreRecord` (`storestring.dart:75-81`) and `StoreChunk` (`storestring.dart:84-88`) do not override `==` or `hashCode` at all. In addition, `Uint8List`, `List`, `Set`, and `Map` also lack value equality under Dart's default `==`. This breaks `BlocSignalBase.equals` deduplication unless containers provide explicit deep equality or wrap values in immutable models with custom `==`.
3. **Untyped dictionary keys:** `Dictionary` parses as `Map<Object?, Object?>` where keys are often `StoreSymbol` rather than `String`. Existing `fromJson(Map<String, dynamic>)` models cannot consume it directly without a key-normalization pass.
4. **No streaming/incremental parser:** `parseStoreStringChunks` takes a single `String` in memory rather than a `Stream<String>` or chunked byte sink, limiting log replay for very large journals.
5. **Binary encoding inefficiency:** `#[b0 b1 ...]` formats every byte as a space-separated decimal integer (`#[13 50 87 ...]`), which is ~2.67× larger than base64 and expensive to parse in pure Dart.
6. **Immaturity / stability:** `v0.1.0` draft format with no published pub.dev package yet.

---

## 4. Answers to Research Questions (#616)

### Q1: Serialization ergonomics (`toJson`/`fromJson` versus `toStore`/`fromStore`)

- **Using existing `toJson`/`fromJson`:** Works with minimal friction if a StoreString adapter converts `StoreSymbol` keys to `String` and rejects or wraps non-JSON types (`Set`, `Uint8List`, `StorePoint`, `StoreRecord`). However, doing so forfeits StoreString's primary type-richness benefits.
- **Adding `toStore`/`fromStore`:** Gives direct access to `Set`, `StoreSymbol`, `Uint8List`, `StorePoint`, and `StoreRecord` without `"__type__"` hacks, and avoids repeated JSON key quoting in tagged records (keeping in mind that `IdentityDictionary` collapses to a regular Dart `Map`, and `Uint8List`, `List`, `Set`, and `Map` lack value equality in Dart default `==`). It also requires a separate contract (or companion mixin such as `StoreStringHydratedMixin`) because `HydratedMixin.fromJson`/`toJson` is typed around JSON-compatible maps, lists, and primitives (`hydrated_bloc_signal.dart:121-195`).
- **Recommendation:** Do **not** alter `HydratedMixin`'s `toJson`/`fromJson` contract. If a companion package is built, provide its own mixin (`StoreStringHydratedMixin` or `JournaledHydratedMixin`) with explicit `toStore`/`fromStore` methods and an optional adapter wrapping `toJson`/`fromJson`.

### Q2: Performance & payload size

Self-contained microbenchmark run on **Dart SDK `3.14.4 (stable)` (`macos_arm64`)**, **macOS `26.7.4 (Build 25G429)`**, JIT mode, 9 rounds after warmup (`bench.dart` `itersPerRound`: `5000` small, `500` medium, `200` binary 4 KB, `30` binary 32 KB, `20` journal replay / `5` journal append-rewrite).

| Scenario | Median | Avg | UTF-8 Size | Notes |
| :--- | ---: | ---: | ---: | :--- |
| Small flat — JSON encode | `0.87 µs` | `1.00 µs` | `103 B` | Baseline |
| Small flat — StoreString stringify | `2.00 µs` | `2.17 µs` | `179 B` | 2.30× slower, 1.74× larger |
| Small flat — JSON decode | `0.59 µs` | `0.84 µs` | `103 B` | Baseline |
| Small flat — StoreString parse | `3.42 µs` | `3.90 µs` | `179 B` | 5.80× slower, 1.74× larger |
| Medium nested (50 records) — JSON encode | `44.86 µs` | `45.37 µs` | `5,593 B` | Baseline |
| Medium nested (50 records) — StoreString stringify | `70.56 µs` | `71.18 µs` | `6,208 B` | 1.57× slower, 1.11× larger |
| Medium nested (50 records) — JSON decode | `29.47 µs` | `29.65 µs` | `5,593 B` | Baseline |
| Medium nested (50 records) — StoreString parse | `122.33 µs` | `120.11 µs` | `6,208 B` | 4.15× slower, 1.11× larger |
| Binary 4 KB — JSON + base64 encode | `15.63 µs` | `17.23 µs` | `5,509 B` | Baseline |
| Binary 4 KB — StoreString `#[...]` stringify | `285.20 µs` | `282.80 µs` | `14,711 B` | 18.25× slower, 2.67× larger |
| Binary 4 KB — JSON + base64 decode | `20.26 µs` | `22.23 µs` | `5,509 B` | Baseline |
| Binary 4 KB — StoreString `#[...]` parse | `269.31 µs` | `268.02 µs` | `14,711 B` | 13.29× slower, 2.67× larger |
| Binary 32 KB — JSON + base64 encode | `116.17 µs` | `118.67 µs` | `43,737 B` | Baseline |
| Binary 32 KB — StoreString `#[...]` stringify | `1,343.00 µs` | `1,353.20 µs` | `117,079 B` | 11.56× slower, 2.68× larger |
| Binary 32 KB — JSON + base64 decode | `156.57 µs` | `167.09 µs` | `43,737 B` | Baseline |
| Binary 32 KB — StoreString `#[...]` parse | `2,472.70 µs` | `2,616.48 µs` | `117,079 B` | 15.79× slower, 2.68× larger |
| Journal 200 — StoreString full replay | `690.00 µs` | `699.16 µs` | `28,980 B` | 6.01× slower than JSON array decode |
| Journal 200 — JSON array full decode | `114.85 µs` | `114.58 µs` | `18,581 B` | Baseline |
| Journal 200 — StoreString 200× append | `398.75 µs` | `407.83 µs` | `28,980 B` | **42.2× faster** than 200× full JSON rewrite |
| Journal 200 — JSON 200× full rewrite | `16,841.80 µs` | `17,077.82 µs` | `18,581 B` | `O(N²)` rewrite penalty |

*Methodology & Caveats:*
- For small and medium non-binary states, absolute StoreString latency (`2–122 µs`) is still well inside a `16.6 ms` (60 FPS) or `8.3 ms` (120 FPS) frame budget.
- For binary payloads, `#[...]` decimal byte arrays are **not** competitive with base64 in JSON. Large binary blobs should be stored as separate files or base64 strings unless `StoreString` adds a compact binary literal in a future spec revision.
- The 42.2× journal-append win compares `O(N)` incremental chunk appending against `O(N²)` full JSON-array rewriting. A newline-delimited JSON (JSONL) append log would similarly achieve `O(N)` append latency with faster parsing, though without Smalltalk-80 `!`-chunk multiline safety or metadata header envelopes.
- All runs are **JIT-only** (no p95 tail latencies or AOT measurements were collected), and journal append numbers measure **in-memory string appending** rather than `dart:io` `FileMode.append` syscall or `flush`/`fsync` overhead.
- All runs used an external scratch harness importing `StoreString/dart/lib/storestring.dart` directly (kept out of `benchmarks/` to keep `#616` documentation-only).

### Q3: Schema evolution & migrations

StoreString offers a cleaner migration envelope than JSON's `__bloc_signals_version__` / `__bloc_signals_data__` wrapper keys (`hydrated_bloc_signal.dart:71-72`):
- **Header-framed versioning:** `!Snapshot version: 2 seq: 42 stamp: '2026-12-31T00:00Z'!` keeps metadata strictly out of the payload body.
- **Self-describing tagged records:** Domain objects (`TodoItem id: 't1' title: 'Buy milk' done: false`) carry their class name natively, allowing a `migrate(StoreRecord record, int fromVersion)` hook to switch directly on `(record.className, fromVersion)` without magic `"__type__"` map keys.
- **Compaction:** Because an append-only journal grows monotonically, a journal backend needs a compaction policy (for example compacting into a single latest-state snapshot file via atomic write-and-rename once the journal exceeds a frame count or byte threshold).
- **Important security note:** Unbounded untrusted StoreString input must still enforce `maxDepth` and payload byte limits (enforced by the adapter on the final encoded StoreString bytes, since `HydratedMixin.maxPayloadBytes` runs before `storage.write()`). Plaintext `!Snapshot` header chunks leak version, sequence, and timestamp metadata outside `HydratedCipher` unless the header itself is encrypted and authenticated. Parse errors must also be redacted: `StoreStringException` has no `source` field and interpolates raw offending input into `message`, and unguarded `int.parse(...)` calls at `storestring.dart:273` (byte literal), `338` (radix prefix), and `386` (decimal integer) throw raw `FormatException` embedding offending input in `source` and `message` on 64-bit overflow, so the adapter must catch and redact **both** `StoreStringException` and `FormatException` (returning a sanitized static error message and `source: null` for `FormatException`, mirroring `SecureHydratedStorage` and `SharedPreferencesHydratedStorage`).

### Q4: Packaging strategy

| Option | Pros | Cons | Verdict |
| :--- | :--- | :--- | :--- |
| **Hard dependency in `bloc_signals_hydrate`** | Single package install | Bumps `bloc_signals_hydrate` SDK from `^3.5.0` to `^3.6.0`; pulls `v0.1.0` dependency into every JSON user | **Reject** |
| **Duck-typed sub-library inside `bloc_signals_hydrate`** | Mirrors `secure_storage.dart` / `shared_preferences.dart` | Requires re-implementing or exposing untyped dynamic hooks for `parseStoreString`/`stringifyStoreString` and `StoreSymbol`/`StoreRecord` conversion | **Reject** |
| **Companion package `bloc_signals_hydrate_storestring`** | Zero impact on `bloc_signals_hydrate` (`sdk: ^3.5.0`); isolates `storestring` dependency and typed APIs; independent `0.x` evolution | Extra workspace package to maintain and publish once `storestring` is on pub.dev; requires reconciling `sdk: ^3.6.0` with `AGENTS.md` | **Recommended** |

**`AGENTS.md` SDK Policy Reconciliation:** `AGENTS.md` requires published `bloc_signals*` packages (excluding `bloc_signals_lint`) to specify `sdk: ^3.5.0`. Because `StoreString/dart/lib/storestring.dart` uses no Dart 3.6-only language features or APIs, before scaffolding `bloc_signals_hydrate_storestring` either:
1. Lower `storestring`'s SDK constraint to `sdk: ^3.5.0` upstream so the companion package conforms directly to `AGENTS.md`, **or**
2. Secure an explicit `AGENTS.md` exception (mirroring `bloc_signals_lint`).

### Q5: Platform support

| Platform | Snapshot Mode | Journal Mode (Append-Only) | Notes |
| :--- | :--- | :--- | :--- |
| **iOS / Android / macOS / Windows / Linux (`dart:io`)** | Works natively via `File.writeAsString` / atomic rename | **Strong fit** via `FileMode.append` with `!`-chunk framing | Synchronous `readAsStringSync()` satisfies frame-1 `HydratedStorage.read()`. `FileMode.append` requires explicit durability (`flush: true` / `fsync`) and cross-isolate locking if multiple containers share a file. |
| **Web (`localStorage`)** | Works, but ~1.1×–2.7× larger than JSON eats into `~5 MB` quota faster | Poor fit — `localStorage.setItem` always rewrites the entire key value | Keep JSON on `localStorage` |
| **Web (`IndexedDB` / OPFS)** | Possible via async pre-load cache (same pattern as `SecureHydratedStorage.build`) | Possible in OPFS via `FileSystemSyncAccessHandle` in a Web Worker | Not synchronous on the main UI thread without pre-loading |

---

## 5. Snapshot Mode vs. Journal Mode Design Matrix

| Dimension | JSON Snapshot (Current Default) | StoreString Snapshot | StoreString Journal (`!`-Chunks) |
| :--- | :--- | :--- | :--- |
| **Write complexity per `emit()`** | `O(state)` full rewrite | `O(state)` full rewrite | `O(delta or snapshot)` append + periodic compaction |
| **Small/medium latency** | Fastest (`0.6–45 µs`) | `1.6–5.8×` slower (`2–122 µs`) | Fast append; slower full replay (`690 µs` for 200 frames) |
| **Binary payload efficiency** | Good (base64, `1.33×` raw) | Poor (`#[...]`, `~3.6×` raw) | Poor unless using base64 strings |
| **Crash safety on partial write** | Requires temp-file + atomic rename | Requires temp-file + atomic rename | Design goal of `!` framing (needs partial-frame API in `StoreString`) |
| **Envelope metadata** | `__bloc_signals_version__` / `__bloc_signals_data__` wrapper map | Optional `StoreRecord` wrapper | Native `!Snapshot ...!` header chunk out-of-band |
| **Rich Dart/Smalltalk types** | Requires JSON conventions | Native (`Set`, `Symbol`, `Point`, `StoreRecord`) | Native |
| **LLM / human readability** | Universal | High (Smalltalk-80 corpora) | High, plus chronological history |

---

## 6. Impact on `#636` (2.0 Cleanup) & Recommended Follow-Up

1. **No blocker for `#636` (`2.0` Stage 4 cleanup):** StoreString requires zero changes to `BlocSignalBase`, `EventTransitionHost`, `ResettableContainer`, `HistorySuppressionHost`, or `HydratedStorage`. Stage 4 cleanup can proceed independently.
2. **Keep `bloc_signals_hydrate` JSON-default** and do not add `storestring` to its `pubspec.yaml`.
3. **Prerequisites before opening a `bloc_signals_hydrate_storestring` implementation ticket:**
   - Publish `storestring` to pub.dev (or stabilize past `v0.1.0`).
   - Add a **partial-frame recovery** API to `StoreString` (`parseStoreStringChunks` currently throws and discards valid preceding frames on a truncated trailing chunk).
   - Add value-based `==` and `hashCode` to `StoreRecord` (and `StoreChunk`) so state equality checks work cleanly.
   - Optionally consider a compact binary literal or base64 convention for large `Uint8List` payloads.
   - Design a redacted error boundary (catching and sanitizing **both** `StoreStringException` and `FormatException` with `source: null`), `.isFinite` validation if finite-only doubles are required, disk-first commit ordering, defensive cloning for non-JSON types, and a compaction threshold (`maxFrames` / `maxJournalBytes`) for the `dart:io` journal adapter.
