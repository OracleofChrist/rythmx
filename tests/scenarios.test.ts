// Stage 2 scenario suite (handover section 12): the engine must return the right GO / WAIT / BLOCK every time.
import { describe, expect, it } from "vitest";
import { evaluate, orderTicket, type EngineInput } from "../src/engine";
import { account, goodCard, LONDON } from "./fixtures";

function run(input: Partial<EngineInput> & Pick<EngineInput, "card">) {
  return evaluate({ account: account(), ...input });
}
function check(res: ReturnType<typeof evaluate>, id: string) {
  const c = res.checks.find((x) => x.id === id);
  if (!c) throw new Error(`no check ${id}`);
  return c;
}

describe("baseline", () => {
  it("a complete setup is GO with a full order plan", () => {
    const res = run({ card: goodCard() });
    expect(res.checks.filter((c) => c.status !== "PASS")).toEqual([]);
    expect(res.verdict).toBe("GO");
    const p = orderTicket(res)!;
    // entry = near edge of entry zone; stop = farther(2001.5 sweep, 2002 edge) - max(2*0.3, 0.1*2.0)
    expect(p.entry).toBe(2003);
    expect(p.stop).toBe(2000.9);
    expect(p.stopLevelUsed).toBe("sweep_extreme");
    expect(p.target).toBe(2010);
    // risk/lot = 2.1*100 + (0.3+0.1)*100 + 7 = 257; reward/lot = 700 - 47 = 653
    expect(p.netR).toBe(2.54);
    expect(p.lots).toBe(0.19);
    expect(p.riskMoney).toBe(48.83);
    expect(p.orderType).toBe("limit");
    expect(p.session).toBe("london_open");
    expect(p.expiresAtUtc).toBe("2026-12-03T09:00:00.000Z"); // 12 x M5
  });

  it("market order only when price is already at the level", () => {
    const res = run({ card: goodCard({ currentPrice: 2002.5 }) });
    expect(orderTicket(res)!.orderType).toBe("market");
  });
});

