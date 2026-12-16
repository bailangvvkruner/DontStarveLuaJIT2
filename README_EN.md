[中文版本](README.md)

# DontStarveLuaJIT2 (32-bit Linux Dedicated Server Fork)

A performance patch that replaces the Lua 5.1 VM embedded in the *Don't Starve Together* (DST) Linux dedicated server with LuaJIT.

This repository is a **32-bit Linux (i386 / ELF32)** fork of [fesily/DontStarveLuaJIT2](https://github.com/fesily/DontStarveLuaJIT2). It only targets:

- the 32-bit DST dedicated-server process on an x86_64 Linux host;
- the game layout `<game>/bin/dontstarve_dedicated_server_nullrenderer`;
- the companion panel `dst-admin-go` mode **`bin=132`** (`BinLuaJITX86`).

> This fork does not provide or maintain Windows, macOS, 64-bit Linux, or client-injection instructions. The 32-bit Linux release asset is `linux_x86_Mod.zip`; do not use upstream's 64-bit `linux_Mod.zip`.

## Iron Rule: Hiding Mods (Clean "No Mods" Server)

The companion panel (`bailangvvkruner/dst-admin-go`) automatically applies this rule before every world start. It applies to LuaJIT and all other server-side functional mods such as Ground Cleaner Pro:

1. **Hiding != uninstalling.** Never remove the mod from `modoverrides.lua`; the server still needs it there to load `modmain.lua`.
2. **Only edit three fields in `modinfo.lua`:**
   ```lua
   client_only_mod    = true
   server_only_mod    = false
   server_filter_tags = {}
   ```
   DST's `KnownModIndex:GetServerModNames()` lists only mods whose `client_only_mod` is not true, while `LoadMods()` still loads enabled mods from `modoverrides.lua`.
3. **Only hide mods clients do not require.** Mods with `all_clients_require_mod = true` must remain visible (the panel skips them automatically).
4. **Patch every copy:** local `mods/*/modinfo.lua`, every shard's `ugc_mods/<cluster>/<shard>/content/322330/*/modinfo.lua`, and the workshop download cache.
5. **Re-apply before every world start.** Steam/panel updates overwrite `modinfo.lua`; a one-time manual edit is not a fix. The panel's `internal/service/modhide` re-applies the flags automatically and idempotently in `Start`/`StartAll`.
6. **LuaJIT hiding mechanics:** `DontStarveLuaJit2` keeps the hidden flags in `modinfo.lua`; `modmain.lua` uses `force_enable_mod.lua` / `inject_server_only_mod.lua` to register a virtual server mod with `force_enabled_server_mod = true`. The installer's `--hide` updates local and UGC copies.
7. **Verify after boot:** on both shards, `KnownModIndex:GetServerModNames()` must be empty (0 mods), while logs still contain `Loading mod:` and `[luajit] current vm type: jit`.

See `docs/mod-hiding.md` in the `dst-admin-go` repository for the full rule and verification commands.

## Scope and limitations

- Target binary: **ELF32 `EM_386`** `dontstarve_dedicated_server_nullrenderer`. Bundled signatures target DST build `765779` in the `linux-x86` section of `Mod/signatures_server.json`.
- The 32-bit DST binary is stripped and exports no dynamic `lua*` symbols; the injector locates Lua APIs through the signature database.
- The host must support executing 32-bit ELF binaries (`ld-linux.so.2`, 32-bit glibc). `Mod/libInjector.so` and bundled runtimes require at most `GLIBC_2.29`; the package ships a 32-bit `libstdc++.so.6.0.35` in `Mod/deps/` (with a `libstdc++.so.6` symlink), so Ubuntu 20.04 (glibc 2.31) and Debian 12 (glibc 2.36) work.
- Upstream's 64-bit `libInjector.so` requires `GLIBC_2.38` / `GLIBCXX_3.4.32` and cannot load on Ubuntu 20.04 or Debian 12. It is not usable here.
- No 32-bit DST client binary is available, so `Mod/signatures_client.json` has no `linux-x86` section and client tests are skipped.
- Back up your saves first; injection and LuaJIT carry risk.

## Package layout

`linux_x86_Mod.zip` extracts with a top-level `Mod/` directory:

```
Mod/
├── libInjector.so                    # real injector (i386; bundled 32-bit runtimes)
├── bin/linux/lib32/
│   ├── libInjector.so                # LD_PRELOAD shell (installed into game bin/lib32)
│   └── liblua51.so                   # 32-bit Lua 5.1 training/reference library
├── deps/                             # 32-bit runtimes (libstdc++.so.6.0.35 + .6 symlink)
├── plugins/                          # 32-bit plugins such as plugin_core_vm
├── signatures_server.json            # includes linux-x86 signatures (version 765779)
├── modinfo.lua / modmain.lua
└── install_linux.sh                  # installs shell, rewrites launcher, writes marker
```

## Installation

### Option 1: manual release-package install

1. Download `linux_x86_Mod.zip`.
2. Copy the **contents of `Mod/`** into `<game>/mods/DontStarveLuaJit2/`; do not nest another `Mod/`:

   ```bash
   mkdir -p /path/to/dst-dedicated-server/mods/DontStarveLuaJit2
   unzip -q linux_x86_Mod.zip -d /tmp/dslj-pkg
   cp -a /tmp/dslj-pkg/Mod/. /path/to/dst-dedicated-server/mods/DontStarveLuaJit2/
   ```

   Linux paths are case-sensitive. The injector accepts `DontStarveLuaJit2`, `DontStarveLuaJIT2`, `dontstarveluajit2`, `luajit`, `Luajit`, `Luajit2`, `workshop-3444078585`, `3444078585`, and related aliases; the installer writes a marker, so other folder names can also work.

3. Run the installer (it checks that no DST process is running first):

   ```bash
   cd /path/to/dst-dedicated-server/mods/DontStarveLuaJit2
   chmod +x install_linux.sh
   ./install_linux.sh
   ```

The installer only deploys the shell; it never migrates or deletes other files in the mod:

- Copies `bin/linux/lib32/libInjector.so` to `<game>/bin/lib32/libInjector.so`.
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

- Writes the absolute module path to `<game>/data/unsafedata/ds_luajit_injector.path`.
- Printing `[CHECK] install OK` means static validation passed.

### Option 2: one-line `install.sh`

Defaults to repo `bailangvvkruner/DontStarveLuaJIT2` and asset `linux_x86_Mod.zip`:

```sh
curl -fsSL https://raw.githubusercontent.com/bailangvvkruner/DontStarveLuaJIT2/master/install.sh \
  | sh -s -- --game-dir "/path/to/dst-dedicated-server"
```

Local zip install:

```sh
curl -fsSL https://raw.githubusercontent.com/bailangvvkruner/DontStarveLuaJIT2/master/install.sh \
  | sh -s -- --package ./linux_x86_Mod.zip --game-dir "/path/to/dst-dedicated-server"
```

Common options: `--package PATH` (`DSJ_PACKAGE`), `--game-dir PATH` (`DSJ_GAME_DIR`), `--mod-folder NAME`, `--repo OWNER/NAME`, `--tag TAG`, `--channel auto|release|preview|pr-<N>`, `--pr NUMBER` / `--branch NAME`. The script validates the zip ELF32 structure, dependencies (glibc) and installer output before rewriting the launcher; failure leaves no half-installed launcher.

## Using with `dst-admin-go`

Companion panel: [bailangvvkruner/dst-admin-go](https://github.com/bailangvvkruner/dst-admin-go). For 32-bit LuaJIT, configure `/app/data/dst_config` (or legacy `/app/dst_config`):

```ini
steamcmd=/app/steamcmd
force_install_dir=/app/dst-dedicated-server
cluster=MyDediServer
bin=132
```

- `bin=132` is 32-bit LuaJIT x86 (`BinLuaJITX86`); `bin=32` is stock 32-bit without injection; `bin=100` is 64-bit LuaJIT.
- The Debian 12 image bundles `/app/packages/linux_x86_Mod.zip` and `/app/install-luajit.sh`; the entrypoint auto-installs when the launcher is missing, and the panel runs `luajit.Service.Ensure()` and `modhide.Service.Hide()` before starting worlds.
- Manual install/repair:

  ```bash
  docker exec dst-admin-go bash /app/install-luajit.sh --arch 32 --hide --selftest --no-set-bin
  # repair existing install in place:
  docker exec dst-admin-go bash /app/install-luajit.sh --repair --hide --selftest --no-set-bin
  ```

- On older containers without the new panel, copy `Mod/` to `/app/dst-dedicated-server/mods/DontStarveLuaJit2/` and run `bash ./install_linux.sh`; ensure the panel mode corresponds to 32-bit LuaJIT (`bin=132` on this panel).

### After a DST update (SteamCMD)

SteamCMD `app_update 343050` restores the official ELF at `bin/dontstarve_dedicated_server_nullrenderer` and overwrites parts of `bin/lib32`, breaking the `LD_PRELOAD` wrapper. After every update rerun:

```bash
docker exec dst-admin-go bash /app/install-luajit.sh --repair --hide --selftest --no-set-bin
# or manual install:
docker exec dst-admin-go bash -lc \
  'cd /app/dst-dedicated-server/mods/DontStarveLuaJit2 && bash ./install_linux.sh'
```

Check logs after restarting: if DST is still build `765779`, `Mod/signatures_server.json` can be reused; if `version.txt` changed, regenerate the `linux-x86` section as described below. Stop worlds and back up saves + `Mod/` before updating.

## Hiding Mods (Required Iron Rule)

`DontStarveLuaJit2` ships with hidden flags:

```lua
client_only_mod    = true
server_only_mod    = false
server_filter_tags = {}
```

`force_enable_mod.lua` also registers a virtual server mod (`DontStarveLuaJIT2-Server`) with `client_only_mod = true`, `server_only_mod = false`, `server_filter_tags = modinfo.server_filter_tags`, and `force_enabled_server_mod = true` through `inject_server_only_mod.lua`. Other server functional mods (e.g. `workshop-3757274642` Ground Cleaner Pro) must be hidden the same way:

- never remove the mod from `modoverrides.lua`;
- patch local `mods/`, `ugc_mods/MyDediServer/{Master,Caves}/content/322330/*`, and `/app/mod/steamapps/workshop/content/322330/*` cache;
- re-apply before every world start (the panel automates this; see `dst-admin-go/docs/mod-hiding.md`);
- after boot `KnownModIndex:GetServerModNames()` must be empty while logs still show `Loading mod:`.

## Verifying the installation

Check logs after starting the dedicated server (Master/Caves):

```text
Mode: 32-bit
AppVersion::GetArchitecture() x32
[luajit] current vm type: jit target vm type: jit
Online Server Started on port: 10999
```

Also check `<game>/data/unsafedata/ds_luajit_boot.log`:

```text
resolve: source=marker module=/app/dst-dedicated-server/mods/DontStarveLuaJit2/libInjector.so
load: OK
shell(stub): HookStartupEntry OK
```

Verify the hidden mod list via either shard's screen console:

```lua
local t=KnownModIndex:GetServerModNames()
local n=0
for _ in pairs(t) do n=n+1 end
print("MODTEST mods="..n.." list="..table.concat(t,","))
```

Expected: `MODTEST mods=0 list=`. Note `luajit_surface.lua` intentionally removes `jit`/`ffi` from `_G`, so `print(jit)` in the console may be `nil` or an undeclared error; `bit` remains visible. Trust the log line `current vm type: jit`.

## Uninstall

Stop the server first:

```bash
cd /path/to/dst-dedicated-server/mods/DontStarveLuaJit2
./install_linux.sh uninstall
```

The script removes `<game>/bin/lib32/libInjector.so` and the marker, and restores `..._1` as the original `dontstarve_dedicated_server_nullrenderer`. Then delete `mods/DontStarveLuaJit2`, clean up the `ugc_mods/.../3444078585` copies, and set the panel `bin` back to `32` if desired.

## Building from source (32-bit Linux)

Validated environment: Ubuntu 20.04.6 x86_64, GCC 13.1, CMake 4.4.0, Ninja 1.13.2, vcpkg `x86-linux-custom` triplet, 32-bit multilib runtimes.

Dependencies: x86_64 Linux with 32-bit compile/run support (`gcc-13`, `g++-13`, multilib), Git, Python 3, pkg-config, zip/unzip, `libffi-dev`, `libpcre2-dev`, `zlib1g-dev`, `ca-certificates`, and the `vcpkg` submodule. LuaJIT source is vendored under `3rd/luajit/`; initialize the `vcpkg` and `3rd/frida-gum-src` submodules.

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

- Install prefix is the in-tree `Mod/`; after install, `Mod/libInjector.so`, `Mod/plugins/`, `Mod/deps/`, `Mod/bin/linux/lib32/` are ready to package.
- On Linux CMake runs `tools/setup_frida_gum.py --arch=x86 -v 17.30.0`; if `3rd/frida-gum/_legacy_linux32/` is absent it downloads `frida-gum-devkit-17.30.0-linux-x86.tar.xz`, configurable via `DS_GITHUB_MIRRORS` / `DS_FRIDA_GUM_DEVKIT_URL`.
- CMake copies the compiler's 32-bit C++ runtime from `${CMAKE_CXX_COMPILER} -m32 -print-file-name=libstdc++.so.6` into `Mod/deps/libstdc++.so.6.0.35` and creates a symlink.
- Default training library is the tracked 32-bit Lua 5.1.4 DST `Mod/deps/liblua51.so`, overridable with `-DDS_LUA51_TRAINING_LIBRARY=/path/to/liblua51.so`; the 32-bit installer also copies it to `Mod/bin/linux/lib32/liblua51.so`.
- Package:

  ```bash
  (cd /path/to/stage-parent && zip -qr linux_x86_Mod.zip Mod)
  ```

  The zip must have `Mod/modinfo.lua`, `Mod/libInjector.so`, etc. at top level.

## Running tests

```bash
# Offline tests
ctest --test-dir build32 --output-on-failure -LE '^game_required$'

# Full suite with a 32-bit DST dedicated server (GAME_DIR points to game root)
ctest --test-dir build32 --output-on-failure
```

Client tests `plugin_client_inject_smoke` / `plugin_client_host_smoke` are skipped because no 32-bit client binary exists; the remaining game tests run once a 32-bit DST server is configured.

## Regenerating signatures

The `linux-x86` section of `Mod/signatures_server.json` is generated from the 32-bit training library `Mod/deps/liblua51.so` and the 32-bit DST server binary. After a DST update (when `version.txt` changes), regenerate/verify:

```bash
build32/tools/Creater/verify_linux_signatures \
  /path/to/Mod/deps/liblua51.so \
  /path/to/dontstarve_dedicated_server_nullrenderer_1 \
  Mod/signatures_server.json
```

- The third argument is the output JSON path; existing platform sections (`linux-x64`, `windows-x64`) are preserved and `linux-x86` is updated.
- Check cache with `--check-cache`.
- Debug with `DS_VERIFY_TRACE=1`.
- The training library must match the target 32-bit DST GCC 9 codegen flags (`-m32 -O2 -fPIC -fno-strict-aliasing -fstack-protector-strong -DDST -DLUA_USE_LINUX -msse2 -mfpmath=sse -U__SSE2__`), otherwise signatures may match wrong functions or non-instruction boundaries.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `wrong ELF class` / `cannot execute binary file` | Host lacks 32-bit ELF support or 32-bit glibc; install i386 runtime libraries |
| `GLIBC_2.38 not found` / `GLIBCXX_3.4.32 not found` | You used upstream's 64-bit package; use `linux_x86_Mod.zip` and panel `bin=132` |
| No LuaJIT effect after start | Check `Mod/install_linux.sh` ran, marker points to `<game>/mods/DontStarveLuaJit2/libInjector.so`, and logs show `load: OK` |
| Log shows `Mode: 64-bit` or `x64` | Panel still uses 64-bit mode (e.g. `bin=100`) or old `bin64` launcher; set `bin=132` in `/app/data/dst_config` and reinstall/repair |
| Launcher reverts to official ELF after game update | SteamCMD overwrote wrapper; run `install-luajit.sh --repair --hide --selftest --no-set-bin`; do not treat old `_1` as official binary |
| Injection fails after DST update | Regenerate/verify `Mod/signatures_server.json` `linux-x86` section; check `version.txt` vs signature version |
| `print(jit)` unavailable in console | Mod removes `jit`/`ffi` from `_G` by design; check log `current vm type: jit` |
| `DontStarveLuaJit2` or other server mods appear in mod list | Hidden flags overwritten/not applied; follow the iron rule, patch all modinfo copies, restart world to auto-hide |
| Real server cannot find mod or `libstdc++` after `install_linux.sh` | Launcher embedded `mod_root`; never test installer on hardlinked copies; repair with `install-luajit.sh --repair` or rerun `install_linux.sh` |

## Credits and license

- Original project: [fesily/DontStarveLuaJIT2](https://github.com/fesily/DontStarveLuaJIT2)
- LuaJIT: [fesily/luajit](https://github.com/fesily/luajit) (`dontstarve` branch)
- Companion panel: [bailangvvkruner/dst-admin-go](https://github.com/bailangvvkruner/dst-admin-go)
- License: [LICENSE](LICENSE)
