# Linux x86 特征码适配：765779

> **32 位 Linux 分支铁律（模组隐藏）**：服务器模组列表必须“纯净无 mod”且功能模组继续加载。只改 `modinfo.lua` 的 `client_only_mod = true`、`server_only_mod = false`、`server_filter_tags = {}`；**禁止**从 `modoverrides.lua` 删除模组；仅隐藏非 `all_clients_require_mod = true` 的模组；覆盖本地 `mods/`、各分片 `ugc_mods/` 与工坊缓存；每次启动世界前重新应用（面板 `internal/service/modhide` 已自动化）；启动后验证 `KnownModIndex:GetServerModNames()` 为空且日志仍有 `Loading mod:` 与 `[luajit] current vm type: jit`。详见 [README.md](../README.md) 与 [AGENTS.md](../AGENTS.md)。

本分支为 32 位 Linux（ELF32 `EM_386`）DST 专用服务器生成并验证 Lua 特征码。目标二进制为 `bin/dontstarve_dedicated_server_nullrenderer`（strip 后无 `.symtab`，也不导出任何 `lua*` 动态符号），版本号 `765779`。


## 产物

- `Mod/signatures_server.json` 的 `linux-x86` 段：104 个 Lua API 入口，全部使用 `765779` 版本。
- 同时保留上游已有的 `linux-x64` / `windows-x64` 段，便于跨平台签名工具读取；32 位 Linux 只使用 `linux-x86`。
- `Mod/signatures_client.json` 没有 `linux-x86` 段：当前环境没有 32 位 DST 客户端二进制，无法生成/验证客户端特征码。

## 训练库

32 位训练库为 `Mod/deps/liblua51.so`（安装时同时复制到 `Mod/bin/linux/lib32/liblua51.so`），由 `src/lua51/src` 的 Lua 5.1.4 DST 分支源码构建：

```
gcc -m32 -O2 -fPIC -fno-strict-aliasing -fstack-protector-strong \
    -DDST -DLUA_USE_LINUX -msse2 -mfpmath=sse -U__SSE2__
```

链接时使用 `gcc -m32 -shared -o liblua51.so <objects> -lm -ldl`。训练库与目标 DST 二进制的编译器代码生成选项必须一致（目标 `.comment` 为 GCC 9.3.0，训练环境使用 GCC 9.4）；`DS_LUA51_TRAINING_LIBRARY` 可以覆盖默认训练库路径。

## 32 位 ELF 与 i386 适配

- 程序基址来自 ELF PT_LOAD，支持 PIE/`ET_DYN`；`verify_linux_signatures` 同时解析 ELF32 与 ELF64。
- 32 位地址在指针运算前先经过 `uintptr_t`，避免把 32 位有符号位移错误扩展成 64 位地址。
- `FunctionRanges` 使用 ELF32 `.eh_frame` 的 FDE 范围确定函数入口和边界；特征码命中位置要求落在指令边界，避免函数尾部的填充字节被误当作独立函数。
- 特征扫描对训练库和目标二进制窗口都做重定位字节遮罩：重定位/绝对地址相关字节按通配符处理，要求训练窗口无重定位，并校验 `match + length <= entry + function_size` 以及 needle 结束位置为指令边界。
- i386 PIC 的 GOT 基址通过 `add $imm, %ebx`（`ebx_is_got`）识别并遮罩；PLT 目标通过 `.rel.plt` 顺序和 GOT 基址 + displacement 解析。
- 32 位代码生成下部分 `luaL_*` 签名会命中函数尾部/相邻函数，工具通过调用图推断（graph-seed）和严格模式验证补全并收敛，例如 `luaL_checkoption` 等函数由调用关系定位后再做字节/入口验证。
- 32 位没有 x86-64 专用的 LuaJIT 5.1 尾调用兼容开关（`LUA_COMPAT_TAILCALL_COUNT` / `LUA_COMPAT_TAILCALL_CFRAME` 在 32 位为空），相关尾调用兼容/一致性测试按 feature gate 跳过；arena GC 变体仅 64 位构建，32 位将 `gengc` 目标别名到默认 VM。

## 验证流程

使用构建出的工具直接对比训练库和目标二进制，并以 `--check-cache` 验证已写入的签名：

```bash
build32/tools/Creater/verify_linux_signatures \
  Mod/deps/liblua51.so \
  /path/to/bin/dontstarve_dedicated_server_nullrenderer_1 \
  Mod/signatures_server.json

build32/tools/Creater/verify_linux_signatures \
  Mod/deps/liblua51.so \
  /path/to/bin/dontstarve_dedicated_server_nullrenderer_1 \
  Mod/signatures_server.json --check-cache
```

设置 `DS_VERIFY_TRACE=1` 可输出每个函数的模式匹配、调用图推断、offset 与验证结果。失败时工具输出 `pattern is missing, ambiguous or targets another entry: <name>`，不会恢复旧偏移或写入不完整的数据库。

验证工具只把 ELF 映射为可读内存并应用 GOT 重定位来复现调用图，不执行游戏代码、构造器或 Steam。它使用与运行时相同的 `resolve_lua_signatures_from_modules` / `unique signature` 逻辑，对每个 32 位 Lua API 检查模式唯一性、`pattern_offset` 和 FDE 入口。

## 运行时自检

启动 32 位专用服务器后，`data/unsafedata/ds_luajit_boot.log` 应包含：

```
resolve: source=marker module=<mod>/libInjector.so
load: OK
shell(stub): HookStartupEntry OK
```

服务器日志应显示：

```
Mode: 32-bit
AppVersion::GetArchitecture() x32
[luajit] current vm type: jit target vm type: jit
```

模组列表验证：

```lua
local t=KnownModIndex:GetServerModNames()
local n=0
for _ in pairs(t) do n=n+1 end
print("MODTEST mods="..n.." list="..table.concat(t,","))
-- 预期：MODTEST mods=0 list=
```

同时日志应仍出现所需模组的 `Loading mod: ...`，表示隐藏生效但功能未丢失。
