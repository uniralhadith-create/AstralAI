import type { VercelRequest, VercelResponse } from '@vercel/node';
import { resolveBedrockBaseURL, resolveBedrockModel } from './_bedrock.js';

export default function handler(_req: VercelRequest, res: VercelResponse) {
  return res.status(200).json({
    ok: true,
    service: 'astral-cloud-agent',
    provider: 'aws-bedrock-mantle',
    region: process.env.AWS_BEDROCK_REGION || 'us-east-1',
    baseURL: resolveBedrockBaseURL(),
    defaultModel: resolveBedrockModel(),
    bedrockKeyConfigured: Boolean(process.env.AWS_BEDROCK_API_KEY?.trim()),
    bearerTokenConfigured: Boolean(process.env.ASTRAL_BEARER_TOKEN?.trim()),
  });
}
