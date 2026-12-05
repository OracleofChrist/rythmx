# RYTHMX: Brad Goh core EA (v0.10, draft)

A Strategy Tester robot for the ACTIVE RYTHMX strategy, built from the RYTHMX Master Handover v1.0 (sections 4 and 5).
**Backtest only.** It refuses to start on a live or demo chart. It is not validated, and makes no profit claim.

Status: draft built on the PA's instruction (5 Dec 2026), **waiting for Oracle's review**. It has not been compiled or run yet.

## Install
1. In MT5: File > Open Data Folder > `MQL5/Experts/`. Copy `RYTHMX_BradGoh_Core.mq5` there.
2. Open it in MetaEditor and press Compile (F7). Send any errors back to Claude.

## Run a test
Strategy Tester (Ctrl+R):
- Expert: `RYTHMX_BradGoh_Core`, Symbol: XAUUSD (your broker's name, e.g. XAUUSD.x)
- Modelling: **Every tick based on real ticks**; Delay: about 100 ms
- Deposit: 10,000; set the broker's commission if the tester doesn't apply it
- **Training run:** 1 Aug to 30 Sep. Then freeze the settings.
- **Holdout run:** 1 Oct to 13 Nov, with the same settings. Only this run counts.

The chart timeframe doesn't matter: the EA reads H4/H1, M15 and M5/M1 itself.

## The test versions (one at a time)
| Version | Inputs |
|---|---|
| V1 baseline | Confirm = shift, Entry = conservative, Stop = farther |
| V2 | Confirm = IFVG |
| V3 | Entry = aggressive |
| V4 | Stop = nearer |
| V5 | Extreme zone only = true |
Run each with Style = Intraday and again with Style = Scalper.

## Results
- Journal tab: the line `RYTHMX 5.8 check: ... => PASS/FAIL`. Pass = profit factor ≥ 1.3, ≥ +0.15R per trade, ≥ 60 trades, drawdown < 6%.
- Trade log: `Common\Files\RYTHMX_BradGoh_log.csv` (File > Open Common Data Folder). It has every tap, sweep, confirmation, GO, BLOCK and cancel, with its reason, session, model, entry/stop/target, planned net R and result in R.

## What the EA follows
- Closed bars only. Bias from the H4/H1 swing breaks; trades only in that direction.
- M15 zones: order block (last opposing candle before a displacement) and FVG from that displacement. First tap only, expiry 24 bars, invalid when a body closes through the far edge. Prefers the extreme zone.
- Sweep of an internal swing by ≥1 tick, closing back within 3 bars. Then a market shift or an IFVG.
- Limit order at the near edge of the zone that caused the shift. Market entry only if price is already at the level.
- Stop: the farther of the sweep extreme and zone far edge, plus max(2 x spread, 0.1 x ATR14).
- Target: the next untouched opposing swing on the entry TF or one above. Needs at least 1.5R net of spread, commission and slippage, else BLOCK.
- Rulebook: 0.5% risk (cap 1%), 2% daily stop, 5% weekly stop, 3 trades/day, two losses = session locked. Competition mode switch included.
- Sessions (UTC): Asia, London open, NY open and NY afternoon. Rollover is blocked.
- Unfilled orders are cancelled after 12 bars, or when the zone or sweep is broken, or the session ends.

## Not in this version (flag for Oracle)
- **News mode:** MT5's tester has no news calendar history. Results include news periods.
- **Flip entry and S/R-flip zones:** not coded yet (V1 uses OB and FVG zones and the shift entry).
- **Daylight saving:** session times are fixed UTC and the broker offset is fixed (+2 default). Check the broker's server time and adjust `InpBrokerGMTOffset`.
- **Entry-vs-bias conflict check:** treated as satisfied by the market-shift confirmation.
- All numbers marked TEST PARAM are starting values. Tune them on training data only.
