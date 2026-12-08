# RYTHMX_Core: each strategy, its rules, how the robot detects it, and its defects (7 Dec 2026)

Robot: `mt5/experts/RYTHMX_Core.mq5`. All numbers: gold (XAUUSD.m), 0.5% risk, costs included.
"Train" = Jan 2025-Jun 2026, "Holdout" = Jul-Nov 2026 (untouched). R = the risk of one trade.
Words: **swing high/low** = a bar higher/lower than the bars on each side (3 each side on H1/H4, 2 on M15/M5/M1).
**Sweep** = price runs past a swing then turns. **Shift** = a candle closes past the last opposite swing.

## Shared rules (every strategy goes through these)
- Rulebook gate: 0.5% risk, daily stop 2%, weekly stop 5%, max 3 trades a day, 2 losses in a row = done for the day,
  10 minutes rest after a loss, one position at a time, no entries 20:45-22:15 UTC (rollover), net reward >= 1.5R.
- Target: fixed 2R net of costs unless the strategy says otherwise.
- Time: broker clock converted to UTC, New York and London time with daylight saving (broker assumed GMT+2/+3).

**Shared defects**
1. **News is not blocked in backtests**: MT5's news calendar does not work in the tester. All strategies trade through NFP/CPI.
2. **First-come wins**: with several strategies on, whichever fires first takes the one position slot.
3. **Broker clock assumption** (GMT+2, +3 in US summer) is not verified against JustMarkets' server.
4. **Hour-of-day results are not stable**: e.g. Callisto at 03:00 UTC made +13.6R in holdout but lost -12.8R in training. Filtering by hour would be curve-fitting.

---

## 1. BG: Brad Goh (Market Mechanics Ep 17), intraday and scalper modes
**Source**: Ep 17 transcript (his own "mechanical plan"), Ep 12 killzones, Ep 19 when not to trade.

| Step | Intraday (his day-trader set) | Scalper (his scalper set, new) |
|---|---|---|
| Trend + swing range | H4 | H1 |
| Zone (pivot candle before a big move, most extreme, unbroken, right half of the range) | H4 | M15 |
| Trigger (sweep of a swing + close past the last opposite swing) | M15 | M1 |
| Entry | limit in the zone that caused the shift | same |
| Stop | beyond the sweep low/high + buffer | same |
| Target | nearest opposing swing (his rule) or 2R | same |
| Time | London 02-05 NY (+ NY 07-10 NY option); no Mon/Fri; no December | same |

**How it is detected**: each new trigger bar: find the trend; find the swing range and its 50%; search zone candles
(opposite candle followed by a candle whose body is 1.5x the 10-bar average) inside the range, on the right side of 50%,
never closed through; pick the most extreme. When a bar touches it, arm the setup. Inside the killzone, wait for the
extreme to run a prior swing, then a fresh close past the last opposite swing. Place the limit.

**Defects found**
- Intraday is far too rare on gold: 11-17 setups in 18 months; 10 of 11 blocked because the nearest swing target was < 1.5R.
- 27 of 40 armed setups died because an M15 candle closed through the 4H zone (gold moves through H4 zones fast).
- He never defines: swing size, stop buffer, what "big move" means, risk %. These are our choices (TEST PARAMs).
- Fixed 2R version: 11 trades train (-0.15R), 6 holdout (-0.46R).
- Scalper mode results: see the end of this file.

## 2. CAL: Callisto (M15 FVG -> M1 CHOCH -> retest)
**Source**: handover section 5.6A (public Telegram examples, no statistics).
**Rules**: most recent untouched M15 fair value gap in the H1 trend direction; first touch only; an M1 candle closes past
the last opposite M1 swing (CHOCH); limit order back at that broken level for 15 minutes; stop beyond the lowest point
since the touch + buffer; 2R.
**How it is detected**: every M1 bar scans the last 60 M15 bars for the newest gap (candle 1 high below candle 3 low),
checks nothing has touched it, waits for an M1 bar to touch it, then watches M1 closes against the M1 swings for 60 min.
**Results**: train 801 trades, +0.01R, PF 0.99, drawdown 30%. Holdout 229 trades, 33% wins, +0.08R, PF 1.10.
**Defects**
- Too many signals (1,427 in training) and 67% of trades hit the full stop: the M1 CHOCH happens very often and means little.
- Median stop only $5.9 on gold: one normal wick takes it out.
- The source never says which FVG is eligible or how long to wait; our "newest, 60 minutes" is a guess.
- Big drawdown (30% train) shows long losing runs even with the daily stops.

## 3. MTCE: Madam TCE (proxy rules)
**Source**: handover 5.6B. Her notes do not give entry, stop or target, so these are **stand-in rules from other tutorials**.
**Rules**: H1 swing high closed through upward becomes support (mirror for sells); a trendline through the last two
rising H1 swing lows must meet that level (within 2 x 0.25 x ATR); an M15 candle dips into the zone and closes back
above the level -> buy now; stop below the zone + buffer; 2R.
**How it is detected**: every M15 bar: latest H1 swing, was it closed through, do the last two swing lows rise, does the
trendline value reach the level, did this M15 bar retest it.
**Results**: train 83 trades, +0.05R. Holdout 31 trades, 19% wins, -0.42R, PF 0.48 (worst).
**Defects**
- Proxy rules: we do not know her real entry/stop/target.
- Median stop $13: wide, so 2R targets are far and rarely reached (25 of 31 holdout trades hit the full stop).
- The trendline is an automatic two-point line; a human would draw it differently.