describe("section 12 scenarios", () => {
  it("two-loss lockout: BLOCK for the rest of the session", () => {
    const res = run({
      card: goodCard(),
      account: account({
        equity: 9_900,
        history: [
          { closedAtUtc: "2026-12-03T07:20:00Z", pnl: -50 },
          { closedAtUtc: "2026-12-03T07:45:00Z", pnl: -50 },
        ],
      }),
    });
    expect(check(res, "two_loss_lock").status).toBe("BLOCK");
    expect(res.verdict).toBe("BLOCK");
    expect(orderTicket(res)).toBeNull();
  });

  it("two-loss lock does not carry over from another session", () => {
    const res = run({
      card: goodCard(),
      account: account({
        equity: 9_900,
        history: [
          { closedAtUtc: "2026-12-03T03:00:00Z", pnl: -50 }, // Asia
          { closedAtUtc: "2026-12-03T07:45:00Z", pnl: -50 }, // London
        ],
      }),
    });
    expect(check(res, "two_loss_lock").status).toBe("PASS");
    expect(res.verdict).toBe("GO");
  });

  it("a win in between breaks the streak", () => {
    const res = run({
      card: goodCard(),
      account: account({
        history: [
          { closedAtUtc: "2026-12-03T07:10:00Z", pnl: -50 },
          { closedAtUtc: "2026-12-03T07:30:00Z", pnl: 80 },
          { closedAtUtc: "2026-12-03T07:50:00Z", pnl: -50 },
        ],
      }),
    });
    expect(check(res, "two_loss_lock").status).toBe("PASS");
  });

  it("daily stop: 2% lost today is BLOCK", () => {
    const res = run({
      card: goodCard(),
      account: account({ equity: 9_800, history: [{ closedAtUtc: "2026-12-03T03:00:00Z", pnl: -200 }] }),
    });
    expect(check(res, "daily_stop").status).toBe("BLOCK");
    expect(res.verdict).toBe("BLOCK");
  });

  it("daily stop: 1.9% lost today still passes", () => {
    const res = run({
      card: goodCard(),
      account: account({ equity: 9_810, history: [{ closedAtUtc: "2026-12-03T03:00:00Z", pnl: -190 }] }),
    });
    expect(check(res, "daily_stop").status).toBe("PASS");
  });

  it("news window: 15 minutes before a high-impact release is BLOCK", () => {
    const res = run({
      card: goodCard(),
      market: { newsEvents: [{ timeUtc: "2026-12-03T08:10:00Z", impact: "high", title: "Test release" }] },
    });
    expect(check(res, "news_window").status).toBe("BLOCK");
    expect(res.verdict).toBe("BLOCK");
  });

  it("news window lasts until the first M5 candle after the release has closed", () => {
    const news = { newsEvents: [{ timeUtc: "2026-12-03T07:58:00Z", impact: "high" as const, title: "Test release" }] };
    // First M5 candle after 07:58 opens 08:00 and closes 08:05.
    expect(run({ card: goodCard({ timeUtc: "2026-12-03T08:04:00Z" }), market: news }).verdict).toBe("BLOCK");
    expect(run({ card: goodCard({ timeUtc: "2026-12-03T08:05:00Z" }), market: news }).verdict).toBe("GO");
  });

  it("medium-impact news does not block", () => {
    const res = run({
      card: goodCard(),
      market: { newsEvents: [{ timeUtc: "2026-12-03T08:05:00Z", impact: "medium", title: "Minor" }] },
    });
    expect(check(res, "news_window").status).toBe("PASS");
  });

  it("R under 1.5 net of costs is BLOCK", () => {
    // reward/lot = 3.0*100 - 47 = 253; risk/lot = 257 -> 0.98R
    const res = run({ card: goodCard({ target: 2006 }) });
    expect(check(res, "gate5_rr").status).toBe("BLOCK");
    expect(res.verdict).toBe("BLOCK");
  });

  it("R exactly at the minimum passes; the same trade with costs is BLOCK", () => {
    const exact = run({
      card: goodCard({ sweep: { happened: true, extreme: 2002, sharpReaction: true }, spread: 0, slippage: 0, commissionPerLot: 0, atr14: 0, target: 2004.5 }),
    });
    // stop 2002 (no buffer), entry 2003, target 2004.5 -> 1.5R
    expect(check(exact, "gate5_rr").status).toBe("PASS");
    const withCosts = run({
      card: goodCard({ sweep: { happened: true, extreme: 2002, sharpReaction: true }, spread: 0.1, slippage: 0, commissionPerLot: 0, atr14: 0, target: 2004.5 }),
    });
    expect(check(withCosts, "gate5_rr").status).toBe("BLOCK");
  });

  it("bias conflict is BLOCK", () => {
    const res = run({ card: goodCard({ bias: "bearish" }) });
    expect(check(res, "gate1_bias").status).toBe("BLOCK");
    expect(res.verdict).toBe("BLOCK");
  });

  it("unclear bias is WAIT", () => {
    expect(run({ card: goodCard({ bias: "unclear" }) }).verdict).toBe("WAIT");
  });

  it("stop on the wrong side of entry is BLOCK", () => {
    // A sweep 'low' typed above the entry for a buy puts the stop above the entry.
    const res = run({ card: goodCard({ sweep: { happened: true, extreme: 2008, sharpReaction: true }, stopVariant: "nearer" }) });
    expect(check(res, "gate5_rr").status).toBe("BLOCK");
    expect(check(res, "gate5_rr").reason).toMatch(/wrong side/);
    expect(res.verdict).toBe("BLOCK");
  });

  it("sell with the target above entry is BLOCK", () => {
    const res = run({
      card: goodCard({
        direction: "sell",
        bias: "bearish",
        entryZone: { low: 2002, high: 2003 },
        sweep: { happened: true, extreme: 2004, sharpReaction: true },
        target: 2010,
      }),
    });
    expect(check(res, "gate5_rr").status).toBe("BLOCK");
  });

  it("stop too wide for the minimum lot is BLOCK", () => {
    // $100 equity -> $0.50 at 0.5%; one 0.01 lot risks $2.57.
    const res = run({ card: goodCard(), account: account({ equity: 100 }) });
    expect(check(res, "lot_size").status).toBe("BLOCK");
    expect(res.verdict).toBe("BLOCK");
  });

  it("missing timeframe screenshot is WAIT and names it", () => {
    const res = run({ card: goodCard({ timeframesChecked: ["H4", "M15"] }) });
    expect(check(res, "timeframes").status).toBe("WAIT");
    expect(check(res, "timeframes").reason).toContain("M5");
    expect(res.verdict).toBe("WAIT");
  });

  it("scalper needs H1, M15 and M1", () => {
    const res = run({ card: goodCard({ style: "scalper", timeframesChecked: ["H4", "M15", "M5"] }) });
    expect(check(res, "timeframes").reason).toContain("H1");
    expect(check(res, "timeframes").reason).toContain("M1");
  });
});

