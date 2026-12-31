import type { VercelRequest, VercelResponse } from '@vercel/node';
import { invokeBedrockMantle } from './_bedrock.js';

/**
 * 24/7 Daily Scheduled Task (Vercel Cron — free on Hobby tier).
 * Optionally forwards the generated brief to Telegram if TELEGRAM_BOT_TOKEN &
 * TELEGRAM_CHAT_ID are configured in Vercel Environment Variables.
 */
export default async function handler(req: VercelRequest, res: VercelResponse) {
  // Vercel automatically sends `Authorization: Bearer <CRON_SECRET>` when configured.
  const cronSecret = process.env.CRON_SECRET?.trim();
  if (cronSecret && req.headers.authorization !== `Bearer ${cronSecret}`) {
    return res.status(401).json({ ok: false, error: 'Unauthorized cron invocation.' });
  }

  const prompt =
    process.env.DAILY_BRIEF_PROMPT?.trim() ||
    'Give me a concise Arabic morning tech & AI summary in 5 bullet points.';

  try {
    const result = await invokeBedrockMantle({
      messages: [
        {
          role: 'system',
          content: 'You are Astral AI running a scheduled 24/7 cloud task. Be crisp and helpful.',
        },
        { role: 'user', content: prompt },
      ],
    });

    let telegramDelivered = false;
    const tgToken = process.env.TELEGRAM_BOT_TOKEN?.trim();
    const tgChatId = process.env.TELEGRAM_CHAT_ID?.trim();
    if (tgToken && tgChatId && result.reply) {
      const tgResp = await fetch(`https://api.telegram.org/bot${tgToken}/sendMessage`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          chat_id: tgChatId,
          text: `✨ Astral AI Daily Brief:\n\n${result.reply}`,
        }),
      });
      telegramDelivered = tgResp.ok;
    }

    return res.status(200).json({
      ok: true,
      model: result.model,
      telegramDelivered,
      reply: result.reply,
    });
  } catch (error) {
    const message = error instanceof Error ? error.message : 'Cron execution failed';
    return res.status(502).json({ ok: false, error: message });
  }
}
