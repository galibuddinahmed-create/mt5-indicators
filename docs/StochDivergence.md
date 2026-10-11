# StochDivergence: design notes

Everything needed to update `StochDivergence.mq5` without breaking it. Short user docs are in the [README](../README.md#stochdivergence), version history in the [CHANGELOG](../CHANGELOG.md#stochdivergence).

## Why it exists

It replaces a proprietary indicator called **Stochastic_Divergence** (5,3,3) that the user had on their templates. That indicator:

- made templates slow to load
- left stray trendlines all over the chart

The goal was **the same signals, without the lag and the junk lines**.

### The proprietary indicator, for reference

Only its settings and output were available, not the source.

- Inputs: `KPeriod=5`, `DPeriod=3`, `Slowing=3`, `drawIndicatorTrendLines`, `drawPriceTrendLines`, `displayAlert`, `emailAlert`, `ColorBearishTrendLines=Red`, `ColorBullishTrendLines=Gold`, `TimeFrame=current`.
- Plots: `0` (CornflowerBlue arrow), `1` (Red arrow), `Sto Main` (CornflowerBlue), `Sto Signal` (Red, dotted).
- Levels 80 / 50 / 20. Scale not fixed (auto).
- Trendline objects are named `Stochastic_DivergenceLine_v...`.
- The input names, arrow plots named `0` / `1`, and solid "classical" vs dotted "reverse" lines identify it as the FX5 divergence family (FX5_MACD_Divergence and its Stochastic ports). StochDivergence 2.00 uses those detection rules, and its arrows matched the proprietary ones on the charts compared.

### What caused the lag and the stray lines

- **MT5 saves every chart object into a template.** The proprietary indicator never deletes its own lines, so they pile up with each save. The user's `test.tpl` (Fusion Markets terminal) held **2,350** `Stochastic_DivergenceLine_` objects. All of them are recreated every time the template loads: that is the lag.
- **Stray lines** are lines drawn from the still-forming bar and never removed once the bar changed. Several ended at points that are not swings at all.

## How it works

### Stochastic

Calculated inside the indicator. It does **not** use `iStochastic`, so it never waits for a second indicator to sync when a template loads.

Same formula as MT5's built-in Stochastic with Low/High prices and an SMA signal:

- `HH`, `LL` = highest high / lowest low over `KPeriod` bars (calculation buffers 4 and 5)
- Main = 100 × Σ(close − LL) / Σ(HH − LL) over `Slowing` bars. It is 100 when Σ(HH − LL) = 0, as in the built-in.
- Signal = SMA(Main, `DPeriod`)

### Divergence rules

The rules are the FX5 ones. Indexes below are non-series: `p-1` is older, `p+1` is newer.

**Trough on the main line at bar `p`:**

```
main[p] <= main[p-1]  &&  main[p] < main[p-2]  &&  main[p] < main[p+1]
```

A peak is the same with the comparisons flipped. `p+1` must be a **closed** bar, so the newest bar checked is `rates_total - 3`. A swing is therefore confirmed one bar after it forms, and signals never repaint.

**The swing it is compared with** (`LastTrough` / `LastPeak`):

1. Starting 5 bars back (`p-5`) and going older, find the first **signal-line** trough: `signal[i]` is <= both neighbours on each side (`i±1`, `i±2`).
2. From that bar going older, take the first **main-line** trough: `main[j] <= main[j±1]` and `main[j] < main[j±2]`.

| Type | Price (bar Low / High) | Main line | Line style |
|---|---|---|---|
| Regular bullish | `low[p] < low[q]` | `main[p] > main[q]` | solid, bullish color |
| Hidden bullish | `low[p] > low[q]` | `main[p] < main[q]` | dotted, bullish color |
| Regular bearish | `high[p] > high[q]` | `main[p] < main[q]` | solid, bearish color |
| Hidden bearish | `high[p] < high[q]` | `main[p] > main[q]` | dotted, bearish color |

- Price is compared on the exact Low / High of the two pivot bars.
- There are no other filters. The only optional one is `MaxPivotDistance` (0 = off), for dropping very long lines.
- The arrow goes on the main-line value at `p`, moved `ArrowShift` pixels away.

### Speed

- **Full rebuild** only on the first run, when history reloads, or when more than one bar arrived since the last call. It covers the last `MaxBars` bars (default 2000).
- **After that:** each tick recalculates only the current bar (and the bar that just closed), then checks only the newly confirmable pivots. `g_lastChecked` remembers where it got to.
- **No `ChartRedraw()` per tick**, only when a new line was drawn.

### Trendline objects

- Named `SDiv_<K>_<D>_<S>_<type>_<pivot time>_P` (price chart) or `_O` (indicator window). Type is `RB` / `HB` / `RS` / `HS`.
- `OBJ_TREND`, no rays, not selectable, hidden from the object list.
- **Every full rebuild deletes everything starting with `SDiv_<K>_<D>_<S>_` and redraws it.** That deletes lines a template saved and stops them piling up, which is the main fix over the proprietary indicator.
- `OnDeinit` deletes them too.

### Alerts

They fire only for divergences found during an incremental update (`live`), never during a full rebuild, so loading a chart or template doesn't replay history. Each pivot is checked once, so each alert fires once. Popup, email and push are optional.

## Rules for future changes

1. **Keep the plot order:**

   | Index | Plot | Buffer type |
   |---|---|---|
   | 0 | `Bullish` | arrow |
   | 1 | `Bearish` | arrow |
   | 2 | `Sto Main` | line |
   | 3 | `Sto Signal` | line |
   | 4 | `HH` | calculation |
   | 5 | `LL` | calculation |

   Templates store plot settings **by position** (draw type, arrow code, color, style). When 1.00 → 2.00 reordered the plots, the user's old template drew the main and signal lines as arrows and the HH/LL buffers as a row of red arrows. Add new plots **after** these. `OnInit` forces the draw types of plots 0-5 as a safety net. It deliberately does **not** force colors, so the user's Colors tab still works.

2. **Don't rename inputs.** Templates store input values by name; a renamed input silently falls back to its default.

3. **Don't change the object prefix** (`SDiv_<K>_<D>_<S>_`). Lines saved in templates under the old prefix would no longer be cleaned up. If it must change, also delete the old prefix in `ResetState`. The prefix includes K/D/S so two instances with different settings don't delete each other's lines.

4. **Closed bars only.** Never let a pivot use the forming bar (`rates_total - 1`). That is how the proprietary indicator ends up with stray lines.

5. **Keep the Stochastic internal.** Switching to `iStochastic` brings back the wait-for-data problem on template load.

6. **New arrays must be set on every new bar.** MT5 doesn't initialize new buffer elements: `OnCalculate` sets the arrow buffers to `EMPTY_VALUE` for each new bar (`i >= prev_calculated`).

## Checking a change

There is no way to run MT5 from Claude Code. Compile cleanly with `deploy.ps1`, then on a chart:

- [ ] Load a template that already contains StochDivergence. The display is correct, and loading feels no slower than without it.
- [ ] Arrows match the proprietary `Stochastic_Divergence(5,3,3)` on the same chart, if it is still installed. Charts used before: GBPAUD, AUDJPY, AUDNZD, EURAUD.
- [ ] Remove the indicator: all `SDiv_` lines disappear.
- [ ] Save a template, reload it twice: the `SDiv_` object count (Ctrl+B) doesn't grow.
- [ ] Leave it running across a new bar: no lines appear and then vanish, and alerts fire once.

## Open items

- `test.tpl` (Fusion Markets) still contains the 2,350 saved `Stochastic_DivergenceLine_` objects and 284 old `SDiv_` ones. Its StochDivergence block was already updated to 2.00; the original is in `test.tpl.bak` next to it. To clean it:
  1. Load the template.
  2. Open the Objects List (Ctrl+B) and delete those objects.
  3. Remove the proprietary indicator from the chart.
  4. Re-save the template.
- The chart `chart06.chr` in the "just scanner" profile (Fusion Markets) still has the 1.00 layout. Re-apply the fixed template to it, or re-add the indicator.
- Possible: a "draw lines only for the last N bars" input, so templates save fewer objects.
- Possible: a GitHub Release with the `.ex5` / `.mq5` attached.
- Not done: an MT4 version. The user has three MT4 terminals: Exness, IC Markets, JustMarkets.
- The proprietary indicator's `TimeFrame` input (multi-timeframe) isn't implemented. StochDivergence always uses the chart's timeframe.
