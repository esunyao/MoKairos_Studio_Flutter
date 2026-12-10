#!/usr/bin/env bash
# 从任意工作目录运行。默认生成原生 Debug 库与 Web Release 产物。
set -euo pipefail
cd "$(dirname "$0")/.."
mode=${1:-all}
case "$mode" in all|native|web) ;; *) echo "Usage: bash tool/build_rust.sh [all|native|web] [web-root]" >&2; exit 2 ;; esac

if [[ "$mode" != web ]]; then
  cargo build --locked -p mokairos-frb --lib
fi
if [[ "$mode" != native ]]; then
  output=${2:-web}
  [[ "$output" = /* ]] || output="$PWD/$output"
  crate=rust/crates/mokairos-frb
  # wasm-pack 也会读取 workspace metadata，先确保锁文件可直接使用。
  cargo metadata --locked --format-version 1 --filter-platform wasm32-unknown-unknown >/dev/null
  # 保留 wasm-bindgen 用来识别目标特性的 custom section。
  export CARGO_PROFILE_RELEASE_STRIP=none
  unset CARGO_ENCODED_RUSTFLAGS
  command -v wasm-pack >/dev/null
  if rustup toolchain list | grep -q '^nightly-'; then
    flutter_rust_bridge_codegen build-web --release --rust-root "$crate" --output "$output" \
      --wasm-pack-rustflags=-Ctarget-feature=-atomics --cargo-build-args=--locked
  else
    # FRB 2.13.0 的 build-web 固定传入 -Z build-std；stable 使用已安装的 wasm 标准库。
    RUSTFLAGS= wasm-pack build "$crate" --release --no-opt --target no-modules --no-typescript \
      --out-dir "$output/pkg" --out-name mokairos_frb -- --locked
  fi
  test -s "$output/pkg/mokairos_frb.js"
  test -s "$output/pkg/mokairos_frb_bg.wasm"
fi
