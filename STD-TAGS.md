# Standard library comment tags

This file defines the tags that may appear as a doc comment (`///`) above a declaration in the
standard library source (`xl-std/`). Each tag is one grep handle, so a reader or a tool finds
every place a fact is recorded without reading the code.

The standard library is a separate repository from the compiler, and its tags answer different
questions. The compiler tags record what the language is: its grammar, its ABI, its layout. The
standard library tags record what the library promises its callers and what it needs from the
operating system: the API contract, the ownership of memory, the system error, the platform
difference, the protocol reference.

Rule: a tag is written only where it is true and useful. A tag that is only decoration is an
error. When the code under a tag changes, the tag changes in the same edit.

Rule: one tag per line. The tag word starts the line, and a line that continues a tag repeats it.
A long tag is wrapped with the tag on every line, never with a bare `///` continuation, so grep
returns the whole tag and nothing is lost:

    /// @contract `pop` returns the last element; on an empty `Vec` it panics, it never returns
    /// @contract a default value.

This makes every tag collectable with one grep, with no state and no tool:

    grep -rn "@contract" .
    grep -rn "@ownership" .
    grep -rn "@errno" .
    grep -rn "@platform" .
    grep -rn "@spec" .
    grep -rn "@cost" .
    grep -rn "@todo" .
    grep -rn "@safety" .
    grep -rn "@init" .

The tag word is always lower case ASCII and always followed by one space, so `@todo` and
`@todos` are different tags and a tag is never a prefix of another by accident.

## The tag set

Nine tags, each one a question a reader of this library asks and the code alone does not answer.

| tag | answers |
| --- | --- |
| `@contract` | what a public function promises and what the caller must hold true |
| `@ownership` | who owns a value or a buffer, who frees it, when it is borrowed |
| `@errno` | which OS error appears, with the number and the meaning |
| `@platform` | a difference between Linux, macOS and Windows and how it is handled |
| `@spec` | the RFC, man page or vendor document a rule implements |
| `@cost` | an allocation, a copy or a quadratic loop at a hot point |
| `@todo` | a known gap, with the reason it is acceptable now |
| `@safety` | code that is only sound under a precondition nobody checks |
| `@init` | a one time setup that a public creator depends on |

## @contract

