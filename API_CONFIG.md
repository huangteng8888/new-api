# New-API 主备切换配置

## 当前渠道配置 (按使用量排序)

| ID | 渠道名称 | 类型 | 使用量 | 余额 | 状态 | 主要模型 |
|----|---------|------|--------|------|------|---------|
| 2  | 硅基流动-免费 | 40 | 298,389 | 0.0 | 正常 | Qwen/Qwen3.5-9B |
| 7  | 百练-免费 | 17 | 236,779 | 0.0 | 正常 | - |
| 4  | 火山-免费-doubaocoder | 45 | 179,215 | 0.0 | 正常 | doubao-seed-2-0-code-preview |
| 1  | cloudflare-免费api | 39 | 6,001 | 0.0 | 正常 | llama-3.1-8b-instruct 等 |
| 10 | 腾讯混元-官方兼容版 | 20 | 12,603 | - | 正常 | - |
| 3  | 智谱-免费 | 26 | 0 | 0.0 | 正常 | glm-4-flash |
| 5  | 千帆-免费 | 46 | 0 | 0.0 | 正常 | ernie-4.0-8k |
| 6  | (空) | - | - | - | - | - |
| 8  | spark lite | 0 | 0 | 0.0 | 正常 | - |
| 9  | 讯飞CodingPlan | 0 | 0 | 0.0 | 正常 | - |
| 11 | openrouter-免费 | 0 | 0 | 0.0 | 正常 | - |

## 权重策略

New-API 使用权重 (weight) 决定请求分配：

- **权重越高 = 请求越多**
- 权重为 0 = 完全停用

### 当前权重配置

| 渠道 | 权重 | 说明 |
|-----|------|------|
| 硅基流动-免费 | 10 | 主渠道 |
| 百练-免费 | 30 | 高用量备选 |
| 火山-免费 | 95 | 高优先级备选 |
| cloudflare-免费 | 5 | 低优先级备选 |
| 其他 | 0 | 备用/禁用 |

## 主备切换方案

### 方案 A: 权重 failover (自动切换)

当某个渠道达到限额或失败时，自动切换：

```yaml
# 设置合理的权重分布
channel_weights:
  硅基流动: 10   # 主
  百练: 30       # 备1
  火山: 95       # 备2 (高权重备用)
  cloudflare: 5  # 备用
```

### 方案 B: 按组 failover (手动切换)

```bash
# 组切换命令
curl -X PUT http://localhost:3000/api/channel/2/group \
  -H "Content-Type: application/json" \
  -d '{"group":"backup"}'
```

### 方案 C: 自动监控 + 权重调整

创建监控脚本，在某个渠道失败时自动调整权重。

## 关键 API 端点

```bash
# 查看所有渠道
curl http://localhost:3000/api/channel

# 查看渠道状态
curl http://localhost:3000/api/channel/2/status

# 测试渠道连通性
curl http://localhost:3000/api/channel/2/test

# 更新渠道权重
curl -X PUT http://localhost:3000/api/channel/{id} \
  -H "Content-Type: application/json" \
  -d '{"weight":50}'
```

## 注意事项

1. **余额监控**: 部分渠道有余额限制，需定期检查
2. **配额限制**: 免费渠道通常有每日/月度配额限制
3. **密钥安全**: API 密钥存储在数据库中，已加密
4. **备份**: 每次修改配置前先执行 `backup-config.sh`
