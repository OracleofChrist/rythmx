# RYTHMX_Core: first test of all 7 strategies on gold (7 Dec 2026)

Robot: `mt5/experts/RYTHMX_Core.mq5` (one Rulebook gate, 7 pattern detectors, each trade tagged).
Runner: `mt5/run-core.ps1`. Raw numbers: `mt5/results/core-results.csv`.
Train 2025-01-01..2026-06-30 (1-minute OHLC), holdout 2026-07-01..2026-11-30 (real ticks), XAUUSD.m, $10k, 0.5% risk.

**Nothing passes section 5.8** (PF >= 1.3, >= +0.15R, >= 60 trades, DD < 6%) on the untouched holdout.

| Strategy | Train trades / avg R / PF | Holdout trades / win % / avg R / PF |
|---|---|---|
| TCE Scalper V6.1 | 288 / +0.07 / 1.08 | 98 / 27% / +0.10 / 1.12 |
| Callisto | 801 / +0.01 / 0.99 | 229 / 33% / +0.08 / 1.10 |
| Asian Sweep | 102 / -0.09 / 0.87 | 31 / 32% / 0.00 / 1.06 |
| Opening range | 326 / +0.09 / 1.15 | 85 / 31% / -0.05 / 0.94 |
| Silver Bullet | 75 / +0.09 / 1.11 | 22 / 32% / -0.04 / 0.89 |
| Madam TCE proxy | 83 / +0.05 / 1.07 | 31 / 19% / -0.42 / 0.48 |
| Brad Goh Ep17 (swing target) | 0 | 0 |
| Brad Goh Ep17 (2R) | 11 / -0.15 / 0.84 | 6 / 17% / -0.46 / 0.44 |

Round 2 (training only, so the holdout stays clean): killzones-only made V6.1 worse (-0.04R) and did nothing for
Callisto; V6.1 strict bias = no change; V6.1 at 2R = +0.02R; Silver Bullet without bias +0.09R (PF 1.13);
all strategies together in killzones +0.05R. No variant reached the bar, so no holdout re-run was spent.

Brad Goh's Ep17 plan is too rare on gold (about one setup a month in his killzone) and his nearest-swing target is
usually under 1.5R. Strategy rules from the sources show no edge on gold after costs in these tests.
