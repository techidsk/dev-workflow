---
description: 智能 Git 提交，自动生成 Conventional Commits 中文提交信息并处理 Changeset。仅在用户显式要求提交时触发。
---

# 智能 Git 提交

在保证提交安全边界的前提下，优先降低主会话上下文占用：大改动走子代理分析，小改动本地直出。

> **触发条件**：仅在用户显式要求提交代码时执行。

## 完整流程

### Step 1: 检查工作区状态

```bash
git rev-parse --abbrev-ref HEAD
git status --porcelain
```

如果没有任何变更，直接告知用户无需提交并结束。

**Worktree 检测**：执行以下命令判断是否在 worktree 中：

```bash
git rev-parse --git-dir          # worktree 时返回绝对路径（含 /worktrees/），主仓库返回 .git
git rev-parse --git-common-dir   # 始终返回主仓库 .git 路径
```

若 `--git-dir` 不等于 `--git-common-dir`，即为 worktree 环境。此时在后续输出中明确提示：

```
⚠ 当前处于 Worktree 环境
  分支：<branch>
  Worktree 路径：<当前目录>
  主仓库：<git-common-dir 的父目录>
```

确保用户清楚提交目标是 worktree 分支，而非主工作区分支。

### Step 2: 阈值判定（决定是否委派）

先用轻量命令评估变更规模：

```bash
git diff --shortstat
git diff --cached --shortstat
git status --porcelain | wc -l
```

满足任一条件即委派到 `git-commit-analyzer` 子代理（`model: fast`）：
- 变更文件数 > 10
- `insertions + deletions` > 300 行
- 出现多模块混合改动（如 `src/` + `packages/` + `scripts/`）

未达到阈值则由当前 Skill 直接分析。

> 子代理失败时，必须自动降级回当前 Skill 本地分析，不得中断提交流程。

### Step 3: 筛选并暂存当前会话相关文件

只提交当前会话实际修改/创建的文件，忽略无关变更。

```bash
git add <本次会话相关文件>
```

若无法可靠识别会话文件，可暂存全部变更文件。

### Step 4: 生成结构化分析结果

无论是本地分析还是子代理分析，必须产出以下结构化字段：

```yaml
type: feat|fix|refactor|style|docs|test|chore|perf
scope: <必填，英文模块名>
subject: <中文主题，<=50字>
body: <中文正文，说明为什么>
changesetLevel: none|patch|minor|major
changesetReason: <中文说明，必须可直接写入 changeset 摘要>
riskNotes: <可选，中文风险提示>
```

#### 类型与 changeset 映射
- `feat` -> `minor`
- `fix|perf|style|refactor|chore|docs|test` -> `patch`
- 含 `BREAKING CHANGE` 或 `!:` -> `major`
- 若暂存区无业务代码（非 `src/`、`packages/` 业务源码）-> `none`

#### changesetReason 写作约束（必须满足）
- 使用"做了什么 + 在哪里/针对谁 + 带来什么结果"的一句话结构。
- 必须包含至少一个具体对象（功能名、页面名、模块名、接口名、组件名等）。
- 必须包含至少一个具体动作（新增、修复、优化、重构、移除、调整等）。
- 必须体现用户可感知结果或开发者可感知结果（如稳定性、性能、流程变化）。
- 禁止笼统表述：`优化体验`、`若干改进`、`修复一些问题`、`功能完善`、`代码调整`、`常规更新`。

推荐模板（择一）：
- `在<模块/页面>中<动作><具体对象>，<结果/收益>。`
- `针对<场景/问题>，在<模块>完成<动作>，<结果/收益>。`

#### changesetReason 示例（好 vs 不好）
- ❌ `优化了画布体验` → ✅ `在画布版本历史面板新增手动快照入口，用户可在关键节点主动保存并回溯版本。`
- ❌ `修复一些版本问题` → ✅ `修复画布自动版本触发重复执行的问题，避免短时间内生成多条冗余快照记录。`
- ❌ `调整了导出逻辑` → ✅ `调整多选导出菜单的可用状态判断，未选中节点时禁用导出按钮并显示明确提示。`
- ❌ `优化性能` → ✅ `优化画布节点布局计算策略，减少拖拽场景下的重复重排，提升大画布操作流畅度。`

#### changesetReason 三秒自检（提交前）
- 有对象吗：是否出现了具体模块、页面、组件、接口或流程名称。
- 有动作吗：是否包含明确动作词（新增、修复、优化、重构、移除、调整）。
- 有结果吗：是否写出用户侧或开发侧可感知的结果。

### Step 5: 组装提交信息

格式固定：

```text
<type>(<scope>): <subject>

<body>
```

规则：
- `type` 英文
- `scope` 必填英文，不可省略
- `subject/body` 必须中文

### Step 6: 创建 Changeset（在 git add 之后、git commit 之前）

**判定 `changesetLevel`**：回顾 Step 4 的分析结果。

- 若 `changesetLevel == none`（暂存区无 `src/`、`packages/` 业务源码），跳过本步骤。
- 若 `changesetLevel != none`，**必须**执行以下三条命令（不可省略、不可合并到其他步骤）：

```bash
# 6-1. 生成随机文件名
CHANGESET_NAME=$(node -e "console.log(require('crypto').randomBytes(8).toString('hex'))")

# 6-2. 写入 changeset 文件
cat > ".changeset/${CHANGESET_NAME}.md" <<'CHANGESET_EOF'
---
'molook': <patch|minor|major>
---

<中文变更摘要，与 Step 4 的 changesetReason 一致>
CHANGESET_EOF

# 6-3. 加入暂存区
git add ".changeset/${CHANGESET_NAME}.md"
```

