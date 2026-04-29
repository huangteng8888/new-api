#!/bin/bash
# New-API 配置文件备份脚本
# 用于备份所有关键配置和数据

BACKUP_DIR="/home/ht/projects/new-api/.backups"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
PROJECT_DIR="/home/ht/projects/new-api"

echo "[$TIMESTAMP] 开始备份 New-API 配置..."

# 备份数据库
if [ -f "$PROJECT_DIR/one-api.db" ]; then
    cp "$PROJECT_DIR/one-api.db" "$BACKUP_DIR/one-api.db.bak.$TIMESTAMP"
    echo "[$TIMESTAMP] 数据库已备份"
fi

# 备份配置文件
for f in start.sh update.sh docker-compose.yml; do
    if [ -f "$PROJECT_DIR/$f" ]; then
        cp "$PROJECT_DIR/$f" "$BACKUP_DIR/$f.bak.$TIMESTAMP"
        echo "[$TIMESTAMP] $f 已备份"
    fi
done

# 清理超过30天的备份
find "$BACKUP_DIR" -name "*.bak.*" -mtime +30 -delete 2>/dev/null
echo "[$TIMESTAMP] 备份完成"

# 列出当前备份
echo "当前备份:"
ls -la "$BACKUP_DIR/" | tail -10
