[English](README_EN.md)

# DontStarveLuaJIT2（32 位 Linux 专用服务器分支）

将 *Don't Starve Together*（DST）Linux 专用服务器内置的 Lua 5.1 虚拟机替换为 LuaJIT 的性能补丁。

本仓库是 [fesily/DontStarveLuaJIT2](https://github.com/fesily/DontStarveLuaJIT2) 的 **32 位 Linux（i386 / ELF32）** 分支，目标平台只有：

- Linux x86_64 主机上的 32 位 DST 专用服务器进程
- 游戏路径布局：`<game>/bin/dontstarve_dedicated_server_nullrenderer`
- 对应 `dst-admin-go` 面板配置：`bin=32`

> 本分支不提供、也不维护 Windows、macOS、64 位 Linux 或客户端注入的安装说明。32 位 Linux 包请使用 `linux_x86_Mod.zip`，不要使用上游的 `linux_Mod.zip`（x64）。

## 适用范围与限制

- 目标 DST 二进制是 **ELF32 `EM_386`** 的 `dontstarve_dedicated_server_nullrenderer`；当前特征码按 DST build `765779` 生成，位于 `Mod/signatures_server.json` 的 `linux-x86` 段。
- 32 位 DST 二进制已 strip、不导出 `lua*` 动态符号，注入器通过特征码数据库定位 Lua API。
- 需要主机支持执行 32 位 ELF（`ld-linux.so.2`、32 位 glibc）。`Mod/libInjector.so` 及随包运行库最高需要 `GLIBC_2.29`；包内自带 32 位 `libstdc++.so.6.0.35`（放在 `Mod/deps/`），因此 Ubuntu 20.04（glibc 2.31）和 Debian 12（glibc 2.36）都可以直接运行。
- 上游 64 位发布包的 `libInjector.so` 需要 `GLIBC_2.38` / `GLIBCXX_3.4.32`，在 Ubuntu 20.04 和 Debian 12 上都无法加载，不适用于本分支的目标环境。
- 当前仓库不提供 32 位客户端二进制，也不生成 `Mod/signatures_client.json` 的 `linux-x86` 段；客户端测试会跳过。
- 请务必先备份存档，任何模组/注入都存在风险。

## 发布包结构

发布包 `linux_x86_Mod.zip` 解压后顶层为 `Mod/`，核心文件：

```
Mod/
├── libInjector.so                    # 真实注入模块（i386，随包 32 位运行库）
├── bin/linux/lib32/
│   ├── libInjector.so                # LD_PRELOAD 薄壳（安装到游戏 bin/lib32）
│   └── liblua51.so                   # 32 位 Lua 5.1 训练/参考库
├── deps/                             # 32 位运行库（含 libstdc++.so.6.0.35 及 .6 软链）
├── plugins/                          # plugin_core_vm 等 32 位插件
├── signatures_server.json            # 含 linux-x86 特征码（version 765779）
├── modinfo.lua / modmain.lua
└── install_linux.sh                  # 安装壳、改写启动器、写 marker
```

## 安装

### 方法一：发布包手动安装（推荐）

1. 下载 `linux_x86_Mod.zip`（如果当前 Release 还没有该资产，使用本地构建的包）。
2. 把 `Mod/` 里的内容复制到游戏根目录的 `mods/DontStarveLuaJit2/`，**不要**多套一层 `Mod/Mod`：

   ```bash
   mkdir -p /path/to/dst-dedicated-server/mods/DontStarveLuaJit2
   unzip -q linux_x86_Mod.zip -d /tmp/dslj-pkg
   cp -a /tmp/dslj-pkg/Mod/. /path/to/dst-dedicated-server/mods/DontStarveLuaJit2/
   ```

   Linux 路径大小写敏感。注入器扫描接受 `DontStarveLuaJit2`、`DontStarveLuaJIT2`、`dontstarveluajit2`、`luajit`、`Luajit`、`Luajit2`、`workshop-3444078585`、`3444078585` 等目录名；安装脚本会写 marker，因此也可以使用其它目录名。

3. 运行安装脚本（会先检查当前没有运行中的 DST 进程）：

   ```bash
   cd /path/to/dst-dedicated-server/mods/DontStarveLuaJit2
   chmod +x install_linux.sh
   ./install_linux.sh
   ```

安装脚本只安装“壳”，不迁移或删除 mod 内的其它文件：

- 把 `bin/linux/lib32/libInjector.so` 复制到 `<game>/bin/lib32/libInjector.so`。
- 把原始 ELF `bin/dontstarve_dedicated_server_nullrenderer` 重命名为 `..._1`，并生成 `LD_PRELOAD` 启动脚本：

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

- 把真实模块的绝对路径写入 `<game>/data/unsafedata/ds_luajit_injector.path`。
- 输出 `[CHECK] install OK` 表示静态检查通过。

### 方法二：`install.sh` 一行安装

脚本默认仓库为 `bailangvvkruner/DontStarveLuaJIT2`，默认资产为 `linux_x86_Mod.zip`：

```sh
curl -fsSL https://raw.githubusercontent.com/bailangvvkruner/DontStarveLuaJIT2/master/install.sh \
  | sh -s -- --game-dir "/path/to/dst-dedicated-server"
```

如果 Release 中尚未发布 `linux_x86_Mod.zip`，可直接安装本地 zip：

```sh
curl -fsSL https://raw.githubusercontent.com/bailangvvkruner/DontStarveLuaJIT2/master/install.sh \
  | sh -s -- --package ./linux_x86_Mod.zip --game-dir "/path/to/dst-dedicated-server"
```

常用选项：

| 选项 | 环境变量 | 说明 |
|---|---|---|
| `--package PATH` | `DSJ_PACKAGE` | 安装本地 zip（不能与版本选择参数同时使用） |
| `--game-dir PATH` | `DSJ_GAME_DIR` | 跳过 Steam 搜索，直接指定游戏根目录 |
| `--mod-folder NAME` | `DSJ_MOD_FOLDER` | `mods` 下目录名，默认 `DontStarveLuaJit2` |
| `--repo OWNER/NAME` | `DSJ_REPO` | GitHub 仓库，默认 `bailangvvkruner/DontStarveLuaJIT2` |
| `--tag TAG` | `DSJ_TAG` | 指定 Release tag |
| `--channel auto\|release\|preview\|pr-<N>` | `DSJ_CHANNEL` | 选择主线/预览版本，默认 `auto` |
| `--pr NUMBER` / `--branch NAME` | `DSJ_PR` / `DSJ_BRANCH` | 拉取 PR 预览包 |

脚本会先校验 zip 的 ELF32 结构、依赖（glibc）和安装脚本输出，再改写启动器；失败时不会留下半安装的启动器。

## 与 `dst-admin-go` 配合

`dst-admin-go` 通过容器内 `/app/dst_config` 的 `bin` 字段选择二进制。使用 32 位模式时确认：

```ini
steamcmd=/app/steamcmd
force_install_dir=/app/dst-dedicated-server
cluster=MyDediServer
bin=32
```

注意 `/app/dst_config` 默认位于容器可写层（除非额外挂载）；**重建容器会恢复默认值**（例如 `bin=100`），需要重新设为 `bin=32`。

把 `Mod/` 放到 `/app/dst-dedicated-server/mods/DontStarveLuaJit2/` 后，在容器内执行安装：

```bash
docker exec dst-admin-go bash -lc \
  'cd /app/dst-dedicated-server/mods/DontStarveLuaJit2 && bash ./install_linux.sh'
```

之后从面板或 API 启动世界即可。安装后的 `bin/dontstarve_dedicated_server_nullrenderer` 是包装脚本，真正的 ELF 是 `bin/dontstarve_dedicated_server_nullrenderer_1`；`screen` 中看到的启动命令仍应指向 32 位二进制。

### 游戏更新（SteamCMD）后的处理

SteamCMD 校验 `app_update 343050` 时，会把 `bin/dontstarve_dedicated_server_nullrenderer` 恢复为官方 ELF，并覆盖 `bin/lib32` 下的部分文件，导致 `LD_PRELOAD` 包装失效。因此每次更新游戏后都必须重新运行：

```bash
docker exec dst-admin-go bash -lc \
  'cd /app/dst-dedicated-server/mods/DontStarveLuaJit2 && bash ./install_linux.sh'
```

再次启动后检查日志：如果 DST 二进制版本仍为 `765779`，`Mod/signatures_server.json` 可直接使用；如果 `version.txt` 变化，需要按下面的“特征码重新生成”更新 `linux-x86` 段。

更新前建议先停止所有世界并备份存档与 `Mod/`；更新完成后重新运行安装脚本，确认输出 `[CHECK] install OK`。

### 可选：从服务器模组列表中隐藏 gen模组

如果希望 `DontStarveLuaJit2` 不出现在服务器模组列表（`KnownModIndex:GetServerModNames()`）中，但仍通过预加载运行 LuaJIT，可在停止服务器后修改 `Mod/modinfo.lua`（以及 `Mod/force_enable_mod.lua`）：

```lua
client_only_mod    = true
server_only_mod    = false
server_filter_tags = {}
```

如果使用了 `ugc_mods/<cluster>/<shard>/content/322330/3444078585/` 下的工坊副本，也要同步修改其中的 `modinfo.lua` 和 `force_enable_mod.lua`。修改后重启游戏，日志仍应出现 `[luajit] Force enable mod: DontStarveLuaJit2` 与 `[luajit] current vm type: jit`。

## 验证安装

启动专用服务器（Master/Caves 均适用）后检查日志：

```
Mode: 32-bit
AppVersion::GetArchitecture() x32
[luajit] current vm type: jit target vm type: jit
Online Server Started on port: 10999
```

并查看 `<game>/data/unsafedata/ds_luajit_boot.log`，正常情况下应包含：

```
resolve: source=marker module=/app/dst-dedicated-server/mods/DontStarveLuaJit2/libInjector.so
load: OK
shell(stub): HookStartupEntry OK
```

如果服务端没有日志可见，也可以在控制台确认模块运行；注意模组的 `luajit_surface.lua` 会有意从全局 `_G` 移除 `jit`/`ffi`（只向模组私有环境提供），所以在控制台执行 `print(jit)` 可能得到 `nil` 或未声明错误，这是预期行为。`bit` 仍然可见，可执行 `print(bit)` 观察 LuaJIT 表；最终以启动日志的 `current vm type: jit` 为准。

可选自检：

```bash
cd /path/to/dst-dedicated-server/mods/DontStarveLuaJit2
./install_linux.sh selftest
```

## 卸载

先停止服务器，然后：

```bash
cd /path/to/dst-dedicated-server/mods/DontStarveLuaJit2
./install_linux.sh uninstall
```

脚本会删除 `<game>/bin/lib32/libInjector.so`、marker，并把 `..._1` 恢复为原始 `dontstarve_dedicated_server_nullrenderer`。之后可以删除 `mods/DontStarveLuaJit2` 目录。

## 从源码构建（Linux 32 位）

已验证环境：Ubuntu 20.04.6 x86_64、GCC 13.1、CMake 4.4.0、Ninja 1.13.2、vcpkg x86-linux-custom triplet、32 位 multilib 运行库。

依赖：

- x86_64 Linux 主机及 32 位编译/运行支持（`gcc-13`、`g++-13`、`gcc-13-multilib`、`g++-13-multilib` 或等价的 multilib 包）
- Git、Python 3、pkg-config、zip/unzip、`libffi-dev`、`libpcre2-dev`、`zlib1g-dev`、`ca-certificates`
- `vcpkg` 子模块（`vcpkg.json` / `vcpkg-configuration.json` 管理依赖）
- LuaJIT 源码已直接 vendoring 在 `3rd/luajit/`；只需初始化 `vcpkg` 和 `3rd/frida-gum-src` 两个子模块

构建：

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

- 安装前缀固定为仓库内 `Mod/`；安装后 `Mod/libInjector.so`、`Mod/plugins/`、`Mod/deps/`、`Mod/bin/linux/lib32/` 等即为可打包内容。
- CMake 会在 Linux 上自动调用 `tools/setup_frida_gum.py --arch=x86 -v 17.30.0`；若本地没有 `3rd/frida-gum/_legacy_linux32/` 的静态 devkit，脚本会从 Frida GitHub Release 下载 `frida-gum-devkit-17.30.0-linux-x86.tar.xz`。可通过 `DS_GITHUB_MIRRORS` 或 `DS_FRIDA_GUM_DEVKIT_URL` 使用镜像/本地地址。
- 构建 32 位包时，CMake 会从 `${CMAKE_CXX_COMPILER} -m32 -print-file-name=libstdc++.so.6` 复制编译器 32 位 C++ 运行库到 `Mod/deps/libstdc++.so.6.0.35` 并创建 `libstdc++.so.6` 符号链接。
- 默认训练库是仓库跟踪的 `Mod/deps/liblua51.so`（32 位 Lua 5.1.4 DST 分支）；可用 `-DDS_LUA51_TRAINING_LIBRARY=/path/to/liblua51.so` 覆盖。32 位安装时还会复制到 `Mod/bin/linux/lib32/liblua51.so`。
- 打包发布资产：

  ```bash
  (cd /path/to/stage-parent && zip -qr linux_x86_Mod.zip Mod)
  ```

  压缩包顶层应包含 `Mod/modinfo.lua`、`Mod/libInjector.so` 等。

## 运行测试

构建后先跑离线测试：

```bash
ctest --test-dir build32 --output-on-failure -LE '^game_required$'
```

在有 32 位 DST 专用服务器的环境（`GAME_DIR` 指向游戏根目录）可以跑完整测试：

```bash
ctest --test-dir build32 --output-on-failure
```

当前 32 位环境中客户端测试 `plugin_client_inject_smoke` / `plugin_client_host_smoke` 因缺少 32 位客户端二进制而跳过；其余 game 测试在配置好 32 位 DST 后可运行。

## 特征码重新生成

`Mod/signatures_server.json` 的 `linux-x86` 段由 32 位训练库 `Mod/deps/liblua51.so` 和 32 位 DST 服务端二进制生成。DST 更新后（`version.txt` 变化）使用构建出的工具重新生成/验证：

```bash
build32/tools/Creater/verify_linux_signatures \
  /path/to/Mod/deps/liblua51.so \
  /path/to/dontstarve_dedicated_server_nullrenderer_1 \
  Mod/signatures_server.json
```

- 第三参数是输出 JSON 路径；它会保留已有平台段（`linux-x64`、`windows-x64`），更新 `linux-x86`。
- 验证已有缓存使用 `--check-cache`：

  ```bash
  build32/tools/Creater/verify_linux_signatures \
    /path/to/Mod/deps/liblua51.so \
    /path/to/dontstarve_dedicated_server_nullrenderer_1 \
    Mod/signatures_server.json --check-cache
  ```

- 调试时设置 `DS_VERIFY_TRACE=1` 可输出匹配/调用图推断细节。
- 训练库必须与目标 32 位 DST 的 GCC 9 代码生成 flags 一致（`-m32 -O2 -fPIC -fno-strict-aliasing -fstack-protector-strong -DDST -DLUA_USE_LINUX -msse2 -mfpmath=sse -U__SSE2__`），否则特征码可能落在错误函数或非指令边界。

## 故障排查

| 现象 | 处理 |
|---|---|
| `wrong ELF class` / `cannot execute binary file` | 主机缺少 32 位 ELF 支持或 32 位 glibc，安装对应的 i386 运行库 |
| `GLIBC_2.38 not found` / `GLIBCXX_3.4.32 not found` | 使用了上游 64 位包；改用 32 位 `linux_x86_Mod.zip`，并确认面板 `bin=32` |
| 启动后没有 LuaJIT 效果 | 检查 `Mod/install_linux.sh` 是否执行、marker 是否指向 `<game>/mods/DontStarveLuaJit2/libInjector.so`，以及启动日志是否出现 `load: OK` |
| 日志显示 `Mode: 64-bit` 或 `x64` | 面板仍在用 64 位模式（如 `bin=100`），或游戏目录存在旧的 `bin64` 启动器；将 `/app/dst_config` 改为 `bin=32` 并重新运行安装脚本 |
| 游戏更新后启动器变回官方 ELF | SteamCMD 覆盖了包装脚本；重新运行 `install_linux.sh`，不要把旧 `_1` 当作官方二进制 |
| DST 更新后注入失败 | 重新生成/验证 `Mod/signatures_server.json` 的 `linux-x86` 段；检查 `version.txt` 与签名版本 |
| `print(jit)` 在控制台不可用 | 模组会从 `_G` 移除 `jit`/`ffi`，这是预期行为；看启动日志的 `current vm type: jit` |
| 模组列表里看不到 `DontStarveLuaJit2` | 如果启用了隐藏（`client_only_mod = true` 等），这是预期行为；日志仍会输出 `[luajit] Force enable mod` |

## 致谢与许可

- 原始项目：[fesily/DontStarveLuaJIT2](https://github.com/fesily/DontStarveLuaJIT2)
- LuaJIT：[fesily/luajit](https://github.com/fesily/luajit)（`dontstarve` 分支）
- 许可证见仓库根目录 [LICENSE](LICENSE)
