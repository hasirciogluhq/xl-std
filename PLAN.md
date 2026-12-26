# Plan

Open work only, in dependency order: each phase uses only what the phases before it deliver.
Finished work lives in the code, `xlang-docs/std/` and git history.

## 0. Language prerequisites
- Thread-local storage, for per-thread state (errno-style results, the allocator cache): `xlc` has no thread-local
  global, and an unknown attribute such as `@threadLocal` is accepted without effect. Needs a compiler change before
  phase 4.

## 3. Time
- `Duration` and monotonic `Instant` (`now`, `elapsed`).
- `sleep(Duration)` on all three OSes.
- Local time zone: find and load the system zone through `tzifParse`.
- RFC 1123 / HTTP-date and strftime-style format and parse; RFC 3339 on `String`.

## 4. Concurrency
- Atomic types (`AtomicBool`, `AtomicU32`, `AtomicU64`, `AtomicPtr`) over the builtins.
- `Mutex<T>` and `RwLock<T>` with guards; remove the raw `mutexLock`/`mutexUnlock` struct API.
- Thread spawn from a closure with a joinable result; remove `threadStart(fn(*void), *void)`.
- Channel (mpsc), `WaitGroup`, `Semaphore`, `Barrier`.
- Thread pool.
- Run Windows threads (`CreateThread`, `WaitOnAddress`) under Wine / real Windows and set the `threads` Windows column.

## 5. IO and file system
- `Reader` / `Writer` interfaces; `io.copy`.
- `File` class: open modes, read, write, seek, flush, close.
- `BufReader`, `BufWriter`; `stdout()` / `stderr()` objects, buffered `print`.
- Path module: `join`, `parent`, `fileName`, `extension`, `normalize`, `relative`, per-OS separators.
- `copyFile`, recursive `walkDir`, `tempFile`, `tempDir`.
- Remove the `fs*` family (`*u8` paths); `files.*` on `*String` is the only file API.

## 6. OS
- Signal handling (SIGINT, SIGTERM; `SetConsoleCtrlHandler` on Windows).
- Public `exit(code)`.
- Home, config and cache directories (XDG, `~/Library`, `%APPDATA%`); hostname, user name.
- `env.set` / `env.remove` on the real process environment.
- Command-line flag parser.
- Logging: levels, targets, structured fields.

## 7. Network
- `IpAddr` / `SocketAddr` with parse and format, IPv4 and IPv6.
- `TcpStream`, `TcpListener`, `UdpSocket` classes implementing `Reader` / `Writer`; IPv6 sockets.
- Connect timeout, non-blocking connect, `setNoDelay`, keepalive, UDP `sendTo` / `recvFrom`.
- DNS on `String`: AAAA, CNAME, MX, TXT.
- Public event loop over the existing `sysPoll*` (epoll, kqueue, IOCP).

## 8. Encoding
- JSON value tree (`parse` → `JsonValue`, serialize); one JSON module, remove `json.xl` (`*u8`).
- CSV writer; `csvRecord` on `*String`.
- URL encoding and query strings in `encoding`.
- INI and `.env`; YAML and XML later.

## Later
- Regex.
- File locking, mmap, file watching (inotify, FSEvents, `ReadDirectoryChangesW`).
- `random` distributions (normal, exponential) and `choose` / `sample`.
- Math: `Complex`, statistics, `f32` variants.
- `testing`: generic `expectEq<T>`, benchmarks.

## Decisions
- TLS, HTTP, S3, compression and archives stay out of the standard library; they are packages.
