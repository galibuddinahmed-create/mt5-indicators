# MT5 indicators

MetaTrader 5 indicators. Each `.mq5` is the source; the `.ex5` next to it is the compiled copy.

| File | What it does |
|---|---|
| `TrendPatternScanner.mq5` | Scans every Market Watch symbol on M5, M6, M10, M12, M15, M20, M30 and H1 for bullish / bearish engulfing and outside bars on the last closed candle, and lists only the ones that point the same way as the TSMomentum v4 trend (bull patterns in an uptrend, bear patterns in a downtrend). The TSM v4 trend engine is built in. |
| `EngulfingOutsideScanner.mq5` | The original pattern scanner: engulfing and outside bars on H2 to W1, no trend filter. |
| `TSMomentum_v4.mq5` | Time Series Momentum for one chart: return-based trend t-stat with adaptive lookback, Baz et al. conviction signal, and a trend phase engine with a dashboard. |

## Install

1. In MetaTrader 5: **File > Open Data Folder**, then go to `MQL5\Indicators`.
2. Copy the `.mq5` (and `.ex5`) files there.
3. Compile in MetaEditor (F7), or refresh the Navigator if you copied the `.ex5`.

## TrendPatternScanner

Attach it to any chart. The panel lists one row per pattern:

```
TF   Symbol     Pattern         Time      Ago      Trend
M15  EURAUD     Bear Engulfing  Fri 23:30 6h 18m   EMERGING DN t-1.84
M20  AUS200     Bull Outside    Fri 22:20 7h 23m   EMERGING UP t+2.39
```

- Click a row to open that symbol and timeframe.
- Scroll with the mouse wheel or the arrows when the list is long.
- Time is the candle's open time in broker server time.

### Trend filter

A pattern is listed when the TSM trend on that symbol / timeframe is significant (|t| above the threshold), its direction matches the pattern, and its phase is allowed. All trending phases are on by default:

| Phase | Meaning |
|---|---|
| EMERGING | trend just turned significant |
| HEALTHY | clean trend, conviction with it |
| OVEREXT | trend strong but conviction fading from a peak |
| PULLBACK | trend intact, conviction against it |
| RE-ENTRY | conviction just flipped back to the trend side |

NO TREND and BREAKDOWN never pass.

### Useful inputs

| Input | Default | |
|---|---|---|
| Scan M5 ... Scan H1 | on | timeframes to scan |
| Only list patterns in the trend direction | on | off = list every pattern, trend shown for information |
| Allow EMERGING / HEALTHY / OVEREXTENDED / PULLBACK / RE-ENTRY | on | phases that count as trending |
| Also list filtered patterns | off | show rejected patterns dimmed at the bottom (no alerts) |
| Bars for the trend calculation | 5000 | same as TSM's "Bars to calculate" |
| Trend settings | TSM v4 defaults | lookback, t-stat, Baz and phase settings, identical to TSMomentum v4 |
| Rescan every N seconds | 10 | |
| Popup alert / Push notification | on / off | fires once per new trend-aligned pattern |

To check a row against TSM: click it, add `TSMomentum_v4` with default inputs to the chart that opens, and its phase and direction should match the Trend column.
