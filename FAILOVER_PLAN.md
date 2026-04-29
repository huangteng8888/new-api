# Claude Code + Hermes 主备切换方案

## 系统架构

```
                    ┌─────────────────────────────────────────┐
                    │           MiniMax 主链路 (优先)         │
                    │                                         │
Claude Code ──────► │ api.minimaxi.com/anthropic             │
Hermes ──────────►  │ api.minimaxi.com/v1                   │
                    │                                         │
                    └─────────────────────────────────────────┘
                              │ 故障时自动切换
                              ▼
                    ┌─────────────────────────────────────────┐
                    │           New-API 备链路                │
                    │                                         │
Claude Code ──────► │ localhost:3000/v1/anthropic            │
Hermes ──────────►  │ localhost:3000/v1                     │
                              │                                         │
                              ▼
                    ┌─────────────────────────────────────────┐
                    │  New-API 路由 (按权重)                  │
                    │                                         │
                    │  ├─► 硅基流动 (权重10) - 主用           │
                    │  ├─► 百练 (权重30)                     │
                    │  └─► 火山 (权重95) - 备用              │
                    └─────────────────────────────────────────┘
```

## 配置文件

### Claude Code 当前配置 (正常状态)
```json
{
  "ANTHROPIC_BASE_URL": "https://api.minimaxi.com/anthropic",
  "ANTHROPIC_AUTH_TOKEN": "sk-cp-***",
  "ANTHROPIC_MODEL": "MiniMax-M2.7"
}
```

### Claude Code 切换后配置 (故障状态)
```json
{
  "ANTHROPIC_BASE_URL": "http://localhost:3000/v1/anthropic",
  "ANTHROPIC_AUTH_TOKEN": "sk-vSxbre1wL8fmPGrvVDvQzAbhxFoeMZ0PN1bqhukCprKVjvai",
  "ANTHROPIC_MODEL": "MiniMax-M2.7"
}
```

### Hermes 配置 (已就绪)
```yaml
primary_providers:
  - provider: minimax
    model: MiniMax-M2.7
    base_url: https://api.minimaxi.com/v1

fallback_providers:
  - provider: custom
    model: Qwen/Qwen3.5-9B
    base_url: http://localhost:3000/v1
    api_key: sk-vSxbre1wL8fmPGrvVDvQzAbhxFoeMZ0PN1bqhukCprKVjvai
```

## 切换脚本

| 脚本 | 用途 |
|-----|------|
| `failover-monitor.sh` | 主切换脚本，监控并切换 Hermes + Claude Code |
| `claude-switch.sh` | Claude Code 专用切换脚本 |
| `channel-monitor.sh` | New-API 渠道健康监控 |

## 使用方法

### 手动操作
```bash
# 查看当前状态
./failover-monitor.sh status

# 单次健康检查并切换
./failover-monitor.sh check

# 手动切换到 New-API
./failover-monitor.sh switch-newapi

# 手动切换回 MiniMax
./failover-monitor.sh switch-minimax
```

### 自动监控 (推荐)
```bash
# 启动后台监控 (每30秒检查一次)
nohup ./failover-monitor.sh monitor >> logs/failover-monitor.log 2>&1 &

# 或使用 cron (每分钟检查)
*/1 * * * * /home/ht/projects/new-api/failover-monitor.sh check >> /home/ht/projects/new-api/logs/failover-cron.log 2>&1
```

## 关键问题: Claude 渠道缺失

### 问题说明
New-API 目前没有配置 Claude 兼容渠道。当 MiniMax 故障时：
- Hermes 可以切换到 New-API (因为 New-API 有 OpenAI 兼容端点) ✅
- Claude Code 无法切换到 New-API (New-API 没有 Anthropic 兼容渠道) ❌

### 解决方案 (二选一)

#### 方案 A: 添加 Claude API Key 到 New-API (推荐)

如果你有 Claude API Key，可以在 New-API 添加 Anthropic 渠道：

1. 在 New-API Web UI (localhost:3000) 添加新渠道
2. 类型选择: `Anthropic` 或 `Claude`
3. 填入 API Key

添加后 Claude Code 就可以通过 New-API 使用 Claude 模型了。

#### 方案 B: 使用 OpenAI 兼容模型

如果无法提供 Claude Key，可以：
1. 在 New-API 添加支持 OpenAI 格式的渠道 (如硅基流动)
2. 配置 Claude Code 使用 OpenAI 兼容模式 (需修改 Claude Code 调用方式)

## 当前状态

| 组件 | 状态 | 说明 |
|-----|------|------|
| MiniMax 主链路 | ✅ 正常 | Claude Code + Hermes 使用中 |
| Hermes → New-API | ✅ 已就绪 | Fallback API Key 已修复 |
| Claude Code → New-API | ⏳ 待配置 | 需要添加 Claude 渠道 |
| 自动监控 | ✅ 已创建 | `failover-monitor.sh` |

## 待完成

1. [ ] 在 New-API 添加 Claude 兼容渠道 (需要 Claude API Key)
2. [ ] 测试 Claude Code 切换到 New-API
3. [ ] 配置 cron 自动化监控
