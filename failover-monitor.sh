#!/bin/bash
# Hermes + Claude Code 主备链路自动切换脚本
# 监控 MiniMax 状态，在故障时自动切换到 New-API

set -e

LOG_FILE="/home/ht/projects/new-api/logs/failover-monitor.log"
CLAUDE_SETTINGS="/home/ht/.claude/settings.json"

# 配置
MINIMAX_URL="https://api.minimaxi.com/v1/models"
NEWAPI_URL="http://localhost:3000/v1"
MINIMAX_API_KEY="${MINIMAX_API_KEY:-}"
NEWAPI_TOKEN="sk-vSxbre1wL8fmPGrvVDvQzAbhxFoeMZ0PN1bqhukCprKVjvai"

# Hermes 配置
HERMES_CONFIG="$HOME/.hermes/config.yaml"

# 状态文件
STATE_FILE="/tmp/failover-state.txt"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# 检查 MiniMax 可用性
check_minimax() {
    local status
    status=$(curl -s -o /dev/null -w "%{http_code}" "$MINIMAX_URL" --max-time 10 2>/dev/null || echo "000")
    echo "$status"
}

# 检查 New-API 可用性
check_newapi() {
    local status
    status=$(curl -s -o /dev/null -w "%{http_code}" "$NEWAPI_URL/models --max-time 5" 2>/dev/null || echo "000")
    echo "$status"
}

# 获取当前状态
get_current_state() {
    if [ -f "$STATE_FILE" ]; then
        cat "$STATE_FILE"
    else
        echo "unknown"
    fi
}

# 保存状态
save_state() {
    echo "$1" > "$STATE_FILE"
}

# 切换 Claude Code 到 New-API
switch_claude_to_newapi() {
    log "切换 Claude Code 到 New-API..."

    # 备份
    cp "$CLAUDE_SETTINGS" "$CLAUDE_SETTINGS.bak.$(date +%Y%m%d_%H%M%S)" 2>/dev/null || true

    # 修改 Base URL
    sed -i 's|https://api.minimaxi.com/anthropic|http://localhost:3000/v1/anthropic|g' "$CLAUDE_SETTINGS" 2>/dev/null || true

    # 修改 Token
    if grep -q "localhost:3000" "$CLAUDE_SETTINGS" 2>/dev/null; then
        log "Claude Code 已切换到 New-API"
        return 0
    else
        log "WARNING: Claude Code 切换可能失败"
        return 1
    fi
}

# 切换 Claude Code 回到 MiniMax
switch_claude_to_minimax() {
    log "切换 Claude Code 回到 MiniMax..."

    # 恢复 Base URL
    sed -i 's|http://localhost:3000/v1/anthropic|https://api.minimaxi.com/anthropic|g' "$CLAUDE_SETTINGS" 2>/dev/null || true

    log "Claude Code 已切换回 MiniMax"
}

# Hermes 使用 New-API (已经是 fallback 配置，只需确保锁文件正确)
ensure_hermes_using_newapi() {
    log "Hermes Fallback 配置已就绪 (New-API)"
}

# 主切换逻辑
perform_failover() {
    local minimax_status=$(check_minimax)
    local newapi_status=$(check_newapi)
    local current_state=$(get_current_state)

    log "=== 健康检查 ==="
    log "MiniMax: $minimax_status"
    log "New-API: $newapi_status"
    log "当前状态: $current_state"

    if [ "$minimax_status" = "200" ]; then
        # MiniMax 可用
        if [ "$current_state" = "using_newapi" ]; then
            log ">>> MiniMax 已恢复，切换回主链路 <<<"
            switch_claude_to_minimax
            save_state "using_minimax"
        else
            log "MiniMax 正常，保持主链路"
            save_state "using_minimax"
        fi
    else
        # MiniMax 不可用
        if [ "$newapi_status" = "200" ] || [ "$newapi_status" = "401" ]; then
            # New-API 可用
            if [ "$current_state" != "using_newapi" ]; then
                log ">>> MiniMax 不可用，切换到 New-API 备链路 <<<"
                switch_claude_to_newapi
                save_state "using_newapi"
            else
                log "已在 New-API 模式 (MiniMax 仍不可用)"
            fi
        else
            log "ERROR: MiniMax 和 New-API 都不可用!"
            save_state "all_down"
        fi
    fi

    log "=== 检查完成 ==="
}

# 单次检查模式
case "${1:-}" in
    check|--check)
        perform_failover
        ;;
    status|--status)
        echo "当前状态: $(get_current_state)"
        echo "MiniMax: $(check_minimax)"
        echo "New-API: $(check_newapi)"
        echo ""
        echo "Claude Code 配置:"
        grep -E "ANTHROPIC_BASE_URL|ANTHROPIC_AUTH_TOKEN" "$CLAUDE_SETTINGS" 2>/dev/null | sed 's/sk-cp-..../sk-cp-***/g; s/sk-..../sk-***/g' | head -2
        ;;
    monitor|--monitor)
        log "开始持续监控 (每30秒检查一次)..."
        while true; do
            perform_failover
            sleep 30
        done
        ;;
    switch-newapi)
        switch_claude_to_newapi
        save_state "using_newapi"
        ;;
    switch-minimax)
        switch_claude_to_minimax
        save_state "using_minimax"
        ;;
    *)
        echo "用法: $0 {check|status|monitor|switch-newapi|switch-minimax}"
        echo ""
        echo "  check        - 执行一次健康检查并切换"
        echo "  status       - 查看当前状态"
        echo "  monitor      - 持续监控模式 (每30秒)"
        echo "  switch-newapi - 手动切换到 New-API"
        echo "  switch-minimax - 手动切换回 MiniMax"
        exit 1
        ;;
esac
