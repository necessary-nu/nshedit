---
id [dec:libedit:linux-aarch64-target]
epitome "aarch64-unknown-linux-gnu and aarch64-unknown-linux-musl are the third and fourth supported Linux targets: the same transcriptions, asserted separately under each architecture-and-library pair, accepted on arm64 hardware rather than under emulation."
state @decided
category @executive
scope {
    elements ([arch:libedit:platform] [arch:libedit:c-abi])
}
author "brendan@necessary.nu"
alternatives (
    {
        option "Stay x86-64 only on Linux."
        rejected_because "AArch64 is where a growing share of the machines running a shell now are: Graviton and Ampere servers, Apple silicon under Linux, Raspberry Pi and appliance images, and the arm64 half of every multi-arch container. A line editor that cannot be built there constrains the shell that embeds it, and the operator hit exactly that. The measured cost of the pair is two cfg arms per record, a cross-check script, and two CI matrix entries — not a port."
    }
    {
        option "Widen the existing x86-64 cfg arms to any(target_arch = \"x86_64\", target_arch = \"aarch64\")."
        rejected_because "This is the same shortcut [dec:libedit:linux-musl-target] rejected across C libraries, and it is worse across architectures, because here the numbers genuinely do move. A C library's userspace struct sigaction member order is chosen per architecture — glibc's MIPS bits/sigaction.h leads with sa_flags where the generic one leads with sa_mask — and signal numbers are the architecture's, not Linux's: measured from Debian's own cross headers, MIPS answers SIGTSTP 24 and SIGCONT 25, PA-RISC 25 and 26, Alpha and SPARC 18 and 19, against x86-64's 20 and 18. An arm inherited by a cfg edit would have written sa_flags over the first word of sa_mask inside a signal handler on any port that disagreed, with no diagnostic. One arm and one assertion per (architecture, C library) pair keeps every claim a measurement the compiler retakes."
    }
    {
        option "Accept AArch64 as compile-only, gated by the cross-check and nothing else."
        rejected_because "The standard [dec:libedit:platform-targets] set for Darwin and [dec:libedit:linux-musl-target] set for musl: a target whose shared object is never built, installed, or loaded by a C consumer is compiled, not supported. GitHub's ubuntu-24.04-arm runners are generally available and free on public repositories, which nshedit is, so the same acceptance the x86-64 targets get costs a matrix entry. There was no reason to accept less."
    }
    {
        option "Run the AArch64 acceptance under qemu-user on the x86-64 runner."
        rejected_because "Measured, not assumed: qemu-user does not present the kernel's signal semantics. nshedit-plat's the_kernel_reads_back_exactly_the_bits_the_sigset_holds sets a mask containing signal 64 and reads it back; under qemu the bit is gone, because the emulator reserves SIGRTMAX for itself. The identical x86_64-unknown-linux-musl test binary passes natively on this machine and fails under qemu-x86_64 with byte-identical values, which proves the failure is the emulator and not the guest architecture. An acceptance stage that has to carry an exception for its own runner is not evidence about the platform."
    }
)
consequences {
    accepted (
        "The supported Linux matrix is x86_64-unknown-linux-gnu, x86_64-unknown-linux-musl, aarch64-unknown-linux-gnu and aarch64-unknown-linux-musl. Every other Linux architecture, byte order, data model, x32 and Android still fail at the nshedit-plat gate. aarch64_be-unknown-linux-{gnu,musl} and aarch64-unknown-linux-gnu_ilp32 are real Rust targets that answer target_arch = \"aarch64\", so the AArch64 arms name target_endian = \"little\" and target_pointer_width = \"64\" to exclude them; target_env excludes aarch64-unknown-linux-ohos."
        "Every Linux record nshedit-plat transcribes now carries one compile-time assertion per (architecture, C library) pair, spelled separately — four for struct passwd, four for struct sigaction and sigset_t. Measured on aarch64 with gcc 14.4.0 against glibc 2.41 and Alpine's gcc 14.2.0 against musl 1.2.5, all four pairs agree exactly: struct passwd is 48 bytes at offsets 0/8/16/20/24/32/40, sigset_t is 128, struct sigaction is 152 at 0/8/136/144, struct termios is 60 with NCCS 32, and every V* subscript, terminal flag word, signal number, SA_*, SIG_*, baud code and _POSIX_VDISABLE is identical to x86-64's. Agreement is the finding rather than the premise: poisoning the AArch64 glibc block fails only the AArch64 glibc build, which was verified by doing it."
        "AArch64 takes the kernel's generic signal numbering. Its asm/signal.h carries nothing but SA_RESTORER and the stack sizes before including asm-generic/signal.h, which is the file x86-64's numbers come from too."
        "C char is unsigned on AArch64 and signed on x86-64, so core::ffi::c_char is u8 on the new pair and i8 on the old one. That is the psABI's choice, not Linux's, and it is the one measured number that moves between the two architectures. wchar_t moves with it: signed int on x86-64 Linux and on Darwin, unsigned int on AArch64 Linux under both libraries, four bytes on all of them. Nothing in the workspace needed changing — the boundary conversions already go through u8 and the wide character is already u32 — but the claim in nshedit-abi that wchar_t is \"signed on every other target this library builds for\" was false and is corrected. Recorded as [spec:nshedit:req:platform.linux-aarch64-layouts]."
        "rustix selects its linux_raw backend on both new targets. Read out of its build script's own output rather than inferred: target/aarch64-unknown-linux-{gnu,musl}/debug/build/rustix/*/run/stdout emits cargo:rustc-cfg=linux_raw. It ships syscall assembly for AArch64 as for x86-64 and falls back to libc only for the architectures it has none for, so the C library still does not change which instruction reaches the kernel."
        "ci/aarch64-cross-check.sh is the non-regression gate on the x86-64 development host: it compiles every crate and every test target for both AArch64 targets, which is what evaluates the AArch64-gated assertions. It deliberately does not run the suite. Recorded as [spec:nshedit:req:workspace.aarch64-cross-check]."
        "The Linux acceptance workflow becomes a matrix over ubuntu-latest and ubuntu-24.04-arm, for both the glibc job and the musl container job, so cargo test --workspace and conformance/run.sh run on the architecture that ships the artifact. rustlang/rust:nightly-alpine publishes an arm64 image, which was checked with docker manifest inspect. ci/musl-acceptance.sh needed no change: it gates on the host being *-linux-musl, which is architecture-neutral, and the conformance stages carry no architecture assumption. Only conformance/run.sh's target allow-list grew."
        "The header-derived checks reach AArch64's headers by the path they already used. nshedit-plat's lookup builds /usr/include/<std::env::consts::ARCH>-linux-<env> from the target rather than from uname, which on AArch64 Debian and Ubuntu is /usr/include/aarch64-linux-gnu — where every header those tests read is installed, including sys/ttydefaults.h, which is a multiarch file on both architectures and not the /usr/include/sys/ one a reader might expect. Verified in an arm64 container: all thirteen headers present, and NCCS 32, VINTR 0, VSWTC 7, VEOL2 16, SIGWINCH 28, SIGCONT 18, SIGTSTP 20, SA_ONSTACK 0x08000000, SA_RESTART 0x10000000, SIG_BLOCK 0, SIG_SETMASK 2, _POSIX_VDISABLE '\\0' and ERANGE 34 all match the transcription."
        "Cross-compiling the AArch64 musl test binaries and running them under an arm64 root is available as evidence but is not the gate. 35 of nshedit-plat's 36 tests pass that way, including every header-derived one; the 36th is the qemu signal-mask artifact above."
    )
    deferred (
        "aarch64_be, the AArch64 ILP32 ABI, OpenHarmony, the other Linux architectures, x32 and Android remain unsupported until separately specified and proven."
        "The published crates still carry the two-target matrix. A consumer resolving nshedit-plat from crates.io rather than by path needs a release; nothing in this repository can make an already-published 0.1.1 build on AArch64."
    )
}
edges {
    requires ([dec:libedit:platform-targets] [dec:libedit:linux-musl-target] [dec:libedit:platform-layer])
}
---

