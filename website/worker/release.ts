export const releaseOrigin = 'https://downloads.revbud.app';

const version = /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$/;

/** The disk image named by latest.json, or null when that is missing or malformed. */
export async function latestRelease(fetcher: typeof fetch = fetch): Promise<string | null> {
  try {
    const response = await fetcher(`${releaseOrigin}/latest.json`, {
      headers: { 'Cache-Control': 'no-cache', 'User-Agent': 'revbud-website/1' },
      signal: AbortSignal.timeout(10_000),
    });
    if (!response.ok) return null;
    const release: unknown = await response.json();
    if (!release || typeof release !== 'object' || !('version' in release) || !('file' in release)) return null;
    const { version: number, file } = release;
    if (typeof number !== 'string' || !version.test(number) || file !== `revbud-${number}.dmg`) return null;
    return `${releaseOrigin}/${file}`;
  } catch {
    return null;
  }
}