**为什么必须在此步骤完成**：Step 8 的 `git commit` 会触发 pre-commit hook（`auto-changeset.sh`）。
该脚本在非交互式环境（Agent / CI）中无法弹出交互提示，会自动跳过。
如果 Step 6 没有提前把 changeset 放入暂存区，changeset 就永远不会被创建。
当暂存区已包含 `.changeset/*.md` 文件时，hook 会直接 `exit 0`，不触发任何提示。

### Step 6.5: 格式化已暂存文件

在预览前自动格式化，避免 pre-commit hook 因格式问题失败后需要手动修复再重新提交，浪费 token 和来回。

**Worktree 环境检查**：若检测到处于 worktree 且当前目录下不存在 `node_modules`，跳过格式化步骤并提示：

```
⚠ Worktree 环境未安装依赖，跳过格式化步骤。如需格式化请先执行 pnpm install。
```

否则执行格式化，并只重新暂存原本已暂存的文件（**禁止使用 `git add -u`** 或 `git add .`）：

```bash
# 1. 用 NUL 分隔记录当前已暂存文件列表，安全处理换行/空格/特殊字符
git diff --cached --name-only -z > /tmp/claude-commit-staged.list

# 2. 执行格式化（biome 可能修改部分文件，使其变成未暂存状态）
pnpm format:staged:fix

# 3. 用 NUL 分隔精确重新暂存原列表，避免 shell word-splitting 把多文件拼成一个路径
xargs -0 -a /tmp/claude-commit-staged.list git add --
rm -f /tmp/claude-commit-staged.list
```

**为什么必须用 `-z` + `xargs -0`**：
- `STAGED_FILES=$(git diff --cached --name-only)` + `git add $STAGED_FILES` 看似可行，但当列表中混入 changeset 等多个文件时，未加引号的展开会按 IFS（含换行）拆分；
  一旦遇到任何路径字段含特殊字符或子进程输出混入，就会拼成形如 `'.changeset/xxx.md\nsrc/...'` 的"单一路径"，git 报 `could not open directory`（exit 128）。
- NUL 分隔是 git/xargs 跨平台传递路径列表的标准做法，对所有路径都安全。

- `format:staged:fix` 会对暂存区文件执行 `biome check --write --unsafe`，自动修复 import 排序和代码格式。
- 此步骤在 changeset 暂存之后执行，确保 changeset 文件也被纳入格式化与重新暂存范围。
- 若该步骤失败，**不得**降级为 `git add -u`/`git add .`；可直接跳过本步骤，让 Step 8 的 pre-commit `format:staged` hook 兜底（hook 会再跑一次格式化）。

### Step 7: 预览与确认

#### 自动提交快速通道（满足条件时跳过用户确认）

当**同时满足**以下所有条件时，直接打印一段简短摘要后立刻进入 Step 8 执行提交，**不**等待用户输入：

- 涉及文件数 ≤ 2
- `insertions + deletions` ≤ 50 行
- `changesetLevel == none`（无业务代码改动，无需写 changeset）
- 无 `riskNotes`（Step 4 未识别出风险）
- 不在 worktree 环境（worktree 场景统一保留确认，避免误判分支）

简短摘要格式：

```text
✓ 小改动，自动提交
  <type>(<scope>): <subject>
  涉及文件: file1[, file2]
```

打印后立即执行 Step 8。若 Step 8 commit 失败（hook 拦截等），按常规错误处理，不再回到本步骤。

#### 标准预览（不满足快速通道条件时）

输出以下预览并等待用户 `ok / edit / cancel`：

```text
提交类型: <type>
影响范围: <scope>
Changeset: <none|patch|minor|major>
提交信息:
────────────────────────────
<完整提交信息>
────────────────────────────
涉及文件 (N 个):
  - file1
  - file2
```

如果 `changesetLevel != none`，额外显示：

```text
Changeset 文件: .changeset/<name>.md（已暂存）
```

并在显示预览前执行 changeset 质量自检（不通过则必须回到 Step 4 重写）：
- 是否出现了具体模块或对象名称（不是"相关功能""若干模块"这类泛称）
- 是否包含明确动作词（新增/修复/优化/重构/移除/调整）
- 是否说明结果或影响（用户侧或开发侧）
- 是否避免笼统词（见 Step 4 禁用列表）
- 长度建议 18~60 个中文字符，避免过短或堆砌细节

### Step 8: 执行提交

```bash
git commit -m "$(cat <<'EOF'
<完整提交信息>
EOF
)"
git log -1 --oneline
```

> **不要使用 `--no-verify`**。pre-commit hook 会执行 `format:staged`、`type-check:staged` 和 `auto-changeset.sh`，
> 这些检查应当正常运行。只要 Step 6 已将 changeset 加入暂存区，`auto-changeset.sh` 会检测到并直接通过。
>
> 如果 hook 因非交互式环境失败（极少见），在报错日志中确认失败原因后，可降级为 `git commit --no-verify`，
> 但必须在响应中向用户说明跳过了哪些检查。

## 注意事项

- 不提交敏感信息（`.env`、密钥、凭证）
- 一次提交尽量只做一件事
- 不主动询问是否推送远端
- 不主动汇报无关未提交文件
