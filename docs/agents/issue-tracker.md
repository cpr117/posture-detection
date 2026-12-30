# 本地任务管理

每个功能使用独立目录 `.scratch/<feature-slug>/`。技能要求发布需求或任务时，在本地按需创建目录和文件，无需创建远程 Issue。

- 需求说明写入 `spec.md`。
- 每个任务单独写入 `issues/<NN>-<slug>.md`，编号从 `01` 开始。
- 在任务文件顶部用 `Status:` 记录[分类标签](triage-labels.md)，例如 `Status: needs-triage`。
- 将讨论按时间顺序追加到文件末尾的 `## Comments` 下。
- 读取任务时，按指定路径或当前功能下的编号查找。若多个功能有相同编号且无法确定所属功能，先确认路径。

## 使用 `/wayfinder` 探索问题

在 `.scratch/<effort>/map.md` 中维护 `## Notes`、`## Decisions so far` 和 `## Fog`。子任务沿用 `issues/<NN>-<slug>.md` 的命名方式，正文写明待解答的问题。

1. 用 `Type:` 标明 `research`、`prototype`、`grilling` 或 `task`。有依赖时，在文件顶部列出 `Blocked by: 01, 02`。
2. 按编号选择首个未领取、未解决且所有依赖都已解决的子任务。开始前写入并保存 `Status: claimed`。
3. 在 `## Answer` 下追加结论，更新为 `Status: resolved`，再将摘要和子任务链接写入 `map.md` 的 `## Decisions so far`。
