# Brad Goh rules: screening list (7 Dec 2026)

**For the owner to screen.** Mark each rule **K** (keep), **D** (drop) or **C** (change, and say how).
Nothing here is built or tested until it is screened. Gold (XAUUSD) first.

How to read the columns:
- **Src**: where the rule comes from. **T** = real transcript (strong). **S** = AI summary (may be wrong). Ep = Market Mechanics episode; "Gold", "Sniper", "Liq" = his other videos (list at the bottom).
- **Robot**: Y = a robot can follow it exactly; P = partly (we must pick a number); N = human only.
- **Now**: what our test robot already does. **Yes** = already in; **Test** = a switch exists, tested in V6-V20; blank = not built.
- **Your call**: fill in K / D / C.

His claimed results are marketing, not evidence. Two outside backtests of his simplest versions lost money (see the end).

## A. Market structure
| # | Rule | Src | Robot | Now | Your call |
|---|---|---|---|---|---|
| A1 | Uptrend = higher highs + higher lows; downtrend = lower highs + lower lows; otherwise range | Ep2, Ep5 S | Y | Yes | |
| A2 | A break of structure counts only when a candle **body closes** past the level; a wick does not | Ep5 S, 10-yrs T | Y | Yes | |
| A3 | The trend flips only when the **strong** swing (the one that caused the last break) is broken with a close | Ep5 S | Y | | |
| A4 | Internal structure (inside the swing range) can shift first: treat it as an early warning only | Ep5 S | Y | Test (bias agree) | |
| A5 | After a break of structure, expect a pullback; don't buy into the expansion leg | Ep2, Ep5 S, Ep20 T | Y | | |
| A6 | Swing range = from the swing that caused the last break to where the pullback started; ignore price outside it | Ep15 T, Liq T | Y | Test (PD) | |

## B. Direction (bias)
| # | Rule | Src | Robot | Now | Your call |
|---|---|---|---|---|---|
| B1 | Bias from 4H (and Daily); 5M is for entries only and never sets the bias | Ep15 T | Y | Yes | |
| B2 | Trade only with the 4H trend; never against both the higher and lower timeframe | Ep15 T, Ep20 T | Y | Yes | |
| B3 | Higher and lower timeframe trends must agree, otherwise no trade (A+ box 1) | Ep25 T | Y | Test | |
| B4 | Gold scalping: 15M and 1H trend must agree | Gold T | Y | | |
| B5 | A bias needs a reason and an invalidation level; no invalidation level = no bias | Ep15 T | Y | | |
| B6 | The bias is wrong only on a close **and hold** through the key level (not a wick); don't flip every candle | Ep15 T | P (what is "hold"? e.g. a 4H close) | | |
| B7 | Premium/discount: Fibonacci on the swing range; buy only below 50%, sell only above 50% | Ep8 S, Ep15 T | Y | Test | |
| B8 | Near the 50% middle: stay out or cut size | Ep15 T | P (how wide is "near"?) | | |
| B9 | Counter-trend = pullback trades only; reversals only at deep premium/discount | Ep15 T | P | | |
| B10 | Unclear structure, or liquidity on both sides and no intent: stand aside | Liq T | P | | |

