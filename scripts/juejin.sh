#!/usr/bin/env bash
# juejin.sh - Juejin (掘金) API wrapper for Hermes Agent
# All API requests go to https://api.juejin.cn
# Auth via cookie from ~/.config/juejin/config.json (or JUEJIN_CONFIG env var)

set -euo pipefail

# Config path: env var > XDG default > legacy fallback
CONFIG_FILE="${JUEJIN_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/juejin/config.json}"
BASE_URL="https://api.juejin.cn"

# ── Helpers ──────────────────────────────────────────────────────────────────

die() { echo "ERROR: $*" >&2; exit 1; }

load_cookie() {
  # Try primary config, fallback to legacy path
  if [[ ! -f "$CONFIG_FILE" ]]; then
    local legacy="/root/.juejin/config.json"
    if [[ -f "$legacy" ]]; then
      CONFIG_FILE="$legacy"
    else
      die "Config not found: $CONFIG_FILE (also checked $legacy)"
    fi
  fi
  COOKIE=$(jq -r '.cookie // empty' "$CONFIG_FILE")
  [[ -n "$COOKIE" ]] || die "No 'cookie' field in $CONFIG_FILE"
}

# POST request with JSON body, returns raw response
api_post() {
  local endpoint="$1"
  local body="$2"
  curl -s -X POST "${BASE_URL}${endpoint}" \
    -H "Content-Type: application/json" \
    -H "Cookie: ${COOKIE}" \
    -H "User-Agent: Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36" \
    -H "Referer: https://juejin.cn/" \
    -d "$body"
}

# GET request with query params
api_get() {
  local endpoint="$1"
  curl -s -X GET "${BASE_URL}${endpoint}" \
    -H "Cookie: ${COOKIE}" \
    -H "User-Agent: Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36" \
    -H "Referer: https://juejin.cn/"
}

# GET request without auth (public endpoints)
api_get_public() {
  local endpoint="$1"
  curl -s -X GET "${BASE_URL}${endpoint}" \
    -H "User-Agent: Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36" \
    -H "Referer: https://juejin.cn/"
}

# Check API response for errors
check_response() {
  local resp="$1"
  # Empty response may indicate success (e.g., check-in)
  if [[ -z "$resp" || "$resp" == "null" ]]; then
    return 0
  fi
  local err_no
  err_no=$(echo "$resp" | jq -r '.err_no // -1' 2>/dev/null)
  if [[ "$err_no" == "-1" || "$err_no" == "null" ]]; then
    return 0  # Can't parse, assume OK
  fi
  if [[ "$err_no" != "0" ]]; then
    local err_msg
    err_msg=$(echo "$resp" | jq -r '.err_msg // "unknown error"')
    die "API error ($err_no): $err_msg"
  fi
}

# ── Commands ─────────────────────────────────────────────────────────────────

cmd_search_articles() {
  local keyword="${1:?Usage: juejin search-articles <keyword> [limit]}"
  local limit="${2:-20}"
  local resp
  resp=$(api_post "/search_api/v1/search" \
    "{\"key_word\":\"${keyword}\",\"id_type\":2,\"limit\":${limit},\"cursor\":\"0\",\"search_type\":0,\"sort_type\":0}")
  check_response "$resp"
  
  echo "$resp" | jq -r '
    .data[] |
    .result_model |
    "📰 \(.article_info.article_id) | \(.article_info.title)\n   👤 \(.author_user_info.user_name) | 👀 \(.article_info.view_count) | 👍 \(.article_info.digg_count) | 💬 \(.article_info.comment_count)\n   🔗 https://juejin.cn/post/\(.article_info.article_id)\n"
  ' 2>/dev/null || echo "$resp" | jq .
}

cmd_search_tags() {
  local keyword="${1:?Usage: juejin search-tags <keyword> [limit]}"
  local limit="${2:-20}"
  local resp
  resp=$(api_post "/tag_api/v1/query_tag_list" \
    "{\"cursor\":\"0\",\"key_word\":\"${keyword}\",\"limit\":${limit},\"sort_type\":1}")
  check_response "$resp"
  
  echo "$resp" | jq -r '
    .data[] |
    "🏷️  \(.tag.tag_id) | \(.tag.tag_name)\n   📊 文章: \(.tag.post_article_count) | 关注: \(.tag.concern_user_count)\n"
  ' 2>/dev/null || echo "$resp" | jq .
}

