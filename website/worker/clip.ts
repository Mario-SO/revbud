type Fetcher = { fetch(request: Request): Promise<Response> };

/**
 * A recording, with byte ranges. Static assets answer a Range request with the
 * whole file, and Safari won't play a video from a server that does. The clips
 * are small, so the range is cut here.
 */
export async function clip(request: Request, assets: Fetcher): Promise<Response> {
  const forwarded = new Headers(request.headers);
  forwarded.delete('Range');
  forwarded.delete('If-Range');
  const asset = await assets.fetch(new Request(request.url, { method: 'GET', headers: forwarded }));
  // A 304 or a 404 goes back as it is.
  if (asset.status !== 200) return asset;

  const isHead = request.method === 'HEAD';
  const headers = new Headers(asset.headers);
  headers.set('Accept-Ranges', 'bytes');
  const range = /^bytes=(\d*)-(\d*)$/.exec(request.headers.get('Range')?.trim() ?? '');
  // If-Range names the copy a range was started on. Any other copy is sent whole.
  const startedOn = request.headers.get('If-Range') ?? asset.headers.get('ETag');
  if (!range || (!range[1] && !range[2]) || startedOn !== asset.headers.get('ETag')) {
    return new Response(isHead ? null : asset.body, { status: 200, headers });
  }

  const bytes = await asset.arrayBuffer();
  const size = bytes.byteLength;
  // "-500" is the last 500 bytes; "500-" runs to the end.
  const start = range[1] ? Number(range[1]) : Math.max(0, size - Number(range[2]));
  const end = range[1] && range[2] ? Math.min(Number(range[2]), size - 1) : size - 1;
  if (start >= size || start > end) {
    headers.set('Content-Range', `bytes */${size}`);
    headers.delete('Content-Length');
    return new Response(null, { status: 416, headers });
  }
  headers.set('Content-Range', `bytes ${start}-${end}/${size}`);
  headers.set('Content-Length', String(end - start + 1));
  return new Response(isHead ? null : bytes.slice(start, end + 1), { status: 206, headers });
}
