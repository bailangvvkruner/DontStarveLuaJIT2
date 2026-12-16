# docs/DrawCacheRender.md

> **32 位 Linux 分支铁律（模组隐藏）**：服务器模组列表必须“纯净无 mod”且功能模组继续加载。只改 `modinfo.lua` 的 `client_only_mod = true`、`server_only_mod = false`、`server_filter_tags = {}`；**禁止**从 `modoverrides.lua` 删除模组；仅隐藏非 `all_clients_require_mod = true` 的模组；覆盖本地 `mods/`、各分片 `ugc_mods/` 与工坊缓存；每次启动世界前重新应用（面板 `internal/service/modhide` 已自动化）；启动后验证 `KnownModIndex:GetServerModNames()` 为空且日志仍有 `Loading mod:` 与 `[luajit] current vm type: jit`。详见 [README.md](../README.md) 与 [AGENTS.md](../AGENTS.md)。

DrawCacheRender 渲染流程（7 阶段）
Phase 1 — 帧选择
- 调用 sAnim::GetFrame(playMode, time) 得到 sFrame*，null 则退出
Phase 2 — 变换矩阵
- CalculateScaleMatrix 计算世界变换 × 缩放矩阵
- 三分支：普通 / 全 billboard / 圆柱 billboard
Phase 3 — 全局 Shader 设置（每节点一次）
- 侵蚀贴图绑定（slot 0）、纹理状态/过滤
- AddColour/MultColour → RGBA 解包 → AutoShaderConstant
- 根据 haunted flag + effectOverride 选择 shader
- SetBlendMode / SetDepthBias / SetVertexDescription
Phase 4 — Pass 循环（1~2 次）
- Pass 0：stencil mask write（关闭 color/depth write）
- Pass 1：正常 color 绘制
- 每 pass 应用旋转矩阵、上传 model matrix 常量
Phase 5 — 隐藏层/符号预处理
- 遍历 sFrame::numObjects，为 override 槽（TDC+0xD8..0xF7）匹配元素索引
Phase 6 — 元素内循环（核心）
for each sAnimElement in pFrame:
  GetOverrideBuildForSymbol(symbolHash, buildFrame) → (pBuild, pSBSF)
  ApplyTextures(pBuild) if pBuild changed
  elemFinal = passMatrix * elemAffine(m_a/b/c/d/m_tx/m_ty)
  upload as AutoShaderConstant
  if vbHandle2 valid: Draw(vertexStart2, vertexCount2)
  if vbHandle  valid: Draw(vertexStart, vertexCount)
- Draw order：secondary VB（bloom underlay）先画，primary 后画
Phase 7 — 清理
- 恢复 depth func、stencil func、color write
- 销毁 6 个 AutoShaderConstant RAII 对象