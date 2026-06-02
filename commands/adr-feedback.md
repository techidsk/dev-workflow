---
description: 回填 ADR 的"事后修正 / 反馈"段，记录实施后发现的问题、推翻的假设、最终调整。当用户说"回填 ADR-NNN"、"ADR 事后修正"、"ADR 上线后发现"、"adr feedback"时触发。**Agent 应主动触发**：完成涉及某 ADR 的实施代码 / 看到 commit-msg hook 的回填提醒 / 用户复盘"上次定的 X 实际跑起来发现 Y"时，主动启动本 skill。这是 living ADR 模式的核心闭环动作——**不要等用户记起来**。
---

# /adr-feedback — 回填 ADR 事后修正

## 触发判定

显式触发：
- "回填 ADR-005" / "给 ADR 加事后修正"
- "ADR 上线后发现 X"

**Agent 主动触发**（这是关闭最大闭环漏洞的关键）：
- 完成涉及某 ADR 的实施代码后（自检：本次改的代码是否在某 ADR 的影响范围内？）
- 用户表达"那时候定的 X，实际跑起来发现..."、"原以为 Y 但其实..."的复盘语义
- commit-msg hook 已经触发提醒"提到 ADR-NNN 但没改对应 ADR 文件"
- 实施过程中发现某 ADR 的假设、候选权衡需要修订

**不触发**：
- ADR 还在 Proposed 状态（没真正实施过，没事后可言）
- 单纯改了某 ADR 涉及的代码但没"发现新事实"——只有"实施过程出现新认知"才回填
- 重大调整需要**新 ADR 取代**而非回填（用 /adr-new 写新 ADR + supersede 原 ADR）

## 流程

### Step 1：确认 ADR

如果用户给了 NNN（如 "ADR-005"）：

```bash
ls docs/adr/*-005-*.md
```

如果用户给了模糊描述（如"那个 brand scope 的"）：

```bash
ls docs/adr/ | grep -iE "<keyword>"
```

定位不到 → 询问用户哪个 ADR；定位多个 → 列出来让用户选。

### Step 2：读 ADR 当前状态

`Read` 工具读完整 ADR，重点看：
- **状态字段**（Proposed / Accepted / Implemented / Revised / Superseded）
- **背景与决策**（确认本次回填的是这一份决策的事后修正）
- **现有的"事后修正 / 反馈"段**——找到 `## 事后修正` heading 位置

### Step 3：与用户确认回填内容

引导用户/agent 给出 4 段：

```
1. 现象：实际跑起来发现什么（用户/监控/code review 看到什么）
2. 根因：当时的假设错在哪 / 没考虑到什么
3. 调整：怎么改的，新的取舍是什么（commit / PR）
4. 对决策的影响：原决策仍成立 / 局部修正 / 整体推翻
```

**关键判断**："对决策的影响"决定下一步：
- 仍成立 → 不动状态，只加事后修正
- 局部修正 → 状态改 `Revised`
- 整体推翻 → 用 `/adr-new` 写新 ADR + 把本 ADR 状态改 `Superseded by [新 ADR 路径]`

### Step 4：在事后修正段加新条目

在 `## 事后修正 / 反馈` heading **之下**、现有"_暂无_" 占位（如果有）**替换掉**，按格式：

```markdown
### YYYY-MM-DD：<一句话发现>

**现象**：xxx

**根因**：xxx

**调整**：xxx（commit / PR）

**对决策的影响**：原决策仍成立 / 局部修正 / 整体推翻
```

如果之前已经有事后修正条目，**新条目加在第一个 `### YYYY-MM-DD` 之前**（按时间倒序）。

### Step 5：可能升级状态字段

根据 Step 3 判断：

- **Revised**：把表头 `**状态**` 行改为 `**状态** \| Revised`
- **Implemented**：如果是首次回填且状态还停在 Accepted，可顺手升级为 Implemented
- **Superseded by [新 ADR]**：本次回填同时建新 ADR 取代

询问用户/agent 是否升级状态。

### Step 6：跑 lint 验证

```bash
pnpm lint:docs
```

### Step 7：输出后续建议

```
✓ 已回填到 docs/adr/<file>.md
✓ 状态：<旧> → <新>（如有升级）

考虑：
- commit message 提到 ADR-NNN 时，commit-msg hook 不会再提醒（已回填）
- 这次发现是否值得也写到对应模块的 pitfalls.md？（用 /pitfall-add）
- 受影响的代码注释 / docs 是否需要同步更新？
```

## 关键约束

- **决策正文（背景 / 决策 / 候选权衡）不能改**——这是历史，要保留
- **只能追加事后修正条目**——不要删旧条目（哪怕事后修正本身又被推翻，加新条目说明就好）
- **新条目加在最上**（时间倒序）
- **状态升级谨慎**：Revised 是部分推翻，整体推翻应该新 ADR + Superseded

## 相关

- 模板（含字段说明）：[`docs/adr/_template.md` §5](../../docs/adr/_template.md)
- Living ADR 规范：[`docs/CONTRIBUTING.md` §3](../../docs/CONTRIBUTING.md#3-adr架构决策记录)
- commit-msg hook（被动提醒）：`.husky/commit-msg`
- 配套 skill：[/adr-new](./adr-new.md)（整体推翻时建新 ADR）、[/pitfall-add](./pitfall-add.md)（如果是踩坑而非决策修正）
