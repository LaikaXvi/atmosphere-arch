# Atmosphere Arch Linux x86_64

Rebuilds Atmosphere's Android native binaries into portable **Linux `x86_64`** binaries and packages them for an **Arch Linux**-based distro (`pacman` package + `archiso` overlay).

## What Gets Rebuilt vs. Installed from Arch
| Component | Source |
|---|---|
| `agy` | Official `linux_x64` binary (SHA-512 verified) |
| `cloudflared` | Built from source (`GOOS=linux GOARCH=amd64`) |
| `llama-server` + `ggml-rpc-server` | Built from `ggml-org/llama.cpp` (`x86_64`, `GGML_RPC=ON`, portable) |
| `atmosphere-engine` | Rebuilt from `antigravity-android-node/native/atmosphere-engine` (`-DAGY_PORTABLE=ON`) |
| `python`, `ffmpeg`, `espeak-ng`, `jq`, `sqlite`, `curl`, `zstd` | Installed directly from Arch repos (no custom rebuild needed) |

## Quick Start (on Linux / Arch)
1. **Build the Linux `x86_64` binaries:**
   ```bash
   ANDROID_NODE_DIR=../antigravity-android-node ./scripts/build-linux-x64.sh
   ```
   Outputs `dist/atmosphere-linux-x64.tar.xz`.
2. **Build the Arch package (`.pkg.tar.zst`):**
   ```bash
   cp dist/atmosphere-linux-x64.tar.xz arch/
   cd arch && makepkg -f --skipchecksums
   sudo pacman -U atmosphere-node-*.pkg.tar.zst
   ```
3. **Roll into an `archiso` image:**
   - Copy `releng` profile: `cp -r /usr/share/archiso/configs/releng/ ./my-iso`
   - Append `archiso/packages.extra.x86_64` to `my-iso/packages.x86_64`
   - Copy `archiso/airootfs/usr/local/bin/atmosphere-check` into `my-iso/airootfs/usr/local/bin/`
   - Add a local pacman repo containing `atmosphere-node-*.pkg.tar.zst` to `my-iso/pacman.conf`
   - Run `sudo mkarchiso -v -w /tmp/archiso-work -o ./iso-out ./my-iso`

## Verify
```bash
atmosphere-check
```