cmd_get_articles() {
  local sort_type="${1:-200}"  # 200=推荐, 300=最新, 3=热榜3天, 7=热榜7天, 30=热榜30天, 0=热榜全部
  local limit="${2:-20}"
  local cursor="${3:-0}"
  local resp
  resp=$(api_post "/recommend_api/v1/article/recommend_all_feed" \
    "{\"id_type\":2,\"client_type\":2608,\"sort_type\":${sort_type},\"cursor\":\"${cursor}\",\"limit\":${limit}}")
  check_response "$resp"
  
  echo "$resp" | jq -r '
    .data[] |
    select(.item_type == 2) |
    .item_info |
    "📰 \(.article_info.article_id) | \(.article_info.title)\n   👤 \(.author_user_info.user_name) | 👀 \(.article_info.view_count) | 👍 \(.article_info.digg_count) | 💬 \(.article_info.comment_count)\n   🔗 https://juejin.cn/post/\(.article_info.article_id)\n"
  ' 2>/dev/null || echo "$resp" | jq .
}

cmd_hot() {
  local category_id="${1:-1}"  # 1=综合
  local resp
  resp=$(api_get_public "/content_api/v1/content/article_rank?category_id=${category_id}&type=hot")
  check_response "$resp"
  
  echo "$resp" | jq -r '
    .data[:20] |
    to_entries |
    .[] |
    "\(.key+1). \(.value.content.title)\n   👤 \(.value.author.name) | 👀 \(.value.content_counter.view) | 👍 \(.value.content_counter.like) | 🔥 \(.value.content_counter.hot_rank)\n   🔗 https://juejin.cn/post/\(.value.content.content_id)\n"
  ' 2>/dev/null || echo "$resp" | jq .
}

cmd_create_draft() {
  local title="${1:?Usage: juejin create-draft <title> <content> [category_id] [tag_ids_json]}"
  local content="${2:?Usage: juejin create-draft <title> <content> [category_id] [tag_ids_json]}"
  local category_id="${3:-0}"
  local tag_ids="${4:-[]}"
  local brief="${5:-}"
  
  # Escape special characters in title and content for JSON
  local title_escaped content_escaped brief_escaped
  title_escaped=$(echo "$title" | jq -Rsa .)
  content_escaped=$(echo "$content" | jq -Rsa .)
  brief_escaped=$(echo "$brief" | jq -Rsa .)
  
  local resp
  resp=$(api_post "/content_api/v1/article_draft/create" \
    "{\"category_id\":\"${category_id}\",\"tag_ids\":${tag_ids},\"link_url\":\"\",\"cover_image\":\"\",\"title\":${title_escaped},\"brief_content\":${brief_escaped},\"edit_type\":10,\"html_content\":\"\",\"mark_content\":${content_escaped},\"theme_ids\":[]}")
  check_response "$resp"
  
  local draft_id article_id
  draft_id=$(echo "$resp" | jq -r '.data.id')
  article_id=$(echo "$resp" | jq -r '.data.article_id')
  
  echo "✅ 草稿创建成功"
  echo "   草稿ID: $draft_id"
  echo "   文章ID: $article_id"
  echo "   标题: $(echo "$resp" | jq -r '.data.title')"
}

cmd_publish_draft() {
  local draft_id="${1:?Usage: juejin publish-draft <draft_id>}"
  
  local resp
  resp=$(api_post "/content_api/v1/article/publish" \
    "{\"draft_id\":\"${draft_id}\",\"sync_to_org\":false,\"column_ids\":[],\"theme_ids\":[],\"encrypted_word_count\":0,\"origin_word_count\":0}")
  check_response "$resp"
  
  local article_id
  article_id=$(echo "$resp" | jq -r '.data.article_id')
  
  echo "✅ 文章发布成功"
  echo "   文章ID: $article_id"
  echo "   标题: $(echo "$resp" | jq -r '.data.title')"
  echo "   🔗 https://juejin.cn/post/$article_id"
}

