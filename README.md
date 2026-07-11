# Hermes Agent v0.18.2 — Zeabur Deployment Source

This repo contains the **v0.18.2** source code of Hermes Agent, packaged for Zeabur deployment.

## Why this exists

- Zeabur 1-Click template `K9XL7P` is locked at **v0.12.0** (April 2026 build)
- Current NousResearch release: **v0.18.2 (v2026.7.7.2)**, published 2026-07-08
- This repo lets Zeabur rebuild from up-to-date source instead of cached template

## Source provenance

- Upstream: https://github.com/NousResearch/hermes-agent @ `v2026.7.7.2` tag
- Verified via `curl https://api.github.com/repos/NousResearch/hermes-agent/releases/latest`
- This deployment package built from `/opt/data/hermes-v0182-staging/` (already extracted locally)

## What changed vs v0.12

- `COMMAND_REGISTRY`: 59 → **82 commands** (+23 new: goal, agents, blueprint, branch, etc.)
- `/goal` command available (was unknown in v0.12)
- Memory subsystem upgraded
- Skill system rewritten

## Deploy to Zeabur

1. Go to https://dash.zeabur.com
2. Edit existing service `hermes001` (or create new)
3. Change source from "Zeabur template" to "GitHub repository"
4. Select this repo: `howard061301-art/hermes-agent-v0182`
5. Branch: `main`
6. Build command: auto-detect (Dockerfile present)
7. Click **Redeploy**

## Env vars to set on Zeabur Service > Variables

```
PUBLIC_DOMAIN=your-domain.zeabur.app
OPENROUTER_API_KEY=sk-or-... (required, for LLM)
TELEGRAM_BOT_TOKEN=... (optional, for Telegram bot)
ANTHROPIC_API_KEY=... (optional, for Claude)
```

## License

MIT (inherited from NousResearch/hermes-agent)
