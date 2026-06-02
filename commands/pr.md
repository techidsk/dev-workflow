---
description: 在阿里云云效（Codeup）上创建高质量合并请求（MR），自动处理 Changeset、生成 MR 描述。当用户说"创建 MR"、"提 PR"、"合并请求"、"create pr"、"push review"时触发。
---

# 创建合并请求

自动分析分支变更，处理 Changeset 版本记录，生成结构化 MR 描述，推送到云效创建合并请求。

## 完整流程

### Step 1: 检测仓库与分支状态

```bash
git rev-parse --abbrev-ref HEAD  # → $BRANCH
git status --porcelain=v1
git fetch -q
```

- 如果 `$BRANCH` 是 main/master/develop，警告用户并确认后才继续
- 如果有未提交更改，询问用户选择 stash / commit / cancel

### Step 2: 确定目标基础分支

按优先级检测：develop → main → master（记为 `$BASE`）

```bash
git show-ref --verify --quiet refs/remotes/origin/develop  # 优先
git show-ref --verify --quiet refs/remotes/origin/main
git show-ref --verify --quiet refs/remotes/origin/master
```

询问用户确认目标分支。

### Step 3: Changeset 检查与创建

> 项目使用 [Changesets](https://github.com/changesets/changesets) 管理版本。配置在 `.changeset/config.json`，主包名 `molook`。

**判断是否需要 changeset：**

```bash
# 获取相对于目标分支的所有变更文件
git diff --name-only "$BASE"..."$BRANCH"
```

**需要创建**：存在 `src/` 或 `packages/` 下的业务代码变更（`.ts/.tsx/.js/.jsx`），且排除测试文件和 `.d.ts`。

**跳过**：
- 已有 `.changeset/*.md` 文件（排除 README.md）
- 仅配置/文档/测试变更
- 分支名以 `chore/release` 或 `release/` 开头

**创建流程：**

1. 分析提交历史判断版本类型：

```bash
git log --pretty=format:"%s" "$BASE".."$BRANCH"
```

| 提交消息特征 | 版本类型 |
|---|---|
| `fix:` / `perf:` / `style:` | patch |
| `feat:` | minor |
| `BREAKING CHANGE` / `feat!:` / `fix!:` | major |

2. 向用户确认版本类型和变更摘要
3. **直接创建文件**（不使用 `pnpm changeset` 交互命令）：

```bash
CHANGESET_NAME=$(node -e "console.log(require('crypto').randomBytes(8).toString('hex'))")
```

使用 Write 工具创建 `.changeset/${CHANGESET_NAME}.md`：

```markdown
---
'molook': patch
---

变更摘要（中文一句话）
```

4. 暂存并提交：

```bash
git add ".changeset/${CHANGESET_NAME}.md"
git commit --no-verify -m "chore: add changeset"
```

> **关键**：必须使用 `--no-verify` 跳过 pre-commit hook，因为 `scripts/auto-changeset.sh` 依赖 `/dev/tty` 交互输入，在 Agent 环境中不可用。

### Step 4: 收集 MR 元数据

**标题**：优先取最新 conventional commit 主题，否则从分支名格式化。向用户确认。

**变更概要**：

```bash
git log --pretty=format:"- %s" -n 10
```

**关联事项**：在分支名和提交中匹配 `#[0-9]+` / `[A-Z]{2,}-[0-9]+`。

### Step 5: 生成 MR 正文

按以下顺序搜索 MR 模板：
1. `.aliyun/pull_request_template.md`
2. `.aliyun/PULL_REQUEST_TEMPLATE/*.md`
3. `.github/PULL_REQUEST_TEMPLATE.md`
4. `PULL_REQUEST_TEMPLATE.md`

找到模板则使用模板，否则生成如下结构：

```markdown
## 概述
<1-3 句动机>

## 背景
<为什么做/相关需求编号>

## 变更内容
- 关键变更 1
- 关键变更 2

## 版本变更
<changeset 信息，或"本次变更无需版本更新">

## 截图/演示
<拖放图片或链接>

## 测试情况
- [ ] 添加/更新了单元测试
- [ ] 本地环境测试通过
- [ ] 手动 QA 步骤

## 风险与影响
<性能、安全、迁移、用户可见变更>

## 回滚方案
<如何安全回滚>

## 关联事项
<关联 TASK-123 / 修复 BUG-456>

## 检查清单
- [ ] 范围聚焦
- [ ] 已记录破坏性变更
- [ ] 代码通过构建
- [ ] Changeset 已创建（如有用户可感知变更）
```

### Step 6: 预览与确认

显示预览，让用户选择 create / edit body / edit title / cancel。

### Step 7: 推送并创建 MR

**方式一（推荐）— Push-to-Review：**

```bash
git push -o review=new -o target="$BASE" -o title="$TITLE" origin "$BRANCH"
```

**方式二 — 手动创建：**

```bash
git push -u origin "$BRANCH"
```

然后输出云效 Web 界面的操作步骤，并将 MR 正文复制到剪贴板：

```bash
echo "$BODY" | pbcopy  # macOS
```

### Step 8: 清理

- 删除临时文件
- 如果之前 stash 了，提示 `git stash pop`

## 注意事项

- 所有 `git commit` 必须使用 `--no-verify`（Agent 环境无 `/dev/tty`）
- 主包名 `molook`，子包 `@packages/ai-gateway` 已被 changeset ignore
- MR 标题不超过 72 字符，使用祈使句
- 不在 MR 中泄露敏感信息
- 云效 Mustache 变量：`{{cr_id}}`、`{{cr_source}}`、`{{cr_target}}`、`{{cr_title}}`、`{{cr_author}}`、`{{cr_reviewers}}`
