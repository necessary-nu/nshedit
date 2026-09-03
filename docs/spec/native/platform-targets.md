# Supported platforms and their ABIs

`plan/decisions/platform-targets.md` makes macOS a supported target and names
the supported Linux targets: `x86_64-unknown-linux-gnu`,
`x86_64-unknown-linux-musl`, `aarch64-unknown-linux-gnu` and
`aarch64-unknown-linux-musl`. Linux support is not inferred from
`target_os = "linux"`: another architecture, byte order, C library, data
model, or Android requires its own transcriptions and acceptance evidence, and
the four supported ones state their layouts separately rather than any of them
inheriting another's.
These rules state what "supported" obliges the workspace to spell, assert,
and gate. Behavioural semantics stay in the `libedit` corpus; this corpus
states which platform's numbers those semantics are read against.

## Per-operating-system platform ABI

> [spec:nshedit:req:platform.per-os-layouts]
> Every foreign record layout, constant, and symbol name `nshedit-plat`
> transcribes MUST be spelled per operating system from that system's
> documented stable ABI, and each spelling MUST carry a compile-time
> assertion that the compiler evaluates when that system is the target. One
> layout shared across systems that is correct on only some of them is
> forbidden, as is a layout whose only check runs on a system other than the
> one it describes. Each transcription MUST name the header or published ABI
> it was read from. A system for which a required layout is not spelled MUST
> fail to compile rather than fall through to another system's numbers.

> [spec:nshedit:req:platform.darwin-termios]
> The Darwin termios projection MUST be Darwin's own: its `NCCS`, its
> `tcflag_t` width, its `V*` subscripts, its flag-word bit values, its
> `_POSIX_VDISABLE`, and its separate `c_ispeed`/`c_ospeed` line speeds. The
> glibc shape that the detailed `def:tty.el-tty-t` rule describes MUST NOT be
> projected onto Darwin, because the macOS drop-in target is Darwin's ABI and
> a caller's `struct termios` there is Darwin's. A terminal behaviour or
> control-character slot the target system's termios does not define MUST be
> absent from the platform layer's representation table and MUST NOT resolve
> to another system's bit; the compatibility `setty` vocabulary MUST follow
> that table rather than a fixed list.

## The supported Linux architectures and C libraries

> [spec:nshedit:req:platform.linux-libc-matrix+1]
> The supported Linux targets are exactly `x86_64-unknown-linux-gnu`,
> `x86_64-unknown-linux-musl`, `aarch64-unknown-linux-gnu` and
> `aarch64-unknown-linux-musl`; every other Linux architecture, byte order,
> data model, C library, and Android MUST fail to compile rather than inherit
> any of their numbers. Each record layout and constant `nshedit-plat`
> transcribes for Linux MUST carry a compile-time assertion that the compiler
> evaluates under each supported architecture-and-C-library pair, spelled
> separately for each: where the pairs agree, that agreement is a measurement
> the build re-checks and MUST NOT become one assertion widened to cover
> several. A check that reads an expected value out of the C library's headers
> MUST read the headers of the architecture and library the *target* names,
> not the ones the running host happens to use, so that a cross build executed
> on the development machine cannot be answered by the host's numbers.

> [spec:nshedit:req:platform.linux-aarch64-layouts]
> The AArch64 Linux targets MUST carry transcription evidence of their own and
> MUST NOT inherit an x86-64 one. A layout is a claim about a specific
> processor ABI as well as a specific C library: `struct sigaction`'s member
> order is the C library's choice per architecture, not Linux's, and the
> signal numbers are the architecture's choice, so an AArch64 build that
> evaluated an x86-64 assertion would prove nothing about the record its
> `sigaction` call actually writes.
>
> No property of the x86-64 psABI may be assumed to hold on AArch64. In
> particular C `char` is unsigned on AArch64 and signed on x86-64, and
> `wchar_t` is likewise unsigned there and signed on x86-64. Every C character
> the workspace exchanges MUST therefore be spelled `core::ffi::c_char` or
> `wchar_t`'s own alias rather than a fixed `i8`/`u8`/`i32`, and no code MUST
> depend on either type's signedness for its meaning.

