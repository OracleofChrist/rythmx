// Loads and checks rulebook.json (handover Appendix B). The handover wins if they ever differ.
import raw from "../../rulebook.json";
import type { RiskMode, Style, Timeframe } from "./types";

export interface ModeRules {
  risk_per_trade_pct: number;
  risk_hard_cap_pct: number;
  daily_loss_stop_pct: number;
  weekly_loss_stop_pct?: number;
  overall_loss_stop_pct?: number;
  max_trades_per_day: number;
  no_adding_to_losers?: boolean;
}

export interface StyleRules {
  bias: Timeframe;
  zone: Timeframe;
  entry: Timeframe;
  required_screenshots: Timeframe[];
}

export interface Rulebook {
  version: string;
  modes: Record<RiskMode, ModeRules>;
  behavior: {
    consecutive_losses_lock: { count: number; action: string };
    block_override_allowed: boolean;
    report_wrong_block_unlocks: boolean;
    rulebook_edit: { frequency: string; apply_delay_hours: number };
  };
  sessions: string[];
  news_mode: {
    impact: string;
    no_new_entries_minutes_before: number;
    wait_for_first_m5_close_after_release: boolean;
  };
  styles: Record<Style, StyleRules>;
  zone_types: string[];
  confirmation: { alternatives: string[] };
  reward_to_risk_min: number;
  strategies: { id: string; status: string }[];
  [key: string]: unknown;
}

function fail(msg: string): never {
  throw new Error(`rulebook.json is not valid: ${msg}`);
}

function num(v: unknown, path: string): number {
  if (typeof v !== "number" || !Number.isFinite(v)) fail(`${path} must be a number`);
  return v;
}

/** Check the shape and the safety rules. Throws if anything is missing or unsafe. */
export function parseRulebook(input: unknown): Rulebook {
  if (!input || typeof input !== "object") fail("not an object");
  const rb = input as Rulebook;
  for (const mode of ["default", "competition"] as const) {
    const m = rb.modes?.[mode];
    if (!m) fail(`modes.${mode} is missing`);
    const risk = num(m.risk_per_trade_pct, `modes.${mode}.risk_per_trade_pct`);
    const cap = num(m.risk_hard_cap_pct, `modes.${mode}.risk_hard_cap_pct`);
    num(m.daily_loss_stop_pct, `modes.${mode}.daily_loss_stop_pct`);
    num(m.max_trades_per_day, `modes.${mode}.max_trades_per_day`);
    if (risk <= 0 || risk > cap) fail(`modes.${mode}: risk per trade must be above 0 and at most the hard cap`);
  }
  num(rb.modes.default.weekly_loss_stop_pct, "modes.default.weekly_loss_stop_pct");
  num(rb.modes.competition.overall_loss_stop_pct, "modes.competition.overall_loss_stop_pct");
  if (rb.behavior?.block_override_allowed !== false) fail("behavior.block_override_allowed must be false");
  if (rb.behavior?.report_wrong_block_unlocks !== false) fail("behavior.report_wrong_block_unlocks must be false");
  num(rb.behavior.consecutive_losses_lock?.count, "behavior.consecutive_losses_lock.count");
  num(rb.behavior.rulebook_edit?.apply_delay_hours, "behavior.rulebook_edit.apply_delay_hours");
  num(rb.news_mode?.no_new_entries_minutes_before, "news_mode.no_new_entries_minutes_before");
  const rr = num(rb.reward_to_risk_min, "reward_to_risk_min");
  if (rr < 1.5) fail("reward_to_risk_min can never be below 1.5");
  for (const s of ["scalper", "intraday"] as const) {
    const st = rb.styles?.[s];
    if (!st || !Array.isArray(st.required_screenshots) || st.required_screenshots.length === 0) {
      fail(`styles.${s} is missing its timeframes`);
    }
  }
  if (!Array.isArray(rb.strategies)) fail("strategies is missing");
  return rb;
}

export const RULEBOOK: Rulebook = parseRulebook(raw);

export function isStrategyActive(rb: Rulebook, id: string): boolean {
  return rb.strategies.some((s) => s.id === id && s.status === "active");
}
