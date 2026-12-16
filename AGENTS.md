# DontStarveLuaJIT2 (32-bit Linux Fork) - Agent Guidelines

## Scope

本仓库只支持 **Linux x86 / ELF32** 的 DST 专用服务器（`<game>/bin/dontstarve_dedicated_server_nullrenderer`），配套面板模式为 `bin=132`（`BinLuaJITX86`）。不要恢复或扩展 Windows/macOS/64 位 Linux 客户端说明；32 位发布包资产为 `linux_x86_Mod.zip`。

## 铁律（必须遵守）

1. **模组隐藏铁律**：服务器模组列表必须保持“纯净无 mod”，同时服务器功能模组照常运行。
   - 只改 `modinfo.lua`：`client_only_mod = true`、`server_only_mod = false`、`server_filter_tags = {}`。
   - **禁止**从 `modoverrides.lua` / `modsettings.lua` 删除模组来隐藏。
   - `all_clients_require_mod = true` 的模组必须跳过。
   - 必须覆盖所有副本：本地 `mods/`、`ugc_mods/<cluster>/<shard>/content/322330/*`、工坊缓存。
   - 每次启动世界前重新应用；配套 `dst-admin-go` 已由 `internal/service/modhide` 自动完成。手动 `--hide` 也必须保留。
   - 启动后同时验证：`KnownModIndex:GetServerModNames()` 为空，日志仍有 `Loading mod:` 且 `[luajit] current vm type: jit`。
2. **LuaJIT 更新恢复铁律**：SteamCMD 更新会覆盖 `bin/dontstarve_dedicated_server_nullrenderer` 与部分 `bin/lib32`；更新后必须重新执行 `install-luajit.sh --repair --hide --selftest --no-set-bin` 或 `Mod/install_linux.sh`。不要删除/缩短 `steamcmd.sh`，更新后需重跑安装脚本。
3. **禁止硬链接测试**：不得用 `cp -al` 等硬链接复制游戏目录测试 `install_linux.sh`；脚本会原地改写启动器并嵌入 `mod_root=<game>/mods/DontStarveLuaJit2`，硬链接会把测试路径泄漏到真实游戏目录。测试使用独立复制目录。
4. **代码生成与签名匹配**：32 位训练库必须由 `src/lua51/src` 以目标 GCC 9 标志构建（`-m32 -O2 -fPIC -fno-strict-aliasing -fstack-protector-strong -DDST -DLUA_USE_LINUX -msse2 -mfpmath=sse -U__SSE2__`），不要用 `3rd/luajit/src` 替代；DST 版本变化后使用 `verify_linux_signatures` 重新生成/验证 `Mod/signatures_server.json` 的 `linux-x86` 段。
5. **32 位兼容性**：`Mod/libInjector.so` 最高依赖 `GLIBC_2.29`，包内自带 32 位 `Mod/deps/libstdc++.so.6.0.35`；不要引入需要 `GLIBC_2.38`/`GLIBCXX_3.4.32` 的 64 位上游产物。i386 的 `-m32` 必须同时传给 C/C++/ASM 编译与链接；Linux 链接需显式链接 `libdl`/`pthread`。
6. **凭据**：不要把 PAT、密码、cluster token、Steam/Discord token 写入仓库、文档或提交。

## 技术栈与结构

- C/C++、Lua、CMake + vcpkg（`x86-linux-custom`）、Ninja、GCC 13 `-m32`、Frida-Gum 32 位。
- `src/` 注入器与插件；`3rd/luajit/` vendored 32 位适配源码；`Mod/` 安装产物与发布包内容；`tools/Creater/verify_linux_signatures` 签名工具；`tests/` 测试。
- 游戏：Klei 引擎、RakNet、SDL 2、Bullet、zlib、Lua 5.1（被 LuaJIT 替换）。
- 逆向流程：优先带符号 macOS/参考二进制 → Ghidra/特征向量匹配 → 交叉验证到目标二进制 → 标注传播；修改 `/workspace/dontstarveluajit2` 前先检查现有实现与测试。

