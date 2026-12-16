# Copilot Instructions

## 项目范围

本仓库是 `DontStarveLuaJIT2` 的 **32 位 Linux（i386 / ELF32）** 分支，仅面向 Linux DST 专用服务器（`<game>/bin/dontstarve_dedicated_server_nullrenderer`）与配套 `dst-admin-go` 面板的 `bin=132`（`BinLuaJITX86`）模式。不要生成 Windows/macOS/64 位 Linux 或客户端注入的说明或默认构建；32 位发布包资产为 `linux_x86_Mod.zip`。

## 铁律（必须写入并遵守）

1. **模组隐藏铁律**：服务器模组列表必须“纯净无 mod”且服务器功能模组继续运行：
   - 只改 `modinfo.lua`：`client_only_mod = true`、`server_only_mod = false`、`server_filter_tags = {}`。
   - **禁止**从 `modoverrides.lua` / `modsettings.lua` 删除模组。
   - 只隐藏 `all_clients_require_mod` 不为 `true` 的模组。
   - 覆盖本地 `mods/*/modinfo.lua`、所有分片 `ugc_mods/<cluster>/<shard>/content/322330/*/modinfo.lua` 和工坊下载缓存。
   - 每次启动世界前重新应用（面板 `internal/service/modhide` 自动、幂等完成，保留注释/CRLF）。
   - 启动后验证：`KnownModIndex:GetServerModNames()` 为空，同时日志有 `Loading mod:` 和 `[luajit] current vm type: jit`。
2. **LuaJIT 更新恢复铁律**：SteamCMD 更新会覆盖启动器/ELF；更新后必须运行 `install-luajit.sh --repair --hide --selftest --no-set-bin` 或 `Mod/install_linux.sh`，并检查 `Mod/signatures_server.json` 的 `linux-x86` 是否匹配 `version.txt`。
3. **禁止硬链接测试**：不要用 `cp -al` 复制游戏目录测试安装器；`install_linux.sh` 会原地改写启动器并嵌入 `mod_root`，硬链接会把测试路径泄漏到真实目录。用独立副本并恢复 marker。
4. **32 位兼容**：训练库必须由 `src/lua51/src` 按目标 GCC 9 标志构建；`Mod/libInjector.so` 最高依赖 `GLIBC_2.29`，自带 32 位 `Mod/deps/libstdc++.so.6.0.35`；不要引入需要 `GLIBC_2.38`/`GLIBCXX_3.4.32` 的上游 64 位产物。
5. **凭据**：不要在源码、文档、测试或提交里写入真实 PAT、密码、Steam/Discord token、cluster token。

## 开发提示

- 构建：CMake + Ninja + vcpkg `x86-linux-custom` + GCC 13 `-m32`（C/C++/ASM 及链接标志都要 `-m32`）；Linux 链接需 `libdl`/`pthread`。
- 测试：`ctest --test-dir build32 --output-on-failure -LE '^game_required$'`（离线）或配置 32 位 DST 后跑完整测试（`DS_TEST_BIN32=1`）；客户端测试无 32 位客户端二进制时跳过。
- 签名：`verify_linux_signatures <train_lib> <target_bin> Mod/signatures_server.json`，保留已有 `linux-x64`/`windows-x64` 段，仅更新/验证 `linux-x86`。
- 更多细节：`README.md`、`README_EN.md`、`AGENTS.md`、`docs/linux-signatures-x86-765779.md`、`tests/README.md`。
