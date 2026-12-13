#!/usr/bin/env bash
set -euo pipefail

# Cross-compiles libzqr_t1, libzqr_t2, libzqr_t3 (7 static .a + 3 Linux GNU .so,
# ReleaseFast, -Denable-png=false for 0-dependency cross-compilation) and packs
# ALL 10 targets + include/zqr.h into ONE unified archive:
#   dist/v<VERSION>/libzqr-v<VERSION>.tar.gz
#
# Usage:
#   cd ~/z-libqr && bash scripts/build-release.sh

VERSION="$(grep '\.version' build.zig.zon | sed -E 's/.*"([^"]+)".*/\1/')"
TAG="v${VERSION}"
DIST_DIR="dist/${TAG}"

STATIC_TARGETS=(
  "x86_64-linux-musl"
  "aarch64-linux-musl"
  "riscv64-linux-musl"
  "aarch64-macos"
  "x86_64-macos"
  "x86_64-freebsd"
  "aarch64-freebsd"
)

DYNAMIC_TARGETS=(
  "x86_64-linux-gnu"
  "aarch64-linux-gnu"
  "riscv64-linux-gnu"
)

rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR"
STAGE="${DIST_DIR}/stage"
mkdir -p "${STAGE}/lib" "${STAGE}/include"

TOTAL_START=$SECONDS
echo "=== Building libzqr ${TAG} (3 tiers x 7 static .a + 3 Linux .so, ReleaseFast, standalone) ==="

for target in "${STATIC_TARGETS[@]}"; do
  echo "--> [${target}] Building libzqr_t{1,2,3}.a..."
  PREFIX="${DIST_DIR}/p-${target}"
  rm -rf "${PREFIX}"
  zig build install \
    -Dtarget="${target}" \
    -Doptimize=ReleaseFast \
    -Dlinkage=static \
    -Denable-png=false \
    --prefix "${PREFIX}"
  mkdir -p "${STAGE}/lib/${target}"
  cp -a "${PREFIX}/lib"/libzqr_t*.a "${STAGE}/lib/${target}/"
  cp -a "${PREFIX}/include/zqr.h" "${STAGE}/include/"
  rm -rf "${PREFIX}"
done

for target in "${DYNAMIC_TARGETS[@]}"; do
  echo "--> [${target}] Building libzqr_t{1,2,3}.so..."
  PREFIX="${DIST_DIR}/p-${target}"
  rm -rf "${PREFIX}"
  zig build install \
    -Dtarget="${target}" \
    -Doptimize=ReleaseFast \
    -Dlinkage=dynamic \
    -Denable-png=false \
    --prefix "${PREFIX}"
  mkdir -p "${STAGE}/lib/${target}"
  cp -a "${PREFIX}/lib"/libzqr_t*.so* "${STAGE}/lib/${target}/"
  rm -rf "${PREFIX}"
done

OUT="${DIST_DIR}/libzqr-${TAG}.tar.gz"
tar -czf "${OUT}" -C "${STAGE}" include lib
rm -rf "${STAGE}"

(
  cd "${DIST_DIR}"
  sha256sum "libzqr-${TAG}.tar.gz" > SHA256SUMS.txt
)
cat "${DIST_DIR}/SHA256SUMS.txt"

ELAPSED=$((SECONDS - TOTAL_START))
echo "OK: ${OUT} ($(du -h "${OUT}" | awk '{print $1}'), ${ELAPSED}s)"