## 构建与测试

```bash
./vcpkg/bootstrap-vcpkg.sh -disableMetrics
cmake -S . -B build32 -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="$PWD/vcpkg/scripts/buildsystems/vcpkg.cmake" \
  -DVCPKG_TARGET_TRIPLET=x86-linux-custom \
  -DVCPKG_INSTALLED_DIR="$PWD/build32/vcpkg_installed" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_C_COMPILER=gcc-13 -DCMAKE_CXX_COMPILER=g++-13 \
  -DCMAKE_C_FLAGS=-m32 -DCMAKE_CXX_FLAGS=-m32 -DCMAKE_ASM_FLAGS=-m32 \
  -DCMAKE_LIBRARY_PATH=/usr/lib32 -DDISABLE_TRACY_FUTURE=ON
cmake --build build32 -j"$(nproc)"
cmake --install build32

# 离线测试 / 配置 32 位 DST 后完整测试
ctest --test-dir build32 --output-on-failure -LE '^game_required$'
ctest --test-dir build32 --output-on-failure
```

- 推送前测试钩子（可选）：`git config core.hooksPath .githooks`；单次跳过用 `git push --no-verify`。
- CMake 会自动调用 `tools/setup_frida_gum.py --arch=x86 -v 17.30.0`；可用 `DS_GITHUB_MIRRORS` / `DS_FRIDA_GUM_DEVKIT_URL`。
- 客户端 smoke tests 因无 32 位客户端二进制跳过；当前完整 32 位 ctest 应为 85 passed / 2 skipped。
- 不要恢复 x64-only 插件（如 `plugin_network_stats`）或 64 位 tailcall 兼容测试到 32 位默认构建。

## 签名生成

```bash
build32/tools/Creater/verify_linux_signatures \
  /path/to/Mod/deps/liblua51.so \
  /path/to/dontstarve_dedicated_server_nullrenderer_1 \
  Mod/signatures_server.json
# 缓存校验加 --check-cache；调试设 DS_VERIFY_TRACE=1
```

保留 `Mod/signatures_server.json` 中已有 `linux-x64`/`windows-x64` 段，仅更新/验证 `linux-x86`。无 32 位客户端二进制，不要伪造 `signatures_client.json` 的 `linux-x86` 段。

## 隐藏与安装脚本

- `Mod/modinfo.lua` 与 `Mod/force_enable_mod.lua` 保持 `client_only_mod = true`、`server_only_mod = false`、`server_filter_tags = {}`；`modmain.lua` 通过 `force_enable_mod.lua` / `inject_server_only_mod.lua` 强制注册虚拟服务器模组。
- `install.sh` 默认仓库 `bailangvvkruner/DontStarveLuaJIT2`、资产 `linux_x86_Mod.zip`、支持 `--package`/`DSJ_PACKAGE`、拒绝 Darwin；成功必须输出 `[CHECK] install OK`。
- 面板仓库 `scripts/install-luajit.sh` 是容器使用的另一份安装器（离线优先 `/app/packages/linux_x86_Mod.zip`、`--repair`、`--hide`、`--selftest`、`--no-set-bin`），改动时保持与 `Mod/install_linux.sh` 兼容。

## 远端与发布

- `origin` 为上游 `fesily/DontStarveLuaJIT2`；`target` 为本分支 `https://github.com/bailangvvkruner/DontStarveLuaJIT2.git`，只推送 32 位相关改动。
- 云端工作流 `.github/workflows/release.yaml` 构建 `linux_x86_Mod.zip`（Ubuntu 20.04 容器 + GCC 13 multilib + CMake 3.31.6/vcpkg x86），发布预览 tag；当前 32 位发布资产：`preview-49721099639-5ccd530/linux_x86_Mod.zip`。
- 推送前检查 `git diff --check`（排除 vendored `3rd/luajit` 噪声）、离线测试与必要构建。
- 配套面板/文档铁律见 `bailangvvkruner/dst-admin-go` 的 `docs/mod-hiding.md` 与 `docs/32bit-luajit.md`。