## 4. V61: TCE Scalper V6.1 (research EA port)
**Source**: handover 5.6C (the team's own V6.1 EA; earlier result: PF 1.06 over 3.5 months).
**Rules**: H1 and M15 trend must not disagree; an M5 candle closes past the last M5 swing -> zone = that level +/- $0.50,
lives 120 minutes; price must leave the zone, then come back within 45 minutes; inside it, an M1 engulfing or M1 CHOCH
-> buy now; stop at the last M1 swing - $1.00, allowed $5-$15, otherwise a fixed $10 stop; target 3R.
**How it is detected**: M5 bars create the zone; M1 bars watch leave/return and the confirmation candle.
**Results**: train 288 trades, +0.07R, PF 1.08. Holdout 98 trades, 27% wins, +0.10R, PF 1.12 (**best, both periods positive**).
**Defects**
- **76% of trades use the $10 fallback stop** (219 of 288 train, 73 of 98 holdout): the M1 swing stop is almost never
  inside $5-$15, so the "structure" stop is really a fixed $10 stop.
- 73% of trades hit the full stop; profit comes from rare 3R wins.
- One confirmation (engulfing OR CHOCH) is enough in this profile; M1 engulfings are very common on gold.
- Original EA had partials at 1.5R and +0.5R lock; not used (Rulebook single target).

## 5. ORB: Opening range breakout
**Source**: handover 5.6D (seller's tools and small samples; anchored on the 09:30 New York stock open).
**Rules**: range = first 15 minutes after 08:00 London and after 09:30 New York; first M5 close outside the range in the
H1 trend direction; limit back at the range edge for 2 hours; stop beyond the other side of the range; 2R.
**How it is detected**: builds the range from M1 bars, then watches M5 closes.
**Results**: train 326 trades, +0.09R, PF 1.15. Holdout 85 trades, -0.05R, PF 0.94.
**Defects**
- The 09:30 stock open has no proven meaning for gold (handover marks it OPEN).
- Stop = whole range ($9-11 median), so 2R needs a big move; 69% full stops in holdout.
- London open hour 08 UTC lost in training (-16R) but won in holdout (+3.7R): unstable.
- 110 breaks cancelled for being against the H1 trend: the filter removes most signals.

## 6. ASW: Asian Sweep (ICT/FXNX version)
**Source**: research card (FXNX blog, Punjabi video summary; a third-party replay of these rules lost money).
**Rules**: Asian range = 20:00-00:00 New York; between 02:00-05:00 New York price runs past one side; only if that side is
against the H4 trend; then an M5 close past the last opposite M5 swing -> enter now; stop beyond the sweep + 0.1 x ATR(M15); 2R.
**Results**: train 102 trades, -0.09R, PF 0.87. Holdout 31 trades, 0.00R, PF 1.06.
**Defects**
- Median stop $13.6 (sweeps on gold are deep), so 2R targets are far.
- 40 of 71 holdout sweeps were against the H4 trend and skipped.
- No evidence of an edge on gold from any source.

## 7. SB: Silver Bullet (stand-in for "Intraday")
**Source**: JadeCap video summary (indices, not gold); TradingView author found the hours "not special".
**Rules**: London range = 02:00-05:00 New York; if one side was swept after 05:00, then in 10:00-11:00 New York the first M5
fair value gap the other way -> limit at its edge until 11:00; stop behind the gap's first candle; 2R; flat by 15:55 New York.
**Results**: train 75 trades, +0.09R, PF 1.11 (177 trades, +0.09R without the H4 filter). Holdout 22 trades, -0.04R.
**Defects**
- Too few trades for a verdict (22 in 5 months).
- 15 of 37 holdout orders never filled before 11:00.
- It is a stand-in: "Intraday" was never defined by the owner.

---

## Overall
- The detection works (each pattern is found and logged); the rules as taught show **no edge on gold after costs**.
- Common pattern of failure: about 70% of trades hit the full stop; small average wins cannot pay for that.
- Best candidates: TCE V6.1 (positive in both periods), then Callisto (positive holdout only).
- Fixes that are allowed without curve-fitting: correct the V6.1 stop defect, add a news calendar file, verify the broker clock.

## Brad Goh scalper mode (H1 range, M15 zone, M1 trigger): training results
| Version | Setups found | Trades | Win % | Avg R | PF | Drawdown |
|---|---|---|---|---|---|---|
| His nearest-swing target | 186 | 2 (180 blocked: target < 1.5R) | 0% | -0.95 | 0.00 | 1.4% |
| Fixed 2R | 187 | 87 | 28% | -0.12 | 0.83 | 8.3% |
| Fixed 2R, Mon/Fri allowed, no premium/discount filter | 368 | 182 | 28% | -0.12 | 0.84 | 13.1% |

- The smaller timeframes give about 10x more zone touches (1,284 vs ~40), so the frequency problem is solved.
- But 64% of armed zones are broken (an M1 candle closes through the M15 zone) and the trades that do fill lose about -0.12R each.
- On M1 the nearest opposing swing is almost always under 1.5R, so his own target rule cannot be used at this size.
- Not run on the holdout: it failed on training, and the holdout stays untouched for a candidate that passes.

## Brad Goh on forex (EURUSD.m, GBPUSD.m), training Jan 2025-Jun 2026
| Pair | Version | Setups | Trades | Win % | Avg R | PF | Drawdown |
|---|---|---|---|---|---|---|---|
| EURUSD | Intraday, his target | 11 | 0 (all blocked: target < 1.5R) | - | - | - | 0% |
| EURUSD | Intraday, fixed 2R | 18 | 9 | 33% | +0.13 | 1.20 | 2.6% |
| EURUSD | Scalper, fixed 2R | 211 | 112 | 21% | -0.11 | 0.85 | 9.8% |
| EURUSD | Scalper, all days | 360 | 181 | 18% | -0.24 | 0.68 | 23.0% |
| GBPUSD | Intraday, his target | 13 | 0 (all blocked) | - | - | - | 0% |
| GBPUSD | Intraday, fixed 2R | 25 | 16 | 13% | -0.58 | 0.32 | 4.8% |
| GBPUSD | Scalper, fixed 2R | 180 | 98 | 17% | -0.34 | 0.55 | 17.9% |
| GBPUSD | Scalper, all days | 308 | 152 | 20% | -0.25 | 0.67 | 20.1% |

- Forex does not fix it: his own nearest-swing target is under 1.5R almost every time, and the scalper loses on both pairs.
- EURUSD intraday 2R is positive but only 9 trades in 18 months: far too few to judge (60 needed). Holdout not used.

## 8. TCEX: TCE combo (Madam TCE H1 zone + TCE scalper M1 trigger), training Jan 2025-Jun 2026
**Rules**: H1 swing level closed through (flip) + trendline through the last two same-side H1 swings meeting it
(within 2 x 0.25 x ATR(H1)); zone armed for 4 h on M15; inside the zone an M1 engulfing or M1 CHOCH, H1/M15 not
against; market entry; stop beyond the zone + buffer; 2R (3R version). "No trendline" version uses the flip only.

| Pair | Version | Trades | Win % | Avg R | PF | Drawdown |
|---|---|---|---|---|---|---|
| Gold | 2R | 75 | 33% | +0.09 | 1.13 | 5.7% |
| Gold | 3R | 75 | 24% | +0.04 | 1.04 | 6.5% |
| Gold | no trendline | 371 | 29% | -0.08 | 0.85 | 21.2% |
| EURUSD | 2R | 75 | 16% | -0.33 | 0.56 | 15.8% |
| EURUSD | 3R | 75 | 13% | -0.27 | 0.64 | 16.7% |
| EURUSD | no trendline | 414 | 18% | -0.26 | 0.63 | 47.5% |
| GBPUSD | 2R | 73 | 19% | -0.23 | 0.70 | 14.6% |
| GBPUSD | 3R | 73 | 11% | -0.38 | 0.54 | 17.7% |
| GBPUSD | no trendline | 415 | 24% | -0.07 | 0.89 | 28.0% |

- On gold the combo beats both parents in training (Madam TCE alone +0.05R, V6.1 alone +0.07R) and the trendline
  clearly matters (without it: -0.08R). Still below the bar (needs +0.15R, PF 1.3).
- On EURUSD/GBPUSD it loses in every version. Holdout not used.

## Leave-open test (owner 7 Dec 2026): take the trade, no target, exit at the stop or 16:55 New York
Test only: the net-R gate is skipped and no take-profit is set; every trade logs how far it went in its favour
(`mfe` in R, in the CLOSED row). Table: % of trades that reached each level before the stop (training).
"Best fixed" = estimate of the best fixed target from those reaches (**costs not included, so optimistic**).

| Run | Trades | 0.5R | 1R | 1.5R | 2R | 3R | 4R | 5R | Left open: avg R / PF | Best fixed (est.) |
|---|---|---|---|---|---|---|---|---|---|---|
| Gold BG intraday | 10 | 30% | 30% | 30% | 30% | 10% | 0% | 0% | -0.57 / 0.30 | too few |
| Gold BG scalper | 84 | 65% | 42% | 33% | 26% | 19% | 15% | 12% | -0.12 / 0.85 | 4R, +0.11 |
| Gold V6.1 scalper | 298 | 57% | 40% | 34% | 26% | 18% | 11% | 8% | **+0.24 / 1.31** (DD 10.3%) | 5R, +0.06 |
| Gold TCE combo | 73 | 63% | 51% | 41% | 34% | 29% | 16% | 14% | -0.47 / 0.44 | 3R, +0.16 |
| EURUSD BG intraday | 9 | 67% | 67% | 56% | 22% | 11% | 11% | 11% | +0.45 / 2.03 | too few |
| EURUSD BG scalper | 111 | 56% | 41% | 32% | 24% | 20% | 15% | 11% | -0.02 / 0.95 | 3R, -0.05 |
| EURUSD TCE combo | 75 | 56% | 40% | 33% | 27% | 15% | 11% | 5% | -0.23 / 0.68 | 1.5R, -0.06 |
| GBPUSD BG intraday | 16 | 50% | 31% | 19% | 12% | 0% | 0% | 0% | -0.44 / 0.30 | too few |
| GBPUSD BG scalper | 97 | 49% | 39% | 31% | 24% | 12% | 8% | 5% | -0.11 / 0.83 | 1R, -0.12 |
| GBPUSD TCE combo | 73 | 58% | 37% | 30% | 27% | 14% | 11% | 10% | -0.13 / 0.81 | 2R, -0.02 |

- Pattern on every strategy and pair: about 6 in 10 trades reach 0.5R, 4 in 10 reach 1R, 3 in 10 reach 1.5R,
  1 in 4 reach 2R, 1 in 5 reach 3R, about 1 in 10 reach 4-5R.
- V6.1 has dollar-sized stops ($5-$15) built for gold, so it does not trade forex (0 trades; ignore those rows).
- Gold V6.1 left open: +0.24R, PF 1.31 over 298 trades, but drawdown 10.3% (bar: < 6%). Closest to passing so far;
  chosen after seeing results, so only the untouched holdout can confirm it.
- Analysis script: `python mt5/tools/rr-reach.py "mt5/results/corelog_core_*OPEN_train.csv"`.

## Trades per day and the daily cap (owner 7 Dec 2026)
- The 3-trades-a-day cap never blocked a trade in any run. What limits the count is **one position at a time**
  (V6.1 left open: 110 signals skipped because a trade was still running) and how often the patterns appear.
- Trades per week (training, 78 weeks): V6.1 gold ~3.8 (1-3 on days it trades), BG scalper ~1.1-1.4,
  TCE combo ~0.9, BG intraday ~0.1-0.2.
- Gold V6.1 with no daily cap and no "two losses = done" (test only): left open 301 trades, +0.26R, PF 1.35,
  DD 10.3%; fixed 3R 295 trades, +0.06R, PF 1.06, DD 17.4%.

## Focus strategy (owner 7 Dec 2026): V6.1 on gold, trades left open, 0.25% risk
Same rules as V6.1; no take-profit (exit at the stop or 16:55 New York); risk 0.25% per trade (lower than the
rulebook 0.5%; everything else as the rulebook).

| Period | Data | Trades | Win % | Avg R | PF | Drawdown | 5.8 check |
|---|---|---|---|---|---|---|---|
| Training Jan 2025-Jun 2026 | 1-min OHLC | 298 | 29% | +0.24 | 1.36 | 4.7% | PASS |
| Holdout Jul-Nov 2026 (used once) | real ticks | 92 | 20% | +0.17 | 1.26 | 4.0% | FAIL (PF < 1.3) |
| Earlier, Jan 2023-Dec 2024 (never used) | 1-min OHLC | 472 | 43% | +0.05 | 1.13 | 3.2% | FAIL |

- Positive in all three periods, but the holdout misses the PF bar (1.26 vs 1.3) and 2023-24 is weak.
- The holdout is now used; any change made from here must be judged on new data (forward test), not on it again.
- 0.5% risk gave the same R but a 10.3% drawdown in training; 0.30% gave 6.3%.
- Known defect still in: the stop falls back to a fixed $10 on most trades; in 2023-24 gold was ~$2,000, so $10
  was a much wider stop in % terms. A stop sized to volatility (ATR) would treat all periods alike.

## V6.1 stop at the invalidation area (owner 7 Dec 2026)
Same as the focus setup (left open, 0.25% risk); only the stop changes. Buffer beyond the area =
max(2 x spread, 0.25 x ATR14 of M5). Every GO line in the log says which area was used and how far it was.

| Stop | Where (buy; mirror for sell) | Median stop train / 2023-24 | Train: trades, win %, avg R, PF, DD | 2023-24: avg R, PF, DD |
|---|---|---|---|---|
| Original | M1 swing - $1, only if $5-15, else $10 (most trades) | ~$10 | 298, 29%, +0.24, 1.36, 4.7% | +0.05, 1.13, 3.2% |
| 1 Retest extreme | lowest price of the pullback into the zone | $2.83 / $1.22 | 324, 12%, +0.11, 1.10, 16.9% | -0.21, 0.72, 40.7% |
| 2 Zone far edge | broken level - $0.50 | $2.43 / $1.57 | 323, 10%, +0.19, 1.22, 14.6% | -0.19, 0.74, 34.6% |
| 3 M5 swing before the break | the M5 swing low the breakout started from | $9.05 / $3.72 | 268, 30%, +0.14, 1.15, 5.9% | -0.04, 0.92, 15.5% |
| 4 Widest of 1 and 2 | lower of retest low and zone edge | $3.02 / $1.63 | 324, 12%, +0.05, 1.06, 15.1% | -0.14, 0.82, 31.7% |

- The invalidation areas on M1/M5 sit only $1-3 away on gold: about 9 in 10 trades are wicked out and costs
  take a big share of each loss, so drawdowns are large even at 0.25% risk.
- The M5 swing before the break is the best invalidation choice but still worse than the original fixed ~$10 stop.
- Conclusion: the old "$10 fallback" works because it is wider than the structure, not because of the structure.

### Swing stop with a minimum distance, and a volatility stop (ATR of H1)
| Stop | Train: trades, avg R, PF, DD | 2023-24: trades, avg R, PF, DD |
|---|---|---|
| Original (~$10 fixed) | 298, +0.24, 1.36, 4.7% | 472, +0.05, 1.13, 3.2% |
| M5 swing, at least 0.5 x ATR(H1) | 267, +0.14, 1.16, 6.0% | 536, +0.01, 1.00, 13.6% |
| M5 swing, at least 0.75 x ATR(H1) | 262, +0.13, 1.18, 4.7% | 525, +0.01, 0.99, 13.7% |
| M5 swing, at least 1.0 x ATR(H1) | 245, +0.13, 1.19, 4.7% | 517, +0.02, 1.02, 11.7% |
| 0.5 x ATR(H1) | 308, -0.04, 0.92, 15.2% | 564, -0.01, 0.97, 21.9% |
| 0.75 x ATR(H1) | 282, +0.09, 1.11, 6.2% | 539, +0.00, 0.99, 18.8% |
| 1.0 x ATR(H1) | 257, +0.12, 1.17, 4.9% | 521, +0.02, 1.00, 14.9% |

- None beats the original fixed ~$10 stop in either period. In 2023-24 every stop choice is about break-even:
  the V6.1 entry itself carries little or no edge there.

## Continuation, exhaustion and reconfirmation add-ons (owner 7 Dec 2026), gold, 0.25% risk
- **CONT** (continuation): H1 and M15 trend agree; M5 EMA20 beyond EMA50; the prior M5 bar pulled back to EMA20,
  closes held EMA50; this M5 bar closes past the prior bar's high (buy) -> market; stop below the 6-bar low + buffer.
- **EXH** (exhaustion): within 4 h, 3+ pushes (rising swing highs for an up-move), extreme at least 2 x ATR(M5) from
  EMA50(M5), extreme within the last 12 bars, then an M5 close back through the last swing -> trade the other way;
  stop beyond the extreme + buffer.
- **Exhaustion exit** (option): close an open trade when its own move shows exhaustion.
- **Add-on** (option, test only): a new market signal in the same direction opens another trade only if every open
  trade is at least 0.5R in profit (never adds to losers); total open risk stays under the 1% hard cap.
- Runs below: trades left open (stop or 16:55 NY), no daily trade cap, no two-loss lock (test only).

| Run | Train Jan 2025-Jun 2026: trades/day, avg R, PF, DD | 2023-24: trades/day, avg R, PF, DD |
|---|---|---|
| CONT, 2R | 1.8, -0.07, 0.92, 9.5% | 1.8, -0.12, 0.82, 26.7% |
| EXH, 2R | 1.8, -0.06, 0.90, 11.6% | 1.7, -0.07, 0.90, 19.5% |
| CONT left open | 1.5, +0.11, 1.14, 12.0% | 1.6, +0.05, 1.05, 23.8% |
| EXH left open | 1.6, +0.15, 1.20, 9.2% | 1.7, +0.04, 1.04, 22.0% |
| V6.1 focus + exhaustion exit | 0.9, +0.06, 1.15, 5.6% | 1.1, +0.02, 1.06, 3.3% |
| V6.1 + CONT + EXH, one trade at a time | 2.7, +0.14, 1.20, 11.3% | 2.7, -0.00, 0.99, 24.8% |
| same, up to 2 trades (add-ons) | 3.8, +0.15, 1.20, 10.9% | 3.7, -0.04, 0.94, 38.9% |
| same, up to 4 trades (add-ons) | 4.4, +0.16, 1.22, 12.1% | 4.1, -0.03, 0.93, 39.1% |

- 3-4+ trades a day is reached with add-ons, but the combined scalper only makes money in 2025-26; in 2023-24 it is
  break-even with a large drawdown. Add-ons themselves averaged better than first entries in most cases
  (e.g. V6.1 add-ons +0.29R / +0.20R in 2023-24), but CONT add-ons lost in 2023-24.
- Exhaustion exit cuts V6.1's results (+0.24R -> +0.06R): it closes winners early.
- Known small bug: 1 trade per run is credited to "BG" (strategy id missing at close); does not change totals.

## TCE scalper (V6.1) + TP1/breakeven + profit add-ons (owner 7 Dec 2026), gold, 0.25% risk, left open
TP1 = close 50% at 1R, then stop to entry + spread; the rest runs (stop or 16:55 NY). Add-ons = up to 3 trades,
a new V6.1 signal in the same direction only when every open trade is >= 0.5R in profit. No daily cap / loss lock (test).

| Version | Train: trades/day, avg R, PF, DD | 2023-24: trades/day, avg R, PF, DD |
|---|---|---|
| Base | 0.8, +0.26, 1.39, 4.7% (PASS) | 0.9, +0.05, 1.12, 3.2% |
| + TP1 50% at 1R + breakeven | 0.8, +0.04, 1.10, 4.9% | 0.9, +0.02, 1.05, 2.6% |
| + add-ons (max 3) | 0.9, +0.24, 1.36, 5.9% (PASS) | 1.1, +0.04, 1.10, 5.1% |
| + TP1 + add-ons | 0.9, +0.05, 1.11, 4.9% | 1.1, +0.02, 1.06, 3.3% |

- TP1 hit on 120 of 313 trades, but it removes most of the profit: V6.1 makes its money from a few trades that run far.
- Add-ons fired 59 / 98 times: a few more trades, about the same result.
- The TCE scalper alone gives about 1 trade a day.

### Move every stop to breakeven after 30-50 pips (owner 7 Dec 2026)
Setup: V6.1 + CONT + EXH, up to 4 trades (profit add-ons), left open, 0.25% risk. When price is N pips (gold pip
$0.10) past the FIRST entry (or the average entry), every open trade's stop moves to that entry + spread.

| Breakeven | Train: trades, avg R, PF, DD | 2023-24: trades, avg R, PF, DD |
|---|---|---|
| none | 1718, +0.16, 1.22, 12.1% | 2113, -0.03, 0.93, 39.1% |
| 30 pips, first entry | 2384, -0.00, 1.00, 26.1% | 2587, -0.04, 0.87, 39.2% |
| 40 pips, first entry | 2264, -0.00, 0.98, 20.4% | 2440, -0.04, 0.90, 40.0% |
| 50 pips, first entry | 2190, +0.03, 1.05, 15.8% | 2344, -0.03, 0.94, 35.8% |
| 30 pips, average entry | 2412, -0.01, 0.97, 26.5% | 2632, -0.04, 0.89, 35.7% |
| 50 pips, average entry | 2160, -0.03, 0.91, 21.7% | 2360, -0.03, 0.93, 34.9% |

- On gold, 30-50 pips ($3-5) is normal noise: trades are stopped at breakeven and then the move goes on without
  them. Same finding as the V18 test. Breakeven stays off.

## Owner's layering on the TCE scalper (owner 7 Dec 2026), gold, 0.25% total risk, left open
Owner's rules: first entry E, stop S ($10 = 100 pips); a layer every 40 pips AGAINST (E-4, E-8 -> 3 entries before
the stop); the 0.25% is SPLIT across all planned entries (full stop = 0.25%). After layers, price back to E then back
to layer 1 -> close all ("cut"). Price N pips past E -> every stop to E (locks the layers' profit). R = whole basket risk.

| Version | Train: trades, win %, avg R, PF, DD | 2023-24: trades, win %, avg R, PF, DD |
|---|---|---|
| No layering (base) | 301, 29%, +0.26, 1.39, 4.7% | 478, 42%, +0.05, 1.12, 3.2% |
| Layers + cut, no BE | 307, 26%, +0.04, 1.06, 4.4% | 497, 40%, +0.04, 1.14, 2.2% |
| Layers + cut + BE at 30 pips | 336, 23%, +0.04, 1.16, 4.1% | 562, 30%, +0.00, 1.02, 3.1% |
| Layers + cut + BE at 40 pips | 330, 26%, +0.03, 1.09, 4.2% | 546, 32%, -0.00, 0.99, 3.0% |
| Layers + cut + BE at 50 pips | 320, 26%, +0.04, 1.13, 4.2% | 538, 35%, +0.00, 1.01, 2.7% |
| Layers + cut + BE 50 only if layered | 311, 38%, +0.07, 1.16, 4.2% | 504, 47%, +0.06, 1.20, 2.2% |
| Layers + BE 50, no cut | 317, 29%, +0.11, 1.34, 4.2% | 525, 39%, +0.04, 1.17, 2.1% |

- Train run "no BE": 332 layers filled, 103 cuts. "BE 50": 236 layers, 45 cuts, 167 breakevens.
- Layering lowers drawdown and wins more often, but each basket earns less: the winners that run far rarely fill a
  layer, so they carry only about a third of the size. Best layered version on both periods: BE at 50 pips only
  when a layer filled (+0.07R / +0.06R); still below the base in 2025-26 and above it in 2023-24.

### Option 3 (owner): first entry at FULL risk, smaller layers on top
First entry = 0.25%; each layer = 0.5x (or 1x) the first entry's lots; the whole basket's worst case stays <= 0.5%.
R here = the FIRST entry's risk (comparable with the no-layering base).

| Version | Train: trades, avg R, PF, DD | 2023-24: trades, avg R, PF, DD |
|---|---|---|
| No layering (base) | 301, +0.26, 1.39, 4.7% | 478, +0.05, 1.12, 3.2% |
| Half layers, BE 50 only if layered, cut | 314, +0.15, 1.28, 6.5% | 504, +0.08, 1.18, 3.7% |
| Full-size layers, same | 318, +0.11, 1.18, 7.5% | 504, +0.11, 1.20, 4.3% |
| Half layers, cut, no BE | 310, +0.12, 1.19, 6.5% | 497, +0.06, 1.12, 4.1% |
| Half layers, BE 50, no cut | 323, +0.15, 1.31, 6.9% | 525, +0.05, 1.13, 3.2% |

- Option 3 keeps more of the big winners than the split-risk version and is the most even across both periods,
  but 2025-26 is still below the no-layering base and drawdown goes over 6%.

## Money-at-risk input (owner 7 Dec 2026): `InpRiskMoney`
The owner types the money they accept to lose on one setup. The EA sizes the first entry and the layers so the
whole basket (every layer filled, stop hit) loses at most that amount; it drops layers if they do not fit, and
leaves the setup (logs "too small for the minimum lot") if even one minimum lot does not fit. Capped by the 1% hard cap.
Gold, $10 stop, $10,000 test account, half-size layers every 40 pips (train):

| Amount | How the EA sized most setups | Trades | PF | DD |
|---|---|---|---|---|
| $50 | first 0.03 lots + 2 layers of 0.01 (worst case avg $39.6, max $49.8) | 318 | 1.23 | 9.5% |
| $25 | first 0.02 lots, no layer fits (max $24.9) | 301 | 1.40 | 4.5% |
| $12 | first 0.01 lots, no layer; 8 setups left | 298 | 1.31 | 2.5% |
| $5 | every setup left: below one minimum lot with a $10 stop | 0 | - | - |

## One-time holdout: no layering vs option 3 (8 Dec 2026)

Holdout 2026.07.01–2026.11.30, real ticks (Model 4), run once per candidate, owner asked for BOTH.

| Run | Trades | Win % | Avg net R | PF | Max DD | 5.8 check |
|---|---|---|---|---|---|---|
| V61T_BASE (no layering) | 96 | 20.8 | +0.21 | 1.30 (just under 1.3) | 3.9% | FAIL |
| LYF_H_BE50LO (option 3 layering) | 98 | 33.7 | +0.51 | 1.79 | 4.0% | PASS |

Across all three periods option 3: train +0.15R PF 1.28 (DD 6.5%), 2023-24 +0.08R PF 1.18, holdout +0.51R PF 1.79.
It passes the holdout only. The train DD is above 6% and 2023-24 is weak, so it is not a proven edge.
Layering adds to a losing trade: it stays TEST ONLY and is never used live.
No profitability claim. Next: forward-test on demo in the Strategy Tester as new months arrive, and re-check 2023-24.

## Owner's 10-15% drawdown limit (8 Dec 2026)

New EA inputs: `InpDDHalvePct=10` (risk per setup halved while equity is 10%+ below its peak, full again once back above) and
`InpDDStopPct=15` (no new setups at 15% below peak; also the 5.8 check DD limit, was 6%).
Re-run at 0.25% risk: results identical (DD never reached 10%); only the verdict rule changed.

At the full rulebook 0.5% risk (train / 2023-24, holdout NOT re-used):

| Run | Period | Trades | Avg R | PF | Max DD | Check |
|---|---|---|---|---|---|---|
| V61T_R50 (no layering) | train | 301 | +0.26 | 1.32 | 10.4% | PASS |
| V61T_R50 | 2023-24 | 477 | +0.05 | 1.10 | 7.3% | FAIL |
| LYF_H_R50 (option 3, basket cap 1%) | train | 318 | +0.12 | 1.18 | 12.2% | FAIL |
| LYF_H_R50 | 2023-24 | 503 | +0.08 | 1.16 | 8.3% | FAIL |

Doubling risk roughly doubles the drawdown; the edge per trade stays the same (slightly lower once the 10% halving kicks in).
The extra drawdown room buys bigger money swings, not a better strategy. No profitability claim.

## Edge search for the TCE scalper (8 Dec 2026)

Method: new research input `InpV61FeatLog` writes a FEAT line (market context, direction-signed) at every V61 entry:
hour, weekday, H1/M15/H4/D1 bias, distance from H1 EMA50/100, H1 EMA slope, ATR(H1), volatility ratio ATR14/ATR100 (H1),
move from the daily open, position in yesterday's range, day range used, M5 stretch, impulse size, zone age, stop, engulf/CHOCH, spread.
`mt5/tools/feat-edge.py` joins FEAT to results. Three periods: 2025-26 (train), 2023-24, 2021-22 (new). Baseline V61T_BASE: +0.26R / +0.05R / -0.02R.

What held in ALL three periods:
- **Gold moving faster than usual** (ATR14 H1 >= ATR100 H1): +0.63R / 0.00R / +0.12R. Quiet markets are where the losses are.
- **Before 13:00 UTC** (Asia + London; NY afternoon adds nothing): +0.41R / +0.13R / -0.04R.
- Together the best and most stable. Hour slices, daily bias, EMA distance etc. flipped sign between periods: not used.

New inputs: `InpV61VolMin` (1.0) and `InpV61LastHourUtc` (13). Real EA runs (filter changes which trades follow which):

| Run | 2025-26 | 2023-24 | 2021-22 | Holdout Jul-Nov 2026 (used once) |
|---|---|---|---|---|
| V61T_BASE (no filter) | 301 tr, +0.26R, PF 1.39 | 478, +0.05R, PF 1.12 | 499, -0.02R, PF 0.95 | 96, +0.21R, PF 1.30 |
| **V61E** (filter, no layering) | 80, +0.97R, PF 2.44, DD 4.8% | 108, +0.10R, PF 1.20 | 117, +0.20R, PF 1.44 | 23, +1.08R, PF 2.47, DD 1.7% |
| **LYF_E** (filter + option 3) | 83, +0.90R, PF 2.69 | 109, +0.26R, PF 1.51 | 119, +0.15R, PF 1.29 | 23, +1.67R, PF 3.09, DD 2.2% |
| V61E_V (volatility only) | 134, +0.57R, PF 1.95 | 241, +0.02R, PF 1.07 | 263, +0.10R, PF 1.33 | not run |

Holdout "FAIL" is only the 60-trade minimum (23 trades). First version positive in every period tested.
Cost: ~0.2 trades a day (about 1 a week), down from ~0.8. Small samples (23-120 trades per period); the
2021-22 period was used for discovery too, so only the holdout is truly unseen. No profitability claim.
Next: more trades with the same filter (add CONT add-ons / other symbols), forward-check new months.

## More trades without losing the edge (8 Dec 2026)

Owner: "not even 1 trade per day". All runs below use the edge filter (E = ATR ratio >= 1 + before 13:00 UTC) unless marked.
Cells: trades, avg net R, PF. 2021-22 | 2023-24 | 2025-26 (train).

| Idea | Run | 2021-22 | 2023-24 | 2025-26 |
|---|---|---|---|---|
| filter now | V61E | 117, +0.20, 1.44 | 108, +0.10, 1.20 | 80, +0.97, 2.44 |
| 1 volatility only | V61E_V | 263, +0.10, 1.33 | 241, +0.02, 1.07 | 134, +0.57, 1.95 |
| 2 several trades at once | E_MP3 | 156, +0.17, 1.36 | 147, +0.06, 1.11 | 93, +0.93, 2.38 |
| 3 CONT add-ons (filtered) | E_CONTA | 129, +0.19, 1.38 | 127, +0.06, 1.11 | 100, +0.97, 2.37 |
| 3b CONT standalone | E_CONTS | 248, +0.08, 1.08 | 246, -0.15, 0.72 | 216, +0.37, 1.44 |
| longer retest wait | E_LONG | 124, +0.24, 1.53 | 103, +0.15, 1.29 | 82, +0.92, 2.35 |
| 5 silver (scaled $ params) | XAG_E | 86, -0.38, 0.61 | 96, -0.41, 0.52 | 77, -0.29, 0.65 |
| **4 three M5 levels** (`InpV61Levels=3`) | E_L3 | 159, +0.23, 1.52 | 152, +0.18, 1.35 | 119, +0.87, 2.15 |
| 4 five M5 levels | E_L5 | 173, +0.22, 1.50 | 173, +0.18, 1.36 | 133, +0.71, 1.97 |
| 4 no filter, three levels | L3 | 590, +0.02, 1.04 | 583, +0.10, 1.23 | 414, +0.35, 1.48 |
| **M15 + H1 swing levels** (`InpV61Htf=2`) | E_HTF2 | 148, +0.18, 1.39 | 141, +0.16, 1.32 | 107, +0.94, 2.20 |
| M15 only | E_HTF1 | 135, +0.18, 1.38 | 129, +0.16, 1.31 | 96, +1.05, 2.38 |
| M5 break must also break M15/H1 (`InpV61HtfConfirm`) | E_HCONF | 51, +0.23, 1.51 | 42, +0.09, 1.18 | 30, +0.23, 1.32 |
| **3 M5 levels + M15 + H1 levels** | E_L3HTF2 | 170, +0.22, 1.48 | 166, +0.17, 1.34 | 131, +0.78, 2.02 |

`L1_REG` (Levels=1) reproduces V61T_BASE exactly (regression check).
Winner: **E_L3HTF2** — the most trades that still passes 5.8 in all three periods. Holdout (Jul-Nov 2026, used once):
30 trades, +0.59R, PF 1.63, DD 2.1% (FAIL only on the 60-trade minimum). ~1.7 trades a week on gold.
Dropped: standalone CONT, silver, the "must also break M15/H1" rule. No profitability claim.

## Funnel, 8 confirmations, scalp TP, TP1-TP4 ladder, relaxed filter (8 Dec 2026)

**Funnel** (`InpV61Funnel`, E_L3HTF2, 2025-26, per day): ~11 levels broken; 4.8 retests with no M1 engulfing/CHOCH;
3.4 never retested; 0.9 never left the zone; 1.7 triggers; filters remove ~1.5 (after 13:00 0.8, too quiet 0.7); 0.3 trades.
H1 and M15 disagree on ~30% of M5 bars (no direction). Fixes tested (trades 21-22/23-24/25-26, PF):
looser trigger F_TRIG 196/208/198 1.29/1.26/1.42; H1-only F_H1 236/234/180 1.30/1.12/1.89; 90-min retest F_RET90 181/178/138 1.45/1.19/1.93;
all F_ALL 276/287/277 1.13/1.11/1.63 — more trades, less total profit.

**8 M1 confirmations** (`InpV61Confirm` bitmask, any one fires; each alone, trades / PF 21-22, 23-24, 25-26):
1 engulfing 160/154/124 1.43/1.33/1.99 (best) | 2 CHOCH 89/97/43 1.73/1.13/1.94 | 4 pin bar 174/185/148 1.31/1.22/1.59 |
8 sweep & reclaim 170/196/171 1.42/1.17/1.21 | 16 inside-bar breakout 69/83/50 1.50/1.12/2.07 | 32 star 89/95/65 1.84/1.22/1.76 |
64 tweezer 158/180/134 1.19/1.16/1.43 (weakest) | 128 momentum 173/178/146 1.33/1.24/1.90 | all 255: 208/236/237 1.24/1.15/1.54.
Best four (163 = engulfing + CHOCH + star + momentum) CF163: 186/198/171, PF 1.39/1.25/1.95.

**Scalp TP (max 300 pips, flat 16:55 NY)**: SC300_E PF 1.43/1.30/1.63, DD ~3% (vs ~7% left open); TP 150 pips is mostly blocked
by the 1.5R rulebook minimum with a ~100-pip stop. **TP1-TP4 ladder** (`InpTPL1..3`, 25% each, TP4 = 300):
75/150/225/300 no BE 1.39/1.27/1.56; BE after TP2 1.44/1.22/1.86 DD 2.1%; BE after TP1 1.36/1.21/2.00 DD 1.5%; trail 1.37/1.16/1.87.
Ladder does not add trades; BE after TP2 matches a plain 300-pip TP with a smaller drawdown.

**Relaxed filter** (CF163, `InpV61LastHourUtc` / `InpV61VolMin`), trades/day and PF 21-22/23-24/25-26:
| Run | per day | PF | 
|---|---|---|
| 13:00, 1.00 (CF163) | ~0.4 | 1.39/1.25/1.95 |
| 14:00, 0.95 RX14_95 | ~0.5 | 1.41/1.21/1.66 |
| 16:00, 0.95 RX16_95 | ~0.6 | 1.41/1.16/1.63 |
| none, 1.00 RX24_100 | ~0.8 | 1.20/1.15/1.56 |
| none, 0.95 RX24_95 | ~0.9 | 1.20/1.07/1.35 |
Scalp versions (RXS*) are a little weaker. Holdout (used once each): RX16_95 left open 69 trades (~0.65/day), +0.25R, PF 1.30, DD 4.3%;
RXS16_95 300-pip scalp 75 trades, -0.07R, PF 0.89 (lost). No profitability claim.

## Scalp test round (8 Dec 2026) — PAUSED, nothing run yet
- Built: `InpBasketTPPips` (TEST ONLY): close the whole basket when price is N pips past the first entry. 100-pip stop = `InpV61MinStop/MaxStop/FallStop = 10`.
- 8 runs added in `mt5/run-core.ps1`: `SP_{H1|HM}_{L|N}_{B|T}` (H1-only vs H1+M15 bias · layering on/off · basket +50 pips vs TP ladder 50/100/200/300 with BE after TP2). NY kept (no time cut), vol filter 0.95, 3 levels + M15/H1, confirmations 163.
- Stopped by the owner before any finished. Resume with:
  `.\run-core.ps1 -Periods train -TrainModel 4 -TrainLabel scalp -Only SP_H1_L_B,SP_H1_L_T,SP_H1_N_B,SP_H1_N_T,SP_HM_L_B,SP_HM_L_T,SP_HM_N_B,SP_HM_N_T`
- Then: best 2 on 2021-22 and 2023-24, then holdout once. Pass mark: profit after costs in all periods, PF ≥ 1.3, ≥ 4 trades/day, DD < 15%.
