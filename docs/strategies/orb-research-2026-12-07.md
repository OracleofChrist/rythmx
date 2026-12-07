# Opening range breakout (ORB): how it is traded, and the evidence (7 Dec 2026)
Text sources only (no videos played). "TSB" = traderssecondbrain.com, a third party that replays YouTubers' rules
on 3 years of data with costs (independent of the creators, not peer reviewed).

## Variants found
| # | Who | Market | Range | Entry | Stop / target | Independent result |
|---|---|---|---|---|---|---|
| 1 | Zarattini & Aziz (SSRN 4416622) | QQQ/NQ | first 5-min candle after 09:30 NY | market, in the colour of the first candle | other end of candle / 10R or close | mql5 replication 2015-26: ~+0.13R before costs on NQ, ~0R after; negative on SPX, Dow, DAX, FTSE. QuantConnect pre-registered variant failed out of sample |
| 2 | Zarattini, Barbon & Aziz "Stocks in Play" | US stocks | 5-min | breakout, top-20 relative volume | 10% ATR / close | needs a stock scanner; not portable to one pair |
| 3 | Casper / Jesse Rogers | NQ ("any market") | first 5-min candle | close outside, then retest (or FVG) | range middle / 2R | TSB: PF 0.89, lost on all 25 markets; FVG version PF 0.97 |
| 4 | Bull Barbie | NQ | 09:30-09:45 | stop orders, VWAP slope filter | other side / 1R | TSB: PF 1.12, held on 3 of 34 markets |
| 5 | Jdub Trades | NQ | 09:30-09:45 | 5-min close beyond, first 2 h | beyond range / 2R | TSB: PF 1.10, held on 4 of 33 |
| 6 | The Moving Average | NAS100 | first 15-min | break + trend filter | 1.5R | TSB +$21k (filter not read) |
| 7 | London breakouts (Alex Ong, Trade Forex with Paul, Mindfully Trading, Backtrex) | EURUSD, GBPUSD | Asia / pre-London | break of range | various | **all lost**: e.g. GBPUSD -$29k / -$92k, EURUSD -$6k / -$91k; lost on every pair tested |
| 8 | René Balke | XAUUSD | 03:05-06:05 server | buy/sell stop at range edges | 1% of price / time exit (TSB 10R) | TSB: PF 1.40, 50 of 51 variants positive; GMT offset unclear |
| 9 | mql5 blog 777540 | XAUUSD | 03:00-08:00 server | 08:00 stop orders | other side, cap 0.6% / 2.5R, BE at 1.5R, out 21:00 | MT5 real ticks 2023-Sep 2026, two brokers: PF ~1.37, ~715 trades; 2026 out of sample PF 1.61. Range filter 0.30-1.60% of price was key |

## What it means for RYTHMX
- **EURUSD/GBPUSD London ORB: no independent positive evidence.** Every replication lost after costs.
- **Gold time-range breakout (8, 9)** is the only outside-the-US-indices variant with two separate positive tests.
- Retest / FVG / engulfing refinements made results worse in TSB's tests.
- Our own ORB (London 08:00 + NY 09:30, limit at edge, H1 trend): gold train +0.09R PF 1.15, holdout -0.05R PF 0.94 (fail).

## Next to code (proposal)
1. Gold Asian-range -> London breakout with the range-size filter (variant 9; variant 8 as a second setting).
2. First-candle-direction 5-min ORB at the London open on EURUSD/GBPUSD, compared against random direction.
3. 15-min ORB, M5 close confirmation, trend filter, one setting for both pairs.
