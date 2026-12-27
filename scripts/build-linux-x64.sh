#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ANDROID_DIR="${ANDROID_NODE_DIR:-$ROOT_DIR/../antigravity-android-node}"
OUT_DIR="${OUT_DIR:-$ROOT_DIR/dist/atmosphere-linux-x64}"
BUILD_TMP="${BUILD_TMP:-/tmp/atmosphere-x64-build}"

mkdir -p "$OUT_DIR/bin" "$OUT_DIR/lib" "$BUILD_TMP"

echo "==> [1/4] Fetching official Linux x64 agy binary..."
MANIFEST="$(curl -fsSL "https://antigravity-cli-auto-updater-974169037036.us-central1.run.app/manifests/linux_amd64.json")"
AGY_VER="$(echo "$MANIFEST" | jq -r '.version')"
AGY_URL="$(echo "$MANIFEST" | jq -r '.url')"
AGY_SHA512="$(echo "$MANIFEST" | jq -r '.sha512')"
mkdir -p "$BUILD_TMP/agy"
curl -fsSL "$AGY_URL" -o "$BUILD_TMP/agy/payload"
echo "${AGY_SHA512}  $BUILD_TMP/agy/payload" | sha512sum -c -
if [[ "$AGY_URL" == *.tar.gz* ]]; then
  tar -xzf "$BUILD_TMP/agy/payload" -C "$BUILD_TMP/agy"
  AGY_BIN="$(find "$BUILD_TMP/agy" -maxdepth 2 -type f \( -name "antigravity" -o -name "agy" \) | head -n 1)"
  cp "$AGY_BIN" "$OUT_DIR/bin/agy"
else
  cp "$BUILD_TMP/agy/payload" "$OUT_DIR/bin/agy"
fi
chmod 755 "$OUT_DIR/bin/agy"
echo "    agy v$AGY_VER ready"

echo "==> [2/4] Building cloudflared (linux/amd64)..."
if [[ ! -d "$BUILD_TMP/cloudflared" ]]; then
  git clone --depth 1 https://github.com/cloudflare/cloudflared.git "$BUILD_TMP/cloudflared"
fi
(
  cd "$BUILD_TMP/cloudflared"
  CGO_ENABLED=0 GOOS=linux GOARCH=amd64 \
    go build -trimpath -ldflags="-s -w" \
    -o "$OUT_DIR/bin/cloudflared" \
    ./cmd/cloudflared
)
chmod 755 "$OUT_DIR/bin/cloudflared"

echo "==> [3/4] Building llama-server + ggml-rpc-server (linux/x86_64)..."
if [[ ! -d "$BUILD_TMP/llama.cpp" ]]; then
  git clone --depth 1 https://github.com/ggml-org/llama.cpp.git "$BUILD_TMP/llama.cpp"
fi
cmake -S "$BUILD_TMP/llama.cpp" -B "$BUILD_TMP/llama-build" \
  -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_SHARED_LIBS=ON \
  -DGGML_BACKEND_DL=ON \
  -DGGML_NATIVE=OFF \
  -DGGML_RPC=ON \
  -DGGML_OPENCL=OFF \
  -DGGML_VULKAN=OFF \
  -DLLAMA_CURL=OFF \
  -DLLAMA_BUILD_TESTS=OFF \
  -DLLAMA_BUILD_EXAMPLES=OFF \
  -DLLAMA_BUILD_SERVER=ON
cmake --build "$BUILD_TMP/llama-build" --target llama-server -j"$(nproc)"
cmake --build "$BUILD_TMP/llama-build" --target ggml-rpc-server -j"$(nproc)" || \
  cmake --build "$BUILD_TMP/llama-build" --target rpc-server -j"$(nproc)"

LLAMA_BIN="$(find "$BUILD_TMP/llama-build" -type f -name "llama-server" | head -n 1)"
cp "$LLAMA_BIN" "$OUT_DIR/bin/llama-server"
RPC_BIN="$(find "$BUILD_TMP/llama-build" -type f \( -name "ggml-rpc-server" -o -name "rpc-server" \) | head -n 1 || true)"
if [[ -n "$RPC_BIN" ]]; then
  cp "$RPC_BIN" "$OUT_DIR/bin/ggml-rpc-server"
  chmod 755 "$OUT_DIR/bin/ggml-rpc-server"
fi
find "$BUILD_TMP/llama-build/bin" -maxdepth 1 -type f -name "lib*.so*" -exec cp -L {} "$OUT_DIR/lib/" \;
chmod 755 "$OUT_DIR/bin/llama-server"

echo "==> [4/4] Building atmosphere-engine (linux/x86_64, portable)..."
if [[ -d "$ANDROID_DIR/native/atmosphere-engine" ]]; then
  cmake -S "$ANDROID_DIR/native/atmosphere-engine" -B "$BUILD_TMP/atmosphere-engine-build" \
    -DCMAKE_BUILD_TYPE=Release \
    -DAGY_PORTABLE=ON
  cmake --build "$BUILD_TMP/atmosphere-engine-build" --target atmosphere-engine -j"$(nproc)"
  cp "$BUILD_TMP/atmosphere-engine-build/atmosphere-engine" "$OUT_DIR/bin/atmosphere-engine"
  chmod 755 "$OUT_DIR/bin/atmosphere-engine"
else
  echo "    WARNING: $ANDROID_DIR/native/atmosphere-engine not found; skipping."
fi

cat > "$OUT_DIR/manifest.json" <<EOF
{
  "platform": "linux-x86_64",
  "agy_version": "${AGY_VER}",
  "built_at": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
  "binaries": [
    "bin/agy",
    "bin/cloudflared",
    "bin/llama-server",
    "bin/ggml-rpc-server",
    "bin/atmosphere-engine"
  ]
}
EOF

echo "==> Packaging tarball..."
tar -C "$ROOT_DIR/dist" -cJf "$ROOT_DIR/dist/atmosphere-linux-x64.tar.xz" "atmosphere-linux-x64"
ls -lh "$ROOT_DIR/dist/atmosphere-linux-x64.tar.xz" "$OUT_DIR/bin/"
