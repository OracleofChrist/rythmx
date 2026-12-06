import type { AccountState, PairProfile, SignalCard } from "../src/engine";

/** Thu 3 Dec 2026, 08:00 UTC: inside the London open session in the draft session table. */
export const LONDON = "2026-12-03T08:00:00Z";

/** A complete intraday gold buy that should pass every check. */
export function goodCard(over: Partial<SignalCard> = {}): SignalCard {
  return {
    pair: "XAUUSD",
    style: "intraday",
    direction: "buy",
    strategyId: "brad_goh_core",
    timeUtc: LONDON,
    timeframesChecked: ["H4", "M15", "M5"],
    bias: "bullish",
    zone: { type: "order_block", low: 2000, high: 2004, priceInside: true, firstTap: true, isExtreme: true, expired: false, invalidated: false },
    sweep: { happened: true, extreme: 2001.5, sharpReaction: true },
    confirmation: "market_shift",
    entryZone: { low: 2002.0, high: 2003.0 },
    target: 2010,
    currentPrice: 2005,
    spread: 0.3,
    slippage: 0.1,
    commissionPerLot: 7,
    atr14: 2.0,
    stopVariant: "farther",
    ...over,
  };
}

export function account(over: Partial<AccountState> = {}): AccountState {
  return { equity: 10_000, riskMode: "default", history: [], openPositions: [], ...over };
}

/**
 * TEST FIXTURE ONLY: made-up specs for a second pair, to check the sizing maths by hand.
 * The owner has not named the second pair yet (handover section 13). Not used by the app.
 */
export const TEST_FX: PairProfile = {
  symbol: "TESTFX",
  contractSize: 100_000,
  minLot: 0.01,
  lotStep: 0.01,
  decimals: 5,
  valuePerPriceUnitPerLot: 100_000,
  note: "Made-up test fixture",
};
