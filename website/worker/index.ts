import { clip } from './clip';
import { latestRelease } from './release';

export interface Env {
  ASSETS: { fetch(request: Request): Promise<Response> };
  DOWNLOADS?: { prepare(sql: string): { run(): Promise<unknown>; first(column: string): Promise<number | null> } };
}

type Context = { waitUntil(task: Promise<unknown>): void };

const noStore = { 'Cache-Control': 'no-store' };

export default {
  async fetch(request: Request, env: Env, context?: Context): Promise<Response> {
    const url = new URL(request.url);
    // One address per page: https, no www.
    if (url.hostname === 'www.revbud.app' || url.protocol === 'http:') {
      url.hostname = 'revbud.app';
      url.protocol = 'https:';
      return Response.redirect(url.toString(), 308);
    }

    const isReading = request.method === 'GET' || request.method === 'HEAD';
    if (url.pathname.replace(/\/$/, '') === '/download/latest') {
      return isReading
        ? download(request, env, context)
        : new Response(null, { status: 405, headers: { Allow: 'GET, HEAD', ...noStore } });
    }
    if (url.pathname.replace(/\/$/, '') === '/download/count' && isReading) return total(request, env);
    if (url.pathname.startsWith('/clips/') && isReading) return clip(request, env.ASSETS);
    return permanent(await env.ASSETS.fetch(request));
  },
};

/** Sends people to the newest disk image, so a release needs no website deploy. */
async function download(request: Request, env: Env, context?: Context): Promise<Response> {
  const image = await latestRelease();
  if (!image) return unavailable(request, env);
  if (request.method === 'GET') context?.waitUntil(count(env));
  return new Response(null, { status: 302, headers: { Location: image, ...noStore } });
}

/** One row for each day, and nothing about who asked. */
async function count(env: Env): Promise<void> {
  try {
    await env.DOWNLOADS?.prepare(`INSERT INTO daily_downloads (day, requests)
      VALUES (date('now'), 1)
      ON CONFLICT(day) DO UPDATE SET requests = requests + 1`).run();
  } catch (error) {
    console.error('Download was not counted', error);
  }
}

/** Every download so far, for the counter on the pages. */
async function total(request: Request, env: Env): Promise<Response> {
  try {
    const total = await env.DOWNLOADS?.prepare('SELECT SUM(requests) AS total FROM daily_downloads').first('total');
    if (total != null) {
      const response = Response.json({ total }, { headers: { 'Cache-Control': 'public, max-age=300' } });
      return request.method === 'HEAD' ? new Response(null, response) : response;
    }
  } catch (error) {
    console.error('Downloads could not be added up', error);
  }
  return new Response(null, { status: 503, headers: noStore });
}

async function unavailable(request: Request, env: Env): Promise<Response> {
  const page = await env.ASSETS.fetch(new Request(new URL('/download/unavailable/', request.url)));
  return new Response(request.method === 'HEAD' ? null : page.body, {
    status: 503, headers: { 'Content-Type': 'text/html; charset=utf-8', ...noStore },
  });
}

/** Static assets add a trailing slash with a 307, which search engines read as temporary. */
function permanent(response: Response): Response {
  if (response.status !== 307) return response;
  return new Response(response.body, { status: 308, headers: response.headers });
}
