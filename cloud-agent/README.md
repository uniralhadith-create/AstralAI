# Astral AI Companion Cloud Runtime (`eve`)

This companion folder shows how to deploy a 24/7 **Durable Cloud Agent** using Vercel's [`eve`](https://eve.dev/docs) framework so Astral AI can continue long-running research, scheduled tasks, and channel replies (Telegram, Slack, GitHub) even when your iPhone screen is locked.

## Quick Setup

```bash
npx eve@latest init astral-cloud-agent
cd astral-cloud-agent
```

1. Follow `node_modules/eve/docs/README.md` inside the generated project to define your durable agent, tools, and schedules.
2. Deploy to Vercel (`vercel deploy --prod`).
3. Open **Astral AI → Settings → Durable Cloud Runtime** and paste your deployed endpoint URL + Bearer token.
4. Keep all provider keys and tokens in Vercel Environment Variables / Vercel Connect — never hardcode secrets in source files.
