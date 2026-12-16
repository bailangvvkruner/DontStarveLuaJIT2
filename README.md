[English](README_EN.md)

# DontStarveLuaJIT2（32 位 Linux 专用服务器分支）

将 *Don't Starve Together*（DST）Linux 专用服务器内置的 Lua 5.1 虚拟机替换为 LuaJIT 的性能补丁。

本仓库是 [fesily/DontStarveLuaJIT2](https://github.com/fesily/DontStarveLuaJIT2) 的 **32 位 Linux（i386 / ELF32）** 分支，只面向：

- Linux x86_64 主机上的 32 位 DST 专用服务器进程；
- 游戏布局 `<game>/bin/dontstarve_dedicated_server_nullrenderer`；
- 配套面板 `dst-admin-go` 的 **`bin=132`**（`BinLuaJITX86`）。

> 本分支不提供也不维护 Windows、macOS、64 位 Linux 或客户端注入说明。32 位 Linux 包资产名为 `linux_x86_Mod.zip`，不要使用上游 64 位 `linux_Mod.zip`。

## 铁律：隐藏模组（纯净无 mod）

配套面板（`bailangvvkruner/dst-admin-go`）会在每次启动世界前自动执行以下规则；无论是 LuaJIT 还是地面清理 Pro 等服务器功能模组，都必须遵守：

1. **隐藏 ≠ 卸载**：禁止从 `modoverrides.lua` 删除模组；服务器仍需按 `modoverrides.lua` 加载 `modmain.lua`。
2. **只改 `modinfo.lua` 三个字段**：
   ```lua
   client_only_mod    = true
   server_only_mod    = false
   server_filter_tags = {}
   ```
   DST 的 `KnownModIndex:GetServerModNames()` 只显示 `client_only_mod` 不为 true 的模组；`LoadMods()` 仍会加载 `modoverrides.lua` 中启用的模组。
3. **只隐藏客户端不需要下载的模组**：`all_clients_require_mod = true` 的模组必须保持可见（面板会自动跳过）。
4. **覆盖所有副本**：本地 `mods/*/modinfo.lua`、每个分片的 `ugc_mods/<cluster>/<shard>/content/322330/*/modinfo.lua`、工坊下载缓存都要同步修改。
5. **每次启动前重新应用**：Steam/面板更新或重新下载会覆盖 `modinfo.lua`；手动改一次不算修好。面板 `internal/service/modhide` 会在 `Start`/`StartAll` 启动前自动、幂等地重新应用。
6. **LuaJIT 的隐藏机制**：`DontStarveLuaJit2` 的 `modinfo.lua` 保持隐藏字段，`modmain.lua` 通过 `force_enable_mod.lua` / `inject_server_only_mod.lua` 创建虚拟服务器模组强启；安装脚本的 `--hide` 会同步处理本地和 UGC 副本。
7. **启动后必须验证**：两个分片控制台 `KnownModIndex:GetServerModNames()` 返回空（0 个），同时日志仍有 `Loading mod:` 与 `[luajit] current vm type: jit`。

完整说明见 `dst-admin-go` 仓库的 `docs/mod-hiding.md`。

## 适用范围与限制

- 目标二进制：ELF32 `EM_386` 的 `dontstarve_dedicated_server_nullrenderer`；内置特征码针对 DST build `765779`，位于 `Mod/signatures_server.json` 的 `linux-x86` 段。
- 32 位 DST 二进制已 strip 且不导出 `lua*` 动态符号，注入器通过特征码数据库定位 Lua API。
- 主机需支持执行 32 位 ELF（`ld-linux.so.2`、32 位 glibc）。`Mod/libInjector.so` 及随包运行库最高需要 `GLIBC_2.29`；包内 `Mod/deps/` 自带 32 位 `libstdc++.so.6.0.35` 及 `.6` 软链，Ubuntu 20.04（glibc 2.31）与 Debian 12（glibc 2.36）均可运行。
- 上游 64 位 `libInjector.so` 需要 `GLIBC_2.38` / `GLIBCXX_3.4.32`，无法在 Ubuntu 20.04/Debian 12 加载，不适用于本分支环境。
- 没有 32 位客户端二进制，不生成 `Mod/signatures_client.json` 的 `linux-x86` 段，客户端测试跳过。
- 请先备份存档，任何注入/模组都有风险。

## 发布包结构

`linux_x86_Mod.zip` 解压后顶层为 `Mod/`：

```text
Mod/
├── libInjector.so                    # 真实注入模块（i386，随包 32 位运行库）
├── bin/linux/lib32/
│   ├── libInjector.so                # LD_PRELOAD 薄壳（安装到 <game>/bin/lib32）
│   └── liblua51.so                   # 32 位 Lua 5.1 训练/参考库
├── deps/                             # 32 位运行库（含 libstdc++.so.6.0.35 及 .6 软链）
├── plugins/                          # 32 位插件（如 plugin_core_vm）
├── signatures_server.json            # 含 linux-x86 特征码（version 765779）
├── modinfo.lua / modmain.lua
└── install_linux.sh                  # 安装 shell、改写启动器、写 marker
```

## 安装

### 方法一：发布包手动安装

1. 下载 `linux_x86_Mod.zip`。
2. 将 `Mod/` **内容**复制到 `<game>/mods/DontStarveLuaJit2/`，不要多套一层 `Mod/Mod`：

   ```bash
   mkdir -p /path/to/dst-dedicated-server/mods/DontStarveLuaJit2
   unzip -q linux_x86_Mod.zip -d /tmp/dslj-pkg
   cp -a /tmp/dslj-pkg/Mod/. /path/to/dst-dedicated-server/mods/DontStarveLuaJit2/
   ```

   Linux 路径大小写敏感；注入器扫描接受 `DontStarveLuaJit2`、`DontStarveLuaJIT2`、`dontstarveluajit2`、`luajit`、`Luajit`、`Luajit2`、`workshop-3444078585`、`3444078585` 等目录名，安装脚本会写 marker，因此也可使用其它目录名。

3. 运行安装脚本（会检查当前没有运行中的 DST 进程）：

   ```bash
   cd /path/to/dst-dedicated-server/mods/DontStarveLuaJit2
   chmod +x install_linux.sh
   ./install_linux.sh
   ```

脚本只部署“壳”，不迁移或删除 mod 内其它文件：

- 复制 `bin/linux/lib32/libInjector.so` 到 `<game>/bin/lib32/libInjector.so`。
- 把原始 ELF `bin/dontstarve_dedicated_server_nullrenderer` 重命名为 `..._1`，生成 `LD_PRELOAD` 启动脚本：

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

- 把真实模块绝对路径写入 `<game>/data/unsafedata/ds_luajit_injector.path`。
- 输出 `[CHECK] install OK` 表示静态检查通过。

### 方法二：`install.sh` 一行安装

默认仓库 `bailangvvkruner/DontStarveLuaJIT2`，默认资产 `linux_x86_Mod.zip`：

```sh
curl -fsSL https://raw.githubusercontent.com/bailangvvkruner/DontStarveLuaJIT2/master/install.sh \
  | sh -s -- --game-dir "/path/to/dst-dedicated-server"
```

本地 zip 安装（Release 未发布时）：

```sh
curl -fsSL https://raw.githubusercontent.com/bailangvvkruner/DontStarveLuaJIT2/master/install.sh \
  | sh -s -- --package ./linux_x86_Mod.zip --game-dir "/path/to/dst-dedicated-server"
```

常用选项：`--package PATH`（`DSJ_PACKAGE`）、`--game-dir PATH`（`DSJ_GAME_DIR`）、`--mod-folder NAME`、`--repo OWNER/NAME`、`--tag TAG`、`--channel auto|release|preview|pr-<N>`、`--pr NUMBER` / `--branch NAME`。脚本会先校验 ELF32 结构、依赖（glibc）和安装脚本输出，再改写启动器；失败不会留下半安装启动器。

## 与 `dst-admin-go` 配合

配套面板是 [bailangvvkruner/dst-admin-go](https://github.com/bailangvvkruner/dst-admin-go)。使用 32 位 LuaJIT 时配置（`/app/data/dst_config` 或旧版 `/app/dst_config`）：

```ini
steamcmd=/app/steamcmd
force_install_dir=/app/dst-dedicated-server
cluster=MyDediServer
bin=132
```

- `bin=132` 是 32 位 LuaJIT x86（`BinLuaJITX86`）；`bin=32` 是未注入的 32 位官方服务器，`bin=100` 是 64 位 LuaJIT。
- 新版 Debian 12 镜像内置 `/app/packages/linux_x86_Mod.zip` 与 `/app/install-luajit.sh`，入口脚本在启动器缺失时会自动安装；面板启动世界前会执行 `luajit.Service.Ensure()` 和 `modhide.Service.Hide()`。
- 手动安装/修复命令：

  ```bash
  docker exec dst-admin-go bash /app/install-luajit.sh --arch 32 --hide --selftest --no-set-bin
  # 已有安装时原地修复：
  docker exec dst-admin-go bash /app/install-luajit.sh --repair --hide --selftest --no-set-bin
  ```

- 旧容器若没有新版面板，仍可复制 `Mod/` 到 `/app/dst-dedicated-server/mods/DontStarveLuaJit2/` 并执行 `bash ./install_linux.sh`；记得把 `bin` 设为 `132`（旧面板不支持时再视情况处理）。

### 游戏更新（SteamCMD）后的处理

SteamCMD 校验 `app_update 343050` 时会把 `bin/dontstarve_dedicated_server_nullrenderer` 恢复为官方 ELF，并覆盖 `bin/lib32` 下部分文件，导致 `LD_PRELOAD` 包装失效。每次更新后必须重新运行：

```bash
docker exec dst-admin-go bash /app/install-luajit.sh --repair --hide --selftest --no-set-bin
# 或手动安装方式：
docker exec dst-admin-go bash -lc \
  'cd /app/dst-dedicated-server/mods/DontStarveLuaJit2 && bash ./install_linux.sh'
```

再次启动后检查日志：若 DST 二进制版本仍为 `765779`，`Mod/signatures_server.json` 可直接使用；若 `version.txt` 变化，需按下面“特征码重新生成”更新 `linux-x86` 段。更新前先停止世界并备份存档与 `Mod/`。

## 隐藏模组（必读铁律）

`DontStarveLuaJit2` 默认使用隐藏配置：

```lua
client_only_mod    = true
server_only_mod    = false
server_filter_tags = {}
```

`force_enable_mod.lua` 还会把 `force_enable_mod.lua` 中对应的虚拟模组信息改为 `client_only_mod = true` / `server_only_mod = false` 并设置 `server_filter_tags = modinfo.server_filter_tags`，通过 `inject_server_only_mod.lua` 创建虚拟服务器模组强制加载。其它服务器功能模组（例如 `workshop-3757274642` 地面清理 Pro）也按同一铁律隐藏：

- 不能从 `modoverrides.lua` 删除模组；
- 必须覆盖本地 `mods/`、`ugc_mods/MyDediServer/{Master,Caves}/content/322330/*` 以及 `/app/mod/steamapps/workshop/content/322330/*` 缓存；
- 每次启动世界前重新应用（面板已自动化，见 `dst-admin-go/docs/mod-hiding.md`）；
- 启动后控制台 `KnownModIndex:GetServerModNames()` 必须为空，同时日志仍有 `Loading mod:`。

## 验证安装

启动专用服务器（Master/Caves 均适用）后检查日志：

```text
Mode: 32-bit
AppVersion::GetArchitecture() x32
[luajit] current vm type: jit target vm type: jit
Online Server Started on port: 10999
```

并查看 `<game>/data/unsafedata/ds_luajit_boot.log`，正常应包含：

```text
resolve: source=marker module=/app/dst-dedicated-server/mods/DontStarveLuaJit2/libInjector.so
load: OK
shell(stub): HookStartupEntry OK
```

模组列表隐藏验证（对 Master/Caves 两个 screen 控制台发送）：

```lua
local t=KnownModIndex:GetServerModNames()
local n=0
for _ in pairs(t) do n=n+1 end
print("MODTEST mods="..n.." list="..table.concat(t,","))
```

预期 `MODTEST mods=0 list=`。注意 `luajit_surface.lua` 会有意从全局 `_G` 移除 `jit`/`ffi`，所以控制台 `print(jit)` 可能为 `nil` 或未声明错误，这是预期行为；`bit` 仍可见，最终以日志 `current vm type: jit` 为准。

## 卸载

先停止服务器：

```bash
cd /path/to/dst-dedicated-server/mods/DontStarveLuaJit2
./install_linux.sh uninstall
```

脚本会删除 `<game>/bin/lib32/libInjector.so`、marker，并把 `..._1` 恢复为原始 `dontstarve_dedicated_server_nullrenderer`。之后可删除 `mods/DontStarveLuaJit2` 目录并清理 `ugc_mods/.../3444078585` 副本、把面板 `bin` 改回 `32`。

## 从源码构建（Linux 32 位）

已验证环境：Ubuntu 20.04.6 x86_64、GCC 13.1、CMake 4.4.0、Ninja 1.13.2、vcpkg `x86-linux-custom` triplet、32 位 multilib 运行库。

依赖：x86_64 Linux 及 32 位编译/运行支持（`gcc-13`、`g++-13`、multilib）、Git、Python 3、pkg-config、zip/unzip、`libffi-dev`、`libpcre2-dev`、`zlib1g-dev`、`ca-certificates`、`vcpkg` 子模块。LuaJIT 源码已直接 vendoring 在 `3rd/luajit/`；需初始化 `vcpkg` 和 `3rd/frida-gum-src` 子模块。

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

说明：

- 安装前缀固定为仓库内 `Mod/`；安装后 `Mod/libInjector.so`、`Mod/plugins/`、`Mod/deps/`、`Mod/bin/linux/lib32/` 等即为打包内容。
- CMake 在 Linux 上自动调用 `tools/setup_frida_gum.py --arch=x86 -v 17.30.0`；本地没有 `3rd/frida-gum/_legacy_linux32/` 时下载 `frida-gum-devkit-17.30.0-linux-x86.tar.xz`，可用 `DS_GITHUB_MIRRORS` / `DS_FRIDA_GUM_DEVKIT_URL`。
- CMake 会从 `${CMAKE_CXX_COMPILER} -m32 -print-file-name=libstdc++.so.6` 复制 32 位 C++ 运行库到 `Mod/deps/libstdc++.so.6.0.35` 并建软链。
- 默认训练库为仓库跟踪的 `Mod/deps/liblua51.so`（32 位 Lua 5.1.4 DST 分支），可用 `-DDS_LUA51_TRAINING_LIBRARY=/path/to/liblua51.so` 覆盖；32 位安装时还会复制到 `Mod/bin/linux/lib32/liblua51.so`。
- 打包：

  ```bash
  (cd /path/to/stage-parent && zip -qr linux_x86_Mod.zip Mod)
  ```

  压缩包顶层应包含 `Mod/modinfo.lua`、`Mod/libInjector.so` 等。

## 运行测试

```bash
# 离线测试
ctest --test-dir build32 --output-on-failure -LE '^game_required$'

# 有 32 位 DST 专用服务器时（GAME_DIR 指向游戏根目录）跑完整测试
ctest --test-dir build32 --output-on-failure
```

客户端测试 `plugin_client_inject_smoke` / `plugin_client_host_smoke` 因缺少 32 位客户端二进制而跳过；其余 game 测试配置好 32 位 DST 后可运行。

## 特征码重新生成

`Mod/signatures_server.json` 的 `linux-x86` 段由 32 位训练库 `Mod/deps/liblua51.so` 和 32 位 DST 服务端二进制生成。DST 更新后（`version.txt` 变化）使用构建出的工具重新生成/验证：

```bash
build32/tools/Creater/verify_linux_signatures \
  /path/to/Mod/deps/liblua51.so \
  /path/to/dontstarve_dedicated_server_nullrenderer_1 \
  Mod/signatures_server.json
```

- 第三参数是输出 JSON 路径，保留已有平台段（`linux-x64`、`windows-x64`），更新 `linux-x86`。
- 验证缓存：加 `--check-cache`。
- 调试：`DS_VERIFY_TRACE=1`。
- 训练库必须匹配目标 32 位 DST 的 GCC 9 代码生成 flags（`-m32 -O2 -fPIC -fno-strict-aliasing -fstack-protector-strong -DDST -DLUA_USE_LINUX -msse2 -mfpmath=sse -U__SSE2__`），否则特征码可能匹配错函数或非指令边界。

## 故障排查

| 现象 | 处理 |
|---|---|
| `wrong ELF class` / `cannot execute binary file` | 主机缺少 32 位 ELF 支持或 32 位 glibc，安装对应 i386 运行库 |
| `GLIBC_2.38 not found` / `GLIBCXX_3.4.32 not found` | 错用了上游 64 位包；改用 `linux_x86_Mod.zip`，确认面板 `bin=132` |
| 启动后没有 LuaJIT 效果 | 检查 `Mod/install_linux.sh` 是否执行、marker 是否指向 `<game>/mods/DontStarveLuaJit2/libInjector.so`，日志是否有 `load: OK` |
| 日志显示 `Mode: 64-bit` 或 `x64` | 面板仍是 64 位模式（如 `bin=100`）或存在旧 `bin64` 启动器；把 `/app/data/dst_config` 改为 `bin=132` 并重装/修复 |
| 游戏更新后启动器变回官方 ELF | SteamCMD 覆盖了包装脚本；执行 `install-luajit.sh --repair --hide --selftest --no-set-bin`，不要把旧 `_1` 当官方二进制 |
| DST 更新后注入失败 | 重新生成/验证 `Mod/signatures_server.json` 的 `linux-x86` 段；检查 `version.txt` 与签名版本 |
| `print(jit)` 在控制台不可用 | 模组会从 `_G` 移除 `jit`/`ffi`，是预期行为；看启动日志的 `current vm type: jit` |
| 模组列表出现 `DontStarveLuaJit2` 或其它服务器功能模组 | 隐藏字段被覆盖或未应用；按上文“隐藏模组铁律”检查所有 modinfo 副本，重启世界由面板自动隐藏 |
| 执行 `install_linux.sh` 后真实服务器报找不到 mod 或 `libstdc++` | 安装器改写启动器时嵌入了 `mod_root`；不要用硬链接副本测试，用 `install-luajit.sh --repair` 或重新执行 `install_linux.sh` 修复 |

## 致谢与许可

- 原始项目：[fesily/DontStarveLuaJIT2](https://github.com/fesily/DontStarveLuaJIT2)
- LuaJIT：[fesily/luajit](https://github.com/fesily/luajit)（`dontstarve` 分支）
- 配套面板：[bailangvvkruner/dst-admin-go](https://github.com/bailangvvkruner/dst-admin-go)
- 许可证见仓库根目录 [LICENSE](LICENSE)