What a public function promises: its result on each input, its side effects, and what the caller
must guarantee before the call. Goes only on an exported declaration, at the point where the
signature is not enough.

    /// @contract `get` returns a pointer to element `i`, or `nil` when `i >= length`; the
    /// @contract pointer stays valid until the next call that grows the `Vec`.
    export fn get(self, i: usize) -> *T {

Rule: the contract states behavior, not implementation. A contract that says how the code works
is a plain comment and belongs in the doc text above it.

## @ownership

Who owns a heap value, who frees it, and who must not. The standard library hands out pointers
and borrows buffers constantly, and the compiler does not check either, so the rule has to be
written down at the boundary.

    /// @ownership the returned `String` is freshly allocated from `currentAllocator` and the
    /// @ownership caller frees it; the input `str` is borrowed and never freed here.

Used where a value crosses a function boundary with a different ownership than the reader would
guess from the type alone.

## @errno

The operating system error that a call produces and what it means for this function. Used at a
syscall, an OS library call or an error check, with the number of each target and the behavior
the code expects, never a guess.

    /// @errno `read` returns `-EINTR` (4 on Linux, 4 on macOS) when a signal arrives; the loop
    /// @errno retries it rather than reporting a short read.

Only Linux, macOS and Windows values are recorded, each with its source.

## @platform

A difference that is real between Linux, macOS and Windows, and what the code does about it. The
whole library is one source tree with `#if os` branches, so every branch needs a reason that a
reader on another platform can check.

    /// @platform macOS returns `ENOTCONN` where Linux returns `EPIPE` for a write to a closed
    /// @platform pipe; both map to `IoError.closed` so the caller sees one error.

Not for a comment that says which line is which OS; that is what `#if` says already.

## @spec

A citation for a rule the code implements: an RFC, a man page, a vendor document, a protocol
specification. The URL, the section, and the one sentence being implemented.

    /// @spec https://www.rfc-editor.org/rfc/rfc6761#section-6.3 for the answer of `localhost`.

## @cost

A measured or clearly reasoned cost at a hot point: an allocation per call, a copy, a quadratic
loop. Says the size and what would fix it, so it is visible without a profiler.

    /// @cost one `String` allocation per element in `join`: acceptable because a join is
    /// @cost called once per message; a builder taking an out buffer would remove it.

## @todo

A known gap with a reason and a boundary, not a wish. Names what is missing, why it is acceptable
now, and what would make it wrong later. A gap that a user can meet also goes into
`xlang-docs/known-limitations.md` in the documentation repository.

    /// @todo there is no TCP fallback for a truncated answer; hosts with that many records are
    /// @todo rare, and such a lookup fails instead of returning a part of them.

## @safety

A place where the code is sound only because of a precondition that nothing checks: a length
that must match a buffer, an index that must be in range, a pointer that must be aligned. Says
the precondition, and who guarantees it.

    /// @safety `slot(i)` computes the address without a bounds check; every caller must test
    /// @safety `i < len`, and `get` is the only public function that calls it unchecked.

The compiler's `--safety=checked` build checks indexing and array bounds; it checks nothing
about a raw pointer, so this tag is the record for the rest.

## @init

A one time setup that a public creator depends on, and the state it leaves behind. The library
hides per platform setup behind one function per area, and this tag is where that is recorded.

    /// @init `socketsUp` calls `WSAStartup` once per process and is called by every function
    /// @init that creates a socket; calling it twice is free.
    fn socketsUp() -> bool {

## Adding a tag

A new tag is added to this file first, with its rule, its example and the reason it is a tag and
not a plain comment. Then the sites are tagged in the same change. Two tags never mean the same
thing.

A tag from the compiler set (`@grammar`, `@layout`, `@abi` and the rest) is not used here: it
answers a question about the language, and the standard library is written in the language, not
about it. A fact that belongs to the compiler is recorded in the compiler repository.

## Collected view

Everything between the two markers is generated by `scripts/tags.sh sync` from the source, so it
is never edited by hand. The pre-commit hook runs the sync and stages this file when it changed,
which keeps the view in the same commit as the tag it came from.

<!-- BEGIN COLLECTED TAGS -->
<!-- written by scripts/tags.sh sync; every line below is a tag found in the .xl
     sources, grouped by tag and then by file. Do not edit inside the markers. -->

### @contract (93)

```
./checksum/xxhash.xl:31:/// @contract the same bytes and seed give the same value on every platform.
./collections/arc.xl:19:/// @contract `inner` is non-nil and `inner.strong` counts the live `Arc` handles on it.
./collections/binaryheap.xl:9:/// @contract for every `i`, `cmp(parent(i), i) >= 0`, so the greatest element is at index `0`.
./collections/bitset.xl:9:/// @contract the bits past `size` in the last word are always zero, so counts and comparisons work on whole words.
./collections/box.xl:6:/// @contract `ptr` points to one live `T` (or the `Box` was moved out and is never used again).
./collections/btreemap.xl:22:/// @contract `entries` is sorted by `cmp` and holds no two keys that compare `0`.
./collections/deque.xl:11:/// @contract `len` elements live in the `cap` slots of `slots` starting at `head`, wrapping once.
./collections/deque.xl:12:/// @contract `cap` is a power of two or `0`, so the wrap is a mask.
./collections/graph.xl:29:/// @contract parallel edges and self-loops are allowed.
./collections/hash.xl:89:/// @contract every byte of `data` and both key words affect the tag; the same input and key give
./collections/hash.xl:90:/// @contract the same tag, and a different key gives an unrelated one.
./collections/hash.xl:203:/// @contract a fresh `SipHash13` keyed from OS entropy, so two calls (and so two tables) almost
./collections/hash.xl:204:/// @contract never share a key; the key is not reproducible and need not be.
./collections/hashmap.xl:240:    /// @contract the table owns `k` and `v`; an existing key is kept and the passed `k` is dropped.
./collections/hashmap.xl:241:    /// @contract it panics when the new size overflows or the allocator gives no memory.
./collections/hashset.xl:12:/// @contract every element appears at most once; two equal keys never coexist.
./collections/hashset.xl:36:    /// @contract the first insertion is kept, so a caller that re-adds an equal key does not
./collections/hashset.xl:37:    /// @contract disturb the stored one.
./collections/iter.xl:41:/// @contract the caller passes the element type and the adaptor type explicitly
./collections/iter.xl:42:/// @contract (`collect<i32, MapIter<i32, i32>>(&it)`), because neither `U` nor `I` is inferred from
./collections/iter.xl:43:/// @contract an adaptor value (see `xlang-docs/known-limitations.md`).
./collections/option.xl:40:    /// @contract the payload of a `Some`; panics on a `None` with a fixed message, because an
./collections/option.xl:41:    /// @contract optional that the caller believes present is a program error, not a value.
./collections/option.xl:51:    /// @contract the payload of a `Some`; panics on a `None` with a message ending in `msg`, which
./collections/option.xl:52:    /// @contract should name what the caller expected.
./collections/rc.xl:21:/// @contract `inner` is non-nil and `inner.strong` counts the live `Rc` handles on it.
./collections/result.xl:53:    /// @contract the success value of an `Ok`; panics on an `Err` with a fixed message, because a
./collections/result.xl:54:    /// @contract result the caller believes successful is a program error, not a value.
./collections/result.xl:64:    /// @contract the success value of an `Ok`; panics on an `Err` with a message ending in `msg`,
./collections/result.xl:65:    /// @contract which should name what the caller expected.
./collections/search.xl:13:/// @contract `s` must be partitioned by `pred`; otherwise the result is some index within the slice.
./collections/search.xl:27:/// @contract `s` must be sorted by `cmp`.
./collections/search.xl:41:/// @contract `s` must be sorted by `cmp`.
./collections/search.xl:54:/// @contract `s` must be sorted by `cmp`.
./collections/search.xl:83:/// @contract the elements of the front keep their order; those behind them may not.
./collections/slice.xl:19:/// @contract both indices must be below the length; `--safety=checked` panics otherwise.
./collections/slice.xl:79:/// @contract `cmp` must be a consistent total order.
./collections/slice.xl:89:/// @contract the slice must be sorted by the order `cmp` describes, or the result is meaningless.
./collections/slice.xl:108:/// @contract only adjacent equal elements collapse, so a full dedup needs `sortSlice` first.
./collections/sort.xl:78:/// @contract `cmp` must be a consistent total order; otherwise the order of the result is unspecified, but it is
./collections/sort.xl:79:/// @contract still a permutation of the input. It is one too when `cmp` panics.
./collections/sort.xl:80:/// @contract Panics, with the elements as they were, when there is no memory for the buffer.
./collections/sort.xl:471:/// @contract `cmp` must be a consistent total order.
./collections/sort.xl:583:/// @contract equal elements may change their relative order.
./collections/sort.xl:593:/// @contract the two sides are in no particular order.
./collections/sort.xl:680:/// @contract an input that is not sorted gives a permutation in no particular order.
./collections/unionfind.xl:7:/// @contract every element is in exactly one group, and `find` names the group by one of its elements.
./collections/vec.xl:242:    /// @contract the relative order of elements that compare equal is kept, so a `sort` after a
./collections/vec.xl:243:    /// @contract `sortBy` on another field uses that field as the tiebreak.
./collections/vec.xl:259:    /// @contract `cmp` must be a consistent total order; an order that is not transitive leaves the
./collections/vec.xl:260:    /// @contract result unspecified, because the merge assumes a consistent answer.
./collections/vec.xl:270:    /// @contract `cmp` must be a consistent total order, as for `sortBy`.
./collections/vec.xl:298:    /// @contract the vector must be sorted by the element's `fn <`; otherwise the result is meaningless.
./collections/vec.xl:338:    /// @contract only *adjacent* equal elements collapse, so a full dedup needs a `sort`/`sortBy` first; without it
./collections/vec.xl:339:    /// @contract the result keeps every element that differs from its predecessor.
./mem/mem.xl:568:/// @contract `p` came from `allocate` with the same `align`, or is nil with `used == 0`; `used <= size`.
./net/addr.xl:16:/// @contract an IPv4 address is held in its IPv4-mapped form `::ffff:a.b.c.d` (RFC 4291 section 2.5.5.2) with `v6` false, so
./net/addr.xl:17:/// @contract `bytes` alone orders and compares both versions; `zone` is 0 unless the address is a scoped IPv6 one.
./net/addr.xl:34:/// @contract `raw` holds at least `at + 16` bytes.
./runtime/fatal.xl:10:/// @contract the program is about to end, with locks held anywhere: the hook must not wait for one. A panic in it is fatal at once.
./runtime/fatal.xl:17:/// @contract Nothing else of the program runs: no `defer`, no drop, no `@fini`.
./str/dec.xl:21:/// @contract `digits` has no leading zero and no trailing zero, and `point` places them so that the value is
./str/dec.xl:22:/// @contract `0.<digits> * 10^point`; a zero value has no digits and a zero point.
./str/diff.xl:20:/// @contract `oldLine` counts the old lines before this step and `newLine` the new ones, from 0; so they index the
./str/diff.xl:21:/// @contract line itself in the text or texts that have it.
./str/diff.xl:131:/// @contract neither side of `q` is empty, and its first lines differ and its last lines differ, so a shortest path
./str/diff.xl:132:/// @contract has at least two edits and both halves are smaller than `q`.
./str/distance.xl:32:/// @contract no part of the text is edited twice (the "optimal string alignment" form), so the triangle inequality
./str/distance.xl:33:/// @contract does not hold: do not build a metric tree on it.
./str/fmt.xl:33:/// @contract `write` reports the count of bytes it accepted — the length of `s` for a writer that never fills up — and
./str/fmt.xl:34:/// @contract a negative return means closed or failed; the caller does not retry a partial accept.
./str/fmt.xl:48:/// @contract `display` appends the whole text of `self` and nothing else, allocates only if the type's own text does,
./str/fmt.xl:49:/// @contract and never panics on a value the type allows.
./str/num.xl:49:/// @contract `text` as a `u64`: decimal digits only, no sign and no spaces. Returns false, and leaves `out` alone, when
./str/num.xl:50:/// @contract `text` is empty, holds another byte, or is above `2^64 - 1`.
./str/num.xl:68:/// @contract `text` as an `i64`: an optional leading `-`, then the digits `toU64` reads. Returns false, and leaves
./str/num.xl:69:/// @contract `out` alone, for a lone sign, another byte, or a value outside `[-2^63, 2^63 - 1]`.
./str/num.xl:86:/// @contract `text` as the nearest `f64`, ties to even. Returns false, and leaves `out` alone, when `text` is not a
./str/num.xl:87:/// @contract number in the grammar the file header states, or when it rounds past DBL_MAX; a value under half the
./str/num.xl:88:/// @contract smallest subnormal gives a signed zero.
./sys/given.xl:12:/// @contract the bytes are from a cryptographic source (RDSEED, RNDRRS, a hardware generator, a seeded DRBG, `crypto.getRandomValues` of a page), never from a timer.
./sys/poll.xl:169:    /// @contract `unwatch` both directions of a watched descriptor before closing it.
./sys/poll.xl:238:    /// @contract call it from the thread that waits on this poller.
./sys/poll.xl:239:    /// @contract do not register a descriptor that has a watch waiting; `unwatch` it first.
./sys/poll.xl:240:    /// @contract `deregister` before closing `fd`. A token of a deregistered descriptor may still be in the batch the last `wait`
./sys/poll.xl:241:    /// @contract returned, and is never in a later one: keep what it points at until that batch is done.
./sys/poll.xl:279:    /// @contract call it from the thread that waits on this poller, before `fd` is closed.
./sys/poll.xl:391:    /// @contract publish the work (into a locked queue, say) before calling, and look for it after every `wait`.
./sys/sock.xl:459:/// @contract `fd` was created for the version of `ip` (`sysTcpSocket(ip.v6)`).
./sys/sock.xl:479:/// @contract `fd` was created for the version of `ip`. A listener on `::` takes IPv4 connections too.
./sys/sock.xl:618:/// @contract `fd` was created for the version of `ip` (`sysUdpSocket(ip.v6)`), and exchanges datagrams of that version only:
./sys/sock.xl:619:/// @contract an answer to an IPv4 peer needs an IPv4 socket, so `::` does not take IPv4 datagrams (IPV6_V6ONLY is set).
./thread/thread.xl:83:/// @contract `threadValid` of the result tells whether the thread started; it does not when the OS refuses the stack or the thread.
```

### @ownership (99)

```
./collections/arc.xl:20:/// @ownership dropping the last handle drops the value and frees the block.
./collections/arc.xl:68:/// @ownership `v` is moved into the block.
./collections/binaryheap.xl:73:    /// @ownership `v` is moved in.
./collections/binaryheap.xl:81:    /// @ownership the caller owns the returned element and drops it.
./collections/binaryheap.xl:99:    /// @ownership `items` is moved into the heap.
./collections/box.xl:7:/// @ownership one owner; there is no `clone`, because a copy would free the value twice.
./collections/box.xl:27:    /// @ownership `v` is moved in and is dropped by the `Box`.
./collections/box.xl:49:    /// @ownership the caller owns the returned value and drops it.
./collections/box.xl:60:/// @ownership `v` is moved in and is dropped by the returned `Box`.
./collections/btreemap.xl:82:    /// @ownership `k` is dropped when an equal key was already present; `v` replaces the old value.
./collections/btreemap.xl:100:    /// @ownership the removed key is dropped; the caller owns the returned value.
./collections/deque.xl:67:    /// @ownership `v` is moved in.
./collections/deque.xl:80:    /// @ownership `v` is moved in.
./collections/deque.xl:94:    /// @ownership the caller owns the returned element and drops it.
./collections/deque.xl:103:    /// @ownership the caller owns the returned element and drops it.
./collections/graph.xl:86:    /// @ownership the iterator borrows the graph; adding an edge may move the edge it points to.
./collections/hash.xl:54:    /// @ownership `data` is borrowed for the call only and is never freed here.
./collections/hash.xl:93:/// @ownership `data` is borrowed for the call; it is never NUL-terminated, copied or freed.
./collections/hash.xl:125:/// @ownership `s` is borrowed; its bytes are hashed in place.
./collections/hash.xl:189:/// @ownership the value holds two words and owns no memory.
./collections/hash.xl:243:/// @ownership `s` is borrowed; its bytes are hashed in place.
./collections/hash.xl:249:/// @ownership `s` is borrowed; nothing is copied or freed.
./collections/hashmap.xl:78:/// @ownership the table owns every key and value it holds; `remove` moves the value out and drops
./collections/hashmap.xl:79:/// @ownership the key, and `drop` releases the one allocation through the current allocator.
./collections/hashmap.xl:269:    /// @ownership the value is borrowed: it stays in the table and is invalidated by any insert
./collections/hashmap.xl:270:    /// @ownership that grows the table, so copy it out if it must outlive the next `put`.
./collections/hashmap.xl:284:    /// @ownership the returned value is moved out and owned by the caller.
./collections/hashmap.xl:310:/// @ownership the pointers borrow the table and are invalidated by the next `put` that grows it.
./collections/hashset.xl:38:    /// @ownership `k` is moved in; an already-present equal key is dropped.
./collections/hashset.xl:51:    /// @ownership the removed key is dropped.
./collections/hashset.xl:58:    /// @ownership the set keeps its keys: a key that needs drop is copied with its own `clone`, any other bitwise.
./collections/iter.xl:17:/// @ownership `v` is borrowed; the adaptor owns nothing and stays valid only while `v` lives.
./collections/iter.xl:23:/// @ownership `v` is borrowed; the adaptor owns nothing and stays valid only while `v` lives.
./collections/iter.xl:29:/// @ownership `v` is borrowed; the adaptor owns nothing and stays valid only while `v` lives.
./collections/iter.xl:35:/// @ownership both vectors are borrowed; the adaptor owns nothing.
./collections/iter.xl:44:/// @ownership the returned vector owns its elements; the adaptor is consumed by the call.
./collections/option.xl:23:    /// @ownership `self` is borrowed, so a payload that needs drop is not dropped by the test.
./collections/option.xl:32:    /// @ownership `self` is borrowed, so a payload that needs drop is not dropped by the test.
./collections/option.xl:42:    /// @ownership the payload is moved out of `self`, which is left uninitialized and is not run
./collections/option.xl:43:    /// @ownership again, so a droppable payload is owned by the caller exactly once.
./collections/option.xl:53:    /// @ownership the payload is moved out of `self` exactly as `unwrap` moves it.
./collections/option.xl:67:    /// @ownership `self` is moved, so an unused payload is dropped here.
./collections/option.xl:112:    /// @ownership the payload is moved into `*out`, and `self` is a `None` afterwards.
./collections/rc.xl:22:/// @ownership dropping the last handle drops the value and frees the block.
./collections/rc.xl:67:/// @ownership `v` is moved into the block.
./collections/result.xl:36:    /// @ownership `self` is borrowed, so a payload that needs drop is not dropped by the test.
./collections/result.xl:45:    /// @ownership `self` is borrowed, so a payload that needs drop is not dropped by the test.
./collections/result.xl:55:    /// @ownership the value is moved out of `self`, and the error payload (if any) is dropped here,
./collections/result.xl:56:    /// @ownership so an `Ok` payload is owned by the caller exactly once.
./collections/result.xl:66:    /// @ownership the value is moved out exactly as `unwrap` moves it.
./collections/result.xl:151:    /// @ownership the payload is moved into `*out`. `self` holds zero bytes afterwards:
./collections/result.xl:152:    /// @ownership dropping it is safe, reading it is not.
./collections/result.xl:168:    /// @ownership the payload is moved into `*out`. `self` holds zero bytes afterwards:
./collections/result.xl:169:    /// @ownership dropping it is safe, reading it is not.
./collections/search.xl:84:/// @ownership elements are swapped, never cloned, and nothing is dropped.
./collections/search.xl:99:/// @ownership elements are moved, never cloned, and nothing is dropped.
./collections/search.xl:122:/// @ownership elements are swapped, never cloned, and nothing is dropped.
./collections/search.xl:136:/// @ownership elements are swapped, never cloned, and nothing is dropped.
./collections/slice.xl:29:/// @ownership elements are moved, never cloned, and nothing is dropped.
./collections/slice.xl:80:/// @ownership elements are moved, never cloned, and nothing is dropped.
./collections/slice.xl:109:/// @ownership nothing is dropped: a slice does not own its elements, so the duplicates stay in it for the owner to
./collections/slice.xl:110:/// @ownership drop (`Vec.dedup` drops them itself).
./collections/sort.xl:472:/// @ownership elements are moved, never cloned, and nothing is dropped.
./collections/sort.xl:584:/// @ownership elements are moved, never cloned, and nothing is dropped.
./collections/sort.xl:594:/// @ownership elements are moved, never cloned, and nothing is dropped.
./collections/sort.xl:681:/// @ownership both vectors are consumed and every element moves into the result. When `cmp` panics each element is
./collections/sort.xl:682:/// @ownership still dropped once.
./collections/vec.xl:244:    /// @ownership the elements are moved, never cloned, so a droppable `T` is dropped exactly once.
./collections/vec.xl:261:    /// @ownership elements are moved, never cloned; `cmp` borrows each element and must not move
./collections/vec.xl:262:    /// @ownership or free it.
./collections/vec.xl:271:    /// @ownership elements are moved, never cloned; `cmp` only borrows them.
./collections/vec.xl:278:    /// @ownership the slice borrows the vector and is invalidated by anything that grows, shrinks or drops it.
./collections/vec.xl:290:    /// @ownership the slice borrows the vector and is invalidated by anything that grows, shrinks or drops it.
./collections/vec.xl:340:    /// @ownership each removed element is dropped in place, so every element is dropped once.
./encoding/utf8.xl:113:/// @ownership `s` is borrowed; nothing is copied.
./encoding/utf8.xl:150:/// @ownership `s` is borrowed and grows by at most four bytes.
./meta/source.xl:68:    /// @ownership the bytes are copied into a `String` that is never freed, so the result stays valid after the
./meta/source.xl:69:    /// @ownership attribute function returns; call it once, at the end, in compile-time code only.
./str/ahocorasick.xl:33:    /// @ownership `words` is borrowed for the call.
./str/dec.xl:23:/// @ownership owns its digit text; nothing is borrowed.
./str/diff.xl:30:/// @ownership the views borrow the bytes of `s`.
./str/fmt.xl:35:/// @ownership `s` is borrowed for the call only: the writer copies what it keeps and never frees or keeps it.
./str/fmt.xl:50:/// @ownership `out` is borrowed and grows; `self` is borrowed for the call.
./str/fmt.xl:58:/// @ownership `p` is borrowed for the call; the writer copies what it keeps.
./str/fmt.xl:67:/// @ownership owns nothing; `fd` stays the caller's to close.
./str/fmt.xl:85:/// @ownership owns nothing: the buffer and the target `String` stay the caller's.
./str/fmtfloat.xl:275:/// @ownership writes at most `cap - at` bytes to `buf` and grows `at`; false when the value is out of its range.
./str/fmtfloat.xl:377:/// @ownership `out` is borrowed and cleared first.
./str/fmtspec.xl:529:/// @ownership `out` is borrowed and grows; the arguments are borrowed for the call.
./str/fmtspec.xl:537:/// @ownership the arguments are borrowed for the call; the result is a fresh String.
./str/num.xl:51:/// @ownership `text` is borrowed; the result is written through `out`.
./str/num.xl:70:/// @ownership `text` is borrowed; a negative value's digits are copied into one short `String`.
./str/num.xl:89:/// @ownership `text` is borrowed; the result is written through `out`.
./str/string.xl:407:/// @ownership `parts` is borrowed; the result is a fresh String that the caller frees.
./str/string.xl:440:/// @ownership `s` is borrowed; the result is a fresh String that the caller frees.
./str/string.xl:452:/// @ownership `s` is borrowed; the result is a fresh String that the caller frees.
./str/unicode.xl:83:/// @ownership the iterator borrows the bytes of `s`; `s` must outlive the loop and must not change while it runs.
./str/unicode.xl:101:/// @ownership `s` is borrowed for the loop; the iterator never outlives it.
./str/unicode.xl:110:/// @ownership `s` is borrowed and grows by at most four bytes.
```

### @errno (3)

```
./net/udp.xl:87:    /// @errno `ConnectionRefused` (Linux, macOS) or `ConnectionReset` (Windows) when an earlier `send` found no socket at the port.
./sys/sock.xl:342:/// @errno a host without IPv6 answers `v6` with `-EAFNOSUPPORT` (97 on Linux, 47 on macOS; WSAEAFNOSUPPORT 10047 on Windows,
./sys/sock.xl:343:/// @errno reported as -1), so a caller that can use IPv4 falls back on any negative result.
```

### @platform (18)

```
./net/error.xl:144:/// @platform Windows says so with WSAEWOULDBLOCK; on Linux and macOS EAGAIN is a failure of `connect` (no free port).
./net/tcp.xl:138:    /// @platform after a timeout on Windows the connection is in an unknown state and should be closed.
./sys/poll.xl:170:    /// @platform Linux refuses regular files (they are always ready); Windows watches only sockets.
./sys/poll.xl:242:    /// @platform macOS hands the registration to the kernel with the next `wait`, so this returns true there; what the kernel
./sys/poll.xl:243:    /// @platform refuses is reported by that `wait` as the tokens of the refused directions, and the read or write tells why.
./sys/poll.xl:244:    /// @platform Windows returns false: `WSAPoll` has no edge triggered mode.
./sys/sock.xl:480:/// @platform IPV6_V6ONLY is on by default on Windows, off on macOS, and a sysctl decides on Linux (net.ipv6.bindv6only), so it is
./sys/sock.xl:481:/// @platform always cleared here (https://learn.microsoft.com/en-us/windows/win32/winsock/dual-stack-sockets).
./sys/sock.xl:563:/// @platform a connection taken with `sysTcpAccept` inherits the mode of its listener on macOS and Windows and is blocking on
./sys/sock.xl:564:/// @platform Linux, so set the mode of an accepted connection explicitly.
./sys/sock.xl:650:/// @platform Windows fails with WSAEMSGSIZE (10040) for a datagram longer than `n`, and with WSAECONNRESET (10054) when an earlier
./sys/sock.xl:651:/// @platform send reached a closed port; the socket stays usable after both.
./sys/sock.xl:674:/// @platform macOS has no flag of `socket` for this, so a `fork` of another thread between the two calls still inherits it; Windows
./sys/sock.xl:675:/// @platform (WSA_FLAG_NO_HANDLE_INHERIT) and Linux (SOCK_CLOEXEC) set it in the call that creates the socket.
./sys/windows.xl:244:/// @platform Windows calls it, with the Microsoft x64 convention (the argument in rcx), and `export(c)` is what gives a function
./sys/windows.xl:245:/// @platform the calling convention of the target; a plain `fn` takes its argument in rdi there.
./thread/thread.xl:30:/// @platform on Linux it is the stack itself, with a guard page below it. macOS and Windows make their own guarded stack of the same
./thread/thread.xl:31:/// @platform size, and the region only carries the start arguments (see `sysThreadCreate`).
```

### @spec (42)

```
./auth/oauth.xl:14:/// @spec https://www.rfc-editor.org/rfc/rfc3986#section-2.3 for `unreserved`.
./checksum/xxhash.xl:32:/// @spec https://github.com/Cyan4973/xxHash/blob/dev/doc/xxhash_spec.md "XXH64 algorithm description".
./collections/graph.xl:141:    /// @spec Kahn, Topological sorting of large networks, CACM 5(11), 1962.
./collections/graph.xl:206:    /// @spec Tarjan, Depth-First Search and Linear Graph Algorithms, SIAM J. Comput. 1(2), 1972.
./collections/graph.xl:267:    /// @spec Dijkstra, A Note on Two Problems in Connexion with Graphs, Numerische Mathematik 1, 1959.
./collections/graph.xl:293:    /// @spec Kruskal, On the Shortest Spanning Subtree of a Graph, Proc. AMS 7, 1956.
./collections/hash.xl:59:// @spec https://www.aumasson.jp/siphash/siphash.pdf section 2.3 for the four initial values.
./collections/hash.xl:91:/// @spec https://www.aumasson.jp/siphash/siphash.pdf section 2 for the construction; the test
./collections/hash.xl:92:/// @spec suite checks the output against the reference implementation's SipHash-1-3 vectors.
./collections/hash.xl:188:/// @spec https://www.aumasson.jp/siphash/siphash.pdf section 2 for the algorithm.
./collections/search.xl:138:/// @spec Knuth, The Art of Computer Programming vol. 4A, section 7.2.1.2, Algorithm L.
./collections/sort.xl:474:/// @spec Musser, Introspective Sorting and Selection Algorithms (1997).
./encoding/toml.xl:19:/// @spec https://toml.io/en/v1.0.0#keys for the bare key alphabet.
./net/dns.xl:29:/// @spec https://man7.org/linux/man-pages/man5/hosts.5.html and https://man7.org/linux/man-pages/man5/resolv.conf.5.html
./net/dns.xl:68:/// @spec https://www.rfc-editor.org/rfc/rfc6761#section-6.3
./runtime/seh.xl:17:/// @spec https://learn.microsoft.com/cpp/build/exception-handling-x64#language-specific-handler (the personality, DISPATCHER_CONTEXT)
./runtime/seh.xl:18:/// @spec https://github.com/llvm/llvm-project/blob/main/clang/lib/CodeGen/MicrosoftCXXABI.cpp (ThrowInfo, CatchableType)
./runtime/seh.xl:19:/// @spec https://devblogs.microsoft.com/oldnewthing/20100730-00/?p=13273 (the parameters of a C++ exception)
./str/chars.xl:40:/// @spec https://www.rfc-editor.org/rfc/rfc5234#section-2.3 for the digit set.
./str/chars.xl:48:/// @spec https://pubs.opengroup.org/onlinepubs/9799919799/functions/isspace.html for the six characters.
./str/chars.xl:55:/// @spec https://www.rfc-editor.org/rfc/rfc5234#appendix-B.1 for `WSP`.
./str/chars.xl:56:/// @spec https://www.rfc-editor.org/rfc/rfc9110#section-5.6.3 for `OWS`.
./str/chars.xl:63:/// @spec https://www.rfc-editor.org/rfc/rfc8259#section-7 for the control-byte rule.
./str/chars.xl:75:/// @spec https://www.rfc-editor.org/rfc/rfc4648#section-8 for the uppercase-only base16 alphabet.
./str/dec.xl:15:// @spec https://www.rfc-editor.org/rfc/rfc8259#section-6 for the round-trip rule a shortest form must satisfy.
./str/diff.xl:172:/// @spec https://pubs.opengroup.org/onlinepubs/9799919799/utilities/diff.html "Diff -u or -U Output Format".
./str/distance.xl:26:/// @spec Wagner and Fischer, The String-to-String Correction Problem, JACM 21(1), 1974.
./str/distance.xl:70:/// @spec Winkler, String Comparator Metrics and Enhanced Decision Rules in the Fellegi-Sunter Model of Record Linkage,
./str/distance.xl:71:/// @spec 1990: prefix weight 0.1 over at most 4 code points.
./str/fmtfloat.xl:18:// @spec https://tc39.es/ecma262/#sec-number.prototype.tostring for the shortest form and its two notations.
./str/fmtfloat.xl:19:// @spec https://www.rfc-editor.org/rfc/rfc8259#section-6 for the round-trip rule a shortest form satisfies.
./str/fmtfloat.xl:212:/// @spec https://pubs.opengroup.org/onlinepubs/9799919799/functions/printf.html for the `g` conversion.
./str/fmtspec.xl:26:// @spec https://doc.rust-lang.org/std/fmt/index.html#syntax for the spec grammar this one follows.
./str/num.xl:26:// @spec https://www.rfc-editor.org/rfc/rfc8259#section-6 for the number grammar.
./str/num.xl:27:// @spec https://dl.acm.org/doi/10.1145/93542.93559 (Clinger, PLDI 1990) for the correctly rounded conversion.
./str/unicode.xl:16:/// @spec https://www.rfc-editor.org/rfc/rfc3629#section-6 for the decoder's substitution rule.
./str/unicode.xl:62:/// @spec https://www.rfc-editor.org/rfc/rfc3629#section-3 for the sequence lengths counted.
./str/unicode.xl:111:/// @spec https://www.rfc-editor.org/rfc/rfc3629#section-3 for the encoding of a scalar value.
./sys/linux.xl:249:/// @spec https://man7.org/linux/man-pages/man2/clock_nanosleep.2.html
./sys/sock.xl:741:/// @spec https://learn.microsoft.com/en-us/windows/win32/winsock/using-so-reuseaddr-and-so-exclusiveaddruse
./sys/sock.xl:846:/// @spec https://man7.org/linux/man-pages/man2/recvmsg.2.html (MSG_TRUNC); Windows fails such a call with WSAEMSGSIZE after it has
./sys/sock.xl:847:/// @spec filled the buffer and the address.
```

### @cost (178)

```
./checksum/xxhash.xl:33:/// @cost one pass, no allocation.
./collections/arc.xl:21:/// @cost `O(1)` clone and drop, one allocation.
./collections/arc.xl:46:    /// @cost `O(1)`.
./collections/arc.xl:55:    /// @cost `O(1)`.
./collections/arc.xl:61:    /// @cost `O(1)`.
./collections/arc.xl:69:/// @cost one allocation.
./collections/binaryheap.xl:10:/// @cost `O(log n)` per push and pop, `O(n)` to build from a vector.
./collections/binaryheap.xl:23:    /// @cost `O(1)`.
./collections/binaryheap.xl:29:    /// @cost `O(1)`.
./collections/binaryheap.xl:35:    /// @cost `O(1)`.
./collections/binaryheap.xl:42:    /// @cost `O(log n)` swaps.
./collections/binaryheap.xl:54:    /// @cost `O(log n)` swaps.
./collections/binaryheap.xl:74:    /// @cost `O(log n)`.
./collections/binaryheap.xl:82:    /// @cost `O(log n)`.
./collections/binaryheap.xl:93:    /// @cost `O(n)` drops.
./collections/binaryheap.xl:100:    /// @cost `O(n)` comparisons, cheaper than `n` pushes.
./collections/bitset.xl:10:/// @cost `size / 8` bytes, whatever the number of elements.
./collections/bitset.xl:61:    /// @cost one bit count per 64 integers of the range.
./collections/bitset.xl:132:    /// @cost one step per 64 integers skipped.
./collections/box.xl:8:/// @cost `O(1)` to create and to drop, one allocation.
./collections/box.xl:28:    /// @cost one allocation on the first `set`; the raw storage is reused after that.
./collections/box.xl:37:    /// @cost `O(1)`.
./collections/box.xl:43:    /// @cost `O(1)`.
./collections/box.xl:50:    /// @cost `O(1)` plus one free.
./collections/box.xl:61:/// @cost one allocation.
./collections/btreemap.xl:23:/// @cost `O(log n)` lookup, `O(n)` insert and remove, `O(n)` to build from sorted pairs.
./collections/btreemap.xl:36:    /// @cost `O(1)`.
./collections/btreemap.xl:42:    /// @cost `O(1)`.
./collections/btreemap.xl:48:    /// @cost `O(log n)` calls to `cmp`.
./collections/btreemap.xl:66:    /// @cost `O(log n)` calls to `cmp`.
./collections/btreemap.xl:76:    /// @cost `O(log n)` calls to `cmp`.
./collections/btreemap.xl:83:    /// @cost `O(n)` to move the later entries up by one.
./collections/btreemap.xl:101:    /// @cost `O(n)` to move the later entries down by one.
./collections/btreemap.xl:121:    /// @cost `O(1)`.
./collections/btreemap.xl:128:    /// @cost `O(1)`.
./collections/btreemap.xl:135:    /// @cost `O(n)` drops.
./collections/btreemap.xl:141:    /// @cost `O(1)` to build, one entry per round.
./collections/deque.xl:13:/// @cost `O(1)` at either end, one grow over the whole ring.
./collections/deque.xl:30:    /// @cost `O(1)`.
./collections/deque.xl:36:    /// @cost `O(1)`.
./collections/deque.xl:51:    /// @cost `O(n)` element moves.
./collections/deque.xl:68:    /// @cost `O(1)` expected, `O(n)` when the ring doubles.
./collections/deque.xl:81:    /// @cost `O(1)` expected, `O(n)` when the ring doubles.
./collections/deque.xl:95:    /// @cost `O(1)`.
./collections/deque.xl:104:    /// @cost `O(1)`.
./collections/deque.xl:114:    /// @cost `O(1)`.
./collections/deque.xl:122:    /// @cost `O(1)`.
./collections/deque.xl:130:    /// @cost `O(n)` drops.
./collections/graph.xl:30:/// @cost four words per edge and two per node, in three arrays.
./collections/graph.xl:62:    /// @cost amortized `O(1)`.
./collections/graph.xl:93:    /// @cost `O(nodes + edges)`.
./collections/graph.xl:113:    /// @cost `O(nodes + edges)`.
./collections/graph.xl:140:    /// @cost `O(nodes + edges)`.
./collections/graph.xl:166:    /// @cost `O(nodes + edges)`.
./collections/graph.xl:205:    /// @cost `O(nodes + edges)`.
./collections/graph.xl:266:    /// @cost `O(edges log edges)`.
./collections/graph.xl:292:    /// @cost `O(edges log edges)`.
./collections/hash.xl:94:/// @cost one pass over the input with one round per 8-byte block, then three finalization rounds;
./collections/hash.xl:95:/// @cost no allocation.
./collections/hash.xl:205:/// @cost one entropy read.
./collections/hash.xl:226:/// @cost one SipHash call, no allocation.
./collections/hash.xl:232:/// @cost one SipHash call, no allocation.
./collections/hashmap.xl:80:/// @cost a lookup is `O(1)` expected and `O(n)` only under an adversarial key stream, which the
./collections/hashmap.xl:81:/// @cost keyed hash prevents; the table is rebuilt when 7/8 of its slots are full or deleted, with
./collections/hashmap.xl:82:/// @cost twice the slots or, when most of those are deleted, as many as before.
./collections/hashmap.xl:187:    /// @cost `O(n)` moves, amortized to `O(1)` per insert over the life of the table.
./collections/hashmap.xl:242:    /// @cost `O(1)` expected, plus `O(n)` on a rehash.
./collections/hashmap.xl:285:    /// @cost `O(1)` expected; no other entry moves.
./collections/hashset.xl:13:/// @cost `O(1)` expected per operation, `O(n)` on a grow.
./collections/hashset.xl:24:    /// @cost `O(1)`.
./collections/hashset.xl:30:    /// @cost `O(1)`.
./collections/hashset.xl:39:    /// @cost `O(1)` expected, `O(n)` on a grow.
./collections/hashset.xl:45:    /// @cost `O(1)` expected.
./collections/hashset.xl:52:    /// @cost `O(1)` expected.
./collections/hashset.xl:59:    /// @cost `O(capacity)` to walk the slots, `O(n)` keys copied out.
./collections/hashset.xl:70:    /// @cost `O(1)` to build, one slot per round.
./collections/iter.xl:45:/// @cost one `Vec` grown by doubling, so `log n` reallocations for `n` elements.
./collections/option.xl:54:    /// @cost one `String` built only on the panic path, so the happy path allocates nothing.
./collections/option.xl:77:    /// @cost one move of the payload through `f`; a droppable `T` is dropped once, at the end.
./collections/rc.xl:23:/// @cost `O(1)` clone and drop, one allocation.
./collections/rc.xl:45:    /// @cost `O(1)`.
./collections/rc.xl:54:    /// @cost `O(1)`.
./collections/rc.xl:60:    /// @cost `O(1)`.
./collections/rc.xl:68:/// @cost one allocation.
./collections/result.xl:67:    /// @cost one `String` built only on the panic path, so the happy path allocates nothing.
./collections/result.xl:96:    /// @cost one move of the payload through `f`; a droppable `T` is dropped once, at the end.
./collections/search.xl:14:/// @cost `log n` calls to `pred`.
./collections/search.xl:28:/// @cost `log n` calls to `cmp`.
./collections/search.xl:42:/// @cost `log n` calls to `cmp`.
./collections/search.xl:55:/// @cost `2 log n` calls to `cmp`.
./collections/search.xl:61:/// @cost `n - 1` calls to `cmp`.
./collections/search.xl:72:/// @cost `n - 1` calls to `cmp`.
./collections/search.xl:85:/// @cost `n` calls to `pred` and at most one swap per matching element.
./collections/search.xl:100:/// @cost `n` calls to `pred` and one buffer of `n` elements.
./collections/search.xl:123:/// @cost `s.len` swaps at most (three reversals), no allocation.
./collections/search.xl:137:/// @cost amortized `O(1)` swaps over a full cycle, `O(n)` at worst.
./collections/slice.xl:20:/// @cost three element moves.
./collections/slice.xl:30:/// @cost `n / 2` swaps and no allocation.
./collections/slice.xl:37:/// @cost up to `n` comparisons, stopping at the first match.
./collections/slice.xl:47:/// @cost up to `n` comparisons, stopping at the first match.
./collections/slice.xl:57:/// @cost up to `n` comparisons.
./collections/slice.xl:70:/// @cost up to `n` calls to `pred`, stopping at the first match.
./collections/slice.xl:81:/// @cost `n log n` calls to `cmp` and one buffer of `n` elements; nothing is allocated up to 8 elements.
./collections/slice.xl:90:/// @cost `log n` calls to `cmp`.
./collections/slice.xl:111:/// @cost one pass, one comparison per element after the first and at most one swap per kept element.
./collections/sort.xl:82:/// @cost `n log n` calls to `cmp` and one buffer of `n` elements; no buffer up to 8 elements, and no merge for two
./collections/sort.xl:83:/// @cost runs that are already in order, so sorted input costs `n` comparisons per pass and is only copied.
./collections/sort.xl:140:/// @cost `n log n` comparisons on average and at worst, one buffer of `n` elements; none up to 16 elements and for
./collections/sort.xl:141:/// @cost input that is one run.
./collections/sort.xl:473:/// @cost `n log n` calls to `cmp` in the worst case, and `log n` stack frames.
./collections/sort.xl:585:/// @cost `n log k` calls to `cmp`, no allocation: cheaper than a full sort when `k` is small.
./collections/sort.xl:595:/// @cost `O(n)` calls to `cmp` on average and `O(n log n)` at worst, no allocation.
./collections/sort.xl:616:/// @cost up to `n - 1` calls to `cmp`, stopping at the first element out of order.
./collections/sort.xl:627:/// @cost one counting pass, then one pass per byte in which the values differ (at most 4), and a buffer of `n`
./collections/sort.xl:628:/// @cost words.
./collections/sort.xl:635:/// @cost one counting pass, then one pass per byte in which the values differ (at most 8), and a buffer of `n`
./collections/sort.xl:636:/// @cost words.
./collections/sort.xl:683:/// @cost at most `a.length() + b.length() - 1` calls to `cmp` and one allocation.
./collections/unionfind.xl:8:/// @cost two words per element.
./collections/vec.xl:104:    /// @cost `O(1)`; `reserve` is called only when the slots are full, so the usual push is one
./collections/vec.xl:105:    /// @cost comparison and one write.
./collections/vec.xl:165:    /// @cost `O(1)` for a `T` that needs no drop, else one drop per removed element.
./collections/vec.xl:245:    /// @cost `n log n` comparisons and one auxiliary buffer of `n` elements; a few elements (8, or 16 of a plain
./collections/vec.xl:246:    /// @cost `T`) are insertion-sorted in place with no buffer.
./collections/vec.xl:263:    /// @cost `n log n` calls to `cmp` and one buffer of `n` elements; nothing is allocated for a
./collections/vec.xl:264:    /// @cost vector of 8 or fewer elements.
./collections/vec.xl:272:    /// @cost `n log n` calls to `cmp` in the worst case.
./collections/vec.xl:299:    /// @cost `log n` comparisons.
./collections/vec.xl:319:    /// @cost up to `n` comparisons, stopping at the first match.
./collections/vec.xl:328:    /// @cost up to `n` comparisons, stopping at the first match.
./collections/vec.xl:341:    /// @cost one pass and one comparison per element after the first.
./encoding/utf8.xl:114:/// @cost one sequence decode.
./encoding/utf8.xl:128:/// @cost one pass, no allocation.
./encoding/utf8.xl:134:/// @cost one pass, no allocation.
./encoding/utf8.xl:151:/// @cost one grow of at most four bytes.
./math/bits.xl:13:/// @cost a dozen operations, whatever the value.
./math/integer.xl:56:/// @cost at most a handful of divisions: Newton's iteration from a power of two not below the root.
./math/primes.xl:13:/// @cost `O(n log log n)` time and one byte per odd number up to `n`.
./math/primes.xl:39:/// @cost about the fourth root of `n` steps, each two modular products: at worst a few hundred thousand of them.
./net/dns.xl:270:/// @cost the addresses are tried one after the other, so one that never answers costs the connect timeout of the OS.
./regex/regex.xl:124:    /// @cost the cheapest question: the search stops at the first match and records no position.
./str/ahocorasick.xl:22:/// @cost building is linear in the total length of the words, times the number of distinct bytes in them.
./str/ahocorasick.xl:115:    /// @cost one table lookup per byte, stopping at the first match.
./str/ahocorasick.xl:127:    /// @cost one table lookup per byte and one step per match.
./str/dec.xl:24:/// @cost one `BigInt` multiply and one `BigInt` to decimal, no allocation beyond those two.
./str/dec.xl:91:    /// @cost `O(1)`.
./str/dec.xl:97:    /// @cost `O(1)`.
./str/dec.xl:104:    /// @cost `O(n)` over the tail.
./str/dec.xl:114:    /// @cost `O(1)`.
./str/diff.xl:46:/// @cost `O((n + m) d)` line comparisons for `d` changed lines, and memory linear in the number of lines.
./str/distance.xl:25:/// @cost `O(n m)` time and one row of memory.
./str/distance.xl:34:/// @cost `O(n m)` time and three rows of memory.
./str/distance.xl:69:/// @cost `O(n m)` at worst, and two flags per code point.
./str/distance.xl:119:/// @cost one `typoDistance` per element.
./str/fmt.xl:68:/// @cost one system call per `write`, no allocation.
./str/fmtfloat.xl:276:/// @cost a few integer operations, no allocation.
./str/fmtspec.xl:520:/// @cost one allocation of the worst-case length of the value, no more than 400 bytes.
./str/fmtspec.xl:538:/// @cost one allocation for the text, which grows as it is built.
./str/fmtspec.xl:553:/// @cost the same work as `format`, an allocation only for a `String` or `Display` argument.
./str/num.xl:52:/// @cost one pass, no allocation.
./str/num.xl:71:/// @cost one pass; one allocation for a negative value.
./str/num.xl:90:/// @cost a few multiplications for an ordinary number; a wide-integer binary search otherwise, no allocation beyond
./str/num.xl:91:/// @cost `BigInt`'s limb vector.
./str/panic.xl:12:/// @cost no allocation; the buffer is part of the caller's frame.
./str/search.xl:14:/// @cost `O(s.len + needle.len)` on any input, no allocation.
./str/search.xl:40:/// @cost linear in `s.len`, no allocation.
./str/str.xl:48:/// @cost `O(s.len + needle.len)` on any input (see `search`).
./str/string.xl:141:    /// @cost `O(1)`; `reserve` is called only when the buffer is full.
./str/string.xl:283:    /// @cost one pass over the bytes, one allocation.
./str/string.xl:289:    /// @cost one pass over the bytes, one allocation.
./str/string.xl:408:/// @cost `O(total bytes)` copies and one grow of the output, which is reserved once when
./str/string.xl:409:/// @cost `parts.length() * 8` is already a lower bound on the text.
./str/string.xl:441:/// @cost one pass over the bytes, one allocation of `s.len` bytes.
./str/string.xl:453:/// @cost one pass over the bytes, one allocation of `s.len` bytes.
./str/string.xl:559:/// @cost `O(min(len))` byte comparisons.
./str/string.xl:565:/// @cost `O(min(len))` byte comparisons.
./str/unicode.xl:63:/// @cost one pass, no allocation.
./str/unicode.xl:102:/// @cost one pass over the bytes, no allocation.
```

### @todo (7)

```
./collections/option.xl:78:    /// @todo `f` is a plain `fn(*T) -> U`, not a generic `F`, because a `U` reached only through an
./collections/option.xl:79:    /// @todo `F` parameter is not inferred (`E0724`); a capturing closure must be a named function.
./collections/result.xl:97:    /// @todo `f` is a plain `fn(*T) -> U`, not a generic `F`, because a `U` reached only through an
./collections/result.xl:98:    /// @todo `F` parameter is not inferred (`E0724`); a capturing closure must be a named function.
./collections/slice.xl:112:/// @todo needs `fn ==(T, T)` for the element type.
./collections/vec.xl:247:    /// @todo the element type needs `fn <`, found because this module imports `str/string`; a type
./collections/vec.xl:248:    /// @todo declared elsewhere without such an import does not resolve here, so it uses `sortBy`.
```

### @safety (28)

```
./collections/deque.xl:42:    /// @safety `i` must be below `len`; every public method bounds it first.
./collections/hash.xl:45:    /// @safety `other` must point to a value of the implementing type; a table only ever passes a
./collections/hash.xl:46:    /// @safety lookup key of the same `K`, so the cast inside an implementation is sound.
./collections/hash.xl:154:/// @safety `at + 8` must not exceed the length of `data`; the only caller tests `i + 8 <= n`.
./collections/hash.xl:166:/// @safety `at + n` must not exceed the length of `data`.
./collections/sort.xl:38:/// @safety `i` must be within the array `p` points to.
./collections/sort.xl:44:/// @safety both indices must be within the array.
./collections/sort.xl:54:/// @safety `j <= i`, within the array.
./collections/sort.xl:67:/// @safety `lo <= hi`, and `hi` must not exceed the array.
./collections/sort.xl:81:/// @safety `p` must point to `n` initialized elements.
./collections/sort.xl:104:/// @safety `p` and `buf` hold `n` slots each.
./collections/sort.xl:214:/// @safety `s` and `d` hold four slots each and do not overlap.
./collections/sort.xl:237:/// @safety `n >= 2`; `s` and `d` hold `n` slots each and do not overlap.
./collections/sort.xl:274:/// @safety `n >= 4`; `p` and `d` hold `n` slots, `spare` eight, and none overlaps another.
./collections/sort.xl:299:/// @safety `n <= QUICK_SMALL`; `halves` holds `n` slots and `merged` `QUICK_SMALL`, and none overlaps another.
./collections/sort.xl:313:/// @safety `buf` holds as many slots as `p`, at the same indices, and `spare` `QUICK_SMALL` slots outside them.
./collections/sort.xl:372:/// @safety `p` must not be the first one.
./collections/sort.xl:380:/// @safety the slot it picks lies in the buffer.
./collections/sort.xl:439:/// @safety `lo <= mid <= hi`, within both arrays.
./collections/sort.xl:517:/// @safety `hi - lo` must be at least 3.
./collections/sort.xl:547:/// @safety `1 <= k <= hi - lo`, within the array.
./collections/sort.xl:692:/// @safety `out` has room for all of them, so that no push allocates.
./str/fmt.xl:59:/// @safety `p` must point to `n` readable bytes, and a `Writer` must only read its argument (the `Writer` contract).
./str/fmtfloat.xl:352:/// @safety `p` must have room for every `put`; `putShortestExact` checks the whole length before the first one.
./str/fmtspec.xl:552:/// @safety `buf` must hold `cap` writable bytes.
./str/unicode.xl:22:/// @safety `at` must be below `s.len`; every caller checks the position before the call.
./str/unicode.xl:49:/// @safety `k` must be the length `validSeqLen` returned for `at`, so the continuation bytes exist.
./str/unicode.xl:70:/// @safety `at` must be at or below `s.length()`.
```

Total: 468 tag lines.
<!-- END COLLECTED TAGS -->
