import type { VercelRequest, VercelResponse } from '@vercel/node';
import { listBedrockModels, verifyBearerAuth } from './_bedrock.js';

export default async function handler(req: VercelRequest, res: VercelResponse) {
  if (req.method !== 'GET') {
    res.setHeader('Allow', 'GET');
    return res.status(405).json({ ok: false, error: 'Method Not Allowed. Use GET.' });
  }

  if (!verifyBearerAuth(req, res)) {
    return;
  }

  try {
    const models = await listBedrockModels();
    return res.status(200).json({ ok: true, models });
  } catch (error) {
    const message = error instanceof Error ? error.message : 'Failed to list Bedrock models';
    return res.status(502).json({ ok: false, error: message });
  }
}
