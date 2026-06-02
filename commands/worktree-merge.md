---
description: 将当前 Worktree 分支合并回目标主分支（默认 merge-uat），处理冲突并可选清理 worktree。当用户说"合并 worktree"、"worktree merge"、"合并到主分支"、"merge back"时触发。
---

# Worktree 合并到主分支

将当前 worktree 的开发成果合并回目标分支，完成开发闭环。

> **触发条件**：仅在用户明确要求将 worktree 合并回主分支时执行。

## 完整流程

### Step 1: 检查 Worktree 环境

```bash
git rev-parse --git-dir
git rev-parse --git-common-dir
git rev-parse --abbrev-ref HEAD
pwd
```

**判断规则**：
- 若 `--git-dir` 等于 `--git-common-dir`（即 `.git`），说明当前在**主工作区**，不是 worktree。
  - 提示：「当前不在 worktree 环境，无需使用此命令。如需合并分支请直接使用 git merge。」并终止。
- 若两者不同，则确认当前在 worktree，继续执行。

输出环境信息：
```
Worktree 分支：<current-branch>
Worktree 路径：<pwd>
主仓库路径：<git-common-dir 的父目录>
目标分支：merge-uat（默认，可在下方选择覆盖）
```

### Step 2: 确认无未提交变更

```bash
git status --porcelain
```

若有未提交变更，提示：
```
⚠ 存在未提交的变更，请先执行 /commit 完成提交后再合并。
```
并终止流程。

### Step 3: 确认目标分支

默认目标分支为 `merge-uat`。询问用户是否需要修改目标分支：

```
目标分支：merge-uat
是否使用此分支？直接回复 ok 确认，或输入其他分支名覆盖。
```

### Step 4: 推送 worktree 分支到 origin

```bash
git push origin <current-branch>
```

若远端已有同名分支，执行：
```bash
git push origin <current-branch> --force-with-lease
```

推送成功后提示分支已同步到远端，方便追溯。

### Step 5: 选择合并方式

展示选项，等待用户确认：

```
请选择合并方式：
  1. merge        保留完整分支历史，生成 merge commit（推荐，历史可追溯）
  2. squash       将所有提交压缩为一个 commit 合并（历史简洁）
  3. rebase       变基到目标分支末尾，线性历史（适合小功能）

直接回复数字或方式名称。
```

### Step 6: 执行合并

切换到主仓库目录操作（**不改变用户当前所在目录**，用绝对路径执行）：

```bash
# 获取主仓库路径
MAIN_REPO=$(git rev-parse --git-common-dir | sed 's|/\.git.*||')
WORKTREE_BRANCH=$(git rev-parse --abbrev-ref HEAD)
TARGET_BRANCH=merge-uat   # 或用户指定的分支

# 在主仓库中操作
cd "$MAIN_REPO"
git fetch origin
git checkout "$TARGET_BRANCH"
git pull origin "$TARGET_BRANCH"
```

根据用户选择：

**merge（默认）**：
```bash
git merge "$WORKTREE_BRANCH" --no-ff -m "merge: 合并 $WORKTREE_BRANCH 到 $TARGET_BRANCH"
```

**squash**：
```bash
git merge "$WORKTREE_BRANCH" --squash
# 提示用户填写 commit message，或自动生成
git commit -m "feat: squash merge $WORKTREE_BRANCH"
```

**rebase**：
```bash
git rebase "$WORKTREE_BRANCH"
```

### Step 7: 冲突处理

若合并产生冲突：
```
⚠ 合并冲突，以下文件需要手动解决：
  - <file1>
  - <file2>

请解决冲突后执行 git add <files> && git commit 完成合并。
或输入 /resolve 让 Claude 协助解决冲突。
```

终止自动流程，等待用户处理。

### Step 8: 清理 worktree（可选）

合并成功后询问：

```
合并完成！是否清理 worktree？

  1. 清理本地 worktree + 删除本地分支（保留远端）
  2. 清理本地 worktree + 删除本地及远端分支
  3. 保留 worktree 不清理

直接回复数字。
```

根据选择执行：

```bash
# 选项 1 / 2：删除 worktree 目录
git worktree remove "$WORKTREE_PATH" --force

# 删除本地分支
git branch -d "$WORKTREE_BRANCH"

# 选项 2 额外：删除远端分支
git push origin --delete "$WORKTREE_BRANCH"
```

### Step 9: 输出合并摘要

```
✓ 合并完成
  来源分支：<worktree-branch>
  目标分支：<target-branch>
  合并方式：<merge|squash|rebase>
  Worktree：<已清理 | 保留于 <path>>
```

## 注意事项

- 合并操作在主仓库执行，不影响用户当前所在 worktree 目录
- squash merge 会丢失中间提交历史，适合小功能；大功能建议用 merge 保留历史
- rebase 会改写提交 hash，若 worktree 分支已被他人使用则慎用
- 清理 worktree 后，该目录下的**未提交变更将永久丢失**，Step 2 的检查确保了这点
