---
description: 处理生产紧急修复流程：从 prod-next 创建 hotfix 分支、最小化修复并提 PR，上线后自动回合并到 merge-uat。当用户说"hotfix"、"紧急修复"、"线上 bug"、"生产故障"、"快速修复"时触发。
---

# Hotfix（生产紧急修复）

适用于：`merge-uat` 有开发中功能，不能直接发生产，但线上出现重大 bug 需要快速修复。

## 目标

1. **先恢复生产**
2. **不把半成品带到生产**
3. **修复回流到 merge-uat，保持分支一致**

---

## Step 1: 收集输入

从用户消息中提取（不全则询问）：

| 参数 | 说明 | 示例 |
|---|---|---|
| `$BUG_DESC` | bug 描述 | 登录后 500 |
| `$SEVERITY` | 严重级别 | P0/P1/P2 |
| `$BASE` | 基线分支 | `prod-next` |
| `$PROD_TARGET` | 生产目标分支 | `prod-next` |
| `$UAT_TARGET` | 回流目标分支 | `merge-uat` |

分支命名：

```text
hotfix/<yyyymmdd>-<keyword>
```

---

## Step 2: 检查工作区状态

```bash
git rev-parse --abbrev-ref HEAD
git status --porcelain
git fetch origin
```

- 如果有未提交改动：提示用户 `stash / commit / cancel`
- 禁止带脏工作区进入 hotfix

---

## Step 3: 从 prod-next 创建 hotfix 分支

```bash
git checkout prod-next
git pull origin prod-next
git checkout -b hotfix/<yyyymmdd>-<keyword>
```

> 关键原则：hotfix 必须从 `prod-next` 拉起，不从 `merge-uat` 拉起。

---

## Step 4: 实施最小修复

- 仅改 bug 相关文件
- 禁止顺手重构、禁止混入新功能
- 如可通过 Feature Flag 降级风险路径，优先“降级 + 修复”

建议先做：

```bash
git diff --stat
```

确保改动范围可控。

---

## Step 5: 验证修复

至少执行：

```bash
pnpm type-check
pnpm test -- --run <相关测试文件或目录>
```

如果没有对应自动化测试，补充手测清单并记录结果。

---

## Step 6: Changeset 策略

如果是用户可感知修复，创建 patch changeset。

示例：

```md
---
'molook': patch
---

修复 <核心问题>，避免 <用户影响>。
```

---

## Step 7: 提交 hotfix

```bash
git add -A
git commit -m "$(cat <<'EOF'
fix(<scope>): <中文问题摘要>

<为什么修这个问题，以及如何避免再次发生>
EOF
)"
```

---

## Step 8: 推送并创建生产 PR

```bash
git push -u origin hotfix/<yyyymmdd>-<keyword>
```

创建 PR：

- 源分支：`hotfix/<...>`
- 目标分支：`prod-next`
- 标题：`hotfix: <中文问题摘要>`

PR 内容至少包含：

- 影响范围
- 根因
- 修复方案
- 验证结果
- 回滚方案

---

## Step 9: 合并生产后回流 UAT

生产 PR 合并后，必须执行回流（防止分支漂移）：

### 方案 A（推荐）

创建 PR：`prod-next` -> `merge-uat`

### 方案 B（备选）

将 hotfix commit cherry-pick 到 `merge-uat`：

```bash
git checkout merge-uat
git pull origin merge-uat
git cherry-pick <hotfix_commit_sha>
git push origin merge-uat
```

---

## Step 10: 最终汇报格式

```text
Hotfix 已完成
────────────────────────────
bug: <BUG_DESC>
严重级别: <P0/P1/P2>
hotfix 分支: hotfix/<...>
生产 PR: <url/编号>
UAT 回流 PR: <url/编号>
验证状态: type-check/test 已通过
────────────────────────────
```

## 异常处理

| 场景 | 处理方式 |
|---|---|
| hotfix 与 prod-next 冲突 | 先 rebase 到最新 prod-next，必要时拆小修复提交 |
| 生产 PR 通过但回流冲突 | 优先保留 hotfix 语义，逐文件解决后再合并 |
| 修复依赖未发布功能 | 改为“降级兜底方案”先止血，再排期完整修复 |
| 修复后测试失败 | 不合并生产，继续修复直到通过 |

## 注意事项

- 不要在 `merge-uat` 直接修复后推生产
- 不要手动修改版本号
- Hotfix 完成后一定要回流 `merge-uat`