> [spec:nshedit:req:abi.musl-drop-in]
> On musl the C compatibility product is the same ELF arrangement as on
> glibc: one shared object carrying SONAME `libnshedit.so.0`, the committed
> export set, the generated headers, and the libedit compatibility names
> installed beside it. It MUST be built with the `crt-static` target feature
> off, because rustc emits no `cdylib` at all while that feature is on and
> that is the default for musl targets; a build configuration that produces no
> shared object MUST NOT be reported as a passing C ABI gate. The object MUST
> record a musl C library among its ELF dependencies and no glibc one. The
> export set, SONAME, installer, compatibility names, pkg-config metadata, and
> a compiled and linked C consumer MUST be gated on a musl host by the same
> conformance stages the glibc target is gated on.

## Darwin ABI surface

> [spec:nshedit:req:abi.darwin-runtime]
> The compatibility crate's access to the C runtime MUST be spelled per
> operating system from that system's documented symbols: the standard
> streams through `stdin`/`stdout`/`stderr` on the GNU and Bionic runtimes
> and through the `__stdinp`/`__stdoutp`/`__stderrp` data symbols on Darwin,
> and the thread-local `errno` slot through `__errno_location` on the former
> and `__error` on the latter. A supported system MUST reach the real stream
> and the caller's real `errno`; an accessor that answers a null stream, a
> private slot, or another system's symbol name does not satisfy this rule.
> Any remaining operation the crate offers on one supported system and not
> another MUST state which system ABI supplies it and what the other systems
> answer instead.

> [spec:nshedit:req:abi.darwin-drop-in]
> On macOS the drop-in claim is source and link compatibility, not
> replacement of the system library. The workspace MUST ship its own Mach-O
> dylib carrying its own install name, install the compatibility link names
> beside it, and generate headers a consumer compiles against unchanged. It
> MUST NOT claim the system `/usr/lib/libedit.3.dylib` install name: that
> path is served from the dyld shared cache and protected by System Integrity
> Protection, so a consumer that recorded it can never resolve to this
> library and a build that asserted otherwise would be asserting something
> unreachable. The Mach-O export set, install name, and compatibility link
> names MUST be gated on macOS by the counterparts of the ELF shape and
> soname stages.

## Cross-target non-regression

> [spec:nshedit:req:workspace.musl-cross-check]
> The workspace MUST compile for `x86_64-unknown-linux-musl` from a glibc
> development machine, and that compilation MUST be reachable as one recorded
> command rather than reconstructed by hand. The check MUST build every crate
> and every test target, so that the musl-gated layout assertions are
> evaluated by the compiler rather than merely written down, and it MUST run
> the test suite: a musl target links statically by default, so the binaries
> it produces execute on the development host and the musl-gated header
> checks are performed rather than only compiled. Work performed on glibc
> MUST NOT be able to break the musl build without that check failing.

> [spec:nshedit:req:workspace.aarch64-cross-check]
> The workspace MUST compile for `aarch64-unknown-linux-gnu` and
> `aarch64-unknown-linux-musl` from an x86-64 development machine, and that
> compilation MUST be reachable as one recorded command rather than
> reconstructed by hand. The check MUST build every crate and every test
> target, so that the AArch64-gated layout assertions are evaluated by the
> compiler rather than merely written down. Work performed on x86-64 MUST NOT
> be able to break either AArch64 build without that check failing.
>
> Unlike the musl cross-check this one MUST NOT report a test run it did not
> perform. An AArch64 binary does not execute on an x86-64 host, so the checks
> that read expected values out of AArch64 headers are performed on an AArch64
> host or under an AArch64 root, and the recorded command MUST say so rather
> than leave a reader to infer that compiling was executing.

> [spec:nshedit:req:workspace.darwin-cross-check]
> The workspace MUST compile for the supported Darwin targets from a Linux
> development machine, and that compilation MUST be reachable as one recorded
> command rather than reconstructed by hand. The check MUST build every
> crate and every test target, so that the Darwin-gated layout assertions are
> evaluated by the compiler rather than merely written down. Work performed
> on Linux MUST NOT be able to break the Darwin build without that check
> failing.
