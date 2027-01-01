# Plan

Open work only, in dependency order: each phase uses only what the phases before it deliver.
Finished work lives in the code, `xlang-docs/std/` and git history.

## 1. Windows on i686 (first priority)
Every program with std exits with 255 on `i686-pc-windows-msvc`, also one with an empty `main` (reported by xlc, `docs/plan.md`
step 7.1; not run again for this note). The compiler side is finished in xlc 1.0.0-rc.40. `xlc --check` of `src/index.xl` passes
for the target, so only running a program shows the fault.

The cause: a `HANDLE`, a `SOCKET` and the pointers inside Windows structs are written as 64-bit words. On i686 an `i64` argument
takes two stack words, so every argument after it is shifted, and the upper half of a returned `i64` is not set. One effect is in
`sysExit`: `NtTerminateProcess(-1 as i64, code)` hands over -1 as the exit status, which would explain
the 255 (found by reading).

1.1 Declarations. `HANDLE` and `SOCKET` become pointer sized, in parameters, results and out parameters (`*i64`):
- `src/sys/windows.xl`: the `Nt*` calls, `GetStdHandle`, `CreateThread`, `CreatePipe`, `SetNamedPipeHandleState`, `GetConsoleMode`,
  `SetConsoleMode`, `CreateFileW`, `SetFileTime`, `DeviceIoControl`, `GetFileType`.
- `src/sys/entry/windows.xl`: the `Nt*` calls and `ObjectAttributes.root`.
- `src/sys/spawn.xl`: the pipe, process and token calls, `GetModuleFileNameW`, the handle list of `UpdateProcThreadAttribute`.
- `src/sys/sock.xl`: every ws2_32 call (`SOCKET` is `u64`), `SetNamedPipeHandleState`, `SetHandleInformation`, `GetHandleInformation`.
- `src/io/testlink.xl` (tests only): `CreateFileW`, `DeviceIoControl`, `CloseHandle`.
- Watch the tests for -1 (`INVALID_HANDLE_VALUE`): a `usize` of all ones becomes 4294967295 in an `i64`, not -1. They are in
  `sysSetTimes`, `sysReadlink`, `inheritable`, `sysSpawn` and `linkDirectory`; `newSocket` compares with the 64-bit value.

1.2 Structs that are laid out for 64 bits:

| Struct | Where | Bytes on 64 bits | Bytes on i686 |
|---|---|---|---|
| `IO_STATUS_BLOCK` | `[i64; 2]` in `sys/windows.xl`, `sys/entry/windows.xl` | 16 | 8 |
| `UNICODE_STRING` | `[u64; 2]` in `createFile` | 16 | 8 |
| `OBJECT_ATTRIBUTES` | `[u64; 6]` in `createFile` | 48 | 24 |
| `WSAPOLLFD` | `sysPollWait` in `sys/windows.xl`, `PollFd` in `sys/poll.xl` | 16 | 8 |
| `STARTUPINFOEXW` | `[u64; 14]` in `sysSpawn` | 112 | 72 |
| `PROCESS_INFORMATION` | `[u64; 3]` in `sysSpawn` | 24 | 16 |
| handle list | `count * 8` in `sysSpawn` | 8 each | 4 each |
| `PROCESSENTRY32W` | `PE_*` offsets in `sys/proc.xl` | 568 | 556 |

`@repr(c)` structs with `usize` and pointer fields fit both, as `UnicodeString` in `sys/entry/windows.xl` does already.

1.3 The callback of `CreateThread` (`xlThreadTrampoline`, `export(c)`) is `stdcall` on i686: `export(stdcall)`, and the parameter
type `fn(stdcall)(*void) -> u32`. `declare` without a convention is harmless for a call (xlc `docs/codegen.md`), not for a callback.

1.4 `register(personality)` for i686. `src/runtime/seh.xl` is for x86-64 and arm64 only; i686 takes `src/runtime/unwind.xl`, which
does not see C++ or system frames. xlc's `test/e2e/win_cxx_exception.xl` has a personality for i686 to start from: `RtlUnwind`
in place of `RtlUnwindEx`, three exception parameters without the image, plain addresses in the type tables. The guards in
`runtime/index.xl`, `runtime/unwind.xl` and `runtime/seh.xl` and `EXCEPTION_SIZE` (24, three 64-bit words) change with it.

1.5 CI: an i686 leg in the `windows` job of `.github/workflows/ci.yml`. The type-check matrix has neither `i686-pc-windows-msvc`
nor `aarch64-pc-windows-msvc`.

Done when the unit suites and the e2e programs of the `windows` job (process, env, threads, threadlocal, ipv6, poller, clock,
netsockets, try, panics, wincxx) pass as i686 programs on Windows, and still pass on x86-64.

