#!/usr/bin/env bash
# Xcode 提供本次构建的架构集合，Release 可同时包含 Intel 与 Apple Silicon。
set -euo pipefail
export PATH="${CARGO_HOME:-$HOME/.cargo}/bin:$PATH"
cd "$SRCROOT/.."
profile=debug
cargo_profile=dev
if [[ "$CONFIGURATION" != Debug ]]; then
  profile=release
  cargo_profile=release
fi
output="$DERIVED_FILE_DIR/mokairos-cargo"
libraries=()
for arch in ${ARCHS:?Xcode ARCHS is required}; do
  case "$arch" in
    arm64) target=aarch64-apple-darwin ;;
    x86_64) target=x86_64-apple-darwin ;;
    *) echo "Unsupported macOS architecture: $arch" >&2; exit 2 ;;
  esac
  cargo build --locked -p mokairos-frb --lib --target "$target" --target-dir "$output" --profile "$cargo_profile"
  libraries+=("$output/$target/$profile/libmokairos_frb.dylib")
done

frameworks="$TARGET_BUILD_DIR/$FRAMEWORKS_FOLDER_PATH"
mkdir -p "$frameworks"
library="$frameworks/libmokairos_frb.dylib"
xcrun lipo -create "${libraries[@]}" -output "$library"
if [[ "${CODE_SIGNING_ALLOWED:-YES}" != NO ]]; then
  /usr/bin/codesign --force --sign "${EXPANDED_CODE_SIGN_IDENTITY:--}" "$library"
fi
