# Brad Goh: YouTube rules vs our robot (6 Dec 2026)

YouTube pages were behind a cookie-consent wall, so the rules come from third-party auto-transcripts
(sozai.app) and AI summaries of his "Market Mechanics" series. Timestamps are approximate. Episodes 12 (kill zones)
and 13 (liquidity and inducements) could not be read. His claimed results are marketing; nothing here shows an edge.

## Sources
- Ep 18, Entry Models: https://sozai.app/transcript/market-mechanics-entry-models-sniper-entries/ (auto transcript)
- Ep 25, How I Find A+ Setups: https://sozai.app/transcript/market-mechanics-ep-25-find-a-plus-setups/ (auto transcript)
- Ep 20, Stop Loss & Take Profit: https://sozai.app/transcript/market-mechanics-stop-loss-take-profit/ (auto transcript)
- Ep 21, Risk Management: https://sozai.app/transcript/market-mechanics-risk-management/ (auto transcript)
- Ep 15, Daily Bias: https://sozai.app/transcript/market-mechanics-daily-bias/ (auto transcript)
- Ranking liquidity targets: https://sozai.app/transcript/identify-liquidity-price-targets/ (auto transcript)
- Ep 5, Market Structure: https://videohighlight.com/v/waLWuc6_HC0 (AI summary + chapters)
- Ep 7, Supply & Demand Zones: https://youtubesummary.com/summary/52aKS7HN_jI (AI summary; speaker not named)
- Ep 8, Premium and Discount: https://www.youtube.com/watch?v=xR1KUjv0PB8 (search snippet only)

## What we were missing or doing differently
| He teaches | Our robot before | Now |
|---|---|---|
| Premium/discount: buy below 50% of the 4H swing range, sell above (Ep 15, 8, 18) | Not coded | `InpPremDisc` (V6-V9) |
| A+ checklist trades the London kill zone only, about 07:00-10:00 UTC (Ep 25) | All four sessions (owner's choice) | `InpLondonOnly` (V6, V7, V9) |
| 4H trend and lower-timeframe internal structure must agree (Ep 15, 25) | One close beyond an H4 swing | `InpBiasAgree` (V6-V9) |
| Stop beyond the protected high/low or a few pips past the zone, whichever gives better R (Ep 20) | Farther level by default (owner's choice) | Nearer in V6-V8; farther in V9 |
| Target: fixed 2R for the basic model, or the next structure on the entry TF or one above, at least 2R (Ep 18, 20, 25) | Next swing, at least 1.5R (owner's choice) | Fixed 2R (V6, V8, V9); structure with at least 2R (V7) |
| Skip mid-range chop (Ep 15) | Not coded | Partly covered by premium/discount; not separate yet |
| Zones: supply/demand base or pivot; mitigated at a 50% fill; stronger if they swept liquidity themselves (Ep 7, 25) | OB + FVG, first tap, 24-bar expiry | Not coded yet |
| No breakeven or partials in the core lessons | Single target | Same |

Versions V1-V5 are unchanged; the new switches are off by default.
The owner's DECIDED rules (farther stop, 1.5R minimum, all four sessions) stay the app's defaults
unless the owner changes them.
