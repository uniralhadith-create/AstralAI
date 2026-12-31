# Astral AI 24/7 Durable Cloud Runtime (AWS Bedrock Mantle + Vercel)

Ready-to-deploy 24/7 cloud backend for **Astral AI iOS** powered by **Amazon Bedrock Mantle** (`ABSK...` API keys) and **Vercel Functions** (Free Hobby tier compatible).

[![Deploy with Vercel](https://vercel.com/button)](https://vercel.com/new/clone?repository-url=https%3A%2F%2Fgithub.com%2Funiralhadith-create%2FAstralAI%2Ftree%2Fmain%2Fcloud-agent&env=AWS_BEDROCK_API_KEY,ASTRAL_BEARER_TOKEN,AWS_BEDROCK_REGION,AWS_BEDROCK_MODEL&envDescription=Configure%20your%20AWS%20Bedrock%20Mantle%20API%20Key%20and%20Astral%20Bearer%20Token&project-name=astral-cloud-agent)

## Endpoints

- `POST /api/run` — Called by **Astral AI → Settings → Durable Cloud Runtime** (`Authorization: Bearer <ASTRAL_BEARER_TOKEN>`).
- `GET /api/health` — Readiness check (confirms region, default model, and whether env vars are set without exposing secrets).
- `GET /api/models` — Lists models available on your Bedrock Mantle region (`Authorization: Bearer <ASTRAL_BEARER_TOKEN>`).
- `GET /api/cron` — Runs daily at `07:00 UTC` via Vercel Cron (free on Hobby) and optionally sends the output to Telegram.

## Environment Variables (Set in Vercel Dashboard ONLY — never commit secrets!)

| Variable | Required | Example / Default |
| --- | --- | --- |
| `AWS_BEDROCK_API_KEY` | Yes | Your Amazon Bedrock Mantle long-term key (`ABSK...`) |
| `ASTRAL_BEARER_TOKEN` | Yes | Any strong secret password you choose (also paste into Astral AI iOS) |
| `AWS_BEDROCK_REGION` | No | `us-east-1` (change to your Bedrock region, e.g. `us-west-2`, `eu-central-1`) |
| `AWS_BEDROCK_MODEL` | No | `openai.gpt-oss-120b` (or any Mantle model ID like `anthropic.claude-sonnet-4-5`) |
| `TELEGRAM_BOT_TOKEN` | No | Optional Telegram bot token for daily cron delivery |
| `TELEGRAM_CHAT_ID` | No | Optional Telegram chat ID for daily cron delivery |

## Connect to Astral AI iOS

1. Deploy this folder to Vercel (click the button above, or run `vercel deploy --prod` inside `cloud-agent/`).
2. Open **Astral AI → Settings → Durable Cloud Runtime (eve)**.
3. **Endpoint URL:** `https://<your-project>.vercel.app/api/run`
4. **Bearer token:** the exact `ASTRAL_BEARER_TOKEN` you entered in Vercel.
5. Tap **Save**.
