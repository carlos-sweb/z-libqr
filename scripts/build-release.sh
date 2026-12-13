#!/usr/bin/env bash
set -euo pipefail

# Cross-compiles libzqr_t1, libzqr_t2, libzqr_t3 (9 static + 5 dynamic targets,
# ReleaseFast, pure-Zig PNG enabled via z-png with 0 C dependencies) and packs
# ALL targets + include/zqr.h into ONE unified archive:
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

WINDOWS_TARGETS=(
  "x86_64-windows-gnu"
  "aarch64-windows-gnu"
)

rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR"
STAGE="${DIST_DIR}/stage"
mkdir -p "${STAGE}/lib" "${STAGE}/include"

TOTAL_START=$SECONDS
echo "=== Building libzqr ${TAG} (3 tiers x 9 static + 5 dynamic, pure-Zig PNG enabled) ==="

for target in "${STATIC_TARGETS[@]}"; do
  echo "--> [${target}] Building libzqr_t{1,2,3}.a..."
  PREFIX="${DIST_DIR}/p-${target}"
  rm -rf "${PREFIX}"
  zig build install \
    -Dtarget="${target}" \
    -Doptimize=ReleaseFast \
    -Dlinkage=static \
    -Denable-png=true \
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
    -Denable-png=true \
    --prefix "${PREFIX}"
  mkdir -p "${STAGE}/lib/${target}"
  cp -a "${PREFIX}/lib"/libzqr_t*.so* "${STAGE}/lib/${target}/"
  rm -rf "${PREFIX}"
done

for target in "${WINDOWS_TARGETS[@]}"; do
  echo "--> [${target}] Building static zqr_t{1,2,3}.lib..."
  PREFIX="${DIST_DIR}/p-${target}-static"
  rm -rf "${PREFIX}"
  zig build install \
    -Dtarget="${target}" \
    -Doptimize=ReleaseFast \
    -Dlinkage=static \
    -Denable-png=true \
    --prefix "${PREFIX}"
  mkdir -p "${STAGE}/lib/${target}"
  cp -a "${PREFIX}/lib"/*zqr_t* "${STAGE}/lib/${target}/"
  rm -rf "${PREFIX}"

  echo "--> [${target}] Building dynamic zqr_t{1,2,3}.dll..."
  PREFIX="${DIST_DIR}/p-${target}-dyn"
  rm -rf "${PREFIX}"
  zig build install \
    -Dtarget="${target}" \
    -Doptimize=ReleaseFast \
    -Dlinkage=dynamic \
    -Denable-png=true \
    --prefix "${PREFIX}"
  mkdir -p "${STAGE}/lib/${target}-shared"
  [ -d "${PREFIX}/bin" ] && cp -a "${PREFIX}/bin"/*zqr_t* "${STAGE}/lib/${target}-shared/" || true
  [ -d "${PREFIX}/lib" ] && cp -a "${PREFIX}/lib"/*zqr_t* "${STAGE}/lib/${target}-shared/" || true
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
