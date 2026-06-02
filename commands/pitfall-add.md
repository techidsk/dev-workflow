---
description: 在模块 pitfalls.md 顶部加一条踩坑记录，自动 grep memory 同主题条目防漂移。当用户说"记一条踩坑"、"加 pitfall"、"写到 pitfalls"、"这个 bug 别再踩"、"pitfall add"时触发。**Agent 应主动触发**：当对话中明显出现"刚踩了个坑 / 这次教训 / 这个 bug 之前怎么没发现 / 以后改这块要注意"等语义信号、或者用户复盘一次刚结束的事故时，主动启动本 skill。**不要等用户显式说 "/pitfall-add"**。
---

# /pitfall-add — 加一条 pitfall 记录

## 触发判定

显式触发（用户原话）：
- "记一条踩坑" / "加 pitfall" / "这个 bug 别再踩"
- "写到 pitfalls / 留个教训"

**Agent 主动触发**（无须等用户 say）：
- 用户描述完一次 bug 修复，提到"以后这块要注意 / 一开始没想到"
- 用户复盘事故："那时候我们错以为 X 是 Y，结果..."
- 实施过程中用户明确说"这次踩坑了"、"这个写错了"、"差点又犯一样错误"
- 看到对话有"为什么之前要这么搞"的发现性语义——可能是揭示了一个被遗忘的踩坑

**不触发**：
- 普通 typo / 格式调整
- 还没修复完的进行中问题（应该先修完再记教训）
- 一次性、不会再踩的偶发问题

## 流程

### Step 1：确认模块

Pitfall 必须挂到一个模块的 `docs/<module>/pitfalls.md`。已有模块：

| 模块 | pitfalls.md | 适用场景 |
|---|---|---|
| canvas | `docs/canvas/pitfalls.md` | 画布渲染、Yjs 写入、节点状态、协同 |
| agent | `docs/agent/pitfalls.md` | Agent 工具、Sub-Agent、Provider、Prompt |
| tasks | `docs/tasks/pitfalls.md` | SubTask 状态机、RequestLog、ESM bundle、worker |

**单模块**：直接选一个就行。

**跨多模块（重要）**：判断是不是跨模块——影响 ≥ 2 个模块的代码 / 业务逻辑就是。如果是：

1. **选主模块**——按优先级判：
   - 修复代码主要落点所在模块（如 ESM 污染最终修在 `lib/api/handle-api-error.ts`，最相关业务模块 = `tasks`）
   - 事故链最初触发所在模块（如 cron crash 表象在 worker 启动 → `tasks`）
   - 都不明确 → 消费方最多 / 影响面最大的模块
2. **列出其他相关模块**：跟用户/agent 确认还有哪些模块受影响（如 ESM 污染：`agent`、`tasks` 都受影响）
3. **保留这两组信息到 Step 3-4**：主模块写完整四段、其他模块加交叉链接简介