## C. Zones
| # | Rule | Src | Robot | Now | Your call |
|---|---|---|---|---|---|
| C1 | Supply/demand zone = where a strong one-sided move left a consolidation | Ep7 S | P | Test (V10) | |
| C2 | Draw the zone as the full consolidation range **or** the pivot candle only; pick one and keep it (he uses full range) | Ep7 S, Sniper T | Y | | |
| C3 | A zone is used up ("mitigated") once price returns to at least its 50%; fresh zones only | Ep7 S, OB S | Y | Test (V10) | |
| C4 | Order block = last opposite candle before the move; the move must sweep a prior high/low, leave an FVG and break structure | Ep10 S, OB S | Y | Yes (simpler) | |
| C5 | FVG = 3-candle gap (candle 1 high below candle 3 low for bullish); overlapping candles = no FVG | Ep9 S, Sniper T | Y | Yes | |
| C6 | If an FVG sits between price and the order block, expect the FVG to fill first | Ep10 S | P | | |
| C7 | Best grade: an FVG inside the order block. A lone FVG is for scalps only | Sniper T | Y | | |
| C8 | Buy only demand zones in discount; sell only supply zones in premium | Ep8 S | Y | Test | |
| C9 | Zones that broke swing (higher-timeframe) structure beat zones that broke only internal structure | S&D S | Y | | |
| C10 | Slow, choppy drift into a zone is a trap; want an impulsive reaction | S&D S | P | | |
| C11 | Flip zone = an opposing zone price reacted from but failed to hold; its failure caused the 5M shift | Ep18 T | P | | |
| C12 | Zone must be with the immediate trend; better if it swept liquidity and has liquidity resting nearby; price must be **inside** it | Ep25 T | P | | |

## D. Liquidity
| # | Rule | Src | Robot | Now | Your call |
|---|---|---|---|---|---|
| D1 | Liquidity sits above swing highs, below swing lows, at equal highs/lows | Ep2 S, Ep13 S | Y | Yes | |
| D2 | Map the previous day high/low, equal highs/lows (2-3 touches) and London/NY session highs/lows | Ep15 T, Liq T | Y | | |
| D3 | **No sweep, no trade**: a sweep must happen before entry; entering at the zone before the sweep gets stopped | Ep13 S, Ep20 T, Gold T | Y | Yes | |
| D4 | After the sweep, price must leave the level with displacement (strong candles) | Liq T, Sniper T | P (e.g. body > 1x ATR) | | |
| D5 | Equal highs/lows alone are not a reason to trade | Liq T | Y | | |
| D6 | Internal liquidity is usually taken before external | Liq T | P | | |

## E. Entry
| # | Rule | Src | Robot | Now | Your call |
|---|---|---|---|---|---|
| E1 | Timeframes (day trading): 4H bias, 15M zone, 5M confirm, 1M finer entry | Ep18 T | Y | Yes | |
| E2 | Drop to the lower timeframe only after price reaches the 15M zone | Ep18 T | Y | Yes | |
| E3 | Confirm: after the sweep, 5M breaks the last lower high (buy) / last higher low (sell) | Ep15 T, Ep25 T | Y | Yes | |
| E4 | No 5M swing to break? Drop to 1M and use its internal break | Ep20 T | Y | | |
| E5 | **Model 1, Flip entry**: limit at the flip zone after the 5M shift | Ep18 T | Y | | |
| E6 | **Model 2, Market-shift entry**: limit in the 5M zone that caused the break | Ep18 T | Y | Yes | |
| E7 | Aggressive: enter right after the sweep (or one more candle in your direction); or as soon as price touches the zone | Gold T, Ep7 S | Y | Test (V3) | |
| E8 | Sniper: enter in the FVG (or the OB if no FVG) on the return | Sniper T | Y | | |
| E9 | False shift: if price breaks the high, then turns and takes the low, the setup is void | Ep18 T | Y | Yes | |
| E10 | No chasing: wait for price to come back to the zone | Ep9 S, Ep20 T | Y | Yes | |
| E11 | Only planned trades: written if-then rules before the open; if not planned, skip | Ep22 T | Y | Yes | |

## F. Stop loss
| # | Rule | Src | Robot | Now | Your call |
|---|---|---|---|---|---|
| F1 | First choice: beyond the protected high/low (the swing that swept liquidity) | Ep20 T, Gold T | Y | Yes | |
| F2 | Otherwise: a few pips beyond the zone (never on its edge); pick whichever gives the better R | Ep20 T | Y | Test (V4 nearer) | |
| F3 | Tighter option: beyond the entry candle, only if that candle swept liquidity | Sniper T | Y | | |
| F4 | The stop is fixed before entry and never widened | Ep22 T | Y | Yes | |
| F5 | Gold: don't use a stop that is too tight (gold sweeps fast) | Gold T | P (we saw this: 76% full stops) | Test (V14-17) | |

