---
description: 解决 Git worktree 之间或分支之间的代码冲突，自动分析冲突内容并智能合并。当用户说"解决冲突"、"合并冲突"、"resolve conflicts"、"merge conflicts"、"worktree 冲突"、"分支冲突"时触发。
---

# Git 冲突解决

自动分析并解决 Git worktree 之间或分支之间的代码冲突，支持智能合并策略。

## 完整流程

### Step 1: 诊断冲突场景

先判断用户所处的冲突场景：

```bash
# 检查当前是否处于合并/变基冲突状态
git status
# 查看当前分支
git rev-parse --abbrev-ref HEAD
# 列出所有 worktree
git worktree list
```

根据输出判断场景类型：

| 场景 | 特征 | 处理方式 |
|---|---|---|
| **合并冲突** | `git status` 显示 `Unmerged paths` | → 走 Step 2a |
| **Worktree 间同步** | 用户想将一个 worktree 的变更同步到另一个 | → 走 Step 2b |
| **分支间合并** | 用户想合并两个分支但尚未执行 merge | → 走 Step 2c |
| **变基冲突** | `git status` 显示 `rebase in progress` | → 走 Step 2d |

### Step 2a: 处理已存在的合并冲突

**2a-1: 列出所有冲突文件**

```bash
git diff --name-only --diff-filter=U
```

**2a-2: 逐文件分析冲突**

对每个冲突文件，使用 Read 工具读取文件内容，定位所有 `<<<<<<<`、`=======`、`>>>>>>>` 冲突标记。

**2a-3: 智能合并决策**

对每个冲突块，分析两侧代码意图：

- **功能不冲突**（双方改不同内容）→ 保留双方改动
- **功能冲突**（双方改同一内容）→ 展示给用户选择，提供合并建议
- **一方是重构、一方是新功能** → 在重构基础上应用新功能
- **纯格式/import 冲突** → 自动合并，保留完整 import

**2a-4: 解决冲突**

使用 Edit 工具移除冲突标记，写入合并后的代码。

**2a-5: 验证解决结果**

```bash
# 确认无残留冲突标记
grep -r '<<<<<<< \|======= \|>>>>>>> ' <file>
# 检查语法（TypeScript）
pnpm type-check 2>&1 | head -30
```

### Step 2b: Worktree 间同步

当用户需要将一个 worktree 的变更同步到当前 worktree：

**2b-1: 确认 worktree 信息**

```bash
git worktree list
```

**2b-2: 预览差异**

```bash
# 查看两个分支的差异
git diff <source-branch>..<target-branch> --stat
# 查看具体文件差异
git diff <source-branch>..<target-branch> -- <file>
```

**2b-3: 选择同步策略**

| 策略 | 命令 | 适用场景 |
|---|---|---|
| Cherry-pick 单次提交 | `git cherry-pick <commit>` | 只需某个提交 |
| 合并整个分支 | `git merge <branch>` | 需要所有变更 |
| 只同步特定文件 | `git checkout <branch> -- <file>` | 只需某些文件 |
| 生成补丁再应用 | `git diff > patch && git apply patch` | 灵活控制 |

**2b-4: 执行同步**

根据用户选择的策略执行，如果产生冲突则回到 Step 2a 处理。

### Step 2c: 分支间合并（预检）

在执行 merge 之前先预检冲突：

**2c-1: 预检差异**

```bash
# 查看将要合并的变更概览
git log --oneline <target>..<source>
# 查看文件级差异
git diff <target>...<source> --stat
# 模拟合并，检查是否有冲突（不实际合并）
git merge --no-commit --no-ff <source> 2>&1
```

**2c-2: 如果预检发现冲突**

```bash
# 查看冲突文件
git diff --name-only --diff-filter=U
```

展示冲突概览给用户：

```
将要合并: <source> → <target>
新提交数: N 个
冲突文件: M 个
  - path/to/file1.ts (双方修改)
  - path/to/file2.ts (双方修改)
无冲突文件: K 个
```

然后走 Step 2a 处理冲突。

**2c-3: 如果无冲突**

```bash
# 提交合并结果
git merge --no-ff <source> -m "merge: 合并 <source> 到 <target>"
```

或中止模拟合并让用户自行决定：

```bash
git merge --abort
```

### Step 2d: 变基冲突

```bash
# 查看变基进度
git status
# 解决冲突后继续变基
git rebase --continue
# 或中止
git rebase --abort
```

冲突解决方式同 Step 2a。

### Step 3: 最终验证

冲突全部解决后：

```bash
# 确认没有残留冲突标记
grep -r '<<<<<<< \|======= \|>>>>>>> ' src/
# 类型检查
pnpm type-check 2>&1 | head -50
# 确认 git 状态干净
git status
```

### Step 4: 报告结果

```
冲突解决完成
────────────────────────────
场景: <合并冲突 | worktree 同步 | 分支合并 | 变基冲突>
处理文件: N 个
  ✅ path/to/file1.ts - 自动合并（双方改动不冲突）
  ✅ path/to/file2.ts - 手动选择（保留 <branch> 侧）
  ✅ path/to/file3.ts - 智能合并（合并双方改动）
类型检查: 通过 ✅
────────────────────────────
```

## 冲突解决策略优先级

1. **自动合并**：双方改动不冲突（不同行 / 不同函数），直接合并
2. **语义合并**：双方改动有关联但可兼容（如一方添加 import，另一方添加不同 import），智能合并
3. **用户选择**：双方改动冲突且无法自动判断时，展示两侧代码和分析，让用户选择
4. **重构优先**：一方是重构（不改行为）、一方是功能变更时，基于重构结果应用功能变更

## 常见冲突类型速查

| 冲突类型 | 自动解决 | 策略 |
|---|---|---|
| Import 语句 | ✅ | 合并所有 import，去重排序 |
| Package.json 依赖版本 | ✅ | 取较新版本 |
| Lock 文件 (pnpm-lock.yaml) | ✅ | 重新生成：`pnpm install` |
| 类型定义 (.d.ts) | ✅ | 合并所有类型定义 |
| 样式文件 | ⚠️ | 检查是否有覆盖，无覆盖则合并 |
| 组件逻辑 | ❌ | 需分析意图，提供建议 |
| 数据库 Schema | ❌ | 需手动确认，涉及数据完整性 |
| 配置文件 | ⚠️ | 通常可自动合并，但需检查 |

## 注意事项

- **不要**使用 `git checkout --ours` 或 `--theirs` 粗暴解决，除非用户明确要求
- 解决冲突前始终先预览差异，确认理解双方意图
- lock 文件（pnpm-lock.yaml）冲突不要手动编辑，删除后重新 `pnpm install`
- 涉及数据库 Schema（Prisma）冲突时要特别谨慎，可能影响迁移
- 合并完成后务必运行类型检查，确保没有引入类型错误
- 如果冲突过于复杂，建议用户分步合并而非一次性解决所有冲突
