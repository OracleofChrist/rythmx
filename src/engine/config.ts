// Engine settings that rulebook.json does not hold.
// Every value carries its handover status. Change one only by creating a named variant.
import type { PairProfile, SessionId, Timeframe } from "./types";

export interface SessionWindow {
  id: SessionId;
  label: string;
  /** IANA time zone the start/end are written in. "UTC" until the owner confirms market-local times. */
  timeZone: string;
  start: string; // "HH:MM", inclusive
  end: string; // "HH:MM", exclusive
}

/**
 * [OPEN] The handover names the four sessions and says they run on market-local clocks
 * (decision 12, PROPOSED) but gives no times. These are the draft EA's fixed UTC times
 * (mt5/experts/RYTHMX_BradGoh_Core.mq5), kept until the owner confirms the real hours.
 * The engine already supports a market-local time zone per session (e.g. "Europe/London").
 */
export const SESSIONS: SessionWindow[] = [
  { id: "asia", label: "Asia", timeZone: "UTC", start: "00:00", end: "06:00" },
  { id: "london_open", label: "London open", timeZone: "UTC", start: "07:00", end: "10:00" },
  { id: "new_york_open", label: "New York open", timeZone: "UTC", start: "12:30", end: "15:30" },
  { id: "new_york_afternoon", label: "New York afternoon", timeZone: "UTC", start: "15:30", end: "19:00" },
];

/** [OPEN] Daily rollover block, from the draft EA (20:45 to 22:15 UTC). */
export const ROLLOVER: { timeZone: string; start: string; end: string } = {
  timeZone: "UTC",
  start: "20:45",
  end: "22:15",
};

export const TEST_PARAMS = {
  /** [TEST PARAM] Cancel an unfilled order after this many entry-timeframe bars (5.5). */
  fillBars: 12,
  /** [TEST PARAM] D14 stop buffer = max(spreadMultiple x spread, atrMultiple x ATR14). */
  stopBufferSpreadMultiple: 2,
  stopBufferAtrMultiple: 0.1,
} as const;

export const TIMEFRAME_MINUTES: Record<Timeframe, number> = {
  D1: 1440,
  H4: 240,
  H1: 60,
  M15: 15,
  M5: 5,
  M1: 1,
};

/**
 * Pair profiles, typed by hand until the MT5 feed reads them from the broker.
 * [OPEN] First pairs besides gold are for the owner to name. Do not guess contract specs.
 * Gold: 100 oz per lot and a 0.01 lot step come from the handover (section 11).
 * The minimum lot (0.01) and the USD account are assumptions to confirm with the broker.
 */
export const PAIR_PROFILES: PairProfile[] = [
  {
    symbol: "XAUUSD",
    contractSize: 100,
    minLot: 0.01,
    lotStep: 0.01,
    decimals: 2,
    valuePerPriceUnitPerLot: 100,
    note: "Gold. 100 oz per lot, 0.01 step (handover). Minimum lot and USD account: confirm with the broker.",
  },
];

export function findPairProfile(symbol: string, profiles: PairProfile[] = PAIR_PROFILES): PairProfile | undefined {
  const s = symbol.trim().toUpperCase();
  // Brokers add suffixes such as XAUUSD.x
  return profiles.find((p) => s === p.symbol || s.startsWith(p.symbol + "."));
}