如果**没有合适模块**，先建模块文件夹（参考 [CONTRIBUTING §2](../../docs/CONTRIBUTING.md#2-模块文件夹-docsmodule)），不要写到顶层。

### Step 2：grep memory 同主题条目（强制）

```bash
ls ~/.claude/projects/-Users-techidsk-code-web/memory/ | grep -iE "<keyword>"
```

`<keyword>` 取自踩坑核心词（如"sub-agent"、"yjs"、"orphan"、"cross-tenant"）。

**找到 → 必须做**：
1. 读那条 memory 内容
2. 把可复述的事实部分提炼到 pitfalls 的 **现象 / 根因 / 修复** 三段
3. memory 那条**精简**（保留偏好 / 口径 / 用户原话 + 链回 docs），删除事实陈述
4. 如果 memory 内容已经是"偏好/口径"为主（不是事实陈述），不动它

**没找到 → 直接写新 pitfall**，不必新建 memory（除非有跨会话的判断口径要记）。

### Step 3：在主模块 pitfalls.md 顶部加完整条目

格式（**严格**）：

```markdown
## YYYY-MM-DD：<一句话现象总结>

**现象**：表象是什么，用户/监控看到什么。

**根因**：底层为什么。要写清楚假设错在哪、被忽略的不变量是什么。

**修复**：怎么改的（commit hash / PR / 文件路径）。

**教训**：写新代码时怎么防——是规则、是 ESLint、是 review checklist 都行。
```

**跨模块情况**：标题尾部加 `（跨模块：[模块A], [模块B]）`，如：

```markdown
## 2026-05-02：cron 启动崩溃 — 业务层共享文件被 framework runtime 污染（跨模块：[agent], [tasks]）
```

**位置**：在 `pitfalls.md` 文件顶部"---"分隔线之后的第一个条目位置（最新在最上）。如果有 "## 长期约束" 段，新条目加在该段**之前**。

### Step 3.5：跨模块 — 在其他相关模块加交叉链接条目

**仅当 Step 1 判定为跨模块时执行**。在每个其他相关模块的 `pitfalls.md` 顶部加：

```markdown
## YYYY-MM-DD：相关 — <一句话现象简介>（主：<主模块>）

详见 [<主模块>/pitfalls.md "<标题>"](../<主模块>/pitfalls.md#YYYY-MM-DD)。
**本模块（<本模块>）受影响因为**：<一行说明这个模块为什么也要看>。
```

**严格要求**：
- **不复述**主模块的四段内容——只写"为什么本模块也要看"一行说明
- **保持日期一致**——所有相关模块的条目用同一个日期（事故发生日 / 修复日）
- **链接锚点**用日期（`#YYYY-MM-DD`）方便跳转

### Step 4：检查是否需要升级 CLAUDE.md / .cursor/rules

如果这次教训是**长期硬规则**（不只是"这次小心"），考虑：
- 加到 CLAUDE.md 对应章节（如"AI Agent 开发规范"、"Canvas 写入管道"）
- 或者加到对应 `.cursor/rules/*.mdc` 作为 ESLint / 触发式规则

询问用户：是否升级到 CLAUDE.md 硬规则？

**判据**：能写成 ESLint / 类型约束 / 编码模板的 → 长期硬规则；只能"小心"、靠记忆的 → 留 pitfalls。

### Step 5：跑 lint 验证

```bash
pnpm lint:docs
```

死链 / 格式错会被抓出来。

### Step 6：输出后续建议

```
✓ 已加 pitfall 到 docs/<module>/pitfalls.md
✓ memory 已精简：<file>（如果有）

考虑：
- 是否升级到 CLAUDE.md / .cursor/rules（长期硬规则）？
- 是否需要补 ESLint 自定义规则防再次踩坑？
- 是否影响某个 ADR 的假设？需要 /adr-feedback 回填吗？
```

## 关键约束

- **必须 grep memory**——这是闭环关键，跳过这一步等于又造一份 docs/memory 漂移
- **日期用今天**（`date +%Y-%m-%d`）
- **倒序插入**（最新在最上）
- **不要按主题分组**——时间线本身就是教训密度的反映
- **CLAUDE.md / .cursor/rules 已固化的规则不复述** → 只记"为什么会变成现在的规则"
- 跨模块踩坑 → 选**事故源头**模块；其他被影响模块的 pitfalls 可以加一行交叉链接

## 相关

- 写作格式：[`docs/CONTRIBUTING.md` §4](../../docs/CONTRIBUTING.md#4-pitfalls踩坑记录)
- Memory 同步约定：[`docs/CONTRIBUTING.md` §8](../../docs/CONTRIBUTING.md#8-memory--docs-边界)
- 配套 skill：[/adr-new](./adr-new.md)（重大决策走 ADR 而非 pitfall）、[/adr-feedback](./adr-feedback.md)（如果踩坑揭示某 ADR 假设错）
