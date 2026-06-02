---
description: 执行版本发布流程，消费 Changeset 更新版本号、生成 CHANGELOG、发送飞书通知、提交发版产物并推送。当用户说"发版"、"release"、"发布版本"、"升级版本"、"版本发布"时触发。
---

# 版本发布

消费 Changeset 文件，自动更新版本号、生成 CHANGELOG、发送飞书通知、提交发版产物并推送。

## 前置条件

- `.changeset/` 目录下存在待消费的 changeset 文件（`.md`，排除 `README.md`）
- `.env.local` 中配置了 `FEISHU_BOT_WEBHOOK_URL`（可选，未配置则跳过飞书通知）

## 完整流程

### Step 1: 检查工作区状态

```bash
git rev-parse --abbrev-ref HEAD  # → $BRANCH
git status --porcelain
```

- 如果有未提交的变更，**先提交或 stash**，不要带着脏工作区发版
- 确认当前分支是否为发版分支（`prod-next`、`merge-uat`）

### Step 2: 检查并汇总 Changeset

列出 `.changeset/` 目录下的 `.md` 文件（排除 `README.md`），读取全部内容后**按业务模块汇总**，而非逐条罗列文件名。

**汇总方法：**

1. 读取所有 changeset，提取版本类型（patch/minor/major）和摘要
2. 根据摘要内容归纳为业务模块（如：知识库、镜头面板、管理后台、权限、画布 等）
3. 同一模块的多个 changeset 合并描述，突出关键变更
4. 按 **新功能（minor）** → **优化与修复（patch）** 分组展示

**输出格式：**

```
当前版本: v{currentVersion} → 预计新版本: v{newVersion}
共 {count} 个 changeset（{minorCount} minor, {patchCount} patch）
━━━━━━━━━━━━━━━━━━━━━━━━━━━━

✦ 新功能
  【知识库】编辑器迁移到 Yjs 实时协作，文档列表重构为树形结构 + 右键菜单
  【镜头面板】两栏布局重构，新增媒体浏览弹窗与 AI 提示词对话生成
  【旁白声线】新增声线配置页 + Admin 管理模块
  ...

✦ 优化与修复
  【管理后台】提取通用布局组件，Provider 页面合并，按钮增加 Tooltip
  【任务系统】修复已删除任务详情缺失、创建者信息不显示等问题
  ...
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

**版本号计算规则**（多个 changeset 取最高级别）：

| changeset 中最高级别 | 版本变化 |
|---|---|
| patch | x.y.z → x.y.(z+1) |
| minor | x.y.z → x.(y+1).0 |
| major | x.y.z → (x+1).0.0 |

如果没有 changeset 文件，告知用户无需发版，建议先运行 `pnpm changeset` 创建。

### Step 3: 用户确认

向用户确认是否继续发版。如需调整，可先手动编辑 changeset 文件中的版本类型或摘要。

### Step 4: 执行发版命令

```bash
pnpm release
```

此命令依次执行：
1. `pnpm changeset:version` — 消费 changeset，更新 `package.json` version + 生成 `CHANGELOG.md`
2. `pnpm changeset:tag` — 打 git tag（格式：`molook@x.y.z`）
3. `pnpm notify:release` — 发送飞书发版通知（读取 `CHANGELOG.md` 最新版本内容推送到群）

> 如果飞书通知失败，脚本不会中断，继续执行后续步骤。

### Step 5: 提交发版产物（仅提交发版相关文件）

```bash
# 读取更新后的版本号
NEW_VERSION=$(node -p "require('./package.json').version")

# 仅暂存发版产物（避免误提交工作区其他改动）
git add package.json CHANGELOG.md
git add -u .changeset

# 提交
git commit -m "chore(release): v${NEW_VERSION}"
```

> 默认不跳过 hook，与仓库脚本和本地发布流程保持一致。
> 若在非交互环境遇到 hook 阻塞，再按需使用 `--no-verify` 作为兜底。
> 注意：commit message 不要用 `<<'EOF'` 单引号 heredoc，会阻止变量展开。

### Step 6: 推送到远程

```bash
git push && git push --tags
```

> 默认不跳过 pre-push 检查；仅在紧急场景使用 `git push --no-verify`。

### Step 7: 确认结果

```bash
git log -1 --oneline
git tag -l --sort=-v:refname | head -3
```

向用户汇报：

```
发版完成
版本: v{newVersion}
Tag: molook@{newVersion}
提交: {commitHash} chore(release): v{newVersion}
```

## 异常处理

| 场景 | 处理方式 |
|---|---|
| 没有 changeset 文件 | 提示用户先创建 changeset（`pnpm changeset`）|
| 工作区有未提交变更 | 提示先提交或 stash |
| `pnpm release` 执行失败 | 检查报错信息，常见原因见下方 |
| 飞书通知失败 | 不影响发版流程，仅记录警告 |
| push 被 pre-push hook 拒绝 | 按提示补齐 changeset / 版本变更；紧急情况下可用 `--no-verify` |

### `pnpm release` 常见失败原因

| 报错 | 原因 | 解决方式 |
|---|---|---|
| `Found changeset for package X which is not in the workspace` | `pnpm-workspace.yaml` 没有包含该包所在目录（根包需要 `'.'`） | 确认 `pnpm-workspace.yaml` 的 `packages` 列表包含 `'.'`（根包）|
| changeset 格式错误 | frontmatter 中版本类型不是 `patch`/`minor`/`major`（如误写为 `feat`/`fix`/`refactor`）| 修正为 `patch`、`minor` 或 `major` |
| 包名不匹配 | changeset 中的包名与 `package.json` 的 `name` 不一致 | 统一使用 `molook` |

## 注意事项

- 主包名 `molook`，子包 `@packages/ai-gateway` 已被 changeset ignore
- changeset 的 baseBranch 配置为 `prod-next`
- `pnpm release` 会**删除**已消费的 changeset 文件，这是正常行为
- tag 格式为 `molook@x.y.z`（由 changeset tag 自动生成）
- 发版后不要手动修改 `package.json` 的 version 字段

## 持续开发阶段（无稳定生产版）建议

如果当前业务持续迭代、还没有稳定生产版本，建议先使用 Changesets 的预发布模式：

```bash
# 进入 beta 预发布模式（首次进入执行一次）
pnpm changeset:pre:enter:beta

# 日常发版仍使用原命令
pnpm release

# 稳定前切换到 rc（可选）
pnpm changeset:pre:enter:rc

# 准备发正式版时退出预发布模式（执行一次）
pnpm changeset:pre:exit
```

- 预发布阶段不会阻碍你持续打标签与沉淀 CHANGELOG。
- 等功能冻结并通过回归后，再退出 pre 模式并发正式版本。
