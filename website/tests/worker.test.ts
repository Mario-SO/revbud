import { Database } from 'bun:sqlite';
import { afterEach, describe, expect, mock, test } from 'bun:test';
import worker, { type Env } from '../worker/index';
import { latestRelease } from '../worker/release';

const realFetch = globalThis.fetch;
afterEach(() => { globalThis.fetch = realFetch; });

const answering = (body: unknown, status = 200) => (async () => Response.json(body, { status })) as unknown as typeof fetch;
const release = { version: '0.1.0', file: 'revbud-0.1.0.dmg' };

function setUp() {
  const run = mock(async () => {});
  const env: Env = {
    ASSETS: {
      async fetch(request) {
        const { pathname } = new URL(request.url);
        if (pathname === '/download') return new Response(null, { status: 307, headers: { Location: '/download/' } });
        return new Response(pathname.startsWith('/clips/') ? '0123456789' : pathname, { headers: { ETag: '"a"' } });
      },
    },
    DOWNLOADS: { prepare: () => ({ run, first: async () => null }) },
  };
  const tasks: Promise<unknown>[] = [];
  const visit = (url: string, init?: RequestInit) => worker.fetch(new Request(url, init), env, { waitUntil: (task) => tasks.push(task) });
  return { visit, run, env, tasks };
}

describe('the download', () => {
  test('goes to the newest disk image and is counted', async () => {
    globalThis.fetch = answering(release);
    const { visit, run } = setUp();
    const response = await visit('https://revbud.app/download/latest');
    expect(response.status).toBe(302);
    expect(response.headers.get('Location')).toBe('https://downloads.revbud.app/revbud-0.1.0.dmg');
    expect(response.headers.get('Cache-Control')).toBe('no-store');
    expect(run).toHaveBeenCalledTimes(1);
    await visit('https://revbud.app/download/latest', { method: 'HEAD' });
    expect(run).toHaveBeenCalledTimes(1);
  });

  test('says so when there is no release', async () => {
    globalThis.fetch = answering({}, 404);
    const { visit, run } = setUp();
    const response = await visit('https://revbud.app/download/latest');
    expect(response.status).toBe(503);
    expect(await response.text()).toBe('/download/unavailable/');
    expect(run).not.toHaveBeenCalled();
  });

  test('never follows a file with another name', async () => {
    expect(await latestRelease(answering({ version: '0.1.0', file: '../else.dmg' }))).toBeNull();
    expect(await latestRelease(answering({ version: '1', file: 'revbud-1.dmg' }))).toBeNull();
    expect(await latestRelease(answering(release))).not.toBeNull();
  });

  test('takes no other method', async () => {
    expect((await setUp().visit('https://revbud.app/download/latest', { method: 'POST' })).status).toBe(405);
  });
});

describe('the count', () => {
  test('adds up every day, with the download just made', async () => {
    globalThis.fetch = answering(release);
    const { visit, env, tasks } = setUp();
    const database = new Database(':memory:');
    database.run(await Bun.file(new URL('../migrations/0001_downloads.sql', import.meta.url)).text());
    database.run("INSERT INTO daily_downloads VALUES ('2026-01-01', 10)");
    env.DOWNLOADS = {
      prepare: (sql) => ({
        run: async () => database.run(sql),
        first: async (column) => (database.query(sql).get() as Record<string, number | null>)[column],
      }),
    };
    await visit('https://revbud.app/download/latest');
    await Promise.all(tasks);
    const response = await visit('https://revbud.app/download/count');
    expect(await response.json()).toEqual({ total: 11 });
    expect(response.headers.get('Cache-Control')).toBe('public, max-age=300');
  });

  test('is left out when nothing was counted or the database is away', async () => {
    const { visit, env } = setUp();
    expect((await visit('https://revbud.app/download/count')).status).toBe(503);
    env.DOWNLOADS = undefined;
    expect((await visit('https://revbud.app/download/count')).status).toBe(503);
  });
});

describe('addresses', () => {
  test.each(['https://www.revbud.app/privacy/?a=1', 'http://revbud.app/privacy/?a=1'])('%s moves to one place', async (url) => {
    const response = await setUp().visit(url);
    expect(response.status).toBe(308);
    expect(response.headers.get('Location')).toBe('https://revbud.app/privacy/?a=1');
  });

  test('a missing slash is a permanent move', async () => {
    expect((await setUp().visit('https://revbud.app/download')).status).toBe(308);
  });
});

describe('clips', () => {
  const part = async (range: string) => {
    const response = await setUp().visit('https://revbud.app/clips/a.mp4', { headers: { Range: range } });
    return [response.status, response.headers.get('Content-Range'), await response.text()];
  };
  test('are cut to the range asked for', async () => {
    expect(await part('bytes=2-4')).toEqual([206, 'bytes 2-4/10', '234']);
    expect(await part('bytes=-3')).toEqual([206, 'bytes 7-9/10', '789']);
    expect(await part('bytes=8-')).toEqual([206, 'bytes 8-9/10', '89']);
    expect((await part('bytes=20-'))[0]).toBe(416);
  });
});
