// Time handling: UTC inside; sessions on their own clock (decision 12).
import { ROLLOVER, SESSIONS, type SessionWindow } from "./config";
import type { NewsEvent, SessionId } from "./types";

const MIN = 60_000;

export function parseUtc(iso: string): Date {
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) throw new Error(`Not a valid time: ${iso}`);
  return d;
}

function hhmm(s: string): number {
  const [h, m] = s.split(":").map(Number);
  return h * 60 + m;
}

/** Minutes after local midnight, and the local date, in a time zone. */
export function localClock(d: Date, timeZone: string): { minutes: number; date: string } {
  const parts = new Intl.DateTimeFormat("en-GB", {
    timeZone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    hourCycle: "h23",
  }).formatToParts(d);
  const get = (t: string) => parts.find((p) => p.type === t)?.value ?? "00";
  return {
    minutes: Number(get("hour")) * 60 + Number(get("minute")),
    date: `${get("year")}-${get("month")}-${get("day")}`,
  };
}

function inWindow(minutes: number, start: number, end: number): boolean {
  return start <= end ? minutes >= start && minutes < end : minutes >= start || minutes < end;
}

export function sessionAt(d: Date, sessions: SessionWindow[] = SESSIONS): SessionWindow | null {
  for (const s of sessions) {
    const { minutes } = localClock(d, s.timeZone);
    if (inWindow(minutes, hhmm(s.start), hhmm(s.end))) return s;
  }
  return null;
}

/** A key that is the same for every moment of one session on one day (for the two-loss lock). */
export function sessionKey(d: Date, sessions: SessionWindow[] = SESSIONS): string | null {
  const s = sessionAt(d, sessions);
  if (!s) return null;
  return `${localClock(d, s.timeZone).date}:${s.id}`;
}

export function inRollover(d: Date): boolean {
  const { minutes } = localClock(d, ROLLOVER.timeZone);
  return inWindow(minutes, hhmm(ROLLOVER.start), hhmm(ROLLOVER.end));
}

/**
 * News mode (4.4): no new entries from N minutes before a high-impact release
 * until the first M5 candle after the release has closed.
 * Returns the blocking event, or null.
 */
export function activeNewsBlock(
  d: Date,
  events: NewsEvent[],
  minutesBefore: number,
): { event: NewsEvent; until: Date } | null {
  const t = d.getTime();
  for (const e of events) {
    if (e.impact !== "high") continue;
    const release = parseUtc(e.timeUtc).getTime();
    const from = release - minutesBefore * MIN;
    // First M5 candle that opens at or after the release, then its close.
    const firstOpen = Math.ceil(release / (5 * MIN)) * 5 * MIN;
    const until = firstOpen + 5 * MIN;
    if (t >= from && t < until) return { event: e, until: new Date(until) };
  }
  return null;
}

/** UTC day key (the engine's trading day; [PROPOSED] internal time is UTC). */
export function utcDay(d: Date): string {
  return d.toISOString().slice(0, 10);
}

/** ISO week key in UTC, e.g. 2026-W49. */
export function utcIsoWeek(d: Date): string {
  const t = new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()));
  const day = t.getUTCDay() || 7;
  t.setUTCDate(t.getUTCDate() + 4 - day);
  const yearStart = Date.UTC(t.getUTCFullYear(), 0, 1);
  const week = Math.ceil(((t.getTime() - yearStart) / 86_400_000 + 1) / 7);
  return `${t.getUTCFullYear()}-W${String(week).padStart(2, "0")}`;
}

export function sessionLabel(id: SessionId | null): string {
  return SESSIONS.find((s) => s.id === id)?.label ?? "Outside the sessions";
}