## G. Target and trade management
| # | Rule | Src | Robot | Now | Your call |
|---|---|---|---|---|---|
| G1 | Beginners: fixed 2R target | Ep18 T, Ep25 T, Sniper T | Y | Test | |
| G2 | Or: the next opposing zone / swing on the entry timeframe or one above; at least 1:2 | Ep20 T | Y | Yes | |
| G3 | Gold scalp target: nearest 15M swing | Gold T | Y | | |
| G4 | One target only: previous day high/low, next opposing zone, or an open FVG | Ep15 T | Y | | |
| G5 | Skip if the trade offers less than 2R | Ep25 T | Y | Test (V7) | |
| G6 | Partials: start 90/10 and adjust from your own data (only mention found) | 10-yrs T | P | Test (V18) | |
| G7 | **Breakeven, trailing stops, layering: not taught** in any episode we could read | - | - | Test (V18, your rule) | |

## H. Time
| # | Rule | Src | Robot | Now | Your call |
|---|---|---|---|---|---|
| H1 | A+ trades: London window only, about 07:00-10:00 UTC (he says 3-6 pm or 5-6 pm Singapore) | Ep25 T | Y | Test (V6) | |
| H2 | Pick one session (London or New York); no all-day trading; Asia not for beginners | Ep3 S | Y | | |
| H3 | Have orders in before the London/NY open | 10-yrs T | P | | |
| H4 | Set a session ceiling before you start (e.g. 2 hours, 3 trades or +2-3%), then stop | Ep22 T | Y | | |

## I. Risk and discipline
| # | Rule | Src | Robot | Now | Your call |
|---|---|---|---|---|---|
| I1 | Fixed risk per trade: 1% default, 0.5% or 0.25% fine | Ep21 T | Y | Yes (0.5% rulebook) | |
| I2 | Optional: A setup 0.5%, A+ setup 1% | Ep25 T | Y | | |
| I3 | Never change size after wins or losses | Ep21 T, Ep0 S | Y | Yes | |
| I4 | Lots = (account x risk %) / stop distance | Ep21 T | Y | Yes | |
| I5 | Daily loss limit 2-3%, then stop for the day | Ep21 T | Y | Yes (2%) | |
| I6 | Max 3 trades a day, win or lose (2 also fine) | Ep21 T | Y | Yes | |
| I7 | Daily profit cap 5-10%, then stop | Ep21 T | Y | | |
| I8 | Drawdown 5-10%: cut size or pause; open risk at most about 5% | Ep21 T | Y | | |
| I9 | After any loss: no new trade for at least 10 minutes, never on the next candle | Ep22 T | Y | | |
| I10 | After a limit is hit: stop, journal, no revenge trades | Ep21 T, Ep15 T | Y | Yes (lock) | |
| I11 | Journal every trade the same day (P&L, screenshots, plan followed?, emotions) | Ep23 S | P (robot logs it) | Yes (log) | |
| I12 | End-of-day review: P&L, win rate, rules broken, one focus for tomorrow | Ep24 S | P | | |

