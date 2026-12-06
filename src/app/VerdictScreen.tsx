// The verdict screen (handover section 6): every check with PASS/WAIT/BLOCK, the order plan on GO,
// a Pulse comment. There is no control anywhere that turns a BLOCK into anything else.
import { useState } from "react";
import { decidingCheck, orderTicket, pulseComment, sessionLabel, type Check, type EngineResult, type SignalCard, type Tone } from "../engine";
import { reportWrongBlock } from "./storage";

const GROUPS: [Check["group"], string][] = [
  ["inputs", "Inputs"],
  ["rulebook", "Rulebook locks"],
  ["gate", "The five gates"],
  ["plan", "Size"],
];

function fmtLocal(iso: string): string {
  return new Date(iso).toLocaleString(undefined, { weekday: "short", hour: "2-digit", minute: "2-digit" });
}

export function VerdictScreen(props: { card: SignalCard; result: EngineResult; tone: Tone; onTone: (t: Tone) => void; onBack: () => void }) {
  const { card, result, tone } = props;
  const ticket = orderTicket(result);
  const head = decidingCheck(result);
  const [reported, setReported] = useState<string | null>(null);
  const [note, setNote] = useState("");
  const v = result.verdict.toLowerCase();

  return (
    <div className="screen">
      <section className={`verdict ${v}`} aria-live="polite">
        <div className="badge">{result.verdict}</div>
        <div className="vtext">
          <strong>
            {card.pair} · {card.direction === "buy" ? "Buy" : "Sell"} · {card.style}
          </strong>
          <span>{head ? head.reason : "Every check passed"}</span>
          <small>{sessionLabel(result.session)} · {fmtLocal(card.timeUtc)}</small>
        </div>
      </section>

      <section className="card pulse">
        <div className="pulse-head">
          <h2>Pulse</h2>
          <div className="seg small">
            {(["gentle", "coach", "commander"] as Tone[]).map((t) => (
              <button key={t} type="button" className={tone === t ? "on" : ""} aria-pressed={tone === t} onClick={() => props.onTone(t)}>
                {t[0].toUpperCase() + t.slice(1)}
              </button>
            ))}
          </div>
        </div>
        <p>{pulseComment(result, tone)}</p>
      </section>

      {ticket && (
        <section className="card ticket">
          <h2>Order plan</h2>
          <p className="note">Place it by hand in MT5. RYTHMX does not connect to a broker.</p>
          <dl>
            <dt>Order</dt>
            <dd>
              {ticket.direction === "buy" ? "Buy" : "Sell"} {ticket.orderType}
            </dd>
            <dt>Entry</dt>
            <dd>{ticket.entry}</dd>
            <dt>Stop</dt>
            <dd>
              {ticket.stop} <small>({ticket.stopVariant}: {ticket.stopLevelUsed.replace("_", " ")} {ticket.direction === "buy" ? "−" : "+"} buffer {ticket.stopBuffer})</small>
            </dd>
            <dt>Target</dt>
            <dd>{ticket.target}</dd>
            <dt>Lot size</dt>
            <dd>
              {ticket.lots} <small>(risk {ticket.riskMoney}, {ticket.riskPct}%)</small>
            </dd>
            <dt>Net R</dt>
            <dd>{ticket.netR}R after costs</dd>
            <dt>Cancel by</dt>
            <dd>{fmtLocal(ticket.expiresAtUtc)} if not filled</dd>
          </dl>
          <p className="why">Why a {ticket.orderType}: {ticket.orderTypeReason}.</p>
          <p className="note">
            Also cancel if a body closes through the zone's far edge or beyond the sweep extreme, or a news or rollover block starts.
          </p>
        </section>
      )}

      {!ticket && result.levels && result.levels.entry !== undefined && (
        <section className="card">
          <h2>Levels so far</h2>
          <p className="note">For information only. There is no order ticket unless the verdict is GO.</p>
          <p className="mono">
            Entry {result.levels.entry} · Stop {result.levels.stop} · Target {result.levels.target}
            {result.levels.netR !== undefined && ` · ${result.levels.netR}R`}
          </p>
        </section>
      )}

      {GROUPS.map(([g, title]) => {
        const items = result.checks.filter((c) => c.group === g);
        if (items.length === 0) return null;
        return (
          <section className="card" key={g}>
            <h2>{title}</h2>
            <ul className="checks">
              {items.map((c) => (
                <li key={c.id} className={c.status.toLowerCase()}>
                  <span className="pill">{c.status}</span>
                  <div>
                    <strong>{c.label}</strong>
                    <span>{c.reason}</span>
                  </div>
                </li>
              ))}
            </ul>
          </section>
        );
      })}

      {result.verdict === "BLOCK" && (
        <section className="card">
          <h2>Think this block is wrong?</h2>
          <p className="note">Reporting only saves a note for review. The block stays.</p>
          {reported ? (
            <p className="ok">{reported}</p>
          ) : (
            <div className="row">
              <input placeholder="What looks wrong?" value={note} onChange={(e) => setNote(e.target.value)} />
              <button
                type="button"
                className="ghost"
                onClick={() => {
                  const count = reportWrongBlock(card, result, note);
                  setReported(`Saved (report ${count}). The block stays in place.`);
                }}
              >
                Report wrong block
              </button>
            </div>
          )}
        </section>
      )}

      <button type="button" className="primary" onClick={props.onBack}>
        Back to the card
      </button>
    </div>
  );
}
