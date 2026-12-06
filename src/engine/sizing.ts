// Stop, R and lot size, by fixed code (handover 3.4, D14, D16, D17).
import { TEST_PARAMS } from "./config";
import type { Direction, PairProfile, StopVariant } from "./types";

export interface Costs {
  spread: number; // price units
  slippage: number; // price units
  commissionPerLot: number; // account currency, round turn
}

export function decimalsOf(step: number): number {
  const s = String(step);
  return s.includes(".") ? s.split(".")[1].length : 0;
}

export function roundTo(x: number, decimals: number): number {
  const f = 10 ** decimals;
  return Math.round(x * f) / f;
}

/** D14: max(2 x spread, 0.10 x ATR14). Without an ATR the spread part is used alone. */
export function stopBuffer(spread: number, atr14?: number): number {
  const a = TEST_PARAMS.stopBufferSpreadMultiple * spread;
  const b = atr14 && atr14 > 0 ? TEST_PARAMS.stopBufferAtrMultiple * atr14 : 0;
  return Math.max(a, b);
}

/**
 * Default stop: the farther of the sweep extreme and the zone's far edge, plus the buffer.
 * Test variant: the nearer level.
 */
export function computeStop(args: {
  direction: Direction;
  sweepExtreme: number;
  zoneFarEdge: number;
  variant: StopVariant;
  buffer: number;
}): { stop: number; levelUsed: "sweep_extreme" | "zone_far_edge" } {
  const { direction, sweepExtreme, zoneFarEdge, variant, buffer } = args;
  let level: number;
  if (direction === "buy") {
    level = variant === "farther" ? Math.min(sweepExtreme, zoneFarEdge) : Math.max(sweepExtreme, zoneFarEdge);
  } else {
    level = variant === "farther" ? Math.max(sweepExtreme, zoneFarEdge) : Math.min(sweepExtreme, zoneFarEdge);
  }
  const levelUsed = level === sweepExtreme ? "sweep_extreme" : "zone_far_edge";
  const stop = direction === "buy" ? level - buffer : level + buffer;
  return { stop, levelUsed };
}

/** Costs on one lot: (spread + slippage) moved in price, plus commission. */
export function costPerLot(profile: PairProfile, costs: Costs): number {
  return (costs.spread + costs.slippage) * profile.valuePerPriceUnitPerLot + costs.commissionPerLot;
}

/** Money lost on 1.0 lot if the stop is hit, costs included. */
export function riskPerLot(profile: PairProfile, entry: number, stop: number, costs: Costs): number {
  return Math.abs(entry - stop) * profile.valuePerPriceUnitPerLot + costPerLot(profile, costs);
}

/** Money made on 1.0 lot at the target, costs taken off. */
export function rewardPerLot(profile: PairProfile, entry: number, target: number, costs: Costs): number {
  return Math.abs(target - entry) * profile.valuePerPriceUnitPerLot - costPerLot(profile, costs);
}

/** Reward-to-risk net of spread, commission and slippage (D16). */
export function netR(profile: PairProfile, entry: number, stop: number, target: number, costs: Costs): number {
  return rewardPerLot(profile, entry, target, costs) / riskPerLot(profile, entry, stop, costs);
}

export interface LotResult {
  lots: number;
  riskMoney: number;
  riskPct: number;
  belowMinLot: boolean;
}

/**
 * Fixed-risk sizing: lots = risk money / risk per lot, rounded DOWN to the lot step,
 * so the real risk never exceeds the Rulebook's percentage.
 */
export function lotSize(args: {
  equity: number;
  riskPct: number;
  profile: PairProfile;
  entry: number;
  stop: number;
  costs: Costs;
}): LotResult {
  const { equity, riskPct, profile, entry, stop, costs } = args;
  const budget = (equity * riskPct) / 100;
  const perLot = riskPerLot(profile, entry, stop, costs);
  const steps = Math.floor(budget / perLot / profile.lotStep + 1e-9);
  let lots = roundTo(steps * profile.lotStep, decimalsOf(profile.lotStep));
  if (profile.maxLot !== undefined && lots > profile.maxLot) lots = profile.maxLot;
  const belowMinLot = lots < profile.minLot;
  if (belowMinLot) lots = 0;
  const riskMoney = roundTo(lots * perLot, 2);
  return { lots, riskMoney, riskPct: equity > 0 ? roundTo((riskMoney / equity) * 100, 4) : 0, belowMinLot };
}