## Rationale

[dec:libedit:platform-targets] rejected "promise support for every target
whose operating system is Linux" and gave the reason: Linux triples disagree
on pointer width, libc records and symbols, signal layouts and numbers, C
`char` signedness, and whether Rust can emit the shared library the
compatibility product requires. Every one of those is a question with an
answer, and for AArch64 the answers are now measured rather than assumed.

Two of them are yes-it-differs. C `char` is unsigned, which changes what
`core::ffi::c_char` is; `wchar_t` follows it. The rest — pointer width, the
`struct passwd` and `struct sigaction` records, `sigset_t`, `struct termios`,
`NCCS`, the `V*` subscripts, the four flag words, the baud codes, the signal
numbers, `SA_*`, `SIG_*`, `_POSIX_VDISABLE`, `ERANGE` — are identical to
x86-64's under both C libraries, because they are the Linux kernel's and the
AArch64 psABI happens to align the same primitives the same way.

## Why the assertions are still written four times

The same argument [dec:libedit:linux-musl-target] made, with more at stake.
"They agree" is a measurement with a date on it, and the cheapest way to keep
it honest is to make the compiler retake it. Each layout has a `const` block
gated on its own `(target_arch, target_env)` pair, so building for AArch64
musl evaluates AArch64 musl's block and nothing else.

That the blocks are live, and live *separately*, was verified rather than
assumed: changing `offsetof(SigAction, flags)` from 136 to 137 in the AArch64
glibc block fails `cargo check --target aarch64-unknown-linux-gnu` and leaves
`aarch64-unknown-linux-musl` and `x86_64-unknown-linux-gnu` compiling; changing
`sizeof(SigSet)` in the AArch64 musl block fails only that one. A widened
`cfg` cannot have that property, which is the whole reason for the repetition.

The hazard this protects against is specific. The **kernel's** `struct
sigaction` orders its members handler, flags, restorer, mask. The record
`nshedit-plat` transcribes is the **C library's** userspace one, which on
x86-64 and AArch64 glibc is handler, mask, flags, restorer — and which some
glibc ports spell differently. Inheriting x86-64's offsets on a port that
disagreed would write `sa_flags` into the first word of `sa_mask` and leave
`sa_restorer` holding flag bits, at runtime, inside a signal handler, with no
diagnostic anywhere.

## Why the acceptance is arm64 hardware and not qemu

The tempting arrangement is `docker/setup-qemu-action` plus a `--platform
linux/arm64` container on the x86-64 runner, or cross-compiled static musl
binaries run under `qemu-aarch64`. Both were tried here and both are real
evidence — 35 of nshedit-plat's 36 tests pass that way against AArch64 musl's
own headers — but neither is the gate, because qemu-user does not reproduce
the kernel's signal semantics.

The failing test sets a thread signal mask containing signal 64 and reads it
back. Under qemu the bit is missing, because the emulator reserves `SIGRTMAX`
for its own use. The discriminating measurement is that the identical
`x86_64-unknown-linux-musl` test binary passes when run natively on this
machine and fails under `qemu-x86_64` with byte-identical values: same
architecture, same C library, only the emulator differs. So the failure is the
emulator's, and an acceptance stage carrying a permanent exception for its own
runner would be evidence about qemu rather than about AArch64.

`ubuntu-24.04-arm` is generally available and free on public repositories, so
the honest arrangement is also the cheap one.