cmd_publish() {
  # Shorthand: create draft + publish in one step
  local title="${1:?Usage: juejin publish <title> <content> [category_id] [tag_ids_json]}"
  local content="${2:?Usage: juejin publish <title> <content> [category_id] [tag_ids_json]}"
  local category_id="${3:-0}"
  local tag_ids="${4:-[]}"
  local brief="${5:-}"
  
  echo "📝 正在创建草稿..."
  local title_escaped content_escaped brief_escaped
  title_escaped=$(echo "$title" | jq -Rsa .)
  content_escaped=$(echo "$content" | jq -Rsa .)
  brief_escaped=$(echo "$brief" | jq -Rsa .)
  
  local resp
  resp=$(api_post "/content_api/v1/article_draft/create" \
    "{\"category_id\":\"${category_id}\",\"tag_ids\":${tag_ids},\"link_url\":\"\",\"cover_image\":\"\",\"title\":${title_escaped},\"brief_content\":${brief_escaped},\"edit_type\":10,\"html_content\":\"\",\"mark_content\":${content_escaped},\"theme_ids\":[]}")
  check_response "$resp"
  
  local draft_id
  draft_id=$(echo "$resp" | jq -r '.data.id')
  echo "   草稿ID: $draft_id"
  
  echo "🚀 正在发布..."
  local pub_resp
  pub_resp=$(api_post "/content_api/v1/article/publish" \
    "{\"draft_id\":\"${draft_id}\",\"sync_to_org\":false,\"column_ids\":[],\"theme_ids\":[],\"encrypted_word_count\":0,\"origin_word_count\":0}")
  check_response "$pub_resp"
  
  local article_id
  article_id=$(echo "$pub_resp" | jq -r '.data.article_id')
  
  echo "✅ 文章发布成功"
  echo "   文章ID: $article_id"
  echo "   标题: $(echo "$pub_resp" | jq -r '.data.title')"
  echo "   🔗 https://juejin.cn/post/$article_id"
}

cmd_collect() {
  local article_id="${1:?Usage: juejin collect <article_id> [collection_ids_json]}"
  local collection_ids="${2:-[]}"
  
  local resp
  resp=$(api_post "/interact_api/v2/collectionset/add_article" \
    "{\"article_id\":\"${article_id}\",\"select_collection_ids\":${collection_ids},\"unselect_collection_ids\":[],\"is_collect_fast\":true}")
  check_response "$resp"
  
  echo "✅ 文章收藏成功 (article_id: $article_id)"
}

cmd_collections() {
  local user_id="${1:?Usage: juejin collections <user_id> [limit]}"
  local limit="${2:-20}"
  
  load_cookie
  local resp
  resp=$(api_post "/interact_api/v2/collectionset/list" \
    "{\"article_id\":\"\",\"user_id\":\"${user_id}\",\"cursor\":\"0\",\"limit\":${limit}}")
  check_response "$resp"
  
  echo "$resp" | jq -r '
    .data[] |
    "📁 \(.collection_id) | \(.collection_name)\n   📊 文章: \(.post_article_count) | 权限: \(if .permission == 0 then "公开" else "私有" end)\(if .is_default then " | ⭐ 默认" else "" end)\n"
  ' 2>/dev/null || echo "$resp" | jq .
}

