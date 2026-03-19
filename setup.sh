#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# OpenClaw AI Agent Team — Setup Script
# Installs OpenClaw, configures 5 agents (Max, Nova, Spark, Quill, Helix),
# sets up Telegram integration with Anthropic Claude.
# ─────────────────────────────────────────────────────────────────────────────

set -euo pipefail

CYAN="\033[0;36m"
GREEN="\033[0;32m"
YELLOW="\033[1;33m"
RED="\033[0;31m"
RESET="\033[0m"

info()    { echo -e "${CYAN}[INFO]${RESET}  $*"; }
success() { echo -e "${GREEN}[OK]${RESET}    $*"; }
warn()    { echo -e "${YELLOW}[WARN]${RESET}  $*"; }
error()   { echo -e "${RED}[ERROR]${RESET} $*" >&2; exit 1; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo ""
echo -e "${CYAN}╔══════════════════════════════════════════════════╗${RESET}"
echo -e "${CYAN}║   OpenClaw AI Agent Team — Setup                ║${RESET}"
echo -e "${CYAN}║   Agents: Max · Nova · Spark · Quill · Helix    ║${RESET}"
echo -e "${CYAN}╚══════════════════════════════════════════════════╝${RESET}"
echo ""

# ─── Step 1: Check Node.js version ───────────────────────────────────────────
info "Checking Node.js version..."
if ! command -v node &>/dev/null; then
  error "Node.js is not installed. Please install Node.js >= 22 from https://nodejs.org/"
fi

NODE_VERSION=$(node --version | sed 's/v//' | cut -d. -f1)
if [ "$NODE_VERSION" -lt 22 ]; then
  error "Node.js >= 22 is required. You have v$(node --version). Please upgrade."
fi
success "Node.js $(node --version) detected."

# ─── Step 2: Install OpenClaw globally ───────────────────────────────────────
info "Installing OpenClaw globally..."
if command -v pnpm &>/dev/null; then
  pnpm add -g openclaw@latest
elif command -v npm &>/dev/null; then
  npm install -g openclaw@latest
else
  error "Neither npm nor pnpm found. Please install Node.js from https://nodejs.org/"
fi
success "OpenClaw installed: $(openclaw --version 2>/dev/null || echo 'latest')"

# ─── Step 3: Load / prompt for environment variables ─────────────────────────
info "Setting up environment variables..."

ENV_FILE="$SCRIPT_DIR/.env"

if [ ! -f "$ENV_FILE" ]; then
  cp "$SCRIPT_DIR/.env.example" "$ENV_FILE"
  warn ".env file created from .env.example. Please fill in your API keys."
fi

# Source the .env file
set -a
# shellcheck source=/dev/null
source "$ENV_FILE"
set +a

# Check required vars
MISSING_VARS=()
[ -z "${ANTHROPIC_API_KEY:-}" ] && MISSING_VARS+=("ANTHROPIC_API_KEY")
[ -z "${TELEGRAM_BOT_TOKEN:-}" ] && MISSING_VARS+=("TELEGRAM_BOT_TOKEN")
[ -z "${YOUR_TELEGRAM_USER_ID:-}" ] && MISSING_VARS+=("YOUR_TELEGRAM_USER_ID")

if [ ${#MISSING_VARS[@]} -gt 0 ]; then
  warn "The following required variables are not set in .env:"
  for var in "${MISSING_VARS[@]}"; do
    echo -e "  ${YELLOW}• $var${RESET}"
  done
  echo ""
  echo "Please edit ${ENV_FILE} and re-run this script."
  echo ""
  echo "  ANTHROPIC_API_KEY  → https://console.anthropic.com/"
  echo "  TELEGRAM_BOT_TOKEN → message @BotFather on Telegram"
  echo "  YOUR_TELEGRAM_USER_ID → message @userinfobot on Telegram"
  echo ""
  exit 1
fi

success "All required environment variables are set."

# ─── Step 4: Create workspace directories ────────────────────────────────────
info "Creating agent workspaces..."
WORKSPACE_BASE="${HOME}/openclaw-workspace"
mkdir -p "$WORKSPACE_BASE"/{max,nova,spark,quill,helix}

# Copy AGENTS.md files to workspaces
for agent in max nova spark quill helix; do
  SRC="$SCRIPT_DIR/workspaces/$agent/AGENTS.md"
  DST="$WORKSPACE_BASE/$agent/AGENTS.md"
  if [ -f "$SRC" ]; then
    cp "$SRC" "$DST"
    success "Copied AGENTS.md → $DST"
  fi
done

# ─── Step 5: Install OpenClaw config ─────────────────────────────────────────
info "Installing OpenClaw configuration..."
OPENCLAW_DIR="${HOME}/.openclaw"
mkdir -p "$OPENCLAW_DIR"

CONFIG_SRC="$SCRIPT_DIR/openclaw.json"
CONFIG_DST="$OPENCLAW_DIR/openclaw.json"

if [ -f "$CONFIG_DST" ]; then
  warn "Existing config found at $CONFIG_DST — backing up to openclaw.json.bak"
  cp "$CONFIG_DST" "${CONFIG_DST}.bak"
fi

# Substitute env vars into the config
# Replace ${YOUR_TELEGRAM_USER_ID} with the actual value
sed \
  -e "s|\${YOUR_TELEGRAM_USER_ID}|${YOUR_TELEGRAM_USER_ID}|g" \
  -e "s|\${HOME}|${HOME}|g" \
  "$CONFIG_SRC" > "$CONFIG_DST"

success "Config installed at $CONFIG_DST"

# ─── Step 6: Start OpenClaw daemon ───────────────────────────────────────────
info "Starting OpenClaw daemon..."
export ANTHROPIC_API_KEY
export TELEGRAM_BOT_TOKEN

openclaw onboard --install-daemon 2>/dev/null || true
success "OpenClaw daemon installed."

# ─── Done ────────────────────────────────────────────────────────────────────
echo ""
echo -e "${GREEN}╔══════════════════════════════════════════════════╗${RESET}"
echo -e "${GREEN}║   Setup complete!                               ║${RESET}"
echo -e "${GREEN}╚══════════════════════════════════════════════════╝${RESET}"
echo ""
echo "Your AI agent team is ready:"
echo ""
echo -e "  🧠 ${CYAN}Max${RESET}   — Coordinator  (default, handles all DMs)"
echo -e "  🔍 ${CYAN}Nova${RESET}  — Researcher"
echo -e "  ⚡ ${CYAN}Spark${RESET} — Developer"
echo -e "  ✍️  ${CYAN}Quill${RESET} — Writer"
echo -e "  ⚙️  ${CYAN}Helix${RESET} — System Automator"
echo ""
echo "Next steps:"
echo "  1. Open Telegram and find your bot (search for its username)."
echo "  2. Send it any message — Max will respond."
echo "  3. To talk to a specific agent, tell Max: 'Ask Nova to research X'"
echo "     or create Telegram forum topics and bind them (see openclaw.json bindings)."
echo ""
echo "Start the gateway manually at any time:"
echo -e "  ${CYAN}openclaw gateway --port 18789${RESET}"
echo ""
echo "View agent list:"
echo -e "  ${CYAN}openclaw agents list${RESET}"
echo ""
