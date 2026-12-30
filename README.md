# xl-std

The standard library of the [xlang](https://github.com/hasirciogluhq/xlang) language, written in xlang. It is a plain package: a directory of `.xl` source with `index.xl` at its root, versioned by git tags. The compiler [`xlc`](https://github.com/hasirciogluhq/xlc) does not know it; the library is passed to the compiler as a module root. Documentation lives in [xlang-docs](https://github.com/hasirciogluhq/xlang-docs) (`std/`).

## Layout

```
xlang.toml        the package: name, and `root = "src"` (the import root; a package user imports "github.com/hasirciogluhq/xl-std")
src/
  index.xl        re-exports every area (`import "std"` gives all of it)
  <area>/         one folder per area, each with its own index.xl: runtime, mem, str, collections, io, os, sys, net, digest, encoding, ...
    index.xl      what the area exports
    <file>.xl     the code; siblings import as "name", parents as "../name"
  sys/            the only place with OS calls (syscalls, libSystem, kernel32/ntdll), one file per area, routed with `#if os`
test/
  unit/           `*.test.xl` suites (std/testing), platform independent (no OS access); run.sh builds and runs them
  e2e/            platform-related programs (OS, CPU, network); tests.txt is the table, run.sh and runner.xl run it
scripts/          tags.sh (STD-TAGS.md) and install-hooks.sh
.github/          CI and release workflows, and the script that installs the compiler
```

TLS, HTTP, S3, compression and archives are not part of the standard library; they are packages. std 2.0.0 removed these modules:

| Removed module | Package | Content |
|---|---|---|
| `std/tls` | [xl-xls](https://github.com/hasirciogluhq/xl-xls) | TLS |
| `std/http` | [xl-http](https://github.com/hasirciogluhq/xl-http), [xl-web](https://github.com/hasirciogluhq/xl-web), [xl-fetch](https://github.com/hasirciogluhq/xl-fetch) | HTTP protocol, server, client |
| `std/cloud`, `std/auth/sigv4` | [xl-s3](https://github.com/hasirciogluhq/xl-s3) | S3 and SigV4 |
| `std/compress` | [xl-compress](https://github.com/hasirciogluhq/xl-compress) | DEFLATE, zlib, gzip |
| `std/archive` | [xl-archive](https://github.com/hasirciogluhq/xl-archive) | tar, zip |

std 3.0.0 removed these:

| Removed module | Package | Content |
|---|---|---|
| `std/crypto` | [xl-crypto](https://github.com/hasirciogluhq/xl-crypto) | Hashes, MACs, ciphers, key exchange, signatures, X.509 |
| `std/auth/jwt`, `std/auth/jws` | [xl-jwt](https://github.com/hasirciogluhq/xl-jwt) | JSON Web Tokens |

`std/digest` holds the few primitives that `std/random` and `std/auth/oauth` are built on. It is not part of `import "std"`.

`src/` is the root of the library because `xlang.toml` names it as `[package] root`; a release archive flattens `src/` to the archive root, because the module root is what the compiler is given. Tests, CI files and this README are not part of a release archive.

## Using it

```
xlc app.xl -M std=<path to this repository>/src --import std -DfeatureDefaultAllocator=true -o app
```

`-M std=<dir>` makes `import "std"` and `import "std/<area>"` resolve inside the directory; `--import std` loads the library so its default `register`ed functions (`alloc`, `free`, `panic`, `unwind`) and `@init` functions take part. Features are plain definitions (`-DfeatureDefaultAllocator=true`).

## Sockets

`std/net` has `TcpStream`, `TcpListener` and `UdpSocket` for IPv4 and IPv6 on Linux, macOS and Windows. A socket closes when its owner is dropped, and every call that can fail returns a `Result` with a `NetError`:

```
from "std" import String, Result, NetError, TcpListener, TcpStream, SocketAddr, ipv4, println

fn echoOnce() -> Result<(), NetError> {
    local listener = TcpListener.bind(SocketAddr.of(ipv4(2130706433), 0))?     // 127.0.0.1, a free port
    local client = TcpStream.connect(listener.localAddr()?)?
    local (server, peer) = listener.accept()?
    client.writeAll(&String("hello"))?
    local got = String()
    server.read(&got, 1024)?                                                    // appends to `got`
    println("{} from {}", &got, &peer)
    return Result.Ok(())
}
```

- `TcpStream.connectHost(&name, port)` resolves and tries each address; `connectTimeout` bounds a connect.
- `ListenOptions` sets the backlog, address reuse and whether `::` also serves IPv4 (it does by default).
- `SO_REUSEADDR` is never set on Windows, where it lets a socket take a port that is in use. UDP sockets there, and listeners with `reuseAddress = false`, are exclusive (`SO_EXCLUSIVEADDRUSE`).
- A datagram that did not fit is reported (`Received.truncated`).
- An event loop gets the OS handle from `std/net/raw` (`rawHandle`), which `std` does not re-export.

## Processes

`std/os/process` starts and controls child processes on Linux, macOS and Windows:

```
from "std" import String, optionIsSome, print
from "std/os/process" import Command, Stdio

@entry fn main() -> i32 {
    local git: Command = Command(String("git"))
    git.arg(String("status"))
    git.arg(String("--short"))
    git.cwd(String("/work"))
    if optionIsSome(git.output()) { return 1 }      // could not start
    print(&git.outText)                              // git.status.code is its exit status
    return 0
}
```

A `Command` holds the child: `start`, `wait`, `tryWait`, `isRunning`, `terminate`, `kill`, the pipes `inPipe` / `outPipe` / `errPipe` (`std/io/stream`, with `readLine` and `readAll`), the environment (`env`, `clearEnv`, `withEnvironment`), the working directory, and redirection to a file or the null device. `id()`, `exists(pid)`, `terminate(pid)`, `kill(pid)`, `isElevated()` and `executable()` work without a child. `std/io/stream` also gives `stdin()`.

## Environment

`std/os/env` reads and changes the environment of the process. Later reads and child processes see the changes. An unset variable and an empty one are different, and errors name the variable but never hold its value.

```
from "std" import String
from "std/os/env" import read, set, snapshot, expand

@entry fn main() -> i32 {
    local key: String = String("PORT")
    local port = read(&key).withDefault(String("8080")).toIntIn(1, 65535)    // Result<i64, EnvError>
    local value: String = String("9000")
    set(&key, &value)                                                        // Result<bool, EnvError>
    local template: String = String("${HOST:-localhost}:$PORT")
    local address = expand(&template)                                        // never runs a command
    local forChild = snapshot()                                              // an Environment: change it, give it to a Command
    return 0
}
```

| Part | Names |
|---|---|
| the process | `get`, `getOr`, `has`, `read`, `set`, `remove`, `clear`, `snapshot` |
| as a value | `Environment` (`fromEntries`, `get`, `set`, `remove`, `iter`, `entries`, ...) |
| typed reads | `toBool`, `toInt`, `toIntIn`, `toUint`, `toFloat`, `toList`, `toPaths`, `text` |
| expansion | `expand`: `$NAME`, `${NAME}`, `${NAME:-default}`, `$$` |
| directories | `homeDir`, `tempDir`, `configDir`, `cacheDir`, `dataDir` |
| path lists | `splitPaths`, `joinPaths`, `findExecutable` |

On macOS and Windows the changes go to the system, so C libraries see them (a C runtime's `getenv` on Windows keeps its own copy). On Linux the process keeps its own table: a linked libc sees the environment the process started with. The module locks its own calls, but a C library that uses the environment on another thread does not take that lock.

## Tests

```
xl check --std=src src/index.xl                          # type-check the whole library (add --target <triple>)
xl test --std=src test/unit                              # unit suites on the host
test/e2e/run.sh                                          # end-to-end programs: host, Linux containers (Docker), Windows (CrossOver `cxrun`)
                                                         # Linux armv7 and i686 run too when the compiler has those targets
XLANG_E2E_FILTER='^process$' test/e2e/run.sh             # one program
```

`test/e2e/run.sh` takes the compiler as the first argument (default `$XLC`, then `xlc` on `PATH`). While working, run only the tests of what changed; run the whole suite once at the end.

## CI and releases

`.github/workflows/ci.yml` installs `xl` and `xlc` with the toolchain action of [xlang](https://github.com/hasirciogluhq/xlang): the newest **stable** release when there is one, otherwise the newest **pre-release** (`-rc.N`). It then type-checks the library for every supported target and runs the unit and end-to-end suites on Linux (x86-64, arm64), macOS (arm64, x86-64) and Windows. While the compiler repository is private, add the repository secret `XLC_TOKEN` (a token with read access to it).

Releases are made by [release-please](https://github.com/googleapis/release-please) from [Conventional Commits](https://www.conventionalcommits.org/) on `main` (`feat(net): ...`, `fix(net): ...`). It keeps a release pull request open; merging it writes `CHANGELOG.md`, creates a draft release without a tag and starts `.github/workflows/release.yml`, which checks the version (`vMAJOR.MINOR.PATCH`, a suffix after `-` makes it a pre-release), runs the CI workflow, attaches `xl-std_<version>.tar.gz` and its checksum to the draft and publishes it. Publishing makes the tag, so a tag always has its files. A tag never moves.

## Comment tags

`STD-TAGS.md` defines the tags a doc comment above a declaration may carry: `@contract`, `@ownership`, `@errno`, `@platform`, `@spec`, `@cost`, `@todo`, `@safety` and `@init`. Each one answers a question a reader of this library asks and the code alone does not answer, and each is greppable with one `grep -rn "@contract" .`.

```
./scripts/install-hooks.sh      # once, after cloning: turns on .githooks/pre-commit
./scripts/tags.sh list          # every tag line, grouped by tag then file
./scripts/tags.sh check         # validate the tags (CI runs this too)
./scripts/tags.sh sync          # rewrite the collected view inside STD-TAGS.md
```

The pre-commit hook runs `check`, then `sync`, and stages `STD-TAGS.md` so the view lands in the same commit as the tag it came from. `XLANG_SKIP_HOOKS=1` skips it. The tags of the compiler (`@grammar`, `@layout`, `@abi` and the rest) are not used here; a fact about the language is recorded in [`xlc`](https://github.com/hasirciogluhq/xlc).

## Contributing

The library is a pyramid (the compiler owns `str`, slices, arrays and pointers; the library builds `String`, `Vec`, `Option`, `Result` on them), signatures take `*String` and return `String`, OS code stays in `sys/`, and every OS feature is written for Linux, macOS and Windows. See [CONTRIBUTING.md](CONTRIBUTING.md), [SECURITY.md](SECURITY.md) and the [Code of Conduct](CODE_OF_CONDUCT.md).

## License

Licensed under the [Apache License, Version 2.0](LICENSE).
