#!/bin/bash
# Hermes + Claude Code 主备链路自动切换脚本
# 监控 MiniMax 状态，在故障时自动切换到 New-API

set -e

LOG_FILE="/home/ht/projects/new-api/logs/failover-monitor.log"
CLAUDE_SETTINGS="$HOME/.claude/settings.json"
HERMES_CONFIG="$HOME/.hermes/config.yaml"
STATE_FILE="/tmp/failover-state.txt"

# 配置
MINIMAX_URL="https://api.minimaxi.com/v1/models"
NEWAPI_URL="http://localhost:3000/v1"

# New-API Tokens
# Fallback Token (Hermes用, 硅基流动Qwen模型)
NEWAPI_TOKEN_FALLBACK="sk-vSxbre1wL8fmPGrvVDvQzAbhxFoeMZ0PN1bqhukCprKVjvai"
# Claude Code Token (Claude模型专用)
NEWAPI_TOKEN_CLAUDE="sk-O0cdWQBUkFI9lNKKZvxi8yUsZ1qoBAlut8Fud8qqd84uiMLV"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

check_minimax() {
    local status
    status=$(curl -s -o /dev/null -w "%{http_code}" "$MINIMAX_URL" --max-time 10 2>/dev/null || echo "000")
    echo "$status"
}

check_newapi() {
    local status
    status=$(curl -s -o /dev/null -w "%{http_code}" "$NEWAPI_URL/models" --max-time 5 2>/dev/null || echo "000")
    echo "$status"
}

get_current_state() {
    if [ -f "$STATE_FILE" ]; then
        cat "$STATE_FILE"
    else
        echo "unknown"
    fi
}

save_state() {
    echo "$1" > "$STATE_FILE"
}

# 切换 Claude Code 到 New-API
switch_claude_to_newapi() {
    log "切换 Claude Code 到 New-API..."

    # 备份
    cp "$CLAUDE_SETTINGS" "$CLAUDE_SETTINGS.bak.$(date +%Y%m%d_%H%M%S)" 2>/dev/null || true

    # 使用 sed 修改配置
    # 1. 修改 Base URL 为 New-API 的 Claude 兼容端点
    sed -i 's|https://api.minimaxi.com/anthropic|http://localhost:3000/v1/anthropic|g' "$CLAUDE_SETTINGS" 2>/dev/null

    # 2. 修改 Token 为 Claude Code 专用 token
    # 需要精确替换 ANTHROPIC_AUTH_TOKEN 的值
    sed -i "s|ANTHROPIC_AUTH_TOKEN.*|ANTHROPIC_AUTH_TOKEN\": \"$NEWAPI_TOKEN_CLAUDE\"|" "$CLAUDE_SETTINGS" 2>/dev/null

    log "Claude Code 已切换到 New-API"
}

# 切换 Claude Code 回到 MiniMax
switch_claude_to_minimax() {
    log "切换 Claude Code 回到 MiniMax..."

    # 恢复 Base URL
    sed -i 's|http://localhost:3000/v1/anthropic|https://api.minimaxi.com/anthropic|g' "$CLAUDE_SETTINGS" 2>/dev/null

    # 恢复 Token (从备份文件读取实际token)
    # 注意: 这里需要真实的 MiniMax token, 从备份中恢复
    if [ -f "$CLAUDE_SETTINGS.bak.20260429" ]; then
        # 提取原始token并恢复
        local orig_token=$(grep "ANTHROPIC_AUTH_TOKEN" "$CLAUDE_SETTINGS.bak.20260429" 2>/dev/null | sed 's/.*: *"\(.*\)".*/\1/')
        if [ -n "$orig_token" ]; then
            sed -i "s|ANTHROPIC_AUTH_TOKEN.*|ANTHROPIC_AUTH_TOKEN\": \"$orig_token\"|" "$CLAUDE_SETTINGS" 2>/dev/null
        fi
    fi

    log "Claude Code 已切换回 MiniMax"
}

# Hermes 使用 New-API (更新 fallback token)
update_hermes_fallback() {
    log "更新 Hermes Fallback Token..."

    # 更新 Hermes 配置中的 fallback api_key
    sed -i "s|api_key: sk-vSxbre1wL8fmPGrvVDvQzAbhxFoeMZ0PN1bqhukCprKVjvai|api_key: $NEWAPI_TOKEN_CLAUDE|" "$HERMES_CONFIG" 2>/dev/null

    log "Hermes Fallback Token 已更新"
}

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
                update_hermes_fallback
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
        grep -E "ANTHROPIC_BASE_URL|ANTHROPIC_AUTH_TOKEN" "$CLAUDE_SETTINGS" 2>/dev/null | sed 's/sk-cp-..../sk-cp-***/g; s/sk-..../sk-***/g; s/sk-O0cd..../sk-O0cd***/g' | head -2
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
        update_hermes_fallback
        save_state "using_newapi"
        ;;
    switch-minimax)
        switch_claude_to_minimax
        save_state "using_minimax"
        ;;
    *)
        echo "用法: $0 {check|status|monitor|switch-newapi|switch-minimax}"
        exit 1
        ;;
esac