cmd_check_in() {
  # Check today's status first
  local status_resp
  status_resp=$(api_get "/growth_api/v1/get_today_status")
  check_response "$status_resp"
  
  local already_checked
  already_checked=$(echo "$status_resp" | jq -r '.data // false')
  
  if [[ "$already_checked" == "true" ]]; then
    echo "ℹ️  今日已签到，无需重复签到"
    # Show check-in counts
    local counts_resp
    counts_resp=$(api_get "/growth_api/v1/get_counts")
    if echo "$counts_resp" | jq -e '.err_no == 0' >/dev/null 2>&1; then
      echo "   连续签到: $(echo "$counts_resp" | jq -r '.data.cont_count') 天"
      echo "   累计签到: $(echo "$counts_resp" | jq -r '.data.sum_count') 天"
    fi
    return 0
  fi
  
  # Do check-in
  local resp
  resp=$(api_post "/growth_api/v1/check_in" "{}")
  
  # Check if response has data
  if [[ -n "$resp" && "$resp" != "null" ]]; then
    local err_no
    err_no=$(echo "$resp" | jq -r '.err_no // 0' 2>/dev/null)
    if [[ "$err_no" != "0" && "$err_no" != "null" && "$err_no" != "-1" ]]; then
      local err_msg
      err_msg=$(echo "$resp" | jq -r '.err_msg // "unknown error"')
      die "签到失败 ($err_no): $err_msg"
    fi
    local incr_point
    incr_point=$(echo "$resp" | jq -r '.data.incr_point // 0' 2>/dev/null)
    if [[ "$incr_point" != "0" && "$incr_point" != "null" ]]; then
      echo "✅ 签到成功"
      echo "   获得矿石: $incr_point"
    else
      echo "✅ 签到请求已发送"
    fi
  else
    echo "✅ 签到请求已发送"
  fi
  
  # Show check-in counts
  local counts_resp
  counts_resp=$(api_get "/growth_api/v1/get_counts")
  if echo "$counts_resp" | jq -e '.err_no == 0' >/dev/null 2>&1; then
    echo "   连续签到: $(echo "$counts_resp" | jq -r '.data.cont_count') 天"
    echo "   累计签到: $(echo "$counts_resp" | jq -r '.data.sum_count') 天"
  fi
}

cmd_ore() {
  load_cookie
  local resp
  resp=$(api_get "/growth_api/v1/get_cur_point")
  check_response "$resp"
  
  local points
  points=$(echo "$resp" | jq -r '.data')
  echo "💎 当前矿石: $points"
}

# ── Main ─────────────────────────────────────────────────────────────────────

usage() {
  cat <<'EOF'
juejin.sh - Juejin (掘金) API wrapper

Usage: juejin.sh <command> [args...]

Commands:
  search-articles <keyword> [limit]          搜索文章
  search-tags <keyword> [limit]              搜索标签
  get-articles [sort_type] [limit] [cursor]  获取文章列表
                                            sort_type: 200=推荐, 300=最新, 3=热榜3天, 7=热榜7天, 30=热榜30天, 0=热榜全部
  hot [category_id]                          热榜文章 (category_id: 1=综合)
  create-draft <title> <content> [category_id] [tag_ids_json] [brief]
                                            创建草稿
  publish-draft <draft_id>                   发布草稿
  publish <title> <content> [category_id] [tag_ids_json] [brief]
                                            创建草稿并发布（一步完成）
  collect <article_id> [collection_ids_json] 收藏文章
  collections <user_id> [limit]              获取收藏集列表
  check-in                                   每日签到
  ore                                        查询矿石数

Config:
  Default: ~/.config/juejin/config.json
  Override: JUEJIN_CONFIG=/path/to/config.json
  Legacy fallback: /root/.juejin/config.json
EOF
}

[[ $# -ge 1 ]] || { usage; exit 1; }

COMMAND="$1"
shift

# Load cookie (available for all commands, required for auth'd ones)
load_cookie

case "$COMMAND" in
  search-articles)  cmd_search_articles "$@" ;;
  search-tags)      cmd_search_tags "$@" ;;
  get-articles)     cmd_get_articles "$@" ;;
  hot)              cmd_hot "$@" ;;
  create-draft)     cmd_create_draft "$@" ;;
  publish-draft)    cmd_publish_draft "$@" ;;
  publish)          cmd_publish "$@" ;;
  collect)          cmd_collect "$@" ;;
  collections)      cmd_collections "$@" ;;
  check-in)         cmd_check_in ;;
  ore)              cmd_ore ;;
  -h|--help|help)   usage ;;
  *)                die "Unknown command: $COMMAND. Run 'juejin.sh help' for usage." ;;
esac
