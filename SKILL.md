---
name: juejin
description: Interact with Juejin (掘金), China's leading developer community platform. Use when user wants to search articles, publish content, check-in, manage collections, or query ore balance on juejin.cn. Pure API-based, no browser needed.
---

# Juejin (掘金) Skill

Pure API-based access to Juejin using cookie authentication.

## Configuration

### Setup

1. Get your Juejin cookie:
   - Visit https://juejin.cn and log in
   - Open browser DevTools (F12) → Network tab
   - Copy any request's Cookie header value

2. Create config file:
   ```bash
   mkdir -p ~/.config/juejin
   cp ~/.config/juejin/config.example.json ~/.config/juejin/config.json
   # Edit config.json and replace YOUR_JUEJIN_COOKIE_HERE with your cookie
   ```

3. Verify setup:
   ```bash
   bash ~/.hermes/skills/juejin/scripts/juejin.sh ore
   ```

### Config Location

- **Default**: `~/.config/juejin/config.json` (XDG compliant)
- **Environment override**: `JUEJIN_CONFIG=/path/to/config.json`
- **Legacy fallback**: `/root/.juejin/config.json` (auto-migrated)

### Config Format

```json
{
  "cookie": "your_juejin_cookie_string_here"
}
```

## Tools

### 1. `juejin_search_articles` — 搜索文章
Search Juejin articles by keyword.

```bash
bash ~/.hermes/skills/juejin/scripts/juejin.sh search-articles "<keyword>" [limit]
```

- **Endpoint**: `POST /search_api/v1/search`
- **Auth**: Not required (public)

**Example**:
```bash
bash ~/.hermes/skills/juejin/scripts/juejin.sh search-articles "React hooks" 10
```

---

### 2. `juejin_search_tags` — 搜索标签
Search tags by keyword. Returns tag IDs needed for publishing.

```bash
bash ~/.hermes/skills/juejin/scripts/juejin.sh search-tags "<keyword>" [limit]
```

- **Endpoint**: `POST /tag_api/v1/query_tag_list`
- **Auth**: Not required (public)

**Example**:
```bash
bash ~/.hermes/skills/juejin/scripts/juejin.sh search-tags "JavaScript" 5
```

---

### 3. `juejin_get_articles` — 获取推荐/最新文章
Get article feed (recommended, latest, or hot by time range).

```bash
bash ~/.hermes/skills/juejin/scripts/juejin.sh get-articles [sort_type] [limit] [cursor]
```

- **sort_type values**:
  - `200` = 推荐 (recommended, default)
  - `300` = 最新 (latest)
  - `3` = 热榜 3天内
  - `7` = 热榜 7天内
  - `30` = 热榜 30天内
  - `0` = 热榜全部
- **Auth**: Not required (public)

---

### 4. `juejin_get_hot_articles` — 热榜文章
Get Juejin hot article rankings.

```bash
bash ~/.hermes/skills/juejin/scripts/juejin.sh hot [category_id]
```

- **category_id**: `1` = 综合 (all categories, default)
- **Auth**: Not required (public)

---

### 5. `juejin_create_draft` — 创建草稿
Create an article draft (does NOT publish).

```bash
bash ~/.hermes/skills/juejin/scripts/juejin.sh create-draft "<title>" "<content>" [category_id] [tag_ids_json] [brief]
```

- **category_id**: Juejin category ID (default: `"0"`)
- **tag_ids_json**: JSON array of tag IDs, e.g. `'["6809640407484334093"]'`
- **Content format**: Markdown
- **Auth**: Required

---

### 6. `juejin_publish_draft` — 发布草稿
Publish an existing draft by draft ID.

```bash
bash ~/.hermes/skills/juejin/scripts/juejin.sh publish-draft <draft_id>
```

- **Auth**: Required

---

### 7. `juejin_publish_article` — 发布文章 (一步完成)
Create a draft and publish it in one step.

```bash
bash ~/.hermes/skills/juejin/scripts/juejin.sh publish "<title>" "<content>" [category_id] [tag_ids_json] [brief]
```

- Combines `create-draft` + `publish-draft`
- **Auth**: Required

---

### 8. `juejin_collect_article` — 收藏文章
Add an article to your collections.

```bash
bash ~/.hermes/skills/juejin/scripts/juejin.sh collect <article_id> [collection_ids_json]
```

- **collection_ids_json**: JSON array of collection IDs. If empty, uses quick collect.
- **Auth**: Required

---

### 9. `juejin_get_collections` — 获取收藏集列表
List your collection sets.

```bash
bash ~/.hermes/skills/juejin/scripts/juejin.sh collections <user_id> [limit]
```

- **user_id**: Your Juejin user ID (numeric string like `1234567890123456`)
- **Auth**: Required

**Finding your user_id**: Visit your Juejin profile page, the user_id is in the URL.

---

### 10. `juejin_check_in` — 签到
Daily check-in to earn ore (矿石).

```bash
bash ~/.hermes/skills/juejin/scripts/juejin.sh check-in
```

- **Auth**: Required

---

### 11. `juejin_get_ore` — 查询矿石
Check current ore (矿石) balance.

```bash
bash ~/.hermes/skills/juejin/scripts/juejin.sh ore
```

- **Auth**: Required

---

## Common Juejin Category IDs

| ID | Name |
|---|---|
| `6809637767543259144` | 前端 |
| `6809637769959178254` | 后端 |
| `6809637773935378440` | 人工智能 |
| `6809637771511070734` | 开发工具 |
| `6809637772874219534` | 代码人生 |
| `6809637776263217160` | 阅读 |
| `6809635626661445640` | iOS |

## Common Juejin Tag IDs

Use `search-tags` to find tag IDs dynamically. Common ones:

| Tag ID | Name |
|---|---|
| `6809640407484334093` | 前端 |
| `6809640408797167623` | 后端 |
| `6809640398105870343` | JavaScript |
| `6809640369764958215` | Vue.js |
| `6809640445233070094` | Java |
| `6809640404791590919` | 面试 |
| `6809640642101116936` | 人工智能 |
| `6809640499062767624` | 算法 |
| `6809640501776482317` | 架构 |
| `6809640394175971342` | CSS |

## Publishing Workflow

1. **Search for tags** to get tag IDs:
   ```bash
   bash ~/.hermes/skills/juejin/scripts/juejin.sh search-tags "你的标签"
   ```

2. **Create a draft** (or use `publish` to do both):
   ```bash
   bash ~/.hermes/skills/juejin/scripts/juejin.sh publish \
     "文章标题" \
     "Markdown内容" \
     "6809637767543259144" \
     '["6809640407484334093"]'
   ```

## Notes

- Config: `~/.config/juejin/config.json` (XDG compliant, env var override supported)
- All write operations (publish, collect, check-in) require valid authentication
- Search and hot articles work without authentication
- Article content uses Markdown format
- Tag IDs are required for publishing — use `search-tags` first
- Category ID is required for proper article categorization
- Legacy config path `/root/.juejin/config.json` is still supported as fallback
