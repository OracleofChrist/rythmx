// Local, on-device storage for slice 1 (no server yet).
import type { EngineResult, SignalCard } from "../engine";

const KEY_STATE = "rythmx.slice1.state";
const KEY_WRONG_BLOCKS = "rythmx.wrongBlockReports";

export function load<T>(fallback: T): T {
  try {
    const raw = localStorage.getItem(KEY_STATE);
    return raw ? { ...fallback, ...JSON.parse(raw) } : fallback;
  } catch {
    return fallback;
  }
}

export function save(state: unknown): void {
  try {
    localStorage.setItem(KEY_STATE, JSON.stringify(state));
  } catch {
    /* storage full or blocked: the app still works for this visit */
  }
}

/** "Report wrong block" only writes a note. It never changes the verdict or unlocks anything. */
export function reportWrongBlock(card: SignalCard, result: EngineResult, note: string): number {
  const list = JSON.parse(localStorage.getItem(KEY_WRONG_BLOCKS) ?? "[]") as unknown[];
  list.push({ reportedAtUtc: new Date().toISOString(), note, card, verdict: result.verdict, checks: result.checks });
  localStorage.setItem(KEY_WRONG_BLOCKS, JSON.stringify(list));
  return list.length;
}
