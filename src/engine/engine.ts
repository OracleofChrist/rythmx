// The verdict engine (handover 3.3). Order of checks:
//   inputs -> Rulebook locks -> shared gates (bias, timing, R) -> strategy slot (zone, trigger) -> verdict.
// GO only if every check passes. Any BLOCK makes the verdict BLOCK; otherwise any WAIT makes it WAIT.
// A BLOCK can never be overridden: nothing in this module, or anything calling it, unlocks one.
import { findPairProfile, TEST_PARAMS, TIMEFRAME_MINUTES } from "./config";
import { isStrategyActive, RULEBOOK, type Rulebook } from "./rulebook";
import { computeStop, lotSize, netR, roundTo, stopBuffer, type Costs } from "./sizing";
import { activeNewsBlock, inRollover, parseUtc, sessionAt, sessionKey, utcDay, utcIsoWeek } from "./time";
import type {
  AccountState,
  Check,
  CheckStatus,
  EngineResult,
  MarketContext,
  OrderPlan,
  PairProfile,
  SignalCard,
  Verdict,
} from "./types";

export interface EngineInput {
  card: SignalCard;
  account: AccountState;
  market?: MarketContext;
  rulebook?: Rulebook;
  pairProfiles?: PairProfile[];
}

const pass = (reason: string): Pick<Check, "status" | "reason"> => ({ status: "PASS", reason });
const wait = (reason: string): Pick<Check, "status" | "reason"> => ({ status: "WAIT", reason });
const block = (reason: string): Pick<Check, "status" | "reason"> => ({ status: "BLOCK", reason });

function pct(x: number): string {
  return `${roundTo(x, 2)}%`;
}

export function combine(statuses: CheckStatus[]): Verdict {
  if (statuses.includes("BLOCK")) return "BLOCK";
  if (statuses.includes("WAIT")) return "WAIT";
  return "GO";
}

