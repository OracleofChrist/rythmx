# Slice 1: rules engine, signal card, verdict screen

Status: draft for Oracle's review. Nothing is validated. No broker connection.

## What is built
- `src/engine/`: the rules engine, a standalone module with no UI code. It loads and checks `rulebook.json`.
  If the file ever allows overriding a BLOCK, sets risk above its cap or R below 1.5, it refuses to start.
  - Rulebook locks: daily stop, weekly stop (default mode), overall stop (competition mode), trades per day,
    the two-loss session lock, no adding to losers (competition), the news window and the rollover block.
  - Shared gates: bias, timing, at least 1.5R net of spread, slippage and commission.
  - Brad Goh core gates: zone (first tap, inside the zone, not expired or broken; extreme zone preferred)
    and trigger (a sweep with a sharp reaction, then a market shift or an IFVG close-through).
  - Order plan, by fixed code: entry at the near edge of the zone that caused the shift; stop = the farther
    (or, as a test variant, the nearer) of the sweep extreme and the zone's far edge, plus max(2 x spread, 0.10 x ATR14);
    lot size rounded down so risk never goes above the Rulebook; limit or market with the reason; expiry 12 entry bars.
  - Weekly Rulebook edit lock: one edit a week, applied 24 hours later.
  - Pulse wording in Gentle (default), Coach and Commander. The tone never changes the verdict.
- `src/app/`: the manual signal card and the verdict screen (dark, phone-first). The order ticket appears only on GO.
  "Report wrong block" only saves a note; nothing unlocks a BLOCK.
- `tests/`: 54 tests, including every Stage 2 scenario in handover section 12 and lot sizing checked by hand.

Run: `pnpm install`, `pnpm test:run`, `pnpm dev`. Screenshots: `docs/screenshots/` (`scripts/screenshots.mjs`).

## Only one strategy
Brad Goh core is the only active strategy. The other six in the handover are listed but refused until Stage 3.
TCE v8 and SCE Gold are not strategies here.

## The day-trader-skill repo
No code from it is used yet. The jobs it maps to for Stage 2 (risk limits, lot sizing, stop and target)
were written fresh for MT5 lots and this Rulebook. If its code is ported later, keep its MIT notice.

## Choices made where the handover is silent (flagged, easy to change)
- Session hours and the rollover window are the draft EA's fixed UTC times (`src/engine/config.ts`).
  The engine already supports market-local clocks; it needs the real hours. **[OPEN]**
- Trading day and week are UTC days and ISO weeks.
- The two-loss lock counts losses in a row inside the current session only.
- Unclear bias = WAIT. Confirmed setup but no target or stop levels = BLOCK ("no clear stop or target").
- An expired, broken or already-tapped zone = WAIT (gate 2's rule in rulebook.json).
- News: the block runs from 15 minutes before a high-impact release until the first M5 candle after it closes.
  How long the "price returns to the zone + M1 rejection" rule lasts afterwards, and the news guardrails
  (half risk, one trade per event), are not built yet. **[OPEN]**
- Gold profile: 100 oz per lot and 0.01 step from the handover; minimum lot 0.01 and a USD account are assumptions.
- The second pair for the sizing test is a made-up test fixture (`TESTFX`), never shown in the app.
- Costs (spread, slippage, commission) must be typed on the card; there are no defaults, so R is never overstated.

## Questions for Oracle
1. Session hours for Asia, London open, New York open and New York afternoon, and the rollover window, in each market's own time.
2. After a news release: how long do the extra entry rules and the half-risk guardrail apply?
3. First pairs besides gold, with their contract specs (or wait for the MT5 feed to read them).
4. Gold's minimum lot and the account currency at your broker.
5. The PROPOSED items in handover section 13 (all five gates required, WAIT vs BLOCK split, target rule, and so on).

## Next slices (not started)
Journal (offline), Plan tab and session timer, Rulebook editor screen, settings and pair profiles,
installable PWA, the screenshot module, then the read-only MT5 feed (Stage 4a, after sponsor approval).
