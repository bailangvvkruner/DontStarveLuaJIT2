# DSTClusterConfig（32 位 Linux 分支测试/参考配置）

本目录存放 DST 专用服务器的参考配置（`cluster.ini`、`server.ini`、mod 配置示例等）。实际生产数据由 `dst-admin-go` 管理，默认位于容器 `/app/data/DoNotStarveTogether/<cluster>/`。

> **铁律：隐藏模组（纯净无 mod）**
> 服务器模组列表必须为空，但功能模组仍要运行：
> 1. 只改 `modinfo.lua`：`client_only_mod = true`、`server_only_mod = false`、`server_filter_tags = {}`；
> 2. **禁止**从 `modoverrides.lua` / `modsettings.lua` 删除模组；
> 3. 只隐藏 `all_clients_require_mod` 不为 `true` 的模组，客户端必需模组保持可见；
> 4. 覆盖本地 `mods/`、各分片 `ugc_mods/<cluster>/<shard>/content/322330/*` 与工坊下载缓存；
> 5. 每次启动世界前重新应用（面板 `internal/service/modhide` 自动完成；LuaJIT 更新后执行 `install-luajit.sh --repair --hide --selftest --no-set-bin`）；
> 6. 启动后控制台 `KnownModIndex:GetServerModNames()` 为空，同时日志仍有 `Loading mod:` 与 `[luajit] current vm type: jit`。

- 32 位 Linux LuaJIT 模式：面板 `bin=132`；`bin=32` 为未注入官方 32 位。
- 完整规则见配套 `dst-admin-go` 仓库的 `docs/mod-hiding.md` 与 `docs/32bit-luajit.md`；测试说明见 `tests/README.md`。
