#!/bin/bash
# Claude Code API 切换脚本
# 当 MiniMax 不可用时，自动切换 Claude Code 到 New-API

set -e

CLAUDE_SETTINGS="/home/ht/.claude/settings.json"
LOG_FILE="/home/ht/projects/new-api/logs/claude-switch.log"

# API 端点配置
MINIMAX_URL="https://api.minimaxi.com/v1/models"
NEWAPI_URL="http://localhost:3000/v1"
FALLBACK_TOKEN="sk-vSxbre1wL8fmPGrvVDvQzAbhxFoeMZ0PN1bqhukCprKVjvai"

# 检测函数
check_minimax() {
    curl -s -o /dev/null -w "%{http_code}" "$MINIMAX_URL" --max-time 10 2>/dev/null
}

check_newapi() {
    curl -s -o /dev/null -w "%{http_code}" "$NEWAPI_URL/models" --max-time 10 2>/dev/null
}

# 记录日志
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# 获取当前 Claude Code 配置状态
get_current_mode() {
    if grep -q "localhost:3000" "$CLAUDE_SETTINGS" 2>/dev/null; then
        echo "newapi"
    else
        echo "minimax"
    fi
}

# 切换到 New-API
switch_to_newapi() {
    log "切换 Claude Code 到 New-API..."

    # 备份当前配置
    cp "$CLAUDE_SETTINGS" "$CLAUDE_SETTINGS.bak.$(date +%Y%m%d_%H%M%S)"

    # 修改配置 - 使用 sed 替换
    sed -i 's|https://api.minimaxi.com/anthropic|http://localhost:3000/v1/anthropic|g' "$CLAUDE_SETTINGS"
    sed -i "s|ANTHROPIC_AUTH_TOKEN.*|ANTHROPIC_AUTH_TOKEN\": \"$FALLBACK_TOKEN\"|g" "$CLAUDE_SETTINGS"

    log "Claude Code 已切换到 New-API (http://localhost:3000/v1/anthropic)"
}

# 切换回 MiniMax
switch_to_minimax() {
    log "切换 Claude Code 回到 MiniMax..."

    # 备份当前配置
    cp "$CLAUDE_SETTINGS" "$CLAUDE_SETTINGS.bak.$(date +%Y%m%d_%H%M%S)"

    # 恢复 MiniMax 配置
    sed -i 's|http://localhost:3000/v1/anthropic|https://api.minimaxi.com/anthropic|g' "$CLAUDE_SETTINGS"

    log "Claude Code 已切换回 MiniMax (https://api.minimaxi.com/anthropic)"
}

# 健康检查主流程
health_check() {
    local minimax_status=$(check_minimax)
    local newapi_status=$(check_newapi)
    local current_mode=$(get_current_mode)

    log "健康检查 - MiniMax: $minimax_status, New-API: $newapi_status, 当前模式: $current_mode"

    if [ "$minimax_status" = "200" ]; then
        # MiniMax 可用
        if [ "$current_mode" = "newapi" ]; then
            log "MiniMax 已恢复，切换回主链路"
            switch_to_minimax
        else
            log "MiniMax 正常，无需切换"
        fi
    else
        # MiniMax 不可用
        if [ "$current_mode" = "minimax" ]; then
            if [ "$newapi_status" = "200" ] || [ "$newapi_status" = "401" ]; then
                log "MiniMax 不可用，切换到 New-API 备链路"
                switch_to_newapi
            else
                log "ERROR: MiniMax 不可用，New-API 也不可用"
            fi
        else
            log "已在 New-API 模式 (MiniMax 仍不可用)"
        fi
    fi
}

# 命令行参数处理
case "${1:-check}" in
    check)
        health_check
        ;;
    switch-newapi)
        switch_to_newapi
        ;;
    switch-minimax)
        switch_to_minimax
        ;;
    status)
        echo "当前模式: $(get_current_mode)"
        echo "MiniMax: $(check_minimax)"
        echo "New-API: $(check_newapi)"
        ;;
    monitor)
        log "开始持续监控..."
        while true; do
            health_check
            sleep 30
        done
        ;;
    *)
        echo "用法: $0 {check|switch-newapi|switch-minimax|status|monitor}"
        exit 1
        ;;
esac
