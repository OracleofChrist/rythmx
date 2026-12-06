# Asian Sweep and Intraday: research cards (6 Dec 2026)

Status: **PARKED research candidates**. The owner asked for rules from YouTube, or something similar if none exist.
Nothing here is validated. YouTube and blog claims are not statistics; no win rate is used.
No YouTube transcript could be read directly; the sources below are written summaries of named videos and blogs.

Time zones: New York is UTC-4 in summer and UTC-5 in winter; London is UTC+1 in summer and UTC+0 in winter.
Work every window out from New York or London time each day, never from a fixed UTC number.

## Card 1: Asian Sweep

- **Sources** (summaries only; transcripts not read):
  - Umar Punjabi, "Learn My Best Gold Trading Strategy in 8 Minutes": https://www.youtube.com/watch?v=q5SYM2zIw-k, read via https://traderssecondbrain.com/strategies/gold-asia-sweep-break-of-structure.
  - FXNX blog, "ICT Asian Range Liquidity": https://fxnx.com/en/blog/ict-asian-range-liquidity-trading-london-judas-swing-trap (article read).
- **Idea:** mark the Asian high and low; when London (or the hour or two before it) runs one side, trade back the other way after an M5 break of structure.
- **Source says (Punjabi):** gold, London only. The Asia high or low is swept in the two hours before London. Enter in the first London hour on an M5 break of structure. Stop beyond the previous swing. Target 1:2. No sweep, no trade.
- **Source says (FXNX):**
  - Asian range is 20:00 to 00:00 New York time; the sweep comes in the 02:00 to 05:00 New York killzone.
  - Higher-timeframe bias picks the side; confirmation is an M1 or M5 market shift with displacement.
  - Entry at the FVG or breaker left by the move. Stop past the sweep wick. Target the other side of the range.
- **Our translation:**
  - Range on M15; sweep and shift on M5; bias gate on H4 (Intraday style).
  - Trigger: price trades past the range high or low, then an M5 body closes past the last opposing swing, in the bias direction.
  - Entry: A, market at the close of the break-of-structure candle; B, limit at the near edge of the M5 FVG.
  - Stop: past the sweep extreme plus 0.1 x ATR(M15) [TEST PARAM].
  - Target: 2R, or the far side of the Asian range if that is further. At least 1.5R net, else BLOCK.
- **Cancel if:** no sweep by the end of the window; the order is unfilled 60 minutes after the break [TEST PARAM]; the sweep is against the bias; the range is too wide or too narrow [TEST PARAM]; high-impact news; Sunday or holiday.
- **Versions:**
  - A (Punjabi): sweep in the two hours before London; market entry in the first London hour.
  - B (ICT/FXNX): sweep from 02:00 to 05:00 New York time; limit entry at the FVG.
  - A2 and B2: the same, plus the range-width filter.
- **Open parameters [TEST PARAM]:** Asian hours for version A, stop buffer, order life, range-width limits, minimum sweep depth (the sources' pip figures are for EUR/GBP, not gold), and when to be flat.
- **Evidence:** a third-party replay of Punjabi's rules on 3 years of M5 XAUUSD reports a loss after costs, and all 30 of its variants lost too. That is one simulation, not proof, but it is a warning sign.
- **Fit:** timing is London open (version A also uses the end of Asia); bias gate H4; 1.5R net minimum; risk comes from the Rulebook (0.5%), never the source's 1%.

## Card 2: Intraday (stand-in: ICT Silver Bullet, New York window), proxy-sourced

- **Sources** (summaries only):
  - JadeCap, "Simple ICT Silver Bullet Strategy": https://www.youtube.com/watch?v=_EQFJ_TLV58, read via https://traderssecondbrain.com/strategies/ict-silver-bullet-first-fvg-after-10am. The title's win-rate claim is not used.
  - Audacity Capital guide (search summary only).
  - A TradingView Silver Bullet backtest script (search summary only).
- **Why a stand-in:** no public method simply called "Intraday strategy" was found.
- **Idea:** inside a one-hour New York window, after nearby liquidity is swept, enter at the first M5 FVG that forms against the sweep.
- **Source says:**
  - Window 10:00 to 11:00 New York time (or 14:00 to 15:00).
  - First, the Asian range, the London range or the 09:00 candle's level must be swept.
  - Then take the first M5 three-candle FVG: a limit at its edge, the stop behind its first candle, a 2R target, and flat by 15:55 New York time.
  - The video is about indices and futures, **not gold**.
- **Our translation:**
  - FVG on M5; bias gate on H4.
  - Window: 14:00 to 15:00 UTC in summer, 15:00 to 16:00 UTC in winter.
  - Entry: a limit at the FVG's near edge (v1) or its middle (v2).
  - Stop: behind the FVG's first candle (variant: past the sweep extreme).
  - Target: 2R, or the nearest opposing liquidity if further. At least 1.5R net.
- **Cancel if:** no FVG in the window; not filled by 11:00 New York time [TEST PARAM]; the sweep is against the bias; US high-impact news; still open at the flat time.
- **Versions:**
  1. New York AM window, edge entry, stop behind the FVG candle.
  2. Midpoint entry.
  3. Stop past the sweep.
  4. New York PM window (14:00 to 15:00 New York time).
- **Open parameters [TEST PARAM]:** order life, the stop variant, the minimum FVG size for gold, whether the 09:00 candle counts as a sweep level, and the flat time for MT5 gold.
- **Evidence:** a third-party simulation found these rules held up only on two US indices out of 34 markets. Gold was not clearly among them. A TradingView backtest author concluded the hours are "not special". So there is no evidence of an edge on gold.
- **Fit:** timing is NY open (the PM version is NY afternoon); bias gate H4; 1.5R net minimum; Rulebook risk. It may double up trades with the Intraday style on the same move, so a "one strategy per move" rule may be needed.

## Still for the owner
- Whether "Asian Sweep" and "Intraday" mean particular videos or teachers (a link would give exact rules).
- For Asian Sweep: sweep before London (A) or in the London killzone (B)? Which hours count as Asia on the broker's clock?
- Is the Silver Bullet stand-in acceptable for "Intraday"?
- Both cards stay PARKED until a real backtest on gold passes section 5.8 on untouched data.
