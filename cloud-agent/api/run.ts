import type { VercelRequest, VercelResponse } from '@vercel/node';
import { invokeBedrockMantle, verifyBearerAuth } from './_bedrock.js';

interface RunRequestBody {
  sessionId?: string;
  prompt?: string;
  source?: string;
  model?: string;
  system?: string;
}

const DEFAULT_SYSTEM_PROMPT =
  'You are Astral AI Durable Cloud Runtime running 24/7 on Vercel with Amazon Bedrock Mantle. ' +
  'Be concise, accurate, and reply in the same language as the user (Arabic or English).';

export default async function handler(req: VercelRequest, res: VercelResponse) {
  if (req.method !== 'POST') {
    res.setHeader('Allow', 'POST');
    return res.status(405).json({ ok: false, error: 'Method Not Allowed. Use POST.' });
  }

  if (!verifyBearerAuth(req, res)) {
    return;
  }

  const body = (typeof req.body === 'string' ? JSON.parse(req.body || '{}') : req.body || {}) as RunRequestBody;
  const prompt = body.prompt?.trim();
  if (!prompt) {
    return res.status(400).json({ ok: false, error: 'Missing required field: prompt' });
  }

  const startedAt = Date.now();
  try {
    const result = await invokeBedrockMantle({
      model: body.model,
      messages: [
        { role: 'system', content: body.system?.trim() || DEFAULT_SYSTEM_PROMPT },
        { role: 'user', content: prompt },
      ],
    });

    return res.status(200).json({
      ok: true,
      sessionId: body.sessionId || null,
      source: body.source || 'astral-ios',
      model: result.model,
      reply: result.reply,
      usage: result.usage ?? null,
      durationMs: Date.now() - startedAt,
    });
  } catch (error) {
    const message = error instanceof Error ? error.message : 'Unexpected Bedrock error';
    return res.status(502).json({
      ok: false,
      error: message,
      durationMs: Date.now() - startedAt,
    });
  }
}
