# External pack fixture

> **32 位 Linux 分支铁律（模组隐藏）**：服务器模组列表必须“纯净无 mod”且功能模组继续加载。只改 `modinfo.lua` 的 `client_only_mod = true`、`server_only_mod = false`、`server_filter_tags = {}`；**禁止**从 `modoverrides.lua` 删除模组；仅隐藏非 `all_clients_require_mod = true` 的模组；覆盖本地 `mods/`、各分片 `ugc_mods/` 与工坊缓存；每次启动世界前重新应用（面板 `internal/service/modhide` 已自动化）；启动后验证 `KnownModIndex:GetServerModNames()` 为空且日志仍有 `Loading mod:` 与 `[luajit] current vm type: jit`。详见 [README.md](../../README.md) 与 [AGENTS.md](../../AGENTS.md)。

`modinfo.lua` describes the DST mod. `plugin.json` declares its Lua plugin entry.
The game runs `modmain.lua` in the standard mod environment. After DST loads the
mod batch, the plugin host runs `plugin_main.lua` with the owner Mod API and the
shared bridge in `ctx`.
