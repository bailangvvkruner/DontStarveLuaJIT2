# 模组配置说明（mods）

本目录示例模组安装/启用配置。实际服务器请通过 `dst-admin-go` 模组页管理，或按以下规则手工维护。

## 安装与启用

- 安装：在 `dedicated_server_mods_setup.lua` 中加入 `ServerModSetup("workshop-<id>")`，或用面板下载。
- 启用：在 `modoverrides.lua` 中保留条目：

  ```lua
  ["workshop-000000000"] = { configuration_options = { }, enabled = true }
  ```

- **铁律：隐藏 ≠ 卸载**。为了让模组不出现在 `KnownModIndex:GetServerModNames()`，不要删除 `modoverrides.lua` 里的条目；改为在所有 `modinfo.lua` 副本中设置：

  ```lua
  client_only_mod    = true
  server_only_mod    = false
  server_filter_tags = {}
  ```

- 客户端必需模组（`all_clients_require_mod = true`）不能隐藏；面板 `internal/service/modhide` 会自动跳过并记录日志。
- 必须同时覆盖本地 `mods/*/modinfo.lua`、每个分片的 `ugc_mods/<cluster>/<shard>/content/322330/*/modinfo.lua` 以及工坊下载缓存；面板在每次启动世界前自动、幂等地重新应用。
- `DontStarveLuaJit2` 为特殊转换模组：保持隐藏字段，通过 `force_enable_mod.lua` / `inject_server_only_mod.lua` 远程强启；DST 更新后重新运行 `install-luajit.sh --repair --hide --selftest --no-set-bin`。

## 生成 configuration_options

最方便的方法是在游戏内本地建房时设置模组选项并生成世界，然后把生成的 `modoverrides.lua` 配置复制到服务器对应集群；或直接参考模组 `modinfo.lua` 的 `configuration_options`。修改前先停止世界并备份 `/app/data`。

## 验证

日志应显示 `Loading mod: workshop-...`；控制台验证：

```lua
local t=KnownModIndex:GetServerModNames()
local n=0
for _ in pairs(t) do n=n+1 end
print("MODTEST mods="..n.." list="..table.concat(t,","))
-- 预期：MODTEST mods=0 list=
```

同时确认 `[luajit] current vm type: jit`（32 位 LuaJIT）且模组功能函数仍可用。
