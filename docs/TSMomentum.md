# TSMomentum_v4: design, research and maintenance notes

Everything needed to change this indicator safely: what the user wants from it, how it works, what was tested, and what is still open. User-facing basics are in the [README](../README.md#tsmomentum_v4); version history is in [CHANGELOG.md](../CHANGELOG.md).

Current version: **4.10** (`#property version` in `TSMomentum_v4.mq5`). The file name stays `TSMomentum_v4` because chart templates and `deploy.ps1` find it by name.

## What the user wants (read this first)

From the 2026-10-10 conversation, in the user's words and meaning:

- "I just needed something better than a 200 MA."
- "I wanted to filter out random noise as much as possible. Basically a 200 MA with a noise filter."
- Originally they wanted the indicator to "do the thinking": one clear answer, not many labels to interpret.

So the job is a **trend filter**: say UP / DOWN only when the move is bigger than random noise would produce, otherwise NO TREND. Noise rejection matters more than speed. It also feeds `TrendPatternScanner` (patterns are listed only with the trend).

## How it works

Per bar, on the applied price (Close by default), using prefix sums so every rolling window is O(1). `InpMaxBars` (5000) caps the history calculated.

1. **Trend t-stat** (the noise test): lookback log return / (std of 1-bar log returns over the lookback × √lookback). About N(0,1) when there is no trend, so |t| ≥ 1.5 means "bigger than noise gets ~87% of the time". A legacy OLS t-stat (v3) is kept as an option only; it is inflated (|t| ≥ 2 on ~87% of random walks).
2. **Adaptive lookback** (on): Kaufman efficiency ratio over 96 bars, EMA-smoothed (20), mapped geometrically onto 32...288 bars. Random-walk ratio (1/√96) gives 96; 0.5+ (clean trend) gives 32; 0 (chop) gives 288.
3. **Trend state** (buffer 4): turns on (UP if t > 0, DOWN if t < 0) when |t| ≥ 1.5 (`InpTStatThreshold`) and the move ≥ `InpMinMovePct` (0 = off). Stays on while t keeps its sign and |t| ≥ 1.0 (`InpTStatExit`). Otherwise NO TREND. The 1.0-1.5 band stops flicker.
4. **Conviction** (Baz et al. 2015, buffer 3): for EMA pairs 8/24, 16/48, 32/96, q = (EMA_S − EMA_L) / price std (63 bars); y = q / std(q over 252); f(y) = y·exp(−y²/4)/0.89; averaged and clipped to ±1. Note f peaks at y = √2 and falls beyond, so conviction drops on very sharp moves.
5. **Signal** (buffer 0): conviction × volatility scalar (10% annual target / realised vol over 96 bars, capped at 5×), only while the trend state is on; flat when conviction is against the trend (`InpRequireAgreement`).
6. **Alerts**: push (default) / popup / sound when the closed-bar state switches; never for switches before the indicator loaded.
7. **Panel**: symbol + TF and BUY / SELL size; UPTREND ▲ / DOWNTREND ▼ / NO TREND; hint; trend and conviction meters; lookback in use and "thr 1.5/1.0". Shows the last closed bar by default.

Buffers for EAs (`iCustom`, read shift 1): 0 signal, 1 lookback return, 2 t-stat, 3 conviction, 4 trend state (+1 / 0 / −1), 5 lookback in bars. No EA in the user's folders reads it (checked 2026-10-10). Object prefix `TSM4_`.

**Kept in sync with** `TrendPatternScanner.mq5`, which ports steps 1-3 (not conviction or sizing). See [docs/TrendPatternScanner.md](TrendPatternScanner.md#keeping-it-in-sync).

## Why 4.10 replaced the 7 phases

4.00 had EMERGING, HEALTHY, OVEREXTENDED, PULLBACK, RE-ENTRY, BREAKING DOWN, NO TREND. Simulated (see Research), with default inputs:

- RE-ENTRY fired 3-10 times in 300,000 bars: ~70% of PULLBACKs ended in BREAKING DOWN, and conviction drifting back through the ±0.10 neutral band skipped RE-ENTRY (missed re-entries outnumbered flagged ones about 7-20 to 1).
- EMERGING ("young trend") was level-based: ~24% of EMERGING entries were mature HEALTHY trends that had weakened.
- No buffer at 1.5: more than half of BREAKING DOWNs turned back into a trend within 6 bars; ~9 phase-change alerts a week per H1 chart.
- The on / off decision of the 7 phases was the same as a plain 2-state rule; the extra labels added no decision content.

## Research (simulated prices)

Script: [research/trend_filter_sim.js](../research/trend_filter_sim.js) (Node, no dependencies). Modes: `node research/trend_filter_sim.js` (4.00 phase stats), `states` (2-state designs), `ma` (vs 200 MA), `ma noise` (noise-filter settings). It ports the 4.00 engine and the t-stat / conviction maths; 4.10's state rule is emulated inside the compare functions.

Data: 300,000 bars each. Random walk, 0.1% per bar (seed 7). Regime series (seeds 11, 23): segments averaging 300 bars, half flat, half trending with drift 0.05-0.25 σ per bar. "Week" = 120 H1 bars. **Caveat:** constant volatility and mostly mild trends; real markets differ. None of this is tested on real prices yet.

| Filter (on / off levels) | Noise: calls a trend | Noise: flips / week | Trends: right way | Trends: wrong way | Bars to turn with a new trend (median) | New trends never caught |
|---|---|---|---|---|---|---|
| Plain 200 MA | 100% | 4.6 | 86% | 14% | ~37 | 0-1% |
| 200 MA, ~2 ATR buffer | 88% | 3.2 | 83% | 12% | ~44 | 1% |
| TSM 4.10 (1.5 / 1.0) | 19% | 1.9 | 42% | 2% | ~68 | 7-8% |
| TSM (1.0 / 0.5) | 52% | 3.5 | 67% | 6-7% | ~58 | 2-4% |
| TSM (2.0 / 1.5) | 6% | 0.8 | 23% | 1% | ~81 | 13-14% |
| TSM (2.5 / 2.0) | 2% | 0.3 | 11% | 0% | ~98 | 27% |
| **200 MA + noise filter (2.0 / 1.5)** | **8%** | **0.5** | **42%** | **2%** | **~103** | **20%** |
| 200 MA + noise filter (1.5 / 1.0) | 22% | 1.1 | 56% | 3% | ~83 | 11% |

Other results: 4.00 phases called a trend 12% of the time on noise; the 1.5 / 1.0 buffer raised that to 19% but cut on / off switches ~60% (5.7 → 2.2 a week) and made trend runs ~3× longer. Requiring conviction to agree before turning on changed almost nothing.

Takeaways: TSM beats a plain 200 MA at staying out of noise and off the wrong side, but turns about twice as late. For the user's goal (max noise rejection), the noise-filtered 200 MA at 2.0 / 1.5 did best: same trend coverage and wrong-way rate as TSM 4.10, under half the false-trend time, about a quarter of the flips; cost is speed (~100 bars ≈ 4 days on H1) and missing ~1 in 5 short trends.

## Open items (next steps)

1. **Build "200 MA + noise filter" as a new indicator.** The user approved this on 2026-10-10; the build was interrupted, nothing written yet. Spec:
   - z = ln(price / SMA200) / (σ × √((n−1)(2n−1)/(6n))), n = 200, σ = std of 1-bar log returns over 200 bars. Under a random walk z ~ N(0,1).
   - State: on (sign of z) when |z| ≥ 2.0; off when |z| < 1.5 or z flips sign. Inputs for MA length, on / off levels, σ window.
   - Draw the SMA200 as a colour line: green up, red down, grey no trend. Buffers: MA, colour index, z, state (+1 / 0 / −1).
   - Closed-bar alerts on state switches (none for history), `InpMaxBars`, unique prefix (e.g. `NFMA_`), add to README, CHANGELOG and a `docs/` page.
   - Run it next to TSMomentum on real charts; if it wins, switch `TrendPatternScanner` to it.
2. **Validate on real data.** An MT5 script comparing filters by how price moved over the next N bars after each call. The simulation can't settle which is better on the user's pairs.
3. **No-code option:** if noise rejection matters most and TSM stays, set entry / exit to 2.0 / 1.5 (catches about half as much trend).
4. **Trade journal:** if the Ledger journal records the trend at entry, compare trades with and against it.

## Testing a change

No way to run MT5 from here. After `deploy.ps1` (0 errors, 0 warnings in all 5 terminals): add TSMomentum to a chart; the headline shows UPTREND / DOWNTREND / NO TREND; a TrendPatternScanner row opened on that chart shows the same state; alerts fire only on state switches of closed bars.
