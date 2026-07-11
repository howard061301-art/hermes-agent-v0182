#!/bin/bash
###############################################################################
# Hermes Agent v0.18.2 一鍵部署腳本
# 用於 Hostinger VPS / Ubuntu 22.04+ / Debian 12+
#
# 一行安裝:
#   curl -L https://raw.githubusercontent.com/howard061301-art/hermes-agent-v0182/main/deploy.sh | bash
#
# 來源: NousResearch/hermes-agent @ v2026.7.7.2
# 備份: GitHub Release v0.18.2-migration-backup
###############################################################################

set -e
set -o pipefail

# === 配置 ===
REPO="howard061301-art/hermes-agent-v0182"
RELEASE_TAG="v0.18.2-migration-backup"
HERMES_USER="hermes"
HERMES_HOME="/opt/data"
HERMES_DIR="/opt/hermes"
PYTHON_VERSION="3.13"
LOG_PREFIX="[hermes-deploy]"

# === 顏色 ===
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

log() { echo -e "${GREEN}${LOG_PREFIX}${NC} $1"; }
warn() { echo -e "${YELLOW}${LOG_PREFIX} WARN${NC} $1"; }
err() { echo -e "${RED}${LOG_PREFIX} ERROR${NC} $1"; exit 1; }

# === 前置檢查 ===
[ "$(id -u)" = "0" ] || err "需要 root 權限。請用: sudo bash deploy.sh"

log "===== Hermes Agent v0.18.2 一鍵部署 ====="
log "OS: $(cat /etc/os-release | grep PRETTY_NAME | cut -d= -f2 | tr -d '\"')"
log "Python target: $PYTHON_VERSION"
log "Hermes user: $HERMES_USER"
log "Hermes home: $HERMES_HOME"
log "Hermes dir: $HERMES_DIR"

# === Step 1: 系統套件 ===
log "[1/8] 安裝系統套件..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq \
    python3.13 python3.13-venv python3.13-dev \
    git curl wget ca-certificates build-essential \
    libffi-dev libssl-dev libolm-dev procps tini \
    ripgrep ffmpeg python3-pip 2>&1 | tail -3

# === Step 2: 安裝 uv ===
log "[2/8] 安裝 uv (Python package manager)..."
if ! command -v uv >/dev/null 2>&1; then
    curl -LsSf https://astral.sh/uv/install.sh | sh 2>&1 | tail -3
    export PATH="$HOME/.local/bin:$PATH"
    echo 'export PATH="$HOME/.local/bin:$PATH"' >> /root/.bashrc
fi
uv --version

# === Step 3: 建立 hermes user ===
log "[3/8] 建立 hermes user..."
if ! id "$HERMES_USER" >/dev/null 2>&1; then
    useradd -u 10000 -m -d "$HERMES_HOME" -s /bin/bash "$HERMES_USER"
    log "  → user $HERMES_USER created"
else
    log "  → user $HERMES_USER exists"
fi

# === Step 4: Clone Hermes source ===
log "[4/8] Clone Hermes Agent v0.18.2 source..."
if [ -d "$HERMES_DIR/.venv" ]; then
    warn "$HERMES_DIR 已存在,跳過 clone"
else
    rm -rf "$HERMES_DIR"
    git clone --depth 1 https://github.com/$REPO.git "$HERMES_DIR"
    log "  → cloned $REPO"
fi
chown -R "$HERMES_USER":"$HERMES_USER" "$HERMES_DIR"

# === Step 5: Build venv ===
log "[5/8] Build Python venv (會跑 1-3 分鐘)..."
cd "$HERMES_DIR"
sudo -u "$HERMES_USER" bash -c "cd $HERMES_DIR && \
    uv venv .venv --python $PYTHON_VERSION && \
    .venv/bin/pip install --upgrade pip wheel setuptools && \
    uv pip install --python .venv/bin/python3 -e ."

# === Step 6: 下載備份 + Restore ===
log "[6/8] 下載備份從 GitHub Release..."
BACKUP_DIR="/tmp/hermes-backups"
mkdir -p "$BACKUP_DIR"
cd "$BACKUP_DIR"

ASSETS=("01-config-secrets" "02-cron-jobs" "03-state-v6-agent" "04-state-v6-goal")
for asset in "${ASSETS[@]}"; do
    log "  → 下載 ${asset}.tar.gz"
    curl -sSL -o "${asset}.tar.gz" \
        "https://github.com/$REPO/releases/download/$RELEASE_TAG/${asset}.tar.gz"
done

log "  → 解壓覆蓋..."
cd /
for asset in "${ASSETS[@]}"; do
    tar xzf "${BACKUP_DIR}/${asset}.tar.gz" -C /
    log "    ✓ ${asset}.tar.gz restored"
done

# 修權限
chown -R "$HERMES_USER":"$HERMES_USER" \
    "$HERMES_HOME/config.yaml" \
    "$HERMES_HOME/secrets" \
    "$HERMES_HOME/state" \
    "$HERMES_HOME/cron" \
    "$HERMES_HOME/.hermes"

# === Step 7: Telegram webhook setup ===
log "[7/8] 設定 systemd service..."
cat > /etc/systemd/system/hermes-gateway.service << EOF
[Unit]
Description=Hermes Agent Gateway
After=network.target

[Service]
Type=simple
User=$HERMES_USER
Group=$HERMES_USER
WorkingDirectory=$HERMES_HOME
Environment="HERMES_HOME=$HERMES_HOME"
Environment="PATH=$HERMES_DIR/.venv/bin:/usr/local/bin:/usr/bin:/bin"
ExecStart=$HERMES_DIR/.venv/bin/hermes gateway
Restart=always
RestartSec=10
StandardOutput=append:/var/log/hermes.log
StandardError=append:/var/log/hermes.log

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable hermes-gateway
systemctl start hermes-gateway
sleep 5

# === Step 8: 驗證 ===
log "[8/8] 驗證部署..."
sleep 3

if systemctl is-active --quiet hermes-gateway; then
    log "✅ hermes-gateway service is RUNNING"
else
    err "❌ hermes-gateway 啟動失敗。看 /var/log/hermes.log"
fi

VERSION=$(sudo -u "$HERMES_USER" "$HERMES_DIR/.venv/bin/python3" -c "import hermes_cli; print(hermes_cli.__version__)" 2>/dev/null || echo "unknown")
log "Hermes version: $VERSION"

if [ "$VERSION" = "0.18.2" ]; then
    log "✅ v0.18.2 confirmed"
else
    warn "⚠️  預期 0.18.2, 實際 $VERSION"
fi

# 顯示 systemd 狀態
echo ""
log "=== service status ==="
systemctl status hermes-gateway --no-pager -l | head -20

echo ""
log "=== 接下來 ==="
log "1. 設定 Telegram webhook: 找 @BotFather 拿 token"
log "2. 設 PUBLIC_DOMAIN: 編輯 $HERMES_HOME/config.yaml"
log "3. 重啟: systemctl restart hermes-gateway"
log "4. 從 Telegram 試 /commands,應該看到 /goal"

echo ""
log "🎉 部署完成!"
