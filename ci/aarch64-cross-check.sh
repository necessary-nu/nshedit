#!/usr/bin/env bash
#
# Compile the whole workspace for both AArch64 Linux targets from the x86-64
# development host:
#
#   ./ci/aarch64-cross-check.sh
#
# AArch64 is the second supported Linux architecture, and the layouts
# nshedit-plat spells for it — struct passwd, struct sigaction, sigset_t, the
# V* subscripts and the terminal flag words — carry compile-time assertions
# that the compiler only evaluates when AArch64 is the target. This is the
# gate that keeps work done on x86-64 from breaking them.
#
# It compiles and does not run, which is where it differs from the musl
# cross-check beside it: an AArch64 binary does not execute on this host, and
# the checks that read expected values out of AArch64 headers cannot be
# answered by this host's /usr/include at all — nshedit-plat's header lookup
# asks for /usr/include/aarch64-linux-<env> by target rather than by uname
# precisely so that it fails loudly instead of quietly checking an AArch64
# transcription against x86-64's numbers. Running the suite is an AArch64
# host's job, on the arm64 leg of .github/workflows/linux.yml.

set -euo pipefail

if [[ $(uname -s) != Linux ]]; then
    printf 'aarch64 cross-check: this command is for the Linux development host\n' >&2
    exit 1
fi

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd -- "$root"

targets=(aarch64-unknown-linux-gnu aarch64-unknown-linux-musl)

for target in "${targets[@]}"; do
    if ! rustc --print target-libdir --target "$target" > /dev/null 2>&1; then
        printf 'aarch64 cross-check: install the target first: rustup target add %s\n' \
            "$target" >&2
        exit 1
    fi
done

# [spec:nshedit:req:workspace.aarch64-cross-check]
for target in "${targets[@]}"; do
    printf 'aarch64 cross-check: compiling every crate and test target for %s\n' \
        "$target"
    cargo check --workspace --all-targets --target "$target"
done

printf 'aarch64 cross-check: compiled for %s; the suite runs on an AArch64 host\n' \
    "${targets[*]}"
