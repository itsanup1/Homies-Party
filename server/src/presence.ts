/**
 * Who is connected right now.
 *
 * Uses a pluggable PresenceStore interface: defaults to InMemoryPresenceStore
 * for single-node simplicity, and can be swapped for a Redis-backed store via
 * setPresenceStore() when scaling horizontally without touching callers.
 */
export interface PresenceStore {
  markConnected(userId: string, socketId: string): void;
  markDisconnected(userId: string, socketId: string, now?: number): void;
  socketIdsOf(userId: string): string[];
  isOnline(userId: string): boolean;
  disconnectedLongerThan(ms: number, now?: number): string[];
  forget(userId: string): void;
  reset(): void;
}

export class InMemoryPresenceStore implements PresenceStore {
  private sockets = new Map<string, Set<string>>();
  private disconnectedAt = new Map<string, number>();

  markConnected(userId: string, socketId: string): void {
    let set = this.sockets.get(userId);
    if (!set) this.sockets.set(userId, (set = new Set()));
    set.add(socketId);
    this.disconnectedAt.delete(userId);
  }

  markDisconnected(userId: string, socketId: string, now = Date.now()): void {
    const set = this.sockets.get(userId);
    if (!set) return;
    set.delete(socketId);
    if (set.size === 0) {
      this.sockets.delete(userId);
      this.disconnectedAt.set(userId, now);
    }
  }

  socketIdsOf(userId: string): string[] {
    return [...(this.sockets.get(userId) ?? [])];
  }

  isOnline(userId: string): boolean {
    return this.sockets.has(userId);
  }

  disconnectedLongerThan(ms: number, now = Date.now()): string[] {
    return [...this.disconnectedAt].filter(([, t]) => now - t > ms).map(([id]) => id);
  }

  forget(userId: string): void {
    this.disconnectedAt.delete(userId);
  }

  reset(): void {
    this.sockets.clear();
    this.disconnectedAt.clear();
  }
}

let store: PresenceStore = new InMemoryPresenceStore();

export function setPresenceStore(next: PresenceStore): void {
  store = next;
}

export function getPresenceStore(): PresenceStore {
  return store;
}

export const markConnected = (userId: string, socketId: string): void => store.markConnected(userId, socketId);
export const markDisconnected = (userId: string, socketId: string, now = Date.now()): void =>
  store.markDisconnected(userId, socketId, now);
export const socketIdsOf = (userId: string): string[] => store.socketIdsOf(userId);
export const isOnline = (userId: string): boolean => store.isOnline(userId);
export const disconnectedLongerThan = (ms: number, now = Date.now()): string[] =>
  store.disconnectedLongerThan(ms, now);
export const forget = (userId: string): void => store.forget(userId);
export const resetPresence = (): void => store.reset();
