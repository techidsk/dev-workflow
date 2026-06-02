---
description: 在将 merge-uat 推送或合并到 prod-next 前，自动评估变更规模并生成可读 changelog 摘要，再输出推送前确认清单。当用户说"uat 推 prod"、"merge-uat"、"prod-next"、"发版前检查"、"变化规模"、"上线前确认"时触发。
---

# UAT 到生产推送前检查

用于 `merge-uat` 准备推送/合并到 `prod-next` 的场景。目标是先回答两个问题：

1. 这次改动规模有多大（风险等级）
2. 这次大概改了什么（面向业务的 changelog 摘要）

## 默认参数

- `SOURCE_BRANCH=merge-uat`
- `TARGET_BRANCH=prod-next`
- `REMOTE=origin`

如果用户明确给了其他分支名，优先使用用户参数。

## 执行流程

### Step 1：同步并校验分支

```bash
git fetch origin --prune
git show-ref --verify --quiet refs/remotes/origin/merge-uat
git show-ref --verify --quiet refs/remotes/origin/prod-next
```

- 任一分支不存在：停止并提示用户确认分支名。
- 默认比较区间使用：`origin/prod-next...origin/merge-uat`。

### Step 2：计算变化规模（硬指标）

运行以下命令：

```bash
git rev-list --count origin/prod-next..origin/merge-uat
git diff --shortstat origin/prod-next...origin/merge-uat
git diff --name-only origin/prod-next...origin/merge-uat
git log --oneline origin/prod-next..origin/merge-uat
```

提取指标：

- `commitCount`: 待进入生产的提交数
- `changedFiles`: 变更文件数
- `insertions/deletions`: 新增/删除行数
- `topPaths`: 主要变更目录（按文件数量排序）

### Step 3：识别风险放大项（软指标）

检查是否触发高风险区域：

- 数据库相关：`prisma-overseas/`、`migrate`、`schema.prisma`
- 认证与权限：`src/auth/`、`src/lib/permission/`、`authHandler`
- 核心基础设施：`src/proxy.ts`、`src/server/`、`packages/ai-gateway/`
- 配置与发布链路：`.changeset/`、`package.json`、发布脚本

建议额外查看：

```bash
git diff --name-only origin/prod-next...origin/merge-uat | grep -E "prisma-overseas|schema\.prisma|src/auth|src/lib/permission|src/proxy\.ts|src/server|packages/ai-gateway|\.changeset|package\.json"
```

### Step 4：生成 changelog 摘要

优先级：

1. **Changeset 内容**（最接近发布语义）
2. Conventional Commits（`feat`/`fix`/`perf`）
3. 目录级变更归纳（作为补充）

建议命令：

```bash
git diff --name-only origin/prod-next...origin/merge-uat | grep "^\.changeset/.*\.md$"
git log --pretty=format:"%s" origin/prod-next..origin/merge-uat
```

输出为"用户可读"语言，避免仅复述技术实现细节。

### Step 5：给出规模评级与推送建议

默认评级规则（可按团队习惯调整）：

- `Small`：`commitCount <= 10` 且 `changedFiles <= 30` 且无高风险区域
- `Medium`：`commitCount <= 30` 或 `changedFiles <= 120`，有少量高风险触达
- `Large`：超过上述阈值，或涉及数据库/认证/发布链路核心改动

输出建议：

- `Small`：可推进，做基础回归后推送
- `Medium`：建议先做重点回归并二次确认 changeset
- `Large`：建议拆批次/灰度，必须补充回归结论再推送

## 输出模板（每次都用）

```markdown
## merge-uat → prod-next 推送前检查

### 1) 变化规模
- 提交数: <commitCount>
- 文件数: <changedFiles>
- 代码行: +<insertions> / -<deletions>
- 主要目录: <topPaths>
- 风险放大项: <none 或 列表>
- 规模评级: <Small|Medium|Large>

### 2) Changelog（面向业务）
- ✨ 新功能: <1-3 条>
- 🐛 修复: <1-3 条>
- 🔧 优化: <1-3 条>
- ⚠️ 注意事项: <破坏性变更/配置变更/迁移说明>

### 3) 推送前确认清单
- [ ] changeset 已覆盖用户可感知变更
- [ ] 关键路径回归已通过（登录/支付/核心创作链路）
- [ ] 数据库或权限改动已评审
- [ ] 已确认本次推送窗口与回滚方案

结论: <建议推送 / 建议延后并补充验证>
```

## 使用示例

用户说：

- "帮我评估一下 merge-uat 推 prod-next 前的变化规模"
- "给我一份这次上线前的 changelog 摘要"
- "uat 推 prod 前先做检查"

执行本技能完整流程，输出统一模板结果，再询问用户是否继续后续推送动作。

## 约束

- 只做检查与汇总，不自动 `git push`
- 发现分支未同步或信息不足时，先提示风险，不做臆断
- 摘要以"业务影响"为主，不仅仅是文件列表
