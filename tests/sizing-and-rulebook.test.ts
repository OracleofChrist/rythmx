import { describe, expect, it } from "vitest";
import {
  canProposeEdit,
  evaluate,
  lotSize,
  orderTicket,
  PAIR_PROFILES,
  parseRulebook,
  proposeEdit,
  pulseComment,
  RULEBOOK,
  rulebookAt,
  type RulebookEdit,
} from "../src/engine";
import { account, goodCard, TEST_FX } from "./fixtures";

const gold = PAIR_PROFILES.find((p) => p.symbol === "XAUUSD")!;

describe("lot sizing matches a hand calculation", () => {
  it("gold", () => {
    // $10,000 x 0.5% = $50. Stop 5.00 away: 5 x $100 = $500 per lot.
    // Costs per lot: (0.30 spread + 0.10 slippage) x $100 + $7 = $47. Risk per lot $547.
    // 50 / 547 = 0.0914 -> rounded down to 0.09 lots -> risk 0.09 x 547 = $49.23.
    const r = lotSize({ equity: 10_000, riskPct: 0.5, profile: gold, entry: 2000, stop: 1995, costs: { spread: 0.3, slippage: 0.1, commissionPerLot: 7 } });
    expect(r).toEqual({ lots: 0.09, riskMoney: 49.23, riskPct: 0.4923, belowMinLot: false });
  });

  it("second pair (made-up TEST FIXTURE until the owner names one)", () => {
    // $50 budget. Stop 0.00200 away: 0.002 x 100,000 = $200 per lot.
    // Costs: (0.00010 + 0.00002) x 100,000 + $7 = $19. Risk per lot $219.
    // 50 / 219 = 0.2283 -> 0.22 lots -> 0.22 x 219 = $48.18.
    const r = lotSize({ equity: 10_000, riskPct: 0.5, profile: TEST_FX, entry: 1.1, stop: 1.098, costs: { spread: 0.0001, slippage: 0.00002, commissionPerLot: 7 } });
    expect(r).toEqual({ lots: 0.22, riskMoney: 48.18, riskPct: 0.4818, belowMinLot: false });
  });

  it("never rounds up past the risk budget", () => {
    const r = lotSize({ equity: 10_000, riskPct: 0.5, profile: gold, entry: 2000, stop: 1999, costs: { spread: 0, slippage: 0, commissionPerLot: 0 } });
    expect(r.lots).toBe(0.5); // exactly $50
    expect(r.riskMoney).toBeLessThanOrEqual(50);
  });

  it("below the minimum lot gives zero lots", () => {
    const r = lotSize({ equity: 100, riskPct: 0.5, profile: gold, entry: 2000, stop: 1995, costs: { spread: 0.3, slippage: 0.1, commissionPerLot: 7 } });
    expect(r.belowMinLot).toBe(true);
    expect(r.lots).toBe(0);
  });
});

describe("rulebook.json", () => {
  it("loads the owner's numbers", () => {
    expect(RULEBOOK.modes.default).toMatchObject({ risk_per_trade_pct: 0.5, risk_hard_cap_pct: 1, daily_loss_stop_pct: 2, weekly_loss_stop_pct: 5, max_trades_per_day: 3 });
    expect(RULEBOOK.modes.competition).toMatchObject({ risk_per_trade_pct: 1, risk_hard_cap_pct: 2, daily_loss_stop_pct: 4, overall_loss_stop_pct: 8, max_trades_per_day: 5 });
    expect(RULEBOOK.reward_to_risk_min).toBe(1.5);
    expect(RULEBOOK.strategies.map((s) => s.id)).toEqual([
      "brad_goh_core",
      "callisto_m15_m1",
      "madam_tce_original",
      "tce_scalper_v61_a32",
      "orb_family",
      "asian_sweep",
      "intraday_strategy",
    ]);
  });

  it("refuses a Rulebook that allows overriding a BLOCK", () => {
    const bad = structuredClone(RULEBOOK);
    bad.behavior.block_override_allowed = true;
    expect(() => parseRulebook(bad)).toThrow(/block_override_allowed/);
  });

  it("refuses risk above the hard cap, and R below 1.5", () => {
    const a = structuredClone(RULEBOOK);
    a.modes.default.risk_per_trade_pct = 1.5;
    expect(() => parseRulebook(a)).toThrow(/hard cap/);
    const b = structuredClone(RULEBOOK);
    b.reward_to_risk_min = 1.2;
    expect(() => parseRulebook(b)).toThrow(/1.5/);
  });
});

