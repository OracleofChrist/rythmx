// The manual signal card (handover 3.2): always available, typed by the owner.
import type { ReactNode } from "react";
import {
  PAIR_PROFILES,
  RULEBOOK,
  type BiasRead,
  type Confirmation,
  type Direction,
  type EngineInput,
  type RiskMode,
  type StopVariant,
  type Style,
  type Timeframe,
  type ZoneType,
} from "../engine";

interface Row {
  time: string; // datetime-local, device time
  value: string;
  title?: string;
}

export interface FormState {
  pair: string;
  style: Style;
  direction: Direction;
  time: string; // "" = now
  timeframes: Timeframe[];
  bias: BiasRead;
  zoneType: ZoneType;
  zoneLow: string;
  zoneHigh: string;
  priceInside: boolean;
  firstTap: boolean;
  isExtreme: boolean;
  expired: boolean;
  invalidated: boolean;
  swept: boolean;
  sweepExtreme: string;
  sharpReaction: boolean;
  confirmation: Confirmation;
  entryLow: string;
  entryHigh: string;
  target: string;
  currentPrice: string;
  stopVariant: StopVariant;
  spread: string;
  slippage: string;
  commission: string;
  atr: string;
  equity: string;
  riskMode: RiskMode;
  startingEquity: string;
  closedTrades: Row[];
  news: Row[];
}

export function defaultForm(): FormState {
  return {
    pair: "XAUUSD",
    style: "intraday",
    direction: "buy",
    time: "",
    timeframes: [],
    bias: "unclear",
    zoneType: "order_block",
    zoneLow: "",
    zoneHigh: "",
    priceInside: false,
    firstTap: true,
    isExtreme: false,
    expired: false,
    invalidated: false,
    swept: false,
    sweepExtreme: "",
    sharpReaction: false,
    confirmation: "none",
    entryLow: "",
    entryHigh: "",
    target: "",
    currentPrice: "",
    stopVariant: "farther",
    spread: "",
    slippage: "",
    commission: "",
    atr: "",
    equity: "",
    riskMode: "default",
    startingEquity: "",
    closedTrades: [],
    news: [],
  };
}

const n = (s: string): number | undefined => {
  if (s.trim() === "") return undefined;
  const v = Number(s.replace(",", "."));
  return Number.isFinite(v) ? v : undefined;
};

const localToUtc = (local: string): string => (local ? new Date(local).toISOString() : new Date().toISOString());

export function toEngineInput(f: FormState): EngineInput {
  return {
    card: {
      pair: f.pair,
      style: f.style,
      direction: f.direction,
      strategyId: "brad_goh_core",
      timeUtc: localToUtc(f.time),
      timeframesChecked: f.timeframes,
      bias: f.bias,
      zone: {
        type: f.zoneType,
        low: n(f.zoneLow),
        high: n(f.zoneHigh),
        priceInside: f.priceInside,
        firstTap: f.firstTap,
        isExtreme: f.isExtreme,
        expired: f.expired,
        invalidated: f.invalidated,
      },
      sweep: { happened: f.swept, extreme: n(f.sweepExtreme), sharpReaction: f.sharpReaction },
      confirmation: f.confirmation,
      entryZone: { low: n(f.entryLow), high: n(f.entryHigh) },
      target: n(f.target),
      currentPrice: n(f.currentPrice),
      spread: n(f.spread),
      slippage: n(f.slippage),
      commissionPerLot: n(f.commission),
      atr14: n(f.atr),
      stopVariant: f.stopVariant,
    },
    account: {
      equity: n(f.equity),
      riskMode: f.riskMode,
      startingEquity: n(f.startingEquity),
      history: f.closedTrades
        .filter((r) => r.time && n(r.value) !== undefined)
        .map((r) => ({ closedAtUtc: new Date(r.time).toISOString(), pnl: n(r.value) as number })),
      openPositions: [],
    },
    market: {
      newsEvents: f.news.filter((r) => r.time).map((r) => ({ timeUtc: new Date(r.time).toISOString(), impact: "high", title: r.title || "High-impact release" })),
    },
  };
}

// ---------- small inputs ----------
function Seg<T extends string>(props: { value: T; options: [T, string][]; onChange: (v: T) => void }) {
  return (
    <div className="seg" role="radiogroup">
      {props.options.map(([v, label]) => (
        <button key={v} type="button" role="radio" aria-checked={props.value === v} className={props.value === v ? "on" : ""} onClick={() => props.onChange(v)}>
          {label}
        </button>
      ))}
    </div>
  );
}

function Num(props: { label: string; value: string; onChange: (v: string) => void; hint?: string }) {
  return (
    <label className="field">
      <span>{props.label}</span>
      <input inputMode="decimal" value={props.value} placeholder={props.hint ?? ""} onChange={(e) => props.onChange(e.target.value)} />
    </label>
  );
}