describe("other Rulebook locks", () => {
  it("weekly stop of 5% is BLOCK", () => {
    const res = run({
      card: goodCard(),
      account: account({ equity: 9_500, history: [{ closedAtUtc: "2026-12-01T09:00:00Z", pnl: -500 }] }),
    });
    expect(check(res, "weekly_stop").status).toBe("BLOCK");
  });

  it("a fourth trade in a day is BLOCK in default mode", () => {
    const history = ["01:00", "02:00", "03:00"].map((t) => ({ closedAtUtc: `2026-12-03T${t}:00Z`, pnl: 10 }));
    expect(check(run({ card: goodCard(), account: account({ history }) }), "trades_per_day").status).toBe("BLOCK");
  });

  it("competition mode allows 5 trades and uses the overall stop", () => {
    const history = ["01:00", "02:00", "03:00"].map((t) => ({ closedAtUtc: `2026-12-03T${t}:00Z`, pnl: 10 }));
    const res = run({ card: goodCard(), account: account({ riskMode: "competition", startingEquity: 10_000, history }) });
    expect(check(res, "trades_per_day").status).toBe("PASS");
    expect(res.checks.find((c) => c.id === "weekly_stop")).toBeUndefined();
    expect(check(res, "overall_stop").status).toBe("PASS");
    expect(res.verdict).toBe("GO");
    // 1% risk: $100 / 257 per lot = 0.38 lots
    expect(orderTicket(res)!.lots).toBe(0.38);
  });

  it("competition overall stop of 8% is BLOCK", () => {
    const res = run({ card: goodCard(), account: account({ riskMode: "competition", startingEquity: 10_000, equity: 9_200 }) });
    expect(check(res, "overall_stop").status).toBe("BLOCK");
  });

  it("competition: no adding to a losing trade", () => {
    const res = run({
      card: goodCard(),
      account: account({ riskMode: "competition", startingEquity: 10_000, openPositions: [{ pair: "XAUUSD", direction: "buy", unrealizedPnl: -20 }] }),
    });
    expect(check(res, "no_adding_to_losers").status).toBe("BLOCK");
  });

  it("rollover window is BLOCK", () => {
    expect(check(run({ card: goodCard({ timeUtc: "2026-12-03T21:00:00Z" }) }), "rollover").status).toBe("BLOCK");
  });

  it("outside the four sessions is BLOCK", () => {
    const res = run({ card: goodCard({ timeUtc: "2026-12-03T06:30:00Z" }) });
    expect(check(res, "gate4_timing").status).toBe("BLOCK");
  });
});

describe("strategy gates (Brad Goh core)", () => {
  it("no sweep yet is WAIT, and levels are not demanded yet", () => {
    const res = run({ card: goodCard({ sweep: { happened: false, sharpReaction: false }, confirmation: "none", target: undefined }) });
    expect(check(res, "gate3_trigger").status).toBe("WAIT");
    expect(check(res, "gate5_rr").status).toBe("WAIT");
    expect(res.verdict).toBe("WAIT");
  });

  it("swept but no confirmation yet is WAIT", () => {
    expect(run({ card: goodCard({ confirmation: "none" }) }).verdict).toBe("WAIT");
  });

  it("confirmed but no target is BLOCK (no clear stop or target)", () => {
    const res = run({ card: goodCard({ target: undefined }) });
    expect(check(res, "gate5_rr").status).toBe("BLOCK");
  });

  it("price near but not in the zone is WAIT", () => {
    const res = run({ card: goodCard({ zone: { ...goodCard().zone, priceInside: false } }) });
    expect(check(res, "gate2_zone").status).toBe("WAIT");
  });

  it("a second tap of a zone is WAIT", () => {
    expect(run({ card: goodCard({ zone: { ...goodCard().zone, firstTap: false } }) }).verdict).toBe("WAIT");
  });

  it("IFVG confirmation is accepted and tagged", () => {
    const res = run({ card: goodCard({ confirmation: "ifvg_close_through" }) });
    expect(res.verdict).toBe("GO");
    expect(orderTicket(res)!.confirmation).toBe("ifvg_close_through");
  });

  it("only the active strategy can be used", () => {
    const res = run({ card: goodCard({ strategyId: "callisto_m15_m1" }) });
    expect(check(res, "strategy").status).toBe("BLOCK");
    expect(run({ card: goodCard({ strategyId: "tce_v8" }) }).verdict).toBe("BLOCK");
  });

  it("nearer-stop variant uses the nearer level", () => {
    const p = orderTicket(run({ card: goodCard({ stopVariant: "nearer" }) }))!;
    expect(p.stopLevelUsed).toBe("zone_far_edge");
    expect(p.stop).toBe(2001.4); // 2002 - 0.6
  });
});

describe("inputs", () => {
  it("missing costs is WAIT (R is always net of costs)", () => {
    expect(run({ card: goodCard({ commissionPerLot: undefined }) }).verdict).toBe("WAIT");
  });
  it("unknown pair is WAIT", () => {
    expect(check(run({ card: goodCard({ pair: "GBPJPY" }) }), "pair_profile").status).toBe("WAIT");
  });
  it("broker suffix still finds the profile", () => {
    expect(run({ card: goodCard({ pair: "XAUUSD.x" }) }).verdict).toBe("GO");
  });
  it("missing equity is WAIT", () => {
    expect(run({ card: goodCard(), account: account({ equity: undefined }) }).verdict).toBe("WAIT");
  });
  it("the same input always gives the same verdict", () => {
    expect(run({ card: goodCard() })).toEqual(run({ card: goodCard() }));
    expect(LONDON).toBe("2026-12-03T08:00:00Z");
  });
});
