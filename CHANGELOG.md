# Changelog

## [3.0.1](https://github.com/hasirciogluhq/xl-std/compare/v3.0.0...v3.0.1) (2026-12-31)


### Bug Fixes

* **collections:** Vec.reserve gets the largest usize without an overflow ([b625877](https://github.com/hasirciogluhq/xl-std/commit/b62587791710b50131a04dbb212f8fc5507ecb8e))

## [3.0.0](https://github.com/hasirciogluhq/xl-std/compare/v2.3.4...v3.0.0) (2026-12-30)


### ⚠ BREAKING CHANGES

* std/crypto, std/auth/jwt and std/auth/jws are gone; import github.com/hasirciogluhq/xl-crypto.

### Features

* crypto, jwt and jws leave the library ([09672b1](https://github.com/hasirciogluhq/xl-std/commit/09672b1e5781ac1725e2521131dd82bbdb1d821d))
* **runtime:** try and catch on WebAssembly ([e652a09](https://github.com/hasirciogluhq/xl-std/commit/e652a09eb78975b2f98ce938a469e340161b4dcb))
* **sys:** a WASI layer, so that the library runs as WebAssembly ([5aa20f0](https://github.com/hasirciogluhq/xl-std/commit/5aa20f054e97ea4b7dc827d6d23fc48f47f96fa6))
* **sys:** the library in a WebAssembly module for a page ([c36f399](https://github.com/hasirciogluhq/xl-std/commit/c36f3993d5f1189786fcba04314e0238743a866b))


### Performance

* **encoding:** base64 decodes with a table, and unpadded text may have any length ([977e69b](https://github.com/hasirciogluhq/xl-std/commit/977e69b68811127ab9487bc10fedeac21f002c4a))
* **mem:** memcpy, memmove and memset are one instruction on wasm32 ([f0063d8](https://github.com/hasirciogluhq/xl-std/commit/f0063d82744ac62c8e6cbc345dbee41d57e8c131))

## [2.3.4](https://github.com/hasirciogluhq/xl-std/compare/v2.3.3...v2.3.4) (2026-12-28)


### Performance

* **collections:** Vec.sort of plain types uses small networks and a faster partition ([#49](https://github.com/hasirciogluhq/xl-std/issues/49)) ([0ca928b](https://github.com/hasirciogluhq/xl-std/commit/0ca928b54cab6623e2ee717b70873c6d1d54854e))

## [2.3.3](https://github.com/hasirciogluhq/xl-std/compare/v2.3.2...v2.3.3) (2026-12-28)


### Performance

* **str:** String grows through reallocate, out of line ([#47](https://github.com/hasirciogluhq/xl-std/issues/47)) ([57f4ddb](https://github.com/hasirciogluhq/xl-std/commit/57f4ddb523cae9c89427c5b997e9026b00e89b7f))

## [2.3.2](https://github.com/hasirciogluhq/xl-std/compare/v2.3.1...v2.3.2) (2026-12-28)


### Bug Fixes

* **collections:** radix sort panics when its buffer cannot be allocated ([4e2a002](https://github.com/hasirciogluhq/xl-std/commit/4e2a002b4c9ee204a2e52cb9a6d8d0f3e9fadc87))
* **derive:** cover the fields of base classes, derive classes without a base ([d3e3a42](https://github.com/hasirciogluhq/xl-std/commit/d3e3a42bf298690d62ee34a8651561c37bd689d6))

## [2.3.1](https://github.com/hasirciogluhq/xl-std/compare/v2.3.0...v2.3.1) (2026-12-28)


### Performance

* **collections:** a HashMap lookup is inlined into the loop of its caller ([a5bbd6b](https://github.com/hasirciogluhq/xl-std/commit/a5bbd6b41ceb969956ad8d1a84f5d5a865f5bee3))

## [2.3.0](https://github.com/hasirciogluhq/xl-std/compare/v2.2.0...v2.3.0) (2026-12-27)


### Features

* **testing:** assert is a macro and takes a message ([c81f94b](https://github.com/hasirciogluhq/xl-std/commit/c81f94bad08dbe7542f76495b6fa6838b4c374eb))
* **testing:** property-based tests with generators and shrinking ([d51a131](https://github.com/hasirciogluhq/xl-std/commit/d51a131a8de1f62477bf9d3f1d93d15833b83182))

## [2.2.0](https://github.com/hasirciogluhq/xl-std/compare/v2.1.0...v2.2.0) (2026-12-27)


### Features

* **derive:** add clone and defaultValue for structs ([ec1a121](https://github.com/hasirciogluhq/xl-std/commit/ec1a1212136d82665415af202dfca53d6a8a1116))
* **runtime:** a panic prints its stack with names, files and lines ([958b110](https://github.com/hasirciogluhq/xl-std/commit/958b110dbb931c357b5285aa38bb08ee1527b43c))


### Bug Fixes

* **collections:** a comparison that panics loses no element and drops none twice ([7f30910](https://github.com/hasirciogluhq/xl-std/commit/7f309104514a6f66d03166e72219960d3b83e1d8))
* **runtime:** C++ copies no more than a std::exception of a panic ([6fd4413](https://github.com/hasirciogluhq/xl-std/commit/6fd441307e62095b22853b5a7c1258a3ccecc798))


### Performance

* **collections:** HashMap is one table with a control byte per slot ([1270e65](https://github.com/hasirciogluhq/xl-std/commit/1270e6548eb2723e4ed209a68688c081286d656f))
* **collections:** Vec grows through reallocate, sorts plain elements in place and shortens at once ([6f520af](https://github.com/hasirciogluhq/xl-std/commit/6f520af14dac52517d8adc377e31af3b97056c57))
* **mem:** the heap keeps freed large blocks and grows them without a copy ([e9be35f](https://github.com/hasirciogluhq/xl-std/commit/e9be35fcfc0782712f7e75d596700cc01521f1d0))

## [2.1.0](https://github.com/hasirciogluhq/xl-std/compare/v2.0.0...v2.1.0) (2026-12-26)


### Features

* **sys:** add a monotonic clock and read Linux clocks through the vDSO ([1318e59](https://github.com/hasirciogluhq/xl-std/commit/1318e594bb25932f8f8c0b5975269f198862f0ca))

## [2.0.0](https://github.com/hasirciogluhq/xl-std/compare/v1.14.0...v2.0.0) (2026-12-26)


### ⚠ BREAKING CHANGES

* std/tls, std/http, std/cloud, std/compress, std/archive and std/auth/sigv4 are removed, together with their names in the std index. Use the packages instead: xl-xls for std/tls; xl-http, xl-web or xl-fetch for std/http; xl-s3 for std/cloud and std/auth/sigv4; xl-compress for std/compress; xl-archive for std/archive.
* **env:** std/os/env `list`, `lookup` and `set(env, name, value)` are replaced by `snapshot`, `Environment` and `set(name, value)`. std/sys `envGet`, `envEntries`, `envBlock` and `envBlockFree` are replaced by the `sysEnv*` calls.

### Features

* **env:** full environment variable support in std/os/env ([3be25c7](https://github.com/hasirciogluhq/xl-std/commit/3be25c751fb5ac6eeab9c9c1d5a3d9da2ce11238))
* move TLS, HTTP, S3, compression and archives out of std ([78960c0](https://github.com/hasirciogluhq/xl-std/commit/78960c06f139cc0b21ff5a7c3eb59f4d3197ed40))
* **sys:** register a descriptor once in Poller, edge triggered ([5bf3340](https://github.com/hasirciogluhq/xl-std/commit/5bf334072ddc672d4339d1ce26fcf2ee83e50a6d))


### Bug Fixes

* **io:** removeAll walks open directory handles and never follows a link or a junction ([b4b9d8d](https://github.com/hasirciogluhq/xl-std/commit/b4b9d8d8aa3f803c80e63746059b5de614347fbe))
* **sys:** guard a whole page in sysMapGuarded ([3ff7ebf](https://github.com/hasirciogluhq/xl-std/commit/3ff7ebfbcbe444949016989e50f61842573904ef))

## [1.14.0](https://github.com/hasirciogluhq/xl-std/compare/v1.13.0...v1.14.0) (2026-12-26)


### Features

* **net:** add TcpStream, TcpListener and UdpSocket ([181d581](https://github.com/hasirciogluhq/xl-std/commit/181d5810e7cd4c6029d845694c3de552c88793d5))
* **str:** String lends its text as str and Vec its elements as a slice ([9e3e7c4](https://github.com/hasirciogluhq/xl-std/commit/9e3e7c4e2b73928fe65da7f6a26ce66a5035bbec))


### Bug Fixes

* **io:** fsReadAllString reads only regular files, to their end, and never panics on a stated size ([2bd6d81](https://github.com/hasirciogluhq/xl-std/commit/2bd6d818a8061d308d27d7bd211b9fc27b75a4df))
* **io:** pass statx a pointer to its empty path, so fsReadAllString reads on x86-64 Linux ([0636cc2](https://github.com/hasirciogluhq/xl-std/commit/0636cc2a1224f8ab033fd4da937d88fdca4e2fa2))

## [1.13.0](https://github.com/hasirciogluhq/xl-std/compare/v1.12.0...v1.13.0) (2026-12-26)


### Features

* **http:** configurable request body limit ([#33](https://github.com/hasirciogluhq/xl-std/issues/33)) ([8bc8f68](https://github.com/hasirciogluhq/xl-std/commit/8bc8f680da8ee3c62a5d9d173caf4b54cc0590d5))

## [1.12.0](https://github.com/hasirciogluhq/xl-std/compare/v1.11.0...v1.12.0) (2026-12-25)


### Features

* **crypto:** constant-time RSA, ECDSA, ECDH, EdDSA and AES ([0d20ba2](https://github.com/hasirciogluhq/xl-std/commit/0d20ba23e1040b3e7aa849612742c2071f355ebe))

## [1.11.0](https://github.com/hasirciogluhq/xl-std/compare/v1.10.0...v1.11.0) (2026-12-25)


### Features

* **runtime:** panics and try run on Windows exception handling, and cross C++ ([dc7f8cb](https://github.com/hasirciogluhq/xl-std/commit/dc7f8cb1bd487f504664b5395ad319b7ce72e625))


### Bug Fixes

* **sys:** each Linux thread has its own thread-local variables ([2ea003c](https://github.com/hasirciogluhq/xl-std/commit/2ea003ca66f164db9e975dc2d7b73cbd44570121))

## [1.10.0](https://github.com/hasirciogluhq/xl-std/compare/v1.9.0...v1.10.0) (2026-12-25)


### Features

* **crypto:** ML-KEM-768 and ML-KEM-1024 (FIPS 203) ([f7ad921](https://github.com/hasirciogluhq/xl-std/commit/f7ad92102b69f8aa20988d4ccf331069c498e3ae))
* **runtime:** `setPanicHook` and `forgetTries`, for crash reporters and guards ([eda756e](https://github.com/hasirciogluhq/xl-std/commit/eda756eb59db00be6a8d7a6c2f2ca385ccd943ea))
* **sys:** the stdlib works without an OS, on what the program supplies ([0bd8dbc](https://github.com/hasirciogluhq/xl-std/commit/0bd8dbcab4e7e9bdabb976ef93249906084368d8))
* **thread:** sleepMs suspends the calling thread ([e5c53c4](https://github.com/hasirciogluhq/xl-std/commit/e5c53c4100a3f72fd505add3c4851a9d0b46768d))


### Bug Fixes

* **collections:** `Option.take`, `Result.takeOk` and `takeErr` work with payloads that need drop ([cc57df5](https://github.com/hasirciogluhq/xl-std/commit/cc57df5f3ebe1957e0ab36c5c85a7ab9ad266bb7))
* **collections:** Option.take, Result.takeOk and takeErr work with payloads that need drop ([dd73304](https://github.com/hasirciogluhq/xl-std/commit/dd73304c6cb269d5baefc79dbda7c39735e4a5c8))
* **crypto:** X25519 takes the same time for every private key ([f0241c6](https://github.com/hasirciogluhq/xl-std/commit/f0241c6da89d5406a0f4d27d32c4710599d751df))
* **sys:** the poll timeout on Windows counts milliseconds, not timer ticks ([e3f4a67](https://github.com/hasirciogluhq/xl-std/commit/e3f4a67ae76d65c61963f65e00a67fb160426e65))
* **tls:** the certificate checks of xl-xls 0.1.1 ([a442005](https://github.com/hasirciogluhq/xl-std/commit/a442005ec43600c09d773ea85e55e03ca2474b66))

## [1.9.0](https://github.com/hasirciogluhq/xl-std/compare/v1.8.0...v1.9.0) (2026-12-25)


### Features

* **testing:** --exact runs an inline test by its whole name ([2d1579b](https://github.com/hasirciogluhq/xl-std/commit/2d1579b6f53a5cf9543694474a016a3943689b8b))
* **tls:** the TLS 1.3 client answers a HelloRetryRequest ([7ee382f](https://github.com/hasirciogluhq/xl-std/commit/7ee382f66b33fbcd394f3cd807391cf895830151))
* **tls:** TLS over any stream with tlsClientOver and tlsServerOver ([afe7991](https://github.com/hasirciogluhq/xl-std/commit/afe79919767b36672a18eb7efc5595110b758a53))

## [1.8.0](https://github.com/hasirciogluhq/xl-std/compare/v1.7.0...v1.8.0) (2026-12-25)


### Features

* **checksum:** XXH64 and CRC-64; CRC-32 and Adler-32 are several times faster ([9f9c62e](https://github.com/hasirciogluhq/xl-std/commit/9f9c62e9f2b666181f78e5765a17d09019c97ccc))
* **collections:** BitSet, UnionFind and Graph ([78b1d57](https://github.com/hasirciogluhq/xl-std/commit/78b1d5767947848069fe677e2eaafd1b0ff1282d))
* **collections:** bounds, partitions, rotation and permutations on slices ([a7a1977](https://github.com/hasirciogluhq/xl-std/commit/a7a197732bbb6783d3d9687100b29489a59c8782))
* **collections:** introsort, quickselect, partial and radix sorts; slices of a Vec ([c12b35c](https://github.com/hasirciogluhq/xl-std/commit/c12b35cf6306e5566d3f6d672638f13a0dd75fdb))
* **http:** the server answers many connections at once ([406b057](https://github.com/hasirciogluhq/xl-std/commit/406b057467749ce2ead71d7e9a4baaed733ffbe5))
* **math:** bit operations, isqrt, primesUpTo and factorize ([09fe45e](https://github.com/hasirciogluhq/xl-std/commit/09fe45e9b45212b51b8899ede0f3201f4277a21b))
* **str:** linear-time find, Aho-Corasick, edit distances and unified diff ([70ec1c3](https://github.com/hasirciogluhq/xl-std/commit/70ec1c31a443953df891a4e26a1d3861dee9377d))
* **sys:** Poller, non-blocking sockets and UDP datagrams ([41c4a93](https://github.com/hasirciogluhq/xl-std/commit/41c4a93dfae61fc21d568489f46fa51c4a18eb13))
* **thread:** stack size of a thread, guard page, send timeout and TCP_NODELAY ([004b7ba](https://github.com/hasirciogluhq/xl-std/commit/004b7bab53ef4a83b32b80b6f434d245a40b8761))


### Bug Fixes

* **collections:** HashSet.toVec copies keys that need drop ([3403230](https://github.com/hasirciogluhq/xl-std/commit/340323077f7cbc77ef1cf7bd6d543bbf3bd5b30a))
* **crypto:** tables made on first use are safe when several threads start at once ([e66f2a4](https://github.com/hasirciogluhq/xl-std/commit/e66f2a42e02cfd3279f5775abcf7a4e0af8d8fbb))
* **math:** mulMod, modPow and isPrime are correct for a modulus above 2^63 ([09fe45e](https://github.com/hasirciogluhq/xl-std/commit/09fe45e9b45212b51b8899ede0f3201f4277a21b))
* **sys:** macOS waits block in the kernel instead of spinning ([5f09208](https://github.com/hasirciogluhq/xl-std/commit/5f092085b6cd31e2e0868b792129d637ee01aa0e))
* **tls:** answer TLS 1.3 clients without a usable key share with a HelloRetryRequest ([6b9140f](https://github.com/hasirciogluhq/xl-std/commit/6b9140ff9e8c2949cc5c7229053d07663ddc4db6))


### Performance

* **collections:** push calls reserve only when the storage is full ([622e1f8](https://github.com/hasirciogluhq/xl-std/commit/622e1f80cf6b3c29318cad3438753a979c48d4d5))

## [1.7.0](https://github.com/hasirciogluhq/xl-std/compare/v1.6.6...v1.7.0) (2026-12-25)


### Features

* **derive:** std/meta and std/derive: [@derive](https://github.com/derive)(equality, display, hashKey) ([#2](https://github.com/hasirciogluhq/xl-std/issues/2)) ([0f324fc](https://github.com/hasirciogluhq/xl-std/commit/0f324fcd6bccea65cb18dc0b6564cbd5ea0a2ae1))
* **net:** IPv6 addresses, sockets, resolver, TLS and HTTP ([04e891a](https://github.com/hasirciogluhq/xl-std/commit/04e891a9e371624edcabe507a0e673ceabe0ad59))
* **net:** IPv6 addresses, sockets, resolver, TLS and HTTP ([46b7e3b](https://github.com/hasirciogluhq/xl-std/commit/46b7e3b7f4fd87e7762062fc347993e23ab1bb1a))
* **regex:** regular expressions with a running time linear in the text ([23f6065](https://github.com/hasirciogluhq/xl-std/commit/23f6065bef2beb80da229de5d57cca14497cde95))
* **testing:** runner of the inline [@test](https://github.com/test) functions ([1fcc785](https://github.com/hasirciogluhq/xl-std/commit/1fcc7851cf7b31a86f544206500f58dcd5b1c1a5))


### Bug Fixes

* **http:** Client.stream compiles with a closure sink again ([2ffc2a8](https://github.com/hasirciogluhq/xl-std/commit/2ffc2a8abcf6725c11e4ddc00dfaffaaf525e063))
* **io:** listDir lists every entry of a directory ([#6](https://github.com/hasirciogluhq/xl-std/issues/6)) ([1d9506c](https://github.com/hasirciogluhq/xl-std/commit/1d9506c8c21bf9511d15f4c784f057260c08547f))
* **thread:** threads start on Windows with the Microsoft x64 convention ([70380a9](https://github.com/hasirciogluhq/xl-std/commit/70380a928b12bce7c1f08aa6fcf8496666fd9f33))