function Toggle(props: { label: string; value: boolean; onChange: (v: boolean) => void }) {
  return (
    <label className="toggle">
      <input type="checkbox" checked={props.value} onChange={(e) => props.onChange(e.target.checked)} />
      <span>{props.label}</span>
    </label>
  );
}

function Section(props: { title: string; note?: string; children: ReactNode }) {
  return (
    <section className="card">
      <h2>{props.title}</h2>
      {props.note && <p className="note">{props.note}</p>}
      {props.children}
    </section>
  );
}

function Rows(props: { rows: Row[]; onChange: (r: Row[]) => void; valueLabel: string; withTitle?: boolean; add: string }) {
  const { rows, onChange } = props;
  const set = (i: number, patch: Partial<Row>) => onChange(rows.map((r, j) => (j === i ? { ...r, ...patch } : r)));
  return (
    <div className="rows">
      {rows.map((r, i) => (
        <div className="row" key={i}>
          <input type="datetime-local" aria-label="Time" value={r.time} onChange={(e) => set(i, { time: e.target.value })} />
          {props.withTitle ? (
            <input aria-label={props.valueLabel} placeholder={props.valueLabel} value={r.title ?? ""} onChange={(e) => set(i, { title: e.target.value })} />
          ) : (
            <input inputMode="decimal" aria-label={props.valueLabel} placeholder={props.valueLabel} value={r.value} onChange={(e) => set(i, { value: e.target.value })} />
          )}
          <button type="button" className="x" aria-label="Remove" onClick={() => onChange(rows.filter((_, j) => j !== i))}>
            ×
          </button>
        </div>
      ))}
      <button type="button" className="ghost" onClick={() => onChange([...rows, { time: "", value: "" }])}>
        + {props.add}
      </button>
    </div>
  );
}

