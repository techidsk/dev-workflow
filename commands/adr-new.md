---
description: 创建新 ADR（架构决策记录）。当用户说"创建 ADR"、"记一个决策"、"这个定下来了"、"adr new"、"新架构决策"时触发。**Agent 应主动触发**：当对话中用户明确表达"我们决定这么做了"、"这个就这么定了"、"这是架构层面的选择"、需要记录跨模块约束时（如 PG 切换、状态机模型、Skill 协议这类决策），主动启动本 skill。**不要等用户显式说 "/adr-new"**。
---

# /adr-new — 创建新 ADR

## 触发判定

显式触发（用户原话）：
- "创建 ADR" / "新 ADR" / "记一个决策" / "adr new"
- "这个决定下来了 / 这个就这么定了"

**Agent 主动触发**（无须等用户 say）：
- 用户明确做出**跨模块、不可逆、需要团队对齐**的架构选择
- 涉及数据模型、状态机、协议、迁移、外部协议适配等
- 用户说"以后都按这样"、"统一这么做"、"以这个为准"等长期约束语义

**不触发**：
- 普通 bug 修复（用 `/pitfall-add` 或直接 commit）
- 局部代码重构（用 commit message 即可）
- 还在讨论中、未拍板的方案（等定下来再触发）

## 流程

### Step 1：与用户确认决策标题与一句话总结

如果用户没给完整信息，问：
- **slug**：4–6 个词的英文小写连字符（如 `canvas-snapshot-rollback`、`brand-scope-strategy`）
- **决策一句话**：定下来要做什么
- **背景一句话**：当时为什么要做这个决定（避免半年后看不懂）

可从对话上下文推断时不必额外问。

### Step 2：算下一个 NNN

```bash
ls docs/adr/ | grep -oE '^[0-9]{4}-[0-9]{2}-[0-9]{2}-([0-9]{3})-' | grep -oE '[0-9]{3}-' | sed 's/-//' | sort -n | tail -1
```

上面输出 + 1 = 下一个 NNN，**0 填充到 3 位**（如 `006` → `007`）。

### Step 3：构造文件名

格式：`docs/adr/YYYY-MM-DD-NNN-<slug>.md`

- `YYYY-MM-DD`：今天的日期（用 `date +%Y-%m-%d`）
- `NNN`：上一步算出的 3 位序号
- `<slug>`：Step 1 确认的 slug

### Step 4：复制模板 + 填初始字段

从 `docs/adr/_template.md` 复制内容，**修改这几处**：

| 模板占位 | 填什么 |
|---|---|
| `# ADR: <一句话决策标题>` | `# ADR-NNN: <用户给的一句话决策标题>` |
| `**状态**` 行 | `**状态** \| Proposed`（默认 Proposed，等实施后改 Accepted） |
| `**日期**` 行 | 今天日期 |
| `**决策者**` 行 | `techidsk`（或从 git config user.name 拿） |

**不要**填具体的"背景与动机"、"决策"内容——这些留给用户/agent 在 skill 完成后协作填写。

### Step 5：用 Write 工具创建文件

写到 `docs/adr/YYYY-MM-DD-NNN-<slug>.md`。

### Step 6：跑 lint 验证

```bash
pnpm lint:docs
```

如果失败（最可能是 ADR 命名不对），调整文件名再重跑。

### Step 7：判定跨模块影响范围

询问用户/agent：本 ADR 受影响的业务模块有哪些？

**单模块**：本 ADR 只影响一个模块（如只动 canvas 内部架构）→ **下沉**到 `docs/<module>/decisions/` 而非 `docs/adr/`：

```bash
git mv docs/adr/<file> docs/<module>/decisions/<file>
```

**跨模块**（绝大多数 ADR 是这种）→ 留 `docs/adr/`，但**必须在每个相关模块的 README** 加一行链入：

```markdown
（在 docs/<module>/README.md 的"跨模块决策"段或合适位置）

- [ADR-NNN <主题>](../adr/YYYY-MM-DD-NNN-<slug>.md) — 一句话说明本 ADR 对本模块意味着什么
```

参考现有做法：[docs/agent/README.md "跨模块决策"段](../../docs/agent/README.md)。

### Step 8：引导用户填具体内容

输出类似：

```
✓ 已创建 docs/adr/2026-MM-DD-NNN-<slug>.md（状态 Proposed）
✓ 已在 docs/<A>/README.md、docs/<B>/README.md 加跨模块链入（如适用）

下一步要填：
1. § 1 背景与动机：当时遇到的问题、约束、想达到的目标
2. § 2 决策：最终拍板的方案
3. § 3 候选与权衡（可选）：考虑过的其他方案
4. § 6 影响范围：哪些代码 / Schema 受决策约束

填完后把状态从 Proposed 改为 Accepted。
实施过程中发现假设错了 → 回填 § 5 事后修正（可用 /adr-feedback）。
```

## 关键约束

- **NNN 必须 3 位 0 填充**：`007` 不是 `7`
- **status 默认 Proposed**：决策正式拍板（开始实施）才改 Accepted
- **不在 skill 里替用户填决策内容**——决策必须本人写，skill 只搭骨架
- **skill 完成 ≠ ADR 完成**——只是建好文件 + 填好元数据，正文要后续协作完成

## 相关

- 模板：[`docs/adr/_template.md`](../../docs/adr/_template.md)
- 命名规范：[`docs/CONTRIBUTING.md` §3](../../docs/CONTRIBUTING.md#3-adr架构决策记录)
- 配套 skill：[/adr-feedback](./adr-feedback.md)（实施完回填）、[/pitfall-add](./pitfall-add.md)（记踩坑）
