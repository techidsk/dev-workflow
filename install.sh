#!/usr/bin/env bash
#
# dev-workflow 安装脚本 —— 跨工具（Claude Code + Codex）
#
# 用法：
#   ./install.sh            # 自动检测并安装到 Claude Code 和 Codex
#   ./install.sh claude     # 仅安装到 Claude Code（~/.claude/commands/）
#   ./install.sh codex      # 仅安装到 Codex（~/.codex/prompts/）
#   ./install.sh --uninstall [claude|codex]   # 卸载
#
# 说明：
#   - Claude Code：把 commands/*.md 软链到 ~/.claude/commands/，
#     `git pull` 后命令自动更新。（也可改用 plugin marketplace，见 README）
#   - Codex：把 commands/*.md 剥离 YAML frontmatter 后写入 ~/.codex/prompts/，
#     变成 /命令名 斜杠命令。更新后需重新执行本脚本。
#
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_DIR="$REPO_DIR/commands"

CLAUDE_DIR="${CLAUDE_COMMANDS_DIR:-$HOME/.claude/commands}"
CODEX_DIR="${CODEX_PROMPTS_DIR:-$HOME/.codex/prompts}"

# 标记注释：用于卸载时识别本仓库写入的文件，避免误删用户自有命令
MARKER="<!-- managed-by: techidsk/dev-workflow -->"

log()  { printf '  %s\n' "$*"; }
ok()   { printf '\033[32m✓\033[0m %s\n' "$*"; }
warn() { printf '\033[33m!\033[0m %s\n' "$*"; }

install_claude() {
  mkdir -p "$CLAUDE_DIR"
  local n=0
  for f in "$SRC_DIR"/*.md; do
    local base; base="$(basename "$f")"
    ln -sf "$f" "$CLAUDE_DIR/$base"
    n=$((n + 1))
  done
  ok "Claude Code：已软链 $n 个命令 → $CLAUDE_DIR"
}

# 剥离首段 YAML frontmatter（开头的 --- ... --- 块），Codex prompt 不识别它
strip_frontmatter() {
  awk '
    NR==1 && $0=="---" { infm=1; next }
    infm && $0=="---"  { infm=0; next }
    !infm              { print }
  ' "$1"
}

install_codex() {
  mkdir -p "$CODEX_DIR"
  local n=0
  for f in "$SRC_DIR"/*.md; do
    local base; base="$(basename "$f")"
    {
      printf '%s\n' "$MARKER"
      strip_frontmatter "$f"
    } > "$CODEX_DIR/$base"
    n=$((n + 1))
  done
  ok "Codex：已生成 $n 个 prompt → $CODEX_DIR"
}

uninstall_claude() {
  local n=0
  for f in "$SRC_DIR"/*.md; do
    local target="$CLAUDE_DIR/$(basename "$f")"
    if [ -L "$target" ]; then rm -f "$target"; n=$((n + 1)); fi
  done
  ok "Claude Code：已移除 $n 个软链"
}

uninstall_codex() {
  local n=0
  for f in "$SRC_DIR"/*.md; do
    local target="$CODEX_DIR/$(basename "$f")"
    if [ -f "$target" ] && head -1 "$target" 2>/dev/null | grep -qF "$MARKER"; then
      rm -f "$target"; n=$((n + 1))
    fi
  done
  ok "Codex：已移除 $n 个 prompt"
}

main() {
  local action="install" target="${1:-auto}"
  if [ "${1:-}" = "--uninstall" ]; then action="uninstall"; target="${2:-auto}"; fi

  if [ "$action" = "uninstall" ]; then
    case "$target" in
      claude) uninstall_claude ;;
      codex)  uninstall_codex ;;
      *)      uninstall_claude; uninstall_codex ;;
    esac
    return
  fi

  case "$target" in
    claude) install_claude ;;
    codex)  install_codex ;;
    auto|all)
      install_claude
      if [ -d "$HOME/.codex" ] || [ "$target" = "all" ]; then
        install_codex
      else
        warn "未检测到 ~/.codex，跳过 Codex（如需安装：./install.sh codex）"
      fi
      ;;
    *) echo "未知参数：$target（可选：claude | codex | all | --uninstall）"; exit 1 ;;
  esac
  echo
  log "完成。Claude Code 输入 / 可见命令；Codex 重启会话后输入 / 可见。"
}

main "$@"
