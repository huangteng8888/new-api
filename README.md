# New-API 项目

统一 AI 模型聚合与分发网关，支持 OpenAI/Claude/Gemini 兼容接口。

## 项目信息

- **版本**: v0.13.1
- **位置**: `/home/ht/projects/new-api/`
- **服务**: http://localhost:3000
- **数据库**: SQLite (`one-api.db`)

## 目录结构

```
new-api/
├── new-api-v0.13.1      # 主程序
├── new-api-v0.13.1.bak.* # 历史备份
├── one-api.db           # SQLite 数据库
├── start.sh             # 启动脚本
├── update.sh            # 自动更新脚本 (每日 02:00)
├── backup-config.sh     # 配置备份脚本
├── channel-monitor.sh   # 渠道监控脚本
├── docker-compose.yml   # Docker 配置
├── API_CONFIG.md        # API 配置文档
└── .backups/            # 备份目录
```

## 管理命令

### 启动/停止服务

```bash
# 启动
cd ~/projects/new-api && ./start.sh

# 停止
pkill -f new-api-v0.13.1

# 重启
pkill -f new-api-v0.13.1 && sleep 2 && ./start.sh
```

### 备份

```bash
# 手动备份配置
./backup-config.sh

# 备份目录
ls -la .backups/
```

### 查看日志

```bash
# 更新日志
tail -f logs/update.log

# 监控日志
tail -f logs/channel-monitor.log
```

### 手动更新

```bash
./update.sh
```

## API 渠道配置

当前配置的渠道和权重详见 [API_CONFIG.md](API_CONFIG.md)。

## 安全注意

- API 密钥存储在数据库中
- 定期执行 `backup-config.sh` 备份配置
- 敏感信息不要提交到 Git

## Git 管理

```bash
git status           # 查看状态
git add .            # 添加更改
git commit -m "描述"  # 提交
git log             # 查看历史
```
