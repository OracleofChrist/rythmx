// RYTHMX rules engine: shared types.
// The engine is deterministic: the same card, account and time always give the same verdict.

export type Verdict = "GO" | "WAIT" | "BLOCK";
export type CheckStatus = "PASS" | "WAIT" | "BLOCK";
export type Direction = "buy" | "sell";
export type Style = "scalper" | "intraday";
export type Timeframe = "D1" | "H4" | "H1" | "M15" | "M5" | "M1";
export type RiskMode = "default" | "competition";
export type ZoneType =
  | "order_block"
  | "fair_value_gap"
  | "flip_zone"
  | "support_resistance_flip";
export type Confirmation = "none" | "market_shift" | "ifvg_close_through";
export type BiasRead = "bullish" | "bearish" | "unclear";
export type StopVariant = "farther" | "nearer";
export type SessionId = "asia" | "london_open" | "new_york_open" | "new_york_afternoon";

/** A setup typed by the owner (the manual signal card). Prices are in the pair's quote units. */
export interface SignalCard {
  pair: string;
  style: Style;
  direction: Direction;
  strategyId: string;
  /** When the setup is checked, ISO 8601 in UTC. */
  timeUtc: string;
  /** Every timeframe the owner has looked at (or uploaded a screenshot of). */
  timeframesChecked: Timeframe[];
  /** Gate 1: the trend on the style's bias timeframe. */
  bias: BiasRead;
  /** Gate 2: the M15 zone. */
  zone: {
    type: ZoneType;
    low?: number;
    high?: number;
    priceInside: boolean;
    firstTap: boolean;
    isExtreme: boolean;
    expired: boolean;
    /** A candle body closed through the far edge. */
    invalidated: boolean;
  };
  /** Gate 3: liquidity sweep on the entry timeframe. */
  sweep: {
    happened: boolean;
    /** The sweep's extreme price (the low for a buy, the high for a sell). */
    extreme?: number;
    sharpReaction: boolean;
  };
  confirmation: Confirmation;
  /** The entry-timeframe zone (OB or FVG) that caused the shift. Entry = its near edge. */
  entryZone: { low?: number; high?: number };
  /** Next opposing zone or structural swing (D15). */
  target?: number;
  /** Latest price, if the owner has it. */
  currentPrice?: number;
  /** Costs, in price units / account currency. Required: R is always net of costs (D16). */
  spread?: number;
  slippage?: number;
  commissionPerLot?: number;
  /** ATR(14) on the entry timeframe, for the stop buffer (D14). Optional. */
  atr14?: number;
  stopVariant: StopVariant;
}

export interface ClosedTrade {
  closedAtUtc: string;
  /** Profit or loss in account currency (negative = loss). */
  pnl: number;
  pair?: string;
}

export interface OpenPosition {
  pair: string;
  direction: Direction;
  unrealizedPnl: number;
}

export interface AccountState {
  /** Typed by the owner until the MT5 feed exists. */
  equity?: number;
  riskMode: RiskMode;
  /** Competition mode: the balance the contest started with (for the overall stop). */
  startingEquity?: number;
  history: ClosedTrade[];
  openPositions: OpenPosition[];
}

export interface NewsEvent {
  timeUtc: string;
  impact: "high" | "medium" | "low";
  title: string;
}

export interface MarketContext {
  newsEvents: NewsEvent[];
}

/** Entered by hand until the MT5 feed reads it from the broker (handover section 11). */
export interface PairProfile {
  symbol: string;
  contractSize: number;
  minLot: number;
  lotStep: number;
  maxLot?: number;
  decimals: number;
  /** Account-currency value of a 1.0 price-unit move on 1.0 lot. */
  valuePerPriceUnitPerLot: number;
  note?: string;
}

export interface Check {
  id: string;
  group: "inputs" | "rulebook" | "gate" | "plan";
  gate?: 1 | 2 | 3 | 4 | 5;
  label: string;
  status: CheckStatus;
  reason: string;
}

export interface OrderPlan {
  orderType: "limit" | "market";
  orderTypeReason: string;
  direction: Direction;
  entry: number;
  stop: number;
  target: number;
  stopVariant: StopVariant;
  stopLevelUsed: "sweep_extreme" | "zone_far_edge";
  stopBuffer: number;
  netR: number;
  lots: number;
  riskMoney: number;
  riskPct: number;
  expiresAtUtc: string;
  session: SessionId;
  confirmation: Confirmation;
}

export interface EngineResult {
  verdict: Verdict;
  checks: Check[];
  /** Only present on GO. */
  plan?: OrderPlan;
  /** Levels worked out so far (shown on WAIT too, never as a ticket). */
  levels?: { entry?: number; stop?: number; target?: number; netR?: number; lots?: number };
  session: SessionId | null;
}
