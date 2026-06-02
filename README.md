# dev-workflow

techidsk 的个人开发工作流命令集，把固化下来的工作流程一次打包，**在每台机器、每个项目里复用**。同时支持 **Claude Code** 和 **Codex**。

## 包含的命令

| 命令 | 作用 | 通用性 |
|------|------|--------|
| `/adr-new` | 创建架构决策记录（ADR） | 通用 |
| `/adr-feedback` | 回填 ADR 的「事后修正 / 反馈」段 | 通用 |
| `/pitfall-add` | 在模块 pitfalls.md 顶部加一条踩坑记录 | 通用 |
| `/spec` | 规格驱动开发：生成需求 / 设计 / 任务文档 | 通用 |
| `/resolve` | 解决 worktree / 分支之间的代码冲突 | 通用 |
| `/commit` | 智能 Conventional Commits 中文提交 + Changeset | ⚠️ 偏 Molook |
| `/pr` | 在阿里云云效（Codeup）创建 MR | ⚠️ Molook 专属 |
| `/release` | 消费 Changeset 发版 + 飞书通知 | ⚠️ Molook 专属 |
| `/prod-release` | merge-uat → prod-next 发版前评估 + changelog | ⚠️ Molook 专属 |
| `/hotfix` | prod-next 紧急修复流程 + 回合 merge-uat | ⚠️ Molook 专属 |
| `/worktree-merge` | 把 worktree 分支合并回主分支 | ⚠️ 偏 Molook |
| `/error-fix-publish` | 修 TS 类型错误 / 测试 → 格式化 → 提交推送 | 偏通用 |

> ⚠️ 标记的命令绑定了 Molook 的约定（changeset、云效、`merge-uat`/`prod-next` 分支模型）。装到其他项目仍可触发，但行为可能不符合该项目流程——按需忽略即可。

---

## 安装

### Claude Code

**方式 A：插件市场（推荐，原生可更新）**

```bash
claude plugin marketplace add techidsk/dev-workflow
claude plugin install dev-workflow@dev-workflow
```

之后在任意会话输入 `/` 即可看到这些命令。更新：`claude plugin update dev-workflow`。

**方式 B：软链脚本（与 Codex 共用同一套源文件）**

```bash
git clone https://github.com/techidsk/dev-workflow.git
cd dev-workflow
./install.sh claude     # 软链 commands/*.md → ~/.claude/commands/
```

软链方式下 `git pull` 后命令自动更新。

### Codex

Codex 没有插件市场，命令以 prompt 形式落到 `~/.codex/prompts/`：

```bash
git clone https://github.com/techidsk/dev-workflow.git
cd dev-workflow
./install.sh codex      # 剥离 frontmatter 后写入 ~/.codex/prompts/
```

重启 Codex 会话后，输入 `/` 即可看到 `/adr-new`、`/spec` 等命令。

### 一次装两端

```bash
./install.sh            # 自动检测：Claude 软链 +（存在 ~/.codex 时）Codex prompt
```

---

## 更新

- **Claude 插件市场**：`claude plugin update dev-workflow`
- **软链 / Codex**：`git pull && ./install.sh`

## 卸载

```bash
./install.sh --uninstall          # 两端都卸
./install.sh --uninstall claude   # 仅 Claude
./install.sh --uninstall codex    # 仅 Codex
```

Codex 卸载只会删除带 `managed-by: techidsk/dev-workflow` 标记的文件，不动你自己的 prompt。

---

## 维护

- **唯一源文件**：`commands/*.md`（Claude Code 斜杠命令格式，含 YAML frontmatter）。
- 改命令只改 `commands/`；Codex 侧由 `install.sh` 在安装时自动剥离 frontmatter 生成，无需手动同步。
- 自定义安装路径：`CLAUDE_COMMANDS_DIR` / `CODEX_PROMPTS_DIR` 环境变量。

## 目录结构

```
.claude-plugin/
  plugin.json        # Claude Code 插件清单
  marketplace.json   # 插件市场入口（source: "./"）
commands/            # 唯一源文件：12 个斜杠命令
install.sh           # 跨工具安装脚本
```
