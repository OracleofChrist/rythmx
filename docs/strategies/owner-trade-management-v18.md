# Owner's trade management test (V18-V20), 6 Dec 2026

Rules tested (EA switch `InpManage`, off by default): TP1 at 1R closes 50%, rest to TP2 (the normal target);
stop to breakeven (average entry + costs) after 50 pips in favour; one more position every 40 pips against the
first entry until the stop (max 5). Gold: 1 pip = 0.10. All positions together risk the Rulebook 0.5% (split, never added).
1R = the whole planned risk of the trade. Conflicts with "no adding to losers" (competition mode), so it is a test only.

- V18 = V1 + management; V19 = wider stop (1x ATR) + fixed 2R TP2 + management; V20 = wider stop + next-swing TP2 + management.
- Train 2025-01-01..2026-06-30 (1-minute OHLC); holdout 2026-07-01..2026-11-30 (real ticks). Results: `mt5/results/bradgoh-results.csv`.

Holdout (untouched data): every version FAILED section 5.8, all with profit factor below 1.
Best sample, V19 scalper: 64 trades, 15 real wins, 30 breakevens, 19 losses (18 full stops), avg -0.11R, PF 0.61, DD 5.2%.
The "win rate" in the CSV counts breakevens closed a few cents up as wins; read the log split instead.

What happened: breakeven at $5 often comes before TP1, cutting wins to zero, while losing trades keep going against
the entry, fill 3-4 layers and lose the full 0.5%. Wins without layers carry only part of the risk, so they pay less.
