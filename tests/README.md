# Automated Tests（32 位 Linux 分支）

> **铁律（模组隐藏）**：服务器模组列表必须保持“纯净无 mod”，但功能模组必须继续加载。只改 `modinfo.lua` 的 `client_only_mod = true`、`server_only_mod = false`、`server_filter_tags = {}`，**不要**从 `modoverrides.lua` 删除模组；必须覆盖本地 `mods/`、各分片 `ugc_mods/` 与工坊缓存；每次启动世界前重新应用（`dst-admin-go` 的 `internal/service/modhide` 已自动化）；跳过 `all_clients_require_mod = true` 的模组。游戏测试启动后需验证 `KnownModIndex:GetServerModNames()` 为空、日志仍有 `Loading mod:`，32 位 LuaJIT 日志有 `[luajit] current vm type: jit`。禁止用硬链接副本测试安装器。

## 环境与构建

构建 32 位产物（GCC 13 multilib、vcpkg `x86-linux-custom`、Ninja）：

```bash
cmake -S . -B build32 -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="$PWD/vcpkg/scripts/buildsystems/vcpkg.cmake" \
  -DVCPKG_TARGET_TRIPLET=x86-linux-custom \
  -DVCPKG_INSTALLED_DIR="$PWD/build32/vcpkg_installed" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_C_COMPILER=gcc-13 -DCMAKE_CXX_COMPILER=g++-13 \
  -DCMAKE_C_FLAGS=-m32 -DCMAKE_CXX_FLAGS=-m32 -DCMAKE_ASM_FLAGS=-m32 \
  -DCMAKE_LIBRARY_PATH=/usr/lib32 -DDISABLE_TRACY_FUTURE=ON
cmake --build build32 -j"$(nproc)"
```

运行测试：

```bash
# 离线测试（不含需要真实 DST 的 game 测试）
ctest --test-dir build32 --output-on-failure -LE '^game_required$'

# 配置 32 位 DST（GAME_DIR 指向游戏根目录）后运行完整测试
ctest --test-dir build32 --output-on-failure
```

32 位环境使用 `DS_TEST_BIN32=1` 选择 32 位游戏服务器；当前完整 32 位测试为 85 passed / 2 skipped（客户端二进制缺失导致 client smoke 跳过）。

## 测试分组（CTest labels）

| Preset / Label | 覆盖范围 |
| --- | --- |
| `offline_native` | 原生工具、hook、分配器、共享库边界 |
| `offline_plugins` | 插件加载、服务、配置与沙箱 fixture |
| `offline_vm` | Lua VM 兼容性、宿主机 Lua 规格与变体输出 |
| `offline_relocation` | 本地 fixture 上的二进制发现与重定位 |
| `offline_tooling` | 源码检查、打包与 harness 单测 |
| `game_signatures` | 针对 Linux x86 游戏二进制的 `linux-x86` 特征码检查 |
| `game_client` | 客户端注入/本地房主测试（无 32 位客户端二进制时跳过） |
| `game_server` | 专用服务器与游戏内 mod 回归 |
| `game_lua` | 通过注入 DST `-e` 入口执行的 Lua 脚本 |
| `game_performance` | 世界生成与启动性能 profile（需 `-DDS_TEST_GAME_PERFORMANCE=ON`） |

`-N` 列出测试；`-L '^game_server$'` 选择分组；`DS_REQUIRE_GAME=1` 让缺失游戏环境从跳过变为失败；`tests/performance/README.md` 记录性能基准工具。

## 分层结构

- `tests/suites/`：CTest 注册。新增测试使用 `ds_add_test(<subgroup> <name> COMMAND ...)`；游戏启动类使用 `ds_add_game_runtime_test` 以共享环境、跳过状态和资源锁。
- `tests/harness/`：游戏目录/注入环境/启动器辅助；`dedicated_executor` 准备隔离 cluster 与 fixture mod；`client_executor` 用于客户端测试（当前 32 位跳过）。
- `tests/function_relocation/`：重定位、FDE、graph seed、unique signature 等单元测试；32 位断言覆盖 ELF32 与 i386 掩码逻辑。
- `tests/plugin/`：注入器插件配置、签名 JSON 格式、VM 行为等；x64-only 测试按架构 gate。
- `tests/performance/`：世界生成/启动性能分析（含基线文档）。
- `tests/fixtures/`、`tests/stress_test_mod/`：测试用模组与外部包 fixture。
- `tests/sect/`：sect 相关测试工具。

## 运行单个测试/调试

```bash
ctest --test-dir build32 -N
ctest --test-dir build32 -R <regex> --output-on-failure
DS_TEST_BIN32=1 GAME_DIR=/path/to/dst-dedicated-server \
  ctest --test-dir build32 -R <game_test_regex> -V
DS_TRACE_LUA=1 ...   # 输出 [trace-lua]，注意日志量很大
```

- 源码/纯 Lua 测试使用 `ds_add_standalone_lua_test`；需要 DST 全局的脚本使用 `ds_add_game_lua_test`（支持 `luajit` / `puc51` backend）。
- 测试不得修改真实游戏目录：使用 `temporary_path` 或独立副本恢复 marker/启动器；不要对真实 `bin/` 做硬链接测试。
- 模组测试必须同时检查“功能仍加载”（如 `Loading mod:`、功能函数存在）和“列表隐藏”（`KnownModIndex:GetServerModNames()` 为空）。
- 推送前建议运行 `git config core.hooksPath .githooks`（如存在）与离线/游戏测试；`git diff --check` 排除 vendored `3rd/luajit` 噪声。
