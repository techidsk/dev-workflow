---
description: 自动修复 TypeScript 类型错误与测试失败，执行格式化校验，通过后提交并推送到 origin。当用户说"修复报错""type-error""测试通过后提交""推送 origin"时触发。
---

# 错误修复并发布到 origin

将"修复错误 + 质量校验 + 提交推送"串成一个可重复执行的流程。

## 执行流程

### Step 1: 明确目标分支与范围

1. 运行 `git branch --show-current` 获取当前分支名
2. 确认在当前分支直接提交并推送
3. 若用户未指定文件范围，默认仅提交本次会话改动

### Step 2: 修复错误

1. 运行类型检查收集错误：

```bash
pnpm type-check
```

2. 按报错文件逐个修复，优先最小改动
3. 若修复引入测试影响，补齐或更新对应测试

### Step 3: 回归校验（必须全通过）

按顺序执行，任一步失败回到 Step 2 继续修复：

```bash
pnpm format:check
pnpm type-check
pnpm test
```

**判定规则：**
- `format:check` 先跑，提前暴露格式问题
- `type-check` 保证无 TypeScript 类型错误
- `test` 保证功能未回归
- **测试是否通过以进程退出码和末尾汇总为准**（`Test Files ... passed`），中间 `stderr` 日志可能是预期输出，不直接判失败

**失败处理：**
- `format:check` 失败 → 运行 `pnpm format` 自动修复，回到本步全量复检
- `type-check` 失败 → 优先修复类型定义、空值分支、泛型与返回类型
- `test` 失败 → 先确认是否为本次改动引起，再修复实现或更新测试

### Step 4: 提交

1. 运行 `git diff --stat` 查看变更，确认无敏感文件（.env、credentials 等）
2. 暂存本次相关文件（`git add <files>`，不要 `git add .`）
3. 生成 Conventional Commits 中文提交信息（scope 从改动文件路径推断，**禁止**用工具名做 scope）

```bash
git add <files>
git commit -m "fix(scope): 修复类型错误并通过测试与格式校验"
```

### Step 5: 推送到 origin

先同步远端再推送，避免引用冲突：

```bash
git fetch origin <branch>
git rev-list --left-right --count origin/<branch>...HEAD
```

**分支差异处理：**
- `0 0` → 直接推送
- 本地落后（左侧 > 0）→ `git pull --rebase origin <branch>`，重新执行 Step 3 校验后推送
- 仅本地领先（右侧 > 0）→ 直接推送

```bash
git push origin HEAD:<branch>
```

若 `push` 失败：重试一次；仍失败则 `git fetch` 后按上方流程重新处理，**不跳过校验直接强推**。

## 输出约定

最终反馈包含：
1. 修复了哪些问题（简要）
2. `format:check` / `type-check` / `test` 执行结果
3. 提交哈希与提交信息
4. 推送目标（`origin/<branch>`）
