/**
 * Sliding-window rate limiter interface. Defaults to bounded in-memory storage;
 * can be swapped for a Redis-backed implementation when scaling across nodes.
 */
export interface RateLimiter {
  allow(key: string, max: number, windowMs: number, now?: number): boolean;
  size?(): number;
}

export function createRateLimiter(pruneThreshold = 1000): RateLimiter {
  const hits = new Map<string, { times: number[]; windowMs: number }>();

  function prune(now: number): void {
    for (const [k, entry] of hits) {
      const fresh = entry.times.filter((t) => now - t < entry.windowMs);
      if (fresh.length === 0) hits.delete(k);
      else entry.times = fresh;
    }
  }

  return {
    /** Returns true if the action is allowed (and records it). */
    allow(key: string, max: number, windowMs: number, now = Date.now()): boolean {
      const existing = hits.get(key);
      const recent = existing ? existing.times.filter((t) => now - t < windowMs) : [];
      if (recent.length >= max) {
        hits.set(key, { times: recent, windowMs });
        return false;
      }
      recent.push(now);
      hits.set(key, { times: recent, windowMs });
      if (hits.size > pruneThreshold) prune(now);
      return true;
    },
    size: () => hits.size,
  };
}

export const limiter: RateLimiter = createRateLimiter();

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export const isUuid = (v: unknown): v is string => typeof v === 'string' && UUID_RE.test(v);