## K. News, prop firm and process (Ep 26-33, all real transcripts)
| # | Rule | Src | Robot | Now | Your call |
|---|---|---|---|---|---|
| K1 | Default: don't trade high-impact news. Only red-folder events for the currencies you trade (NFP, FOMC, CPI...) | Ep30 T | Y | Yes (news block) | |
| K2 | No new trades from 15 min before to 15 min after the release; then wait 30-60 min for things to settle | Ep30 T, Ep31 T | Y | Partly (15 min before, to first M5 close after) | |
| K3 | Already in a trade before news: you may close part or move stop to breakeven; never widen the stop | Ep30 T | Y | | |
| K4 | Experienced only: trade after the spike, after a sweep + structure shift + return to the zone | Ep30 T | P | | |
| K5 | Prop accounts that ban news holding: close before the release | Ep30 T | Y | | |
| K6 | Risk: 0.5% default; 1% only on an A+ setup; never more than 1% | Ep31 T | Y | Yes (0.5%) | |
| K7 | Max trades a day: 3 (intraday) to 5 (scalpers) | Ep31 T | Y | Yes (3) | |
| K8 | Own daily-loss stop below the firm's: he uses 2% (4% at most when the firm allows 5%) | Ep31 T | Y | Yes (2%) | |
| K9 | Daily profit stop: +1% (3-5% if aggressive), then stop for the day | Ep31 T | Y | | |
| K10 | Trading window = your best session from your own data; his is London 07:00-10:00 UTC | Ep31 T, Ep27 T | Y | Test (V6) | |
| K11 | After a loss: at least 3 minutes away (10 min in Ep22) before the next trade | Ep29 T | Y | | |
| K12 | When in profit: breakeven or first partial only; no early exit unless invalidated or structure flips | Ep29 T | Y | Test (V18) | |
| K13 | Change rules only after 100 trades or 3 months; at most 1-3 changes a quarter; re-test after every change | Ep26 T, Ep27 T | Y | Yes (weekly edit lock) | |
| K14 | Weekly report: win rate, net R, average win/loss R, max drawdown, % of trades that followed the plan | Ep26 T | Y | | |
| K15 | Fix-it rules: high win rate but low R -> stop exiting early; low win rate but high R -> A+ only | Ep27 T | P | | |
| K16 | Keep the same risk through losing streaks; 10 losses in a row does not prove the plan is broken | Ep32 T | Y | Yes | |

## L. The 7 missing episodes (6, 11, 12, 14, 16, 17, 19), real transcripts read 7 Dec 2026
| # | Rule | Src | Robot | Now | Your call |
|---|---|---|---|---|---|
| L1 | **Ep17 plan**: 4H trend -> 4H swing range from the last break -> Fibonacci 0/0.5/1, sell only premium, buy only discount | Ep17 T | Y | Yes (RYTHMX_Core BG) | |
| L2 | Point of interest = 4H zone in the range (whole consolidation or the pivot candle); prefer the most extreme; drop zones near 50% or already broken | Ep17 T | Y | Yes | |
| L3 | Don't look at lower timeframes until a 4H zone is touched; entry on 15M (1H as middle step) | Ep17 T, Ep11 T | Y | Yes | |
| L4 | Trigger = liquidity sweep (ideally two highs/lows) + market shift (break of the last lower high / higher low) | Ep17 T | Y | Yes | |
| L5 | Aggressive: enter on the candle after the sweep. Conservative: limit in the 15M zone that caused the shift | Ep17 T | Y | Yes (conservative) | |
| L6 | Stop a few pips beyond the entry zone or swing; target the nearest opposing 15M zone/low; set and forget (no partials, no moving the stop) | Ep17 T | Y | Yes | |
| L7 | Killzones in New York time: Asia 20:00-00:00, **London 02:00-05:00 (his main one)**, New York 07:00-10:00, London close 10:00-12:00 | Ep12 T | Y | Yes | |
| L8 | If the daily trend is up, London often sweeps the Asia high... (sweeps the Asia side against the trend first) | Ep12 T | P | ASW | |
| L9 | One session only; no trigger in the window = no trade | Ep12 T | Y | Yes | |
| L10 | Flip zone valid only if: the opposing zone failed + a candle closes beyond the reaction point + structure breaks | Ep14 T | Y | | |
| L11 | Timeframe sets: day trader 4H/15M/5M; scalper 1H/5M/1M; when unsure follow the higher timeframe | Ep11 T | Y | Yes | |
| L12 | Candles: body > previous = momentum; doji = indecision only, judge by the next candle; engulfing/morning star only with trend + location | Ep6 T | Y | | |
| L13 | Don't trade: middle of nowhere, slow choppy range, **Mondays and Fridays**, **all of December**, last trading day of the month, around news (15-30 min after) | Ep19 T | Y | Yes (Mon/Fri, Dec) | |
| L14 | After 5-10 losses in a row: stop about a week and review | Ep19 T | Y | | |
| L15 | Plan = conditions, valid/invalid setup, stop, target, when to stay out; every checklist box ticked or no trade | Ep16 T | P | Yes | |
| L16 | Never stated anywhere: risk %, stop buffer in pips, exact swing definition, breakeven (he uses none) | - | - | our choice | |

