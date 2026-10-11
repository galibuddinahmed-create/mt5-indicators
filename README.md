# MT5 indicators

MetaTrader 5 indicators. Each `.mq5` is the source; the `.ex5` next to it is the compiled copy.

| File | What it does |
|---|---|
| `TrendPatternScanner.mq5` | Scans every Market Watch symbol on M5, M6, M10, M12, M15, M20, M30 and H1 for bullish / bearish engulfing and outside bars on the last closed candle, and lists only the ones that point the same way as the TSMomentum v4 trend (bull patterns in an uptrend, bear patterns in a downtrend). The TSM v4 trend engine is built in. |
| `EngulfingOutsideScanner.mq5` | The original pattern scanner: engulfing and outside bars on H2 to W1, no trend filter. |
| `TSMomentum_v4.mq5` | Time Series Momentum for one chart: return-based trend t-stat with adaptive lookback, Baz et al. conviction signal, and a two-state trend (UPTREND / DOWNTREND or NO TREND) with a dashboard. |
| `StochDivergence.mq5` | Stochastic (5,3,3) with regular and hidden divergence: arrows in the indicator window, trendlines on price and oscillator. Non-repainting and light enough to load from a template without lag. |

## Install

On this PC, run the deploy script (see below). It installs into every MT5 terminal at once.

On another PC:

1. In MetaTrader 5: **File > Open Data Folder**, then go to `MQL5\Indicators`.
2. Copy the `.mq5` (and `.ex5`) files there.
3. Compile in MetaEditor (F7), or refresh the Navigator if you copied the `.ex5`.

## Updating

This folder is the master copy. Copies in `Documents` and in the terminals are overwritten by the deploy script, so don't edit them there.

1. Edit the `.mq5` in this folder.
2. Bump `#property version` in the file and add a line to [CHANGELOG.md](CHANGELOG.md).
3. Deploy:
   ```
   powershell -ExecutionPolicy Bypass -File .\deploy.ps1
   ```
   This copies every changed indicator into `MQL5\Indicators` of every MT5 terminal on the PC and compiles it there. If all terminals compile with 0 errors, it copies the `.ex5` back here and the `.mq5` + `.ex5` into Documents. Unchanged indicators are skipped.
   - `-Name TrendPatternScanner`: only that indicator.
   - `-Rebuild`: compile even if nothing changed.
   - `-Force`: overwrite copies that were edited outside this folder (in MetaEditor or Documents) since the last deploy. Without it, the script stops and lists them so an edit isn't lost.
4. Commit and push:
   ```
   git add -A
   git commit -m "What changed"
   git push
   ```

| File | |
|---|---|
| `deploy.ps1` | the deploy script above |
| `CHANGELOG.md` | version history per indicator |
| `CLAUDE.md` | notes for Claude Code: workflow and conventions |

## TrendPatternScanner

Attach it to any chart. The panel lists one row per pattern:

```
TF   Symbol     Pattern         Time      Ago      Trend
M15  EURAUD     Bear Engulfing  Fri 23:30 6h 18m   DOWNTREND t-1.84
M20  AUS200     Bull Outside    Fri 22:20 7h 23m   UPTREND t+2.39
```

- Click a row to open that symbol and timeframe.
- Scroll with the mouse wheel or the arrows when the list is long.
- Time is the candle's open time in broker server time.

### Trend filter

A pattern is listed when the TSM trend on that symbol / timeframe is on (UPTREND or DOWNTREND) and points the same way as the pattern. The trend turns on when |t| reaches 1.5 and stays on until |t| falls below 1.0, the same as TSMomentum v4.

### Useful inputs

| Input | Default | |
|---|---|---|
| Scan M5 ... Scan H1 | on | timeframes to scan |
| Only list patterns in the trend direction | on | off = list every pattern, trend shown for information |
| Also list filtered patterns | off | show rejected patterns dimmed at the bottom (no alerts) |
| Bars for the trend calculation | 5000 | same as TSM's "Bars to calculate" |
| Trend settings | TSM v4 defaults | lookback and t-stat settings (trend on at 1.5, off below 1.0), identical to TSMomentum v4 |
| Rescan every N seconds | 10 | |
| Popup alert / Push notification | on / off | fires once per new trend-aligned pattern, only while its candle is the latest closed one |

To check a row against TSM: click it, add `TSMomentum_v4` with default inputs to the chart that opens, and its headline (UPTREND / DOWNTREND / NO TREND) should match the Trend column.

## TSMomentum_v4

One chart, two states:

| State | When |
|---|---|
| UPTREND / DOWNTREND | turns on when the trend t-stat reaches 1.5, stays on until it falls below 1.0 or flips sign |
| NO TREND | otherwise: stand aside |

The panel also shows the BUY / SELL size (volatility-scaled, flat when conviction is against the trend), a trend and a conviction meter, and the lookback in use. Alerts fire when the state switches on a closed bar.

For EAs (`iCustom`, read shift 1): buffer 0 signal, 1 lookback return, 2 t-stat, 3 conviction, 4 trend state (+1 up, 0 none, -1 down), 5 lookback in bars.

## StochDivergence

Stochastic oscillator that marks divergences between price and the main line.

| Signal | Price | Stochastic | Drawn as |
|---|---|---|---|
| Regular bullish | lower low | higher low | blue arrow, solid gold line |
| Hidden bullish | higher low | lower low | blue arrow, dotted gold line |
| Regular bearish | higher high | lower high | red arrow, solid red line |
| Hidden bearish | lower high | higher high | red arrow, dotted red line |

A swing is confirmed one closed bar after it forms, and is compared with the previous main-line swing found behind a signal-line swing at least 5 bars back (the classic FX5 divergence rules). Only closed bars are used, so signals never repaint.

Why it loads fast from a template:

- the Stochastic is calculated internally, so it never waits on a second indicator to sync
- only the last `MaxBars` bars are calculated, then only new bars
- on load it deletes its own saved trendlines and redraws them, so lines saved in a template never pile up

### Useful inputs

| Input | Default | |
|---|---|---|
| KPeriod / DPeriod / Slowing | 5 / 3 / 3 | Stochastic settings |
| drawIndicatorTrendLines / drawPriceTrendLines | on | lines in the indicator window / on the price chart |
| displayAlert / emailAlert / pushAlert | on / off / off | fire once per new divergence, never for history |
| MaxPivotDistance | 0 | max bars between the two swings, 0 = no limit (set 40-60 to drop very long lines) |
| MaxBars | 2000 | bars to calculate, 0 = all history |