export function evaluate(input: EngineInput): EngineResult {
  const rb = input.rulebook ?? RULEBOOK;
  const { card, account } = input;
  const market = input.market ?? { newsEvents: [] };
  const now = parseUtc(card.timeUtc);
  const mode = rb.modes[account.riskMode];
  const style = rb.styles[card.style];
  const checks: Check[] = [];
  const add = (c: Check) => checks.push(c);

  // ---------- Inputs ----------
  add({
    id: "strategy",
    group: "inputs",
    label: "Strategy",
    ...(isStrategyActive(rb, card.strategyId)
      ? pass(`${card.strategyId} is the active strategy`)
      : block(`"${card.strategyId}" is not an active strategy. Only Brad Goh core is active in Stage 2`)),
  });

  const missing = style.required_screenshots.filter((tf) => !card.timeframesChecked.includes(tf));
  add({
    id: "timeframes",
    group: "inputs",
    label: `Timeframes (${style.required_screenshots.join(", ")})`,
    ...(missing.length === 0
      ? pass(`All ${card.style} timeframes checked`)
      : wait(`Missing ${missing.join(", ")}. Every timeframe of the ${card.style} stack is needed`)),
  });

  const profile = findPairProfile(card.pair, input.pairProfiles);
  add({
    id: "pair_profile",
    group: "inputs",
    label: "Pair profile",
    ...(profile ? pass(`${profile.symbol} profile found`) : wait(`No pair profile for ${card.pair}. Add its contract specs first`)),
  });

  const hasEquity = typeof account.equity === "number" && account.equity > 0;
  add({
    id: "equity",
    group: "inputs",
    label: "Account equity",
    ...(hasEquity ? pass(`Equity ${account.equity}`) : wait("Type your current equity")),
  });

  const costs: Costs | null =
    typeof card.spread === "number" && typeof card.slippage === "number" && typeof card.commissionPerLot === "number"
      ? { spread: card.spread, slippage: card.slippage, commissionPerLot: card.commissionPerLot }
      : null;
  add({
    id: "costs",
    group: "inputs",
    label: "Spread, slippage and commission",
    ...(costs ? pass("Costs entered; R is net of them") : wait("Enter spread, slippage and commission. R is always net of costs")),
  });

  // ---------- Rulebook locks ----------
  const equity = hasEquity ? (account.equity as number) : 0;
  const today = utcDay(now);
  const week = utcIsoWeek(now);
  const past = account.history.filter((t) => parseUtc(t.closedAtUtc).getTime() <= now.getTime());
  const todays = past.filter((t) => utcDay(parseUtc(t.closedAtUtc)) === today);
  const weeks = past.filter((t) => utcIsoWeek(parseUtc(t.closedAtUtc)) === week);
  const dayPnl = todays.reduce((s, t) => s + t.pnl, 0);
  const weekPnl = weeks.reduce((s, t) => s + t.pnl, 0);

  if (hasEquity) {
    const dayStartEquity = equity - dayPnl;
    const dayLossPct = dayPnl < 0 ? (-dayPnl / dayStartEquity) * 100 : 0;
    add({
      id: "daily_stop",
      group: "rulebook",
      label: `Daily loss stop (${mode.daily_loss_stop_pct}%)`,
      ...(dayLossPct >= mode.daily_loss_stop_pct
        ? block(`Today's loss is ${pct(dayLossPct)}. The daily stop of ${mode.daily_loss_stop_pct}% is reached`)
        : pass(`Today's loss ${pct(dayLossPct)} of ${mode.daily_loss_stop_pct}%`)),
    });

    if (account.riskMode === "default" && mode.weekly_loss_stop_pct !== undefined) {
      const weekStartEquity = equity - weekPnl;
      const weekLossPct = weekPnl < 0 ? (-weekPnl / weekStartEquity) * 100 : 0;
      add({
        id: "weekly_stop",
        group: "rulebook",
        label: `Weekly loss stop (${mode.weekly_loss_stop_pct}%)`,
        ...(weekLossPct >= mode.weekly_loss_stop_pct
          ? block(`This week's loss is ${pct(weekLossPct)}. The weekly stop of ${mode.weekly_loss_stop_pct}% is reached`)
          : pass(`This week's loss ${pct(weekLossPct)} of ${mode.weekly_loss_stop_pct}%`)),
      });
    }

    if (account.riskMode === "competition" && mode.overall_loss_stop_pct !== undefined) {
      const start = account.startingEquity;
      if (!start || start <= 0) {
        add({ id: "overall_stop", group: "rulebook", label: "Overall loss stop", ...wait("Type the contest's starting balance") });
      } else {
        const lossPct = equity < start ? ((start - equity) / start) * 100 : 0;
        add({
          id: "overall_stop",
          group: "rulebook",
          label: `Overall loss stop (${mode.overall_loss_stop_pct}%)`,
          ...(lossPct >= mode.overall_loss_stop_pct
            ? block(`Overall loss is ${pct(lossPct)}. The overall stop of ${mode.overall_loss_stop_pct}% is reached`)
            : pass(`Overall loss ${pct(lossPct)} of ${mode.overall_loss_stop_pct}%`)),
        });
      }
    }
  }

  add({
    id: "trades_per_day",
    group: "rulebook",
    label: `Trades today (max ${mode.max_trades_per_day})`,
    ...(todays.length >= mode.max_trades_per_day
      ? block(`${todays.length} trades today. The limit is ${mode.max_trades_per_day}`)
      : pass(`${todays.length} of ${mode.max_trades_per_day} trades today`)),
  });

  // Two losses in a row inside this session: stop for the rest of the session.
  const lockCount = rb.behavior.consecutive_losses_lock.count;
  const key = sessionKey(now);
  let streak = 0;
  if (key) {
    const inSession = past
      .filter((t) => sessionKey(parseUtc(t.closedAtUtc)) === key)
      .sort((a, b) => parseUtc(a.closedAtUtc).getTime() - parseUtc(b.closedAtUtc).getTime());
    for (let i = inSession.length - 1; i >= 0 && inSession[i].pnl < 0; i--) streak++;
  }
  add({
    id: "two_loss_lock",
    group: "rulebook",
    label: "Two-loss session lock",
    ...(streak >= lockCount
      ? block(`${streak} losses in a row this session. Trading is paused for the rest of the session`)
      : pass(streak === 0 ? "No losing streak this session" : `${streak} loss this session`)),
  });

  if (account.riskMode === "competition" && mode.no_adding_to_losers) {
    const loser = account.openPositions.find(
      (p) => p.pair.toUpperCase() === card.pair.toUpperCase() && p.direction === card.direction && p.unrealizedPnl < 0,
    );
    add({
      id: "no_adding_to_losers",
      group: "rulebook",
      label: "No adding to a losing trade",
      ...(loser ? block(`You already hold a losing ${card.direction} on ${card.pair}`) : pass("No losing position to add to")),
    });
  }

  const news = activeNewsBlock(now, market.newsEvents, rb.news_mode.no_new_entries_minutes_before);
  add({
    id: "news_window",
    group: "rulebook",
    label: "News mode",
    ...(news
      ? block(`High-impact news: ${news.event.title}. No new entries until the first M5 candle after it closes (${news.until.toISOString().slice(11, 16)} UTC)`)
      : pass("No high-impact release in the window")),
  });

  const rollover = inRollover(now);
  add({
    id: "rollover",
    group: "rulebook",
    label: "Daily rollover",
    ...(rollover ? block("Daily rollover window. No new entries") : pass("Not in the rollover window")),
  });

  // ---------- Gate 1: bias (shared) ----------
  const wanted = card.direction === "buy" ? "bullish" : "bearish";
  add({
    id: "gate1_bias",
    group: "gate",
    gate: 1,
    label: `Bias (${style.bias})`,
    ...(card.bias === "unclear"
      ? wait(`${style.bias} bias is not clear yet`)
      : card.bias === wanted
        ? pass(`${style.bias} is ${card.bias}, same as a ${card.direction}`)
        : block(`${style.bias} is ${card.bias} but this is a ${card.direction}. Trade only with the bias`)),
  });

  // ---------- Gate 2: zone (strategy) ----------
  const z = card.zone;
  const zoneTypeOk = rb.zone_types.includes(z.type);
  let zone: Pick<Check, "status" | "reason">;
  if (!zoneTypeOk) zone = wait(`"${z.type}" is not a valid zone type`);
  else if (z.low === undefined || z.high === undefined || z.low >= z.high) zone = wait("Enter the zone's low and high");
  else if (z.invalidated) zone = wait("A body closed through the zone's far edge. Find a new zone");
  else if (z.expired) zone = wait("The zone has expired. Find a new zone");
  else if (!z.firstTap) zone = wait("Only the first tap of a zone counts");
  else if (!z.priceInside) zone = wait('Price is not inside the zone yet. "Near the zone" does not count');
  else zone = pass(`Price is in the ${style.zone} ${z.type.replace(/_/g, " ")}${z.isExtreme ? " (extreme zone)" : " (near zone; the extreme zone is preferred)"}`);
  add({ id: "gate2_zone", group: "gate", gate: 2, label: `Zone (${style.zone})`, ...zone });

  // ---------- Gate 3: sweep + confirmation (strategy) ----------
  let trig: Pick<Check, "status" | "reason">;
  if (!card.sweep.happened) trig = wait("No liquidity sweep yet. No sweep, no entry");
  else if (!card.sweep.sharpReaction) trig = wait("Sweep seen but no sharp reaction yet");
  else if (card.confirmation === "none") trig = wait("Swept. Waiting for a market shift or an IFVG close-through");
  else trig = pass(`Sweep, then ${card.confirmation === "market_shift" ? "market shift" : "IFVG close-through"} on ${style.entry}`);
  add({ id: "gate3_trigger", group: "gate", gate: 3, label: `Sweep + confirmation (${style.entry})`, ...trig });

  // ---------- Gate 4: timing (shared) ----------
  const session = sessionAt(now);
  add({
    id: "gate4_timing",
    group: "gate",
    gate: 4,
    label: "Timing",
    ...(session ? pass(`${session.label} session`) : block("Outside the four sessions")),
  });

  // ---------- Gate 5: levels, R and size ----------
  const levels: EngineResult["levels"] = {};
  const buy = card.direction === "buy";
  const ez = card.entryZone;
  const haveLevels =
    ez.low !== undefined && ez.high !== undefined && ez.low < ez.high && card.sweep.extreme !== undefined && card.target !== undefined;
  let rGate: Pick<Check, "status" | "reason">;
  let plan: OrderPlan | undefined;
  let sizing: Pick<Check, "status" | "reason"> | null = null;

  if (!haveLevels) {
    rGate =
      trig.status === "PASS"
        ? block("No clear stop or target. Enter the entry zone, the sweep extreme and the target")
        : wait("Levels come after the confirmation");
  } else if (!costs || !profile) {
    rGate = wait("R needs the pair profile and the costs");
  } else {
    const entry = buy ? (ez.high as number) : (ez.low as number);
    const farEdge = buy ? (ez.low as number) : (ez.high as number);
    const buffer = stopBuffer(costs.spread, card.atr14);
    const { stop, levelUsed } = computeStop({
      direction: card.direction,
      sweepExtreme: card.sweep.extreme as number,
      zoneFarEdge: farEdge,
      variant: card.stopVariant,
      buffer,
    });
    const target = card.target as number;
    const d = profile.decimals;
    levels.entry = roundTo(entry, d);
    levels.stop = roundTo(stop, d);
    levels.target = roundTo(target, d);

    const stopWrong = buy ? stop >= entry : stop <= entry;
    const targetWrong = buy ? target <= entry : target >= entry;
    if (stopWrong) {
      rGate = block(`Stop ${levels.stop} is on the wrong side of entry ${levels.entry}`);
    } else if (targetWrong) {
      rGate = block(`Target ${levels.target} is not beyond entry ${levels.entry}`);
    } else {
      const r = netR(profile, entry, stop, target, costs);
      levels.netR = roundTo(r, 2);
      rGate =
        r >= rb.reward_to_risk_min
          ? pass(`${levels.netR}R net of costs (minimum ${rb.reward_to_risk_min}R)`)
          : block(`${levels.netR}R net of costs is below the ${rb.reward_to_risk_min}R minimum`);

      if (hasEquity) {
        const riskPct = Math.min(mode.risk_per_trade_pct, mode.risk_hard_cap_pct);
        const size = lotSize({ equity, riskPct, profile, entry, stop, costs });
        levels.lots = size.lots;
        sizing = size.belowMinLot
          ? block(`Stop too wide: ${riskPct}% risk is less than the minimum lot of ${profile.minLot}`)
          : pass(`${size.lots} lots risks ${size.riskMoney} (${size.riskPct}% of equity)`);

        if (session) {
          const expiryMin = TEST_PARAMS.fillBars * TIMEFRAME_MINUTES[style.entry];
          const atLevel =
            card.currentPrice !== undefined &&
            (buy ? card.currentPrice <= entry && card.currentPrice > stop : card.currentPrice >= entry && card.currentPrice < stop);
          plan = {
            orderType: atLevel ? "market" : "limit",
            orderTypeReason: atLevel
              ? "Price is already at the entry level and the setup is confirmed"
              : "Limit at the near edge of the zone that caused the shift: let price come back to it, never chase",
            direction: card.direction,
            entry: levels.entry,
            stop: levels.stop,
            target: levels.target,
            stopVariant: card.stopVariant,
            stopLevelUsed: levelUsed,
            stopBuffer: roundTo(buffer, d),
            netR: levels.netR,
            lots: size.lots,
            riskMoney: size.riskMoney,
            riskPct: size.riskPct,
            expiresAtUtc: new Date(now.getTime() + expiryMin * 60_000).toISOString(),
            session: session.id,
            confirmation: card.confirmation,
          };
        }
      }
    }
  }
  add({ id: "gate5_rr", group: "gate", gate: 5, label: `Reward-to-risk (min ${rb.reward_to_risk_min}R)`, ...rGate });
  if (sizing) add({ id: "lot_size", group: "plan", label: "Lot size", ...sizing });

  const verdict = combine(checks.map((c) => c.status));
  return {
    verdict,
    checks,
    plan: verdict === "GO" ? plan : undefined,
    levels,
    session: session?.id ?? null,
  };
}

/** The order ticket exists only for a GO. There is no other way to get one. */
export function orderTicket(result: EngineResult): OrderPlan | null {
  return result.verdict === "GO" && result.plan ? result.plan : null;
}

/** First check that decided the verdict (for Pulse and the headline). */
export function decidingCheck(result: EngineResult): Check | undefined {
  if (result.verdict === "GO") return undefined;
  return result.checks.find((c) => c.status === result.verdict);
}