## J. Older / different methods (not his main ICT-style teaching)
| # | Rule | Src | Robot | Your call |
|---|---|---|---|---|
| J1 | Scalp: 1H trend, 5M break of the last higher/lower low, retest + engulfing/long wick, stop past the candle, 2R | Scalp S | Y | |
| J2 | Gold 2022: zone at the start of strong same-colour candles + 8/9 EMA cross + engulfing, wait for retest, stop past zone | Gold-2022 S | Y | |

## The A+ checklist (Ep 25, transcript): all 5 or no trade
1. Higher and lower timeframe agree (B3)
2. Price inside a good zone (C12)
3. Sweep, then structure break (D3 + E3)
4. London window (H1)
5. At least 2R (G5)

## Coverage
All 34 episodes (0-33) are now covered. Real transcripts: 6, 11, 12, 14-22, 25-33. AI summaries only: 0-5, 7-10, 13, 23, 24.
Ep 33 has no trading rules. Breakeven/partials appear only as options (K3, K12), never as a fixed rule.

## Evidence warning
- traderssecondbrain.com replayed his Sniper rules (NQ, 15M, 1%, 2R): lost about 80% over 3 years, 34% wins.
- Same site, his scalping rules (J1) on XAUUSD 5M: lost about 89% over 3 years, 30% wins.
- Our own gold tests (V1-V20) of the core chain: no version passed on untouched data.

## Sources
Ep 15 https://sozai.app/transcript/market-mechanics-daily-bias/ (T) · Ep 18 https://sozai.app/transcript/market-mechanics-entry-models-sniper-entries/ (T) ·
Ep 20 https://sozai.app/transcript/market-mechanics-stop-loss-take-profit/ (T) · Ep 21 https://sozai.app/transcript/market-mechanics-risk-management/ (T) ·
Ep 22 https://sozai.app/transcript/market-mechanics-trading-psychology/ (T) · Ep 25 https://sozai.app/transcript/market-mechanics-ep-25-find-a-plus-setups/ (T) ·
Ep 0-5, 7-10, 13, 23, 24: https://videohighlight.com/v/<id> and https://youtubesummary.com/summary/<id> (S) ·
Liq: https://sozai.app/transcript/identify-liquidity-price-targets/ (T) · Gold: https://sozai.app/transcript/best-gold-scalping-strategy-beginner-pro/ (T) ·
Sniper: https://sozai.app/transcript/combine-liquidity-sweeps-order-blocks-fvgs-sniper-entries/ (T) · 10-yrs: https://sozai.app/transcript/10-years-trading-knowledge-60-minutes/ (T) ·
Scalp: https://videohighlight.com/v/8LQsR7B2vQ0 (S) · Gold-2022: https://readray.ai/en/notes/trading-strategy-20260819/gold-trading-strategy-daily-profit (S) ·
OB / S&D: https://juliachencoding.blogspot.com/2026/06/order-blocks-explained-trade-like-banks.html (S) · Playlist: https://www.youtube.com/playlist?list=PLBYSdC_HMWMrXE0cmstpBbcIN5pLgebEm
