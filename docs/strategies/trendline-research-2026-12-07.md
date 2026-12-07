# Trendline + S/R-flip strategies related to Madam TCE (7 Dec 2026)
Text sources only.

## Is "Madam TCE" or "TCE" public?
- Madam TCE: nothing public found. Her notes remain the only source.
- The only public "TCE" is an MQL5 blog "Trend Continuation strategy (TCE)" indicator (mql5.com/en/blogs/post/744183): buy dips in strong trends using its own strength indicators, rules only in images, no statistics, no trendline/flip logic. Probably unrelated.

## Closest public matches
- **PipModo trendline continuation / break-retest** (mql5 blog 775075): trendline as a zone + nearby horizontal level; rejection candle to enter; stop beyond zone and swing; target next swing/zone. Closest to Madam TCE. No statistics.
- **Rayner Teo trendline bounce/break**: H1 "where", lower timeframe "when"; third touch; flip level and MA as confluence. Same design as our TCE combo. No statistics.
- **KedArc trendline breakout** (TradingView): line through the last two higher lows (our exact rule), optional retest, EMA200 filter, 2xATR stop, 2R.
- **LuxAlgo Role Reversal**: objective S/R-flip detector (2+ touches, ATR buffer on break, move-away before retest counts, return window). Best template for the H1 flip.
- **Automatic trendline scoring** (Metrify, trendln): try every pivot pair, score by touches/recency, penalise violations.

## Evidence
- Osler 2000/2003 (NY Fed, Journal of Finance, independent): published FX S/R levels beat random levels at predicting intraday pauses; stops cluster beyond levels so breaks accelerate. Effects last hours.
- EdgeTools 2025 (vendor, not peer reviewed): bounces off support lost on average, worst in currencies; breakouts did better (but many parameters tested).
- Nakayama Nov 2026 (mql5 blog 782152, self-run, careful out-of-sample): trendline breakouts on gold, US500, USDJPY, EURUSD, M15-D1 - **no version paid for costs** (best -0.047R).
- No independent statistics exist for trendline + flip confluence or the engulfing/CHOCH trigger.

## Recommendations for the TCE combo (TCEX)
1. H1 flip level needs 2+ touches, a break by 0.1-0.2xATR, and a move of 1xATR away before a return counts.
2. Trendline anchors at least 6 bars apart, no close through it since the first anchor, slope limit in ATR per bar.
3. Stop clearly beyond the flip level (Osler), not just behind it.
4. Test in order: flip alone, trendline alone, both, then add the M1 trigger. Compare with a random-entry baseline. Keep to about 5 free settings.
5. Also test trading the H1 flip **break** itself, since breaks tend to beat bounces.