// ---------- the card ----------
export function CardForm(props: { form: FormState; onChange: (f: FormState) => void; onCheck: () => void }) {
  const f = props.form;
  const set = (patch: Partial<FormState>) => props.onChange({ ...f, ...patch });
  const st = RULEBOOK.styles[f.style];
  const buy = f.direction === "buy";
  const tz = Intl.DateTimeFormat().resolvedOptions().timeZone;
  const tfChoices: Timeframe[] = [...st.required_screenshots, "D1"];
  const toggleTf = (tf: Timeframe) =>
    set({ timeframes: f.timeframes.includes(tf) ? f.timeframes.filter((t) => t !== tf) : [...f.timeframes, tf] });

  return (
    <form
      className="screen"
      onSubmit={(e) => {
        e.preventDefault();
        props.onCheck();
      }}
    >
      <Section title="Signal card" note="Strategy: Brad Goh core (the only active strategy).">
        <label className="field">
          <span>Pair</span>
          <select value={f.pair} onChange={(e) => set({ pair: e.target.value })}>
            {PAIR_PROFILES.map((p) => (
              <option key={p.symbol}>{p.symbol}</option>
            ))}
          </select>
        </label>
        <div className="field">
          <span>Style</span>
          <Seg value={f.style} options={[["intraday", "Intraday · H4/M15/M5"], ["scalper", "Scalper · H1/M15/M1"]]} onChange={(style) => set({ style, timeframes: [] })} />
        </div>
        <div className="field">
          <span>Direction</span>
          <Seg value={f.direction} options={[["buy", "Buy"], ["sell", "Sell"]]} onChange={(direction) => set({ direction })} />
        </div>
        <label className="field">
          <span>Time ({tz}). Empty = now</span>
          <input type="datetime-local" value={f.time} onChange={(e) => set({ time: e.target.value })} />
        </label>
      </Section>

      <Section title="Timeframes checked" note={`Tick each chart you have looked at. All of ${st.required_screenshots.join(", ")} are needed; D1 is optional.`}>
        <div className="chips">
          {tfChoices.map((tf) => (
            <button type="button" key={tf} className={f.timeframes.includes(tf) ? "chip on" : "chip"} aria-pressed={f.timeframes.includes(tf)} onClick={() => toggleTf(tf)}>
              {tf}
            </button>
          ))}
        </div>
      </Section>

      <Section title={`1 · Bias (${st.bias})`}>
        <Seg value={f.bias} options={[["bullish", "Bullish"], ["bearish", "Bearish"], ["unclear", "Unclear"]]} onChange={(bias) => set({ bias })} />
      </Section>

      <Section title={`2 · Zone (${st.zone})`}>
        <label className="field">
          <span>Zone type</span>
          <select value={f.zoneType} onChange={(e) => set({ zoneType: e.target.value as ZoneType })}>
            <option value="order_block">Order block</option>
            <option value="fair_value_gap">Fair value gap (FVG)</option>
            <option value="flip_zone">Flip zone</option>
            <option value="support_resistance_flip">Support/resistance flip</option>
          </select>
        </label>
        <div className="pair">
          <Num label="Zone low" value={f.zoneLow} onChange={(zoneLow) => set({ zoneLow })} />
          <Num label="Zone high" value={f.zoneHigh} onChange={(zoneHigh) => set({ zoneHigh })} />
        </div>
        <Toggle label="Price is inside the zone now" value={f.priceInside} onChange={(priceInside) => set({ priceInside })} />
        <Toggle label="This is the first tap" value={f.firstTap} onChange={(firstTap) => set({ firstTap })} />
        <Toggle label="Extreme zone (origin of the break)" value={f.isExtreme} onChange={(isExtreme) => set({ isExtreme })} />
        <Toggle label="Zone expired (over 24 bars old)" value={f.expired} onChange={(expired) => set({ expired })} />
        <Toggle label="A body closed through its far edge" value={f.invalidated} onChange={(invalidated) => set({ invalidated })} />
      </Section>

      <Section title={`3 · Sweep + confirmation (${st.entry})`}>
        <Toggle label={`Liquidity sweep of a swing ${buy ? "low" : "high"}`} value={f.swept} onChange={(swept) => set({ swept })} />
        <Toggle label="Sharp reaction (closed back within 3 bars)" value={f.sharpReaction} onChange={(sharpReaction) => set({ sharpReaction })} />
        <Num label={`Sweep extreme (the ${buy ? "lowest low" : "highest high"})`} value={f.sweepExtreme} onChange={(sweepExtreme) => set({ sweepExtreme })} />
        <div className="field">
          <span>Confirmation</span>
          <Seg value={f.confirmation} options={[["none", "Not yet"], ["market_shift", "Market shift"], ["ifvg_close_through", "IFVG"]]} onChange={(confirmation) => set({ confirmation })} />
        </div>
      </Section>

      <Section title="Levels" note={`Entry is the ${buy ? "top" : "bottom"} (near edge) of the ${st.entry} zone that caused the shift. The stop is worked out for you.`}>
        <div className="pair">
          <Num label={`${st.entry} entry zone low`} value={f.entryLow} onChange={(entryLow) => set({ entryLow })} />
          <Num label={`${st.entry} entry zone high`} value={f.entryHigh} onChange={(entryHigh) => set({ entryHigh })} />
        </div>
        <div className="pair">
          <Num label="Target (next opposing swing/zone)" value={f.target} onChange={(target) => set({ target })} />
          <Num label="Current price (optional)" value={f.currentPrice} onChange={(currentPrice) => set({ currentPrice })} />
        </div>
        <div className="field">
          <span>Stop level</span>
          <Seg value={f.stopVariant} options={[["farther", "Farther (default)"], ["nearer", "Nearer (test)"]]} onChange={(stopVariant) => set({ stopVariant })} />
        </div>
      </Section>

      <Section title="Costs" note="R is always worked out after spread, slippage and commission.">
        <div className="pair">
          <Num label="Spread (price)" value={f.spread} onChange={(spread) => set({ spread })} />
          <Num label="Slippage (price)" value={f.slippage} onChange={(slippage) => set({ slippage })} />
        </div>
        <div className="pair">
          <Num label="Commission per lot" value={f.commission} onChange={(commission) => set({ commission })} />
          <Num label={`ATR(14) on ${st.entry} (optional)`} value={f.atr} onChange={(atr) => set({ atr })} />
        </div>
      </Section>

      <Section title="Account and today">
        <div className="field">
          <span>Risk mode</span>
          <Seg value={f.riskMode} options={[["default", "Default 0.5%"], ["competition", "Competition 1%"]]} onChange={(riskMode) => set({ riskMode })} />
        </div>
        <div className="pair">
          <Num label="Equity now" value={f.equity} onChange={(equity) => set({ equity })} />
          {f.riskMode === "competition" && <Num label="Contest starting balance" value={f.startingEquity} onChange={(startingEquity) => set({ startingEquity })} />}
        </div>
        <h3>Trades closed this week</h3>
        <p className="note">Time closed and profit or loss (minus for a loss). Used for the daily and weekly stops, trades per day and the two-loss lock.</p>
        <Rows rows={f.closedTrades} onChange={(closedTrades) => set({ closedTrades })} valueLabel="P/L" add="Add a closed trade" />
        <h3>High-impact news today</h3>
        <Rows rows={f.news} onChange={(news) => set({ news })} valueLabel="What (e.g. US jobs)" withTitle add="Add a release" />
      </Section>

      <button type="submit" className="primary">
        Check setup
      </button>
    </form>
  );
}
