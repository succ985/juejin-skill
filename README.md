# Juejin (掘金) Skill for Hermes Agent

Pure API-based access to Juejin (juejin.cn), China's leading developer community platform.

## Features

- 🔍 Search articles and tags
- 📝 Create and publish articles
- ✅ Daily check-in for ore
- 📁 Manage collections
- 💎 Query ore balance

## Installation

1. Copy this skill to your Hermes skills directory:
   ```bash
   cp -r juejin ~/.hermes/skills/
   ```

2. Set up your configuration:
   ```bash
   mkdir -p ~/.config/juejin
   cp config/config.example.json ~/.config/juejin/config.json
   # Edit config.json and add your Juejin cookie
   ```

3. Get your cookie:
   - Visit https://juejin.cn and log in
   - Open browser DevTools (F12) → Network tab
   - Copy any request's Cookie header value

## Usage

```bash
# Search articles
bash scripts/juejin.sh search-articles "React hooks" 10

# Daily check-in
bash scripts/juejin.sh check-in

# Query ore balance
bash scripts/juejin.sh ore
```

See [SKILL.md](SKILL.md) for full documentation.

## Configuration

- **Default**: `~/.config/juejin/config.json`
- **Environment override**: `JUEJIN_CONFIG=/path/to/config.json`
- **Template**: `config/config.example.json`

## License

MIT