## 2. Speed
Left over from step 1 of xlc's `docs/plan.md` (rc.39), which has the cases. The numbers come from GitHub's Mac runners, which differ by
about 15 percent between runs: measure again on a quiet Mac before and after a change, with `bun tools/quick/main.ts bench_langs --full
hashmap,sort10,fileio,vec` in xlc. An item is done when its case is at most 1 percent slower than the fastest other language, or
when the plan says why it cannot be.
- `HashMap` (`src/collections/hashmap.xl`, `hash.xl`): `hashmap/lookup-hit` takes about 3 times as long as C, which uses a weaker hash,
  and 12 to 35 percent longer than Rust, which uses the same one. `string-keys` and `remove` are behind too. Named causes: SipHash-1-3
  and the group search. A group is 8 slots tested as one `u64`; 16 slots in a vector register are an idea, not tried.
- `Vec.sort` (`src/collections/sort.xl`): `sort10/std-sort` is about 21 percent behind Rust. Named cause: the partition (`splitBelow`,
  `splitUpTo`, `gather`).
- `fileio/write-seq`: the buffer is named as the cause. The case calls `sysWrite` with 64 KiB from `allocate`, so the block of the
  heap is what can change (the buffer starts 16 bytes behind a header). Not proved.
- Large blocks of the heap (`src/mem/mem.xl`): `vec/push-grow`.
- `mulHigh` in `src/random/prng.xl` multiplies in four parts, and xlc does not make one instruction of it. `__builtin_mulHigh` does, and
  `Xoshiro256.below` uses it for every number.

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
- Set the `threads` Windows column in xlang-docs; CI runs `test/e2e/threads.xl` on Windows.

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
- Hostname, user name.
- Command-line flag parser.
- Logging: levels, targets, structured fields.

## 7. Network
- Parse a `SocketAddr` (`parseIp` has the address only).
- `TcpStream` and `UdpSocket` implement `Reader` / `Writer`.
- DNS on `String`: CNAME, MX, TXT.
- Edge triggered `Poller.register` on Windows, where it returns false (IOCP).

## 8. Encoding
- JSON value tree (`parse` → `JsonValue`, serialize); one JSON module, remove `json.xl` (`*u8`).
- CSV writer; `csvRecord` on `*String`.
- URL encoding and query strings in `encoding`.
- INI and `.env`; YAML and XML later.

## Follow-ups
Each stands alone and waits for no phase.
- **Text on a Windows console.** `sysWriteFile` hands UTF-8 bytes to `NtWriteFile`, and nothing in `src` calls `SetConsoleOutputCP` or
  `WriteConsoleW`. So letters outside ASCII, the Turkish ones too, should be garbled on code pages 437 and 857. Found by reading,
  never tried. Write through `WriteConsoleW` as UTF-16 when the handle is a console (`sysIsTerminal` has the test), with a character that
  is split over two writes kept whole. `SetConsoleOutputCP(65001)` is shorter, but it changes the console of the parent shell
  and stays after the program. Done when `println("ğüşıöç")` is right in a console with code page 857 and a pipe still gets UTF-8.
- **`HashKey` for the primitive types.** Only `I32Key`, `U64Key`, `I64Key` and `String` implement it (`src/collections/hash.xl`), so a
  `u32`, `u8`, `usize` or `bool` key needs a struct of its own. The comments in `hash.xl` and `hashmap.xl` say that a primitive
  cannot have an `impl` (`E0706`); xlc 1.0.0-rc.40 takes it, and `HashMap<u32, i32>` with such an `impl` works. Implement it for the
  integers and `bool`, correct the comments, and decide whether the three wrappers stay. Done when a unit suite uses each as a key.
- **`process` on Windows arm64.** `test/e2e/process.xl` is reported to fail on real Windows arm64 in the check "clearEnv leaves only the
  variables set with env"; not run again, and CI has no such host. The child counts its variables and the check wants the
  count to start with `1`, so it also passes with 10 to 19. First print the names the child sees: they tell whether Windows adds
  variables or `envBlock` in `src/sys/spawn.xl` is wrong. Done when the check compares names and passes on a `windows-11-arm` runner.
- **`onceRun` after a panic** ([#53](https://github.com/hasirciogluhq/xl-std/issues/53)). When `body` panics, `Once.state` stays 1 and every
  later caller waits for ever (`src/thread/sync.xl`). Done when a second call ends, and the comment says whether it runs the body
  again or panics.
- **Idea: terminal input.** Raw keyboard mode and the terminal size for Linux, macOS and Windows could move here from `terminal.xl` of
  the package xl-prompt; std has neither. That code was not read for this note.
- The comment at the top of `src/math/bits.xl` says that xlang has no bit-count builtin. It has: `__builtin_popCount`,
  `leadingZeros`, `trailingZeros`, `byteSwap`, `rotateLeft`. On x86-64 xlc already makes one instruction of the written-out `leadingZeros`,
  `trailingZeros` and `swapBytes`, so this is for plainer code, not for speed.

## Later
- File locking, mmap, file watching (inotify, FSEvents, `ReadDirectoryChangesW`).
- `random` distributions (normal, exponential) and `choose` / `sample`.
- Math: `Complex`, statistics, `f32` variants.
- `testing`: generic `expectEq<T>`, benchmarks.

## Decisions
- TLS, HTTP, S3, compression and archives stay out of the standard library; they are packages.
