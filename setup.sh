#!/usr/bin/env bash
# setup.sh — 一键初始化代理服务
set -euo pipefail

CYAN='\033[0;36m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'

echo -e "${CYAN}== 代理服务初始化脚本 ==${NC}\n"

# 1. 检查依赖
command -v docker >/dev/null 2>&1 || { echo "请先安装 Docker"; exit 1; }
docker compose version >/dev/null 2>&1 || { echo "请先安装 Docker Compose v2"; exit 1; }
command -v openssl >/dev/null 2>&1 || { echo "请先安装 OpenSSL"; exit 1; }

# 2. 生成 Xray 密钥（临时容器）
echo -e "${CYAN}▶ 生成 Xray Reality 密钥...${NC}"
docker pull --quiet teddysun/xray:latest

UUID=$(docker run --rm teddysun/xray:latest xray uuid)
KEY_OUTPUT=$(docker run --rm teddysun/xray:latest xray x25519)
PRIVATE_KEY=$(echo "$KEY_OUTPUT" | awk -F': ' '/PrivateKey|Private key/ {print $2; exit}')
PUBLIC_KEY=$(echo "$KEY_OUTPUT"  | awk -F': ' '/PublicKey|Public key/ {print $2; exit}')
if [ -z "$PRIVATE_KEY" ] || [ -z "$PUBLIC_KEY" ]; then
  echo "解析 Xray Reality 密钥失败："
  echo "$KEY_OUTPUT"
  exit 1
fi
SHORT_ID=$(openssl rand -hex 8)

# 3. 生成 Hysteria2 密码
HY2_PASS=$(openssl rand -base64 24 | tr -d '=+/' | cut -c1-20)

# 4. 写入 .env
cat > .env <<EOF
# ── Xray Reality ────────────────────────────────────────────────
XRAY_UUID=${UUID}
REALITY_PRIVATE_KEY=${PRIVATE_KEY}
REALITY_SHORT_ID=${SHORT_ID}
REALITY_DEST=www.microsoft.com:443
REALITY_SERVER_NAME=www.microsoft.com

# ── Hysteria2 ───────────────────────────────────────────────────
HY2_PASSWORD=${HY2_PASS}
EOF

echo -e "${GREEN}✓ .env 已生成${NC}"

# 5. 渲染服务配置。Xray/Hysteria 不会自动展开 Compose environment 变量。
echo -e "${CYAN}▶ 渲染服务配置...${NC}"
sed \
  -e "s|\${XRAY_UUID}|${UUID}|g" \
  -e "s|\${REALITY_PRIVATE_KEY}|${PRIVATE_KEY}|g" \
  -e "s|\${REALITY_SHORT_ID}|${SHORT_ID}|g" \
  -e "s|\${REALITY_DEST}|www.microsoft.com:443|g" \
  -e "s|\${REALITY_SERVER_NAME}|www.microsoft.com|g" \
  xray/config.template.json > xray/config.json

sed \
  -e "s|\${HY2_PASSWORD}|${HY2_PASS}|g" \
  hysteria2/config.template.yaml > hysteria2/config.yaml
echo -e "${GREEN}✓ 配置已生成${NC}"

# 6. 生成 Hysteria2 自签证书（若 certs/ 不存在）
if [ ! -f certs/cert.pem ]; then
  echo -e "${CYAN}▶ 生成自签 TLS 证书...${NC}"
  mkdir -p certs
  openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 \
    -keyout certs/key.pem -out certs/cert.pem \
    -days 3650 -nodes -subj "/CN=bing.com" 2>/dev/null
  echo -e "${GREEN}✓ 证书已生成 → certs/${NC}"
fi

# 7. 构建并启动
echo -e "${CYAN}▶ 构建镜像并启动服务...${NC}"
docker compose build --quiet
docker compose up -d

echo ""
echo -e "${GREEN}══════════════════════════════════════${NC}"
echo -e "${GREEN}  服务已启动${NC}"
echo -e "${GREEN}══════════════════════════════════════${NC}"
echo ""
SERVER_IP=$(curl -s ifconfig.me 2>/dev/null || echo '<服务器IP>')
if [[ "$SERVER_IP" == *:* && "$SERVER_IP" != \<* ]]; then
  SERVER_ENDPOINT="[${SERVER_IP}]"
else
  SERVER_ENDPOINT="$SERVER_IP"
fi
echo -e "${YELLOW}【Xray Reality 客户端配置】${NC}"
echo "  协议:       VLESS"
echo "  地址:       ${SERVER_IP}"
echo "  端口:       443"
echo "  UUID:       ${UUID}"
echo "  Flow:       xtls-rprx-vision"
echo "  TLS:        reality"
echo "  SNI:        www.microsoft.com"
echo "  Public Key: ${PUBLIC_KEY}"
echo "  Short ID:   ${SHORT_ID}"
echo "  指纹:       chrome"
echo ""
echo -e "${YELLOW}【Hysteria2 客户端配置】${NC}"
echo "  地址:       ${SERVER_ENDPOINT}:8443"
echo "  密码:       ${HY2_PASS}"
echo "  跳过验证:   true（自签证书）"
echo ""
echo -e "查看日志: ${CYAN}docker compose logs -f${NC}"
