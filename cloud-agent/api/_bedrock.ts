import crypto from 'node:crypto';
import type { VercelRequest, VercelResponse } from '@vercel/node';

export interface BedrockMessage {
  role: 'system' | 'user' | 'assistant';
  content: string;
}

export interface BedrockCompletionResult {
  reply: string;
  model: string;
  usage?: Record<string, unknown>;
}

/**
 * Resolves the Amazon Bedrock Mantle OpenAI-compatible base URL.
 * Defaults to `https://bedrock-mantle.<region>.api.aws/v1`.
 */
export function resolveBedrockBaseURL(): string {
  const custom = process.env.AWS_BEDROCK_BASE_URL?.trim();
  if (custom) return custom.replace(/\/+$/, '');
  const region = (process.env.AWS_BEDROCK_REGION || 'us-east-1').trim();
  return `https://bedrock-mantle.${region}.api.aws/v1`;
}

export function resolveBedrockModel(override?: string): string {
  const picked = override?.trim() || process.env.AWS_BEDROCK_MODEL?.trim();
  return picked && picked.length > 0 ? picked : 'openai.gpt-oss-120b';
}

/**
 * Constant-time Bearer token check against `ASTRAL_BEARER_TOKEN`.
 */
export function verifyBearerAuth(req: VercelRequest, res: VercelResponse): boolean {
  const expected = process.env.ASTRAL_BEARER_TOKEN?.trim();
  if (!expected) {
    res.status(500).json({
      ok: false,
      error: 'Server misconfigured: ASTRAL_BEARER_TOKEN is not set in Vercel Environment Variables.',
    });
    return false;
  }

  const header = req.headers.authorization || '';
  const token = header.startsWith('Bearer ') ? header.slice(7).trim() : '';
  const encoder = new TextEncoder();
  const a = encoder.encode(token);
  const b = encoder.encode(expected);
  if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
    res.status(401).json({ ok: false, error: 'Unauthorized: invalid Bearer token.' });
    return false;
  }
  return true;
}

/**
 * Calls Amazon Bedrock Mantle's OpenAI-compatible `/chat/completions` API
 * using the long-term Bedrock API key (`AWS_BEDROCK_API_KEY`, starting with `ABSK...`).
 */
export async function invokeBedrockMantle(params: {
  messages: BedrockMessage[];
  model?: string;
  temperature?: number;
  maxTokens?: number;
}): Promise<BedrockCompletionResult> {
  const apiKey = process.env.AWS_BEDROCK_API_KEY?.trim();
  if (!apiKey) {
    throw new Error('AWS_BEDROCK_API_KEY is not configured in Vercel Environment Variables.');
  }

  const baseURL = resolveBedrockBaseURL();
  const model = resolveBedrockModel(params.model);

  const payload = {
    model,
    messages: params.messages,
    temperature: params.temperature ?? 0.4,
    max_tokens: params.maxTokens ?? 2048,
    stream: false,
  };

  // Try primary `/v1/chat/completions`, and if Mantle returns 404 for a model
  // served under `/openai/v1`, automatically retry there once.
  const endpoints = [`${baseURL}/chat/completions`];
  if (baseURL.endsWith('/v1') && !baseURL.endsWith('/openai/v1')) {
    endpoints.push(`${baseURL.slice(0, -3)}/openai/v1/chat/completions`);
  }

  let lastError = 'Unknown Bedrock Mantle error';
  for (const url of endpoints) {
    const response = await fetch(url, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${apiKey}`,
      },
      body: JSON.stringify(payload),
    });

    if (response.ok) {
      const json = (await response.json()) as {
        model?: string;
        choices?: Array<{ message?: { content?: string } }>;
        usage?: Record<string, unknown>;
      };
      const reply = json.choices?.[0]?.message?.content?.trim() ?? '';
      return {
        reply,
        model: json.model || model,
        usage: json.usage,
      };
    }

    const errText = await response.text().catch(() => '');
    lastError = `Bedrock Mantle HTTP ${response.status}: ${errText.slice(0, 400)}`;
    if (response.status !== 404) {
      break;
    }
  }

  throw new Error(lastError);
}

/**
 * Lists models available on the configured Bedrock Mantle region.
 */
export async function listBedrockModels(): Promise<unknown> {
  const apiKey = process.env.AWS_BEDROCK_API_KEY?.trim();
  if (!apiKey) {
    throw new Error('AWS_BEDROCK_API_KEY is not configured in Vercel Environment Variables.');
  }
  const baseURL = resolveBedrockBaseURL();
  const response = await fetch(`${baseURL}/models`, {
    method: 'GET',
    headers: {
      Authorization: `Bearer ${apiKey}`,
    },
  });
  if (!response.ok) {
    const errText = await response.text().catch(() => '');
    throw new Error(`Bedrock Mantle HTTP ${response.status}: ${errText.slice(0, 300)}`);
  }
  return response.json();
}
