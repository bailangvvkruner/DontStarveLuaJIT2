[中文版本](README.md)

# DontStarveLuaJIT2 (32-bit Linux Dedicated Server Fork)

A performance patch that replaces the Lua 5.1 VM embedded in the *Don't Starve Together* (DST) Linux dedicated server with LuaJIT.

This repository is a **32-bit Linux (i386 / ELF32)** fork of [fesily/DontStarveLuaJIT2](https://github.com/fesily/DontStarveLuaJIT2). It only targets:

- the 32-bit DST dedicated-server process on an x86_64 Linux host,
- game layout `<game>/bin/dontstarve_dedicated_server_nullrenderer`,
- the `dst-admin-go` panel setting `bin=32`.

> This fork does not provide or maintain Windows, macOS, 64-bit Linux, or client-injection instructions. Use `linux_x86_Mod.zip` for the 32-bit Linux package; do not use upstream's `linux_Mod.zip` (x64).

## Scope and limitations

- Target DST binary: **ELF32 `EM_386`** `dontstarve_dedicated_server_nullrenderer`. The bundled signatures were generated for DST build `765779` and live in the `linux-x86` section of `Mod/signatures_server.json`.
- The 32-bit DST binary is stripped and exports no dynamic `lua*` symbols; the injector locates Lua APIs through the signature database.
- The host must support executing 32-bit ELF binaries (`ld-linux.so.2`, 32-bit glibc). `Mod/libInjector.so` and the bundled runtime libraries require at most `GLIBC_2.29`; the package ships its own 32-bit `libstdc++.so.6.0.35` in `Mod/deps/` (with a `libstdc++.so.6` symlink), so both Ubuntu 20.04 (glibc 2.31) and Debian 12 (glibc 2.36) work.
- Upstream's 64-bit `libInjector.so` requires `GLIBC_2.38` / `GLIBCXX_3.4.32` and cannot load on Ubuntu 20.04 or Debian 12. It is not usable for this fork's target environment.
- No 32-bit DST client binary is available here, so `Mod/signatures_client.json` has no `linux-x86` section and client tests are skipped.
- Back up your saves first; injection and LuaJIT carry risk.

## Package layout

`linux_x86_Mod.zip` extracts with a top-level `Mod/` directory:

```
Mod/
├── libInjector.so                    # real injector (i386; bundled 32-bit runtimes)
├── bin/linux/lib32/
│   ├── libInjector.so                # LD_PRELOAD shell (installed into game bin/lib32)
│   └── liblua51.so                   # 32-bit Lua 5.1 training/reference library
├── deps/                             # 32-bit runtimes (includes libstdc++.so.6.0.35 + .6 symlink)
├── plugins/                          # 32-bit plugins such as plugin_core_vm
├── signatures_server.json            # includes linux-x86 signatures (version 765779)
├── modinfo.lua / modmain.lua
└── install_linux.sh                  # installs the shell, rewrites the launcher, writes the marker
```

## Installation

### Option 1: manual release-package install (recommended)

1. Download `linux_x86_Mod.zip` (if the current release does not have that asset yet, use a locally built zip).
2. Copy the **contents of `Mod/`** into `<game>/mods/DontStarveLuaJit2/`; do not nest another `Mod/` inside it:

   ```bash
   mkdir -p /path/to/dst-dedicated-server/mods/DontStarveLuaJit2
   unzip -q linux_x86_Mod.zip -d /tmp/dslj-pkg
   cp -a /tmp/dslj-pkg/Mod/. /path/to/dst-dedicated-server/mods/DontStarveLuaJit2/
   ```

   Linux paths are case-sensitive. The injector scan accepts `DontStarveLuaJit2`, `DontStarveLuaJIT2`, `dontstarveluajit2`, `luajit`, `Luajit`, `Luajit2`, `workshop-3444078585`, `3444078585`, and related aliases. The installer writes a marker, so an automated install may also use another folder name.

3. Run the installer (it checks that no DST process is running first):

   ```bash
   cd /path/to/dst-dedicated-server/mods/DontStarveLuaJit2
   chmod +x install_linux.sh
   ./install_linux.sh
   ```

The installer only deploys the shell; it never migrates or deletes other files in the mod:

- Copies `bin/linux/lib32/libInjector.so` into `<game>/bin/lib32/libInjector.so`.
- Renames the original ELF `bin/dontstarve_dedicated_server_nullrenderer` to `..._1` and creates an `LD_PRELOAD` launcher:

  ```sh
  #!/bin/sh
  set -eu
  bin_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
  mod_root=/absolute/path/to/mods/DontStarveLuaJit2
  export LD_LIBRARY_PATH="$bin_dir/lib32:$mod_root/deps${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
  export LD_PRELOAD="$bin_dir/lib32/libInjector.so"
  cd "$bin_dir"
  exec "$bin_dir/dontstarve_dedicated_server_nullrenderer_1" "$@"
  ```

- Writes the absolute path of the real module to `<game>/data/unsafedata/ds_luajit_injector.path`.
- Prints `[CHECK] install OK` when the static checks pass.

### Option 2: one-line `install.sh`

The script defaults to repository `bailangvvkruner/DontStarveLuaJIT2` and asset `linux_x86_Mod.zip`:

```sh
curl -fsSL https://raw.githubusercontent.com/bailangvvkruner/DontStarveLuaJIT2/master/install.sh \
  | sh -s -- --game-dir "/path/to/dst-dedicated-server"
```

If a release does not yet publish `linux_x86_Mod.zip`, install a local zip:

```sh
curl -fsSL https://raw.githubusercontent.com/bailangvvkruner/DontStarveLuaJIT2/master/install.sh \
  | sh -s -- --package ./linux_x86_Mod.zip --game-dir "/path/to/dst-dedicated-server"
```

Common options:

| Option | Environment variable | Meaning |
|---|---|---|
| `--package PATH` | `DSJ_PACKAGE` | Install a local zip (cannot be combined with release selectors) |
| `--game-dir PATH` | `DSJ_GAME_DIR` | Skip Steam discovery and use this game root |
| `--mod-folder NAME` | `DSJ_MOD_FOLDER` | Folder under `mods`, default `DontStarveLuaJit2` |
| `--repo OWNER/NAME` | `DSJ_REPO` | GitHub repository, default `bailangvvkruner/DontStarveLuaJIT2` |
| `--tag TAG` | `DSJ_TAG` | Install an exact release tag |
| `--channel auto\|release\|preview\|pr-<N>` | `DSJ_CHANNEL` | Select mainline/preview channel, default `auto` |
| `--pr NUMBER` / `--branch NAME` | `DSJ_PR` / `DSJ_BRANCH` | Install a PR preview asset |

The script validates the zip's ELF32 layout, checks glibc compatibility, verifies the packaged installer output, and only then rewrites the launcher; a failed check does not leave a half-installed launcher.

## Using with `dst-admin-go`

`dst-admin-go` selects the game binary through `bin` in the container's `/app/dst_config`. For 32-bit mode confirm:

```ini
steamcmd=/app/steamcmd
force_install_dir=/app/dst-dedicated-server
cluster=MyDediServer
bin=32
```

`/app/dst_config` lives in the container writable layer unless you mount it; **recreating the container resets it** (for example to `bin=100`), so set `bin=32` again.

Place `Mod/` at `/app/dst-dedicated-server/mods/DontStarveLuaJit2/`, then run the installer inside the container:

```bash
docker exec dst-admin-go bash -lc \
  'cd /app/dst-dedicated-server/mods/DontStarveLuaJit2 && bash ./install_linux.sh'
```

Start the world from the panel or API. After installation, `bin/dontstarve_dedicated_server_nullrenderer` is a wrapper script and the real ELF is `bin/dontstarve_dedicated_server_nullrenderer_1`; the process shown in `screen` must still be the 32-bit binary.

### After a DST update (SteamCMD)

When SteamCMD validates `app_update 343050`, it restores `bin/dontstarve_dedicated_server_nullrenderer` to the official ELF and overwrites files under `bin/lib32`, which breaks the `LD_PRELOAD` wrapper. Rerun the installer after every game update:

```bash
docker exec dst-admin-go bash -lc \
  'cd /app/dst-dedicated-server/mods/DontStarveLuaJit2 && bash ./install_linux.sh'
```

Check the logs after restarting. If the DST binary is still build `765779`, `Mod/signatures_server.json` can be reused as is; if `version.txt` changed, regenerate the `linux-x86` section as described below.

Stop all worlds and back up saves and `Mod/` before updating. After updating and reinstalling, confirm the installer prints `[CHECK] install OK`.

### Optional: hide the mod from the server mod list

To keep `DontStarveLuaJit2` out of the server mod list (`KnownModIndex:GetServerModNames()`) while still running LuaJIT through preloading, stop the server and edit `Mod/modinfo.lua` (and `Mod/force_enable_mod.lua`):

```lua
client_only_mod    = true
server_only_mod    = false
server_filter_tags = {}
```

If you also have Workshop copies under `ugc_mods/<cluster>/<shard>/content/322330/3444078585/`, update `modinfo.lua` and `force_enable_mod.lua` there as well. Restart afterwards; the log should still contain `[luajit] Force enable mod: DontStarveLuaJit2` and `[luajit] current vm type: jit`.

## Verifying the installation

After starting the dedicated server (Master and Caves alike), check the log for:

```
Mode: 32-bit
AppVersion::GetArchitecture() x32
[luajit] current vm type: jit target vm type: jit
Online Server Started on port: 10999
```

Also inspect `<game>/data/unsafedata/ds_luajit_boot.log`; a healthy boot contains:

```
resolve: source=marker module=/app/dst-dedicated-server/mods/DontStarveLuaJit2/libInjector.so
load: OK
shell(stub): HookStartupEntry OK
```

If you use the server console, note that the mod's `luajit_surface.lua` intentionally removes `jit`/`ffi` from global `_G` (they remain available only in mod-private environments), so `print(jit)` may report `nil` or an undeclared variable. That is expected. `bit` remains visible (`print(bit)`); the authoritative check is `current vm type: jit` in the boot log.

Optional self-test:

```bash
cd /path/to/dst-dedicated-server/mods/DontStarveLuaJit2
./install_linux.sh selftest
```

## Uninstall

Stop the server first, then:

```bash
cd /path/to/dst-dedicated-server/mods/DontStarveLuaJit2
./install_linux.sh uninstall
```

This removes `<game>/bin/lib32/libInjector.so` and the marker, and restores `..._1` to the original `dontstarve_dedicated_server_nullrenderer`. You may then delete `mods/DontStarveLuaJit2`.

## Building from source (32-bit Linux)

Validated environment: Ubuntu 20.04.6 x86_64, GCC 13.1, CMake 4.4.0, Ninja 1.13.2, vcpkg `x86-linux-custom` triplet, and 32-bit multilib runtime libraries.

Requirements:

- x86_64 Linux host with 32-bit compile/runtime support (`gcc-13`, `g++-13`, `gcc-13-multilib`, `g++-13-multilib` (or equivalent multilib packages))
- Git, Python 3, pkg-config, zip/unzip, `libffi-dev`, `libpcre2-dev`, `zlib1g-dev`, `ca-certificates`
- the `vcpkg` submodule (`vcpkg.json` / `vcpkg-configuration.json` manage dependencies)
- LuaJIT sources are vendored in `3rd/luajit/`; only the `vcpkg` and `3rd/frida-gum-src` submodules need to be initialized

Build:

```bash
git clone --recurse-submodules https://github.com/bailangvvkruner/DontStarveLuaJIT2.git
cd DontStarveLuaJIT2

./vcpkg/bootstrap-vcpkg.sh -disableMetrics

cmake -S . -B build32 -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="$PWD/vcpkg/scripts/buildsystems/vcpkg.cmake" \
  -DVCPKG_TARGET_TRIPLET=x86-linux-custom \
  -DVCPKG_INSTALLED_DIR="$PWD/build32/vcpkg_installed" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_C_COMPILER=gcc-13 \
  -DCMAKE_CXX_COMPILER=g++-13 \
  -DCMAKE_C_FLAGS=-m32 \
  -DCMAKE_CXX_FLAGS=-m32 \
  -DCMAKE_ASM_FLAGS=-m32 \
  -DCMAKE_LIBRARY_PATH=/usr/lib32 \
  -DDISABLE_TRACY_FUTURE=ON

cmake --build build32 -j"$(nproc)"
cmake --install build32
```

Notes:

- The install prefix is the in-tree `Mod/`. After installation, `Mod/libInjector.so`, `Mod/plugins/`, `Mod/deps/`, and `Mod/bin/linux/lib32/` form the release package.
- On Linux, CMake automatically calls `tools/setup_frida_gum.py --arch=x86 -v 17.30.0`. If no static devkit exists under `3rd/frida-gum/_legacy_linux32/`, the script downloads `frida-gum-devkit-17.30.0-linux-x86.tar.xz` from Frida's GitHub releases. Use `DS_GITHUB_MIRRORS` or `DS_FRIDA_GUM_DEVKIT_URL` for mirrors or a local URL.
- For 32-bit builds, CMake copies the compiler's 32-bit C++ runtime (`${CMAKE_CXX_COMPILER} -m32 -print-file-name=libstdc++.so.6`) into `Mod/deps/libstdc++.so.6.0.35` and creates the `libstdc++.so.6` symlink.
- The default training library is the tracked `Mod/deps/liblua51.so` (32-bit Lua 5.1.4 DST fork); override with `-DDS_LUA51_TRAINING_LIBRARY=/path/to/liblua51.so`. A 32-bit install also copies it to `Mod/bin/linux/lib32/liblua51.so`.
- Package the release asset with:

  ```bash
  (cd /path/to/stage-parent && zip -qr linux_x86_Mod.zip Mod)
  ```

  The archive must have `Mod/modinfo.lua`, `Mod/libInjector.so`, etc. at its top level.

## Running tests

Run the offline tests after building:

```bash
ctest --test-dir build32 --output-on-failure -LE '^game_required$'
```

With a 32-bit DST dedicated server available (`GAME_DIR` pointing at the game root), run the full suite:

```bash
ctest --test-dir build32 --output-on-failure
```

In the current 32-bit environment, `plugin_client_inject_smoke` and `plugin_client_host_smoke` are skipped because no 32-bit client binary exists; the remaining game tests run once 32-bit DST is configured.

## Regenerating signatures

The `linux-x86` section of `Mod/signatures_server.json` is generated from the 32-bit training library `Mod/deps/liblua51.so` and the 32-bit DST server binary. After a DST update (when `version.txt` changes), regenerate/verify it with the built tool:

```bash
build32/tools/Creater/verify_linux_signatures \
  /path/to/Mod/deps/liblua51.so \
  /path/to/dontstarve_dedicated_server_nullrenderer_1 \
  Mod/signatures_server.json
```

- The third argument is the output JSON; existing platform sections (`linux-x64`, `windows-x64`) are preserved and `linux-x86` is updated.
- Validate an existing cache with `--check-cache`:

  ```bash
  build32/tools/Creater/verify_linux_signatures \
    /path/to/Mod/deps/liblua51.so \
    /path/to/dontstarve_dedicated_server_nullrenderer_1 \
    Mod/signatures_server.json --check-cache
  ```

- Set `DS_VERIFY_TRACE=1` for pattern/call-graph diagnostics.
- The training library must match the target 32-bit DST's GCC 9 code-generation flags (`-m32 -O2 -fPIC -fno-strict-aliasing -fstack-protector-strong -DDST -DLUA_USE_LINUX -msse2 -mfpmath=sse -U__SSE2__`), otherwise patterns may resolve to the wrong function or a non-instruction boundary.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `wrong ELF class` / `cannot execute binary file` | The host lacks 32-bit ELF support or 32-bit glibc; install the i386 runtime libraries |
| `GLIBC_2.38 not found` / `GLIBCXX_3.4.32 not found` | You are using the upstream 64-bit package; use the 32-bit `linux_x86_Mod.zip` and make sure the panel has `bin=32` |
| No LuaJIT after startup | Check that `Mod/install_linux.sh` ran, the marker points to `<game>/mods/DontStarveLuaJit2/libInjector.so`, and the boot log has `load: OK` |
| Log says `Mode: 64-bit` or `x64` | The panel still uses 64-bit mode (e.g. `bin=100`) or an old `bin64` launcher is being used; set `bin=32` in `/app/dst_config` and rerun the installer |
| Launcher reverts to the official ELF after an update | SteamCMD overwrote the wrapper; rerun `install_linux.sh` (do not mistake the old `_1` for the official binary) |
| Injection fails after a DST update | Regenerate/verify the `linux-x86` section of `Mod/signatures_server.json`; check `version.txt` against the signature version |
| `print(jit)` is unavailable in the console | The mod removes `jit`/`ffi` from `_G` by design; use the `current vm type: jit` boot log line |
| `DontStarveLuaJit2` is absent from the mod list | If hiding is enabled (`client_only_mod = true`, etc.), this is expected; the log still prints `[luajit] Force enable mod` |

## Credits and license

- Original project: [fesily/DontStarveLuaJIT2](https://github.com/fesily/DontStarveLuaJIT2)
- LuaJIT: [fesily/luajit](https://github.com/fesily/luajit) (`dontstarve` branch)
- License: see [LICENSE](LICENSE) at the repository root