describe("weekly Rulebook edit lock with the 24-hour delay", () => {
  const t0 = "2026-12-01T10:00:00Z";

  it("an edit applies only 24 hours later", () => {
    const edit = proposeEdit(RULEBOOK, [], t0, "default", { max_trades_per_day: 2 });
    expect(edit.effectiveAtUtc).toBe("2026-12-02T10:00:00.000Z");
    expect(rulebookAt(RULEBOOK, [edit], "2026-12-02T09:59:00Z").modes.default.max_trades_per_day).toBe(3);
    expect(rulebookAt(RULEBOOK, [edit], "2026-12-02T10:00:00Z").modes.default.max_trades_per_day).toBe(2);
  });

  it("only one edit a week", () => {
    const edit = proposeEdit(RULEBOOK, [], t0, "default", { max_trades_per_day: 2 });
    expect(canProposeEdit([edit], "2026-12-05T10:00:00Z").allowed).toBe(false);
    expect(() => proposeEdit(RULEBOOK, [edit], "2026-12-05T10:00:00Z", "default", { max_trades_per_day: 3 })).toThrow(/once a week/);
    expect(canProposeEdit([edit], "2026-12-08T10:00:00Z").allowed).toBe(true);
  });

  it("an edit can never break a safety rule", () => {
    expect(() => proposeEdit(RULEBOOK, [], t0, "default", { risk_per_trade_pct: 5 })).toThrow(/hard cap/);
  });

  it("a pending loosening does not change today's verdict", () => {
    const history = ["01:00", "02:00", "03:00"].map((t) => ({ closedAtUtc: `2026-12-03T${t}:00Z`, pnl: 10 }));
    const edit: RulebookEdit = proposeEdit(RULEBOOK, [], "2026-12-03T07:00:00Z", "default", { max_trades_per_day: 4 });
    const rb = rulebookAt(RULEBOOK, [edit], "2026-12-03T08:00:00Z");
    expect(evaluate({ card: goodCard(), account: account({ history }), rulebook: rb }).verdict).toBe("BLOCK");
  });
});

describe("no path overrides a BLOCK", () => {
  const blocked = evaluate({ card: goodCard({ bias: "bearish" }), account: account() });

  it("a BLOCK has no order ticket", () => {
    expect(blocked.verdict).toBe("BLOCK");
    expect(blocked.plan).toBeUndefined();
    expect(orderTicket(blocked)).toBeNull();
  });

  it("Pulse wording never changes the verdict and never softens it", () => {
    for (const tone of ["gentle", "coach", "commander"] as const) {
      const text = pulseComment(blocked, tone);
      expect(text).not.toMatch(/you (can|could|may) override|anyway|just this once|go ahead|try it/i);
    }
    expect(blocked.verdict).toBe("BLOCK");
  });

  it("Pulse uses the two-loss wording from the handover", () => {
    const res = evaluate({
      card: goodCard(),
      account: account({ history: [{ closedAtUtc: "2026-12-03T07:20:00Z", pnl: -50 }, { closedAtUtc: "2026-12-03T07:45:00Z", pnl: -50 }] }),
    });
    expect(pulseComment(res, "commander")).toBe(
      "Locked. Two losses in a row means you're done for this session. Close the charts and write up the trades.",
    );
  });

  it("Pulse never promises an outcome", () => {
    const go = evaluate({ card: goodCard(), account: account() });
    for (const tone of ["gentle", "coach", "commander"] as const) {
      expect(pulseComment(go, tone)).not.toMatch(/win rate|probab|guarantee|sure thing|profit/i);
    }
  });
});
