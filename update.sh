#!/bin/bash
# New-API 自动更新脚本
# 每日 2:00 执行

set -e

NEW_API_DIR="/home/ht/projects/new-api"
LOG_FILE="$NEW_API_DIR/logs/update.log"
TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')

echo "[$TIMESTAMP] 开始更新 New-API..." >> $LOG_FILE

cd $NEW_API_DIR

# 检查当前运行的版本
CURRENT_VERSION=$(./new-api-v0.13.1 --version 2>&1 | head -1 || echo "unknown")
echo "[$TIMESTAMP] 当前版本: $CURRENT_VERSION" >> $LOG_FILE

# 获取最新版本号和下载链接
echo "[$TIMESTAMP] 获取最新版本信息..." >> $LOG_FILE
LATEST_INFO=$(curl -sL "https://api.github.com/repos/Calcium-Ion/new-api/releases/latest")
NEW_TAG=$(echo "$LATEST_INFO" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('tag_name',''))")
DOWNLOAD_URL=$(echo "$LATEST_INFO" | python3 -c "import sys,json; d=json.load(sys.stdin); [print(a['browser_download_url']) for a in d.get('assets',[]) if a['name'].startswith('new-api-') and not a['name'].startswith('new-api-arm') and not a['name'].startswith('new-api-macos') and '.exe' not in a['name']]" 2>/dev/null | head -1)

if [ -z "$DOWNLOAD_URL" ]; then
    echo "[$TIMESTAMP] 获取下载链接失败" >> $LOG_FILE
    exit 1
fi

echo "[$TIMESTAMP] 最新版本: $NEW_TAG" >> $LOG_FILE

# 比较版本，决定是否需要更新
if [ "$CURRENT_VERSION" = "$NEW_TAG" ]; then
    echo "[$TIMESTAMP] 版本一致，无需更新" >> $LOG_FILE
    exit 0
fi

echo "[$TIMESTAMP] 发现新版本，开始更新..." >> $LOG_FILE

# 停止当前服务
pkill -f new-api-v0.13.1 || true
sleep 2

# 备份当前版本
if [ -f "$NEW_API_DIR/new-api-v0.13.1" ]; then
    cp "$NEW_API_DIR/new-api-v0.13.1" "$NEW_API_DIR/new-api-v0.13.1.bak.$(date +%Y%m%d)"
    echo "[$TIMESTAMP] 已备份当前版本" >> $LOG_FILE
fi

# 下载最新版本
echo "[$TIMESTAMP] 下载最新版本..." >> $LOG_FILE
curl -L -o "$NEW_API_DIR/new-api-latest" "$DOWNLOAD_URL" 2>> $LOG_FILE

if [ -f "$NEW_API_DIR/new-api-latest" ] && [ -s "$NEW_API_DIR/new-api-latest" ]; then
    chmod +x "$NEW_API_DIR/new-api-latest"

    # 获取版本信息
    NEW_VERSION=$("$NEW_API_DIR/new-api-latest" --version 2>&1 | head -1 || echo "unknown")
    echo "[$TIMESTAMP] 下载完成，版本: $NEW_VERSION" >> $LOG_FILE

    # 替换旧版本
    mv "$NEW_API_DIR/new-api-latest" "$NEW_API_DIR/new-api-v0.13.1"
    echo "[$TIMESTAMP] 已替换为新版本" >> $LOG_FILE
else
    echo "[$TIMESTAMP] 下载失败或文件为空" >> $LOG_FILE
    rm -f "$NEW_API_DIR/new-api-latest"
    exit 1
fi

# 重启服务
nohup ./new-api-v0.13.1 >> /dev/null 2>&1 &
sleep 3

# 检查是否运行
if pgrep -f new-api-v0.13.1 > /dev/null; then
    echo "[$TIMESTAMP] New-API 已启动" >> $LOG_FILE
else
    echo "[$TIMESTAMP] 启动失败" >> $LOG_FILE
    exit 1
fi

echo "[$TIMESTAMP] 更新完成" >> $LOG_FILE
