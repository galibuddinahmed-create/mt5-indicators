# SmaEngulfScanner: design and maintenance notes

Everything needed to change this indicator safely: what it does, how each part works, why it works that way, and what to test. User-facing basics are in the [README](../README.md#smaengulfscanner). Version history is in [CHANGELOG.md](../CHANGELOG.md).

Current version: **1.01** (`#property version` in `SmaEngulfScanner.mq5`). Object prefix `SES_`.

## Purpose

Galib trades pullbacks in a trend. In an uptrend, price dips to the 20 SMA, StochDivergence's blue line goes below 20, then a bullish engulfing forms. In a downtrend it's the mirror case, with the blue line above 80. The scanner watches for that on the 28 FX pairs:

- **Panel:** a grid of every pair × every timeframe turned on. Each cell shows the SMA trend, a pullback to the SMA, or a BUY / SELL.
- **Alert:** an MT5 popup when a BUY / SELL candle closes (push optional).
- **List mode:** alerts only for pairs that CurrencyStrengthMatrix (CSM) or FxMomentumMatrix_H1 (FMM) list in the alert's direction. Galib keeps both open next to the scanner.

Decisions Galib made when it was built (2026-10-23):

| Decision | Choice |
|---|---|
| Trend | the 20 SMA's slope: higher than 5 candles ago = uptrend, lower = downtrend |
| Touch | the engulfing candle, the candle it engulfs, or the one before that reached the SMA (the last 3 candles) |
| Panel | grid of all 28 pairs × the timeframes turned on |
| Default timeframes | every MT5 timeframe from M5 to M30: M5, M6, M10, M12, M15, M20, M30 |
| Engulfing rule | CandleSetups' code (GitHub `galibuddinahmed-create/CandleSetups`, 3.10) with its defaults |
| Engulfing that is also an outside bar | alerts too: `EB_SkipIfOutside` is off (CandleSetups' default is on) |
| List mode default | either list: CSM has the pair as a buy / sell, or FMM under UPTRENDS / DOWNTRENDS, in the alert's direction |
| Stochastic filter (1.01) | StochDivergence's blue line (Sto Main, 5,3,3) below 20 for a BUY, above 80 for a SELL, on the engulfing candle or one of the 2 before it |
| Engulfings that fail only the stochastic (1.01) | hidden: the cell shows the trend or touch as if there were none |

The FX template `regular currency pair ltf fx (clean)` has Bollinger Bands (20, 2). Their middle line is the 20 SMA on close, the line this scanner uses.

## How a scan works

```
OnInit ──> pairs resolved, first scan after 1 s
OnTimer ─> Scan() ─> DrawPanel() ─> set next timer
             │
             ├─ ReadLists()                            CSM_L_* / FMMH1_L_* global variables
             ├─ for each pair found
             │    └─ for each timeframe turned on
             │         ├─ CopyRates(shift 0 .. BarsNeeded-1)
             │         ├─ EvalCell()                   SMA, trend, newest signal, touch
             │         └─ CheckNew()                   signal on the last closed candle, allowed by the lists
             ├─ CheckPause()                           popup when list mode has no list left
             ├─ SendAlerts()                           popup per signal, one combined push
             └─ PrintSignals()                         Experts log, only when the signals change
```

### Timer

| When | Next scan |
|---|---|
| After loading | 1 s |
| Some history still loading (`g_pending > 0`), fewer than 12 retries so far | 5 s (or the rescan interval if that is shorter) |
| Otherwise | `Rescan every N seconds` (default 5, minimum 2) |

### Pairs

- `InpSymbols` is the same 28-pair default as FxMomentumMatrix_H1. `NAME=BROKERSYMBOL` forces a broker name.
- Names are resolved as in FxMomentumMatrix (`LoadBrokerSymbols`, `TrySymbol`, `ScanSymbol`, `ResolveRow`, copied): the forced name, the name with `InpSymbolSuffix`, the bare name, then any broker suffix by IMM's `SuffixOk` rule.
- Only resolved names are selected in Market Watch.
- A pair that isn't found shows `n/a` in every cell, and the Experts log names it.

### Bars

`CopyRates(sym, tf, 0, BarsNeeded())` returns a non-series array: the forming candle is last, the last closed candle is next to last.

- **Count:** `BarsNeeded()` is the larger of two counts, 30 with the defaults:
  - SMA: `InpShowBars + max(InpSlopeBars, InpTouchBars − 1) + InpMAPeriod`. The oldest signal candle checked needs the SMA `InpSlopeBars` and `InpTouchBars − 1` candles further back, and each SMA needs `InpMAPeriod` closes.
  - Stochastic: `InpShowBars + InpStochBars + InpStochK + InpStochSlowing − 2`, which is 14.
- **Not all bars yet:** the cell keeps its last state (`··` at first) and counts as pending.

### Rules (`EvalCell`, `SignalAt`, `TrendAt`, `Touched`)

For a closed candle `i`:

| Part | Rule |
|---|---|
| SMA | the plain average of the last `InpMAPeriod` closes (20), as MT5's Moving Average (Simple, Close) and the Bollinger middle line. No `iMA` handles. |
| Trend | UP when `sma[i] > sma[i − InpSlopeBars]`, DOWN when lower, none when equal |
| Engulfing | CandleSetups' rule, below (`EngulfAt`) |
| Touch | uptrend: `low ≤ SMA` on candle `i` or one of the `InpTouchBars − 1` candles before it. Downtrend: `high ≥ SMA`. A wick through the SMA counts. |
| Close side | with `InpCloseTrendSide` (on): a BUY closes above the SMA, a SELL below |
| Stochastic (1.01) | with `InpStochFilter` (on): the blue line below `InpStochLow` (20) for a BUY / above `InpStochHigh` (80) for a SELL on candle `i` or one of the `InpStochBars − 1` (2) before it (`StochReached`, below) |
| Signal | BUY = uptrend + bullish engulfing + close side + stochastic + touch; SELL = the mirror |

What each cell shows (`EvalCell`), the first match wins:

| State | Text | When |
|---|---|---|
| `CELL_SIGNAL` | `BUY` / `SELL`, with `n` from the second candle on (`BUY 3`) | the newest signal among the last `InpShowBars` (5) closed candles; `n` = candles closed since. An engulfing that fails any rule, the stochastic included, isn't a signal and isn't shown. |
| `CELL_TOUCH` | `▲ touch` / `▼ touch` | everything but the engulfing is in place. The trend is on (last closed candle). Price is at the SMA on the forming candle or within the last `InpTouchBars − 1` closed candles. The stochastic is beyond its level on the forming candle or within the last `InpStochBars − 1` closed ones. An engulfing closing now would count. The forming candle is used only for this display, never for a signal. |
| `CELL_TREND` | `▲` / `▼` / `─` | SMA rising / falling / flat on the last closed candle |
| `CELL_LOADING` | `··` | no history yet |
| `CELL_NA` | `n/a` | pair not at this broker |

### Stochastic filter (`EvalCell`, `StochReached`, 1.01)

The line is StochDivergence's **Sto Main**, the blue (CornflowerBlue) line in Galib's templates, with its default settings (5, 3, 3). It's recomputed in `EvalCell` with StochDivergence's formula, the same as MT5's built-in Stochastic on Low/High:

- `HH` / `LL` = highest high / lowest low of the last `InpStochK` (5) bars;
- main = 100 × Σ(close − LL) / Σ(HH − LL) over the last `InpStochSlowing` (3) bars, 100 when the range is 0.

Each value needs only `InpStochK + InpStochSlowing − 1` (7) bars, so a short copy gives exactly the chart's value. %D (the red dotted signal line) isn't used.

- **`StochReached(sto, i, dir)`:** for a BUY, the lowest value on candle `i` and the `InpStochBars − 1` before it must be below `InpStochLow`. For a SELL, the highest must be above `InpStochHigh`. Strictly below / above: exactly 20 or 80 doesn't count.
- **Off:** with `InpStochFilter` off, it always passes and the alert leaves out the stochastic.
- **Shown:** the alert and the log give the qualifying low / high (`stoch 86`). The cell tooltip gives it with the level, plus the line's value on the last closed candle.
- **Matching the chart:** use StochDivergence with the same %K and slowing. If the chart's StochDivergence uses other settings, set `InpStochK` / `InpStochSlowing` to them.

### Engulfing: CandleSetups' rule (`EngulfAt`, `BodyPct`, `InBody`, `CloseTop`, `CloseBot`)

A port of `Detect()` in CandleSetups 3.10 (separate repo, `CandleSetups.mq5`): the engulfing part, and the outside-bar part only for `EB_SkipIfOutside`. The input names, the enum values and labels, and the defaults are CandleSetups'. The one exception is `EB_SkipIfOutside`, which is off here.

| `EngulfRule` | Bullish rule (bearish is the mirror) |
|---|---|
| **Original** (default) | body ≥ `EB_SizeRatioPct` % (100) of the previous body, body top ≥ previous body top − tol and body bottom ≤ previous body bottom + tol (tol = `EB_TolerancePips`, 2 pips), body % of range within `EB_MinBodyPct`…`EB_MaxBodyPct`, close in the top `EB_CloseWithinXpct` % (40) of the range. Options: `EB_MustBreak` (close above the previous high), `EB_PrevOppColor` (previous candle bearish). |
| Close beyond previous open | previous candle bearish, this one bullish, close > previous open (= TrendPatternScanner's default) |
| Strict | previous bearish, open ≤ previous close, close ≥ previous open, not identical (= TrendPatternScanner's strict) |
| Either | Close OR Original |

- **Pip:** worked out per symbol, `SYMBOL_POINT` × 10 on 3- and 5-digit symbols, else one point. This is CandleSetups' rule, which uses the chart's `_Digits`.
- **`EB_SkipIfOutside`:** when on, a candle that also passes CandleSetups' outside-bar rule (`OutsideRule`, `OB_*` inputs, Original by default) isn't an engulfing. That matches where CandleSetups draws a yellow EB arrow and not a white OB arrow.
- **Outside bar note:** the tooltip and alert say "+ outside bar" when the engulfing candle also has a higher high and a lower low. This is information only.
- **Not ported:** pin bars, the other patterns, levels, combos, `*_MustFollow`, the session hours, the bar-height filters and the follow-colour filters. At CandleSetups' defaults those filters pass everything.

### List mode (`ReadLists`, `Allowed`, `ListsUsable`, `CheckPause`)

CSM (2.92+) and FMM (1.07+) publish their lists as temporary terminal global variables on every recalc:

| Variable | Value | Published by |
|---|---|---|
| `CSM_L_<PAIR>` | +1 listed as BUY, −1 as SELL, 0 not listed | CurrencyStrengthMatrix `PublishList`, from POTENTIAL TRADES as shown (the `InpScanCount` cap applies) |
| `CSM_L_TIME` | local time of the last update | |
| `FMMH1_L_<PAIR>` | +1 UPTRENDS, −1 DOWNTRENDS (RANGE rows included), 0 otherwise | FxMomentumMatrix `PublishList` |
| `FMMH1_L_TIME` | local time of the last update | |

`<PAIR>` is the 6-letter name (`EURUSD`), not the broker symbol, so suffixes don't matter. The scanner looks up its own pair names, so a pair it lists under a different name (`NAS100=...`) is never on a list.

- **A list is live** while its `_TIME` is at most 30 s old (`LIST_STALE`). It isn't live when its indicator isn't running, is still loading (neither publishes while loading), or has its list turned off (CSM's `Show POTENTIAL TRADES list`).
- **`InpPairSource`** sets when a BUY (+1) / SELL (−1) may alert:

  | Value | Allowed when |
  |---|---|
  | All pairs | always |
  | CSM only | CSM is live and has the pair this way |
  | FMM only | FMM is live and has the pair this way |
  | **Either (default)** | CSM or FMM does |
  | Both | both do |

- **When lists are missing:** the header's lists line shows `CSM live/off`, `FMM live/off`, and `PAUSED` when the mode has no usable list (Either: neither live). From 60 s after loading (`PAUSE_GRACE`), one popup says alerts are paused, and another says when they resume.
- **Grid:** signals, touches and trend arrows that the mode wouldn't alert on are grey. A pair with neither direction allowed has a grey name. The `C` / `F` columns show `▲` / `▼` / `·`, or `?` when that list isn't live.

## Alerts (`CheckNew`, `IsFresh`, `SendAlerts`)

A signal alerts only when **all** of these hold:

1. **It's on the last closed candle** (`sigAge == 0`).
2. **The list mode allows it** (`Allowed`). Lists are read at the start of each scan. A pair that joins a list a few seconds after the candle closes still alerts while the candle is fresh.
3. **The candle is fresh:** it closed less than one bar ago in server time (TrendPatternScanner's `IsFresh`). Weekend and late-loaded candles are shown but never alerted.
4. **It hasn't alerted before:** `SES_A_<symbol>_<tf>` stores the open time of the last candle alerted for that pair and timeframe.
5. **Not start-up silence:** the first time a pair / timeframe is ever seen on a terminal (no global variable yet), during start-up, it is recorded silently. Start-up ends when a scan finishes with nothing pending, or after 12 retries.

Output:

- **Popup** (`InpAlerts`, on): `SMA engulf: M15 EURUSD BUY | engulfing after SMA20 touch, SMA rising, stoch 14 | CSM buy, FMM up`.
  - `stoch 14` is the blue line's low (BUY) / high (SELL) in the window; it's left out with the filter off.
  - The last part names the lists that have the pair this way; it's left out in "All pairs" mode.
- **Push** (`InpPush`, off): one combined message per scan, cut to 255 characters.
- **Experts log** (`InpPrintToLog`, on): every BUY / SELL in the grid, with `(not on the lists)` where the mode wouldn't alert, printed when that list changes.

## Panel

```
SMA20 ENGULF + STO 20/80  |  28 pairs x 7 TF  |  2 buy  1 sell
Alerts: CSM or FMM list  |  CSM live  |  FMM live
Scan 09:41:05  |  click a cell to open
PAIR    C F  M5      M6      M10     M12     M15     M20     M30
EURUSD  ▲ ▲  BUY     ▲       ▲ touch ▲       ▲       ▲       ▲
GBPUSD  · ▼  ▼       SELL 2  ▼       ▼       ▼ touch ▼       ─
USDJPY  · ·  ▲       ▲       ─       ▲       ▲       ▲       ▲
...
BUY/SELL n: n candles ago  |  touch: at the SMA20  |  C F: lists
```

| Part | Detail |
|---|---|
| Header | SMA period, `+ STO 20/80` while the stochastic filter is on (tooltip: its settings), pairs × timeframes, the BUY / SELL count the lists allow |
| Lists line | the mode and each list's state (amber when a list the mode needs isn't live); tooltip explains |
| Info | last scan (local time), history still loading, "click a cell to open" |
| Columns | PAIR (8), C (2), F (3), one 8-character column per timeframe: 68 characters with 7 timeframes |
| Colours | BUY lime on the last closed candle, sea green after; SELL tomato, then salmon; touch amber; trend arrows dim green / red; grey = not allowed by the lists, flat, loading |
| Tooltips | pair: broker symbol (or the names tried); C / F: what the list says; cell: the state, the SMA and its value, the signal candle's time, whether it's on the lists |
| Click | a timeframe cell opens that pair / timeframe; the pair name (or C / F) opens the first timeframe. A new chart gets `InpTemplate` (`regular currency pair ltf fx (clean)`, Fusion only); an open chart is brought to the front. TrendPatternScanner's `OpenChart` / `TemplatePath`. |
| Fit and scroll | the panel stops `InpY` above the chart's bottom edge (FxMomentumMatrix 1.05's rule). Rows that don't fit scroll: wheel 3 rows, arrows 1, track a page; chart scrolling pauses while the mouse is over the panel. Redrawn on `CHARTEVENT_CHART_CHANGE`. |

**Width:** Galib's display runs at 150% scaling. Rows past about 70 characters are cut off at the chart edge. Each timeframe adds 8 characters, so with more than 7 turned on, the panel needs a wide chart or a smaller font.

**How it draws:** objects are created once and updated in place (`EnsureObject`); objects not used in the current layout are deleted at the end of `DrawPanel`. Each row slot is `SES_r<slot>_<part>`: `n` pair, `c` / `f` the list marks, `t<k>` timeframe k. Scrolling only changes their text, colour and tooltip. Character positions come from Consolas' measured width (`MeasureFont`, `CX`), as in FxMomentumMatrix.

## Inputs

| Group | Input | Default | Notes |
|---|---|---|---|
| Pairs | Pairs | the 28 majors | `NAME=BROKERSYMBOL` forces a name |
| | Broker suffix | "" | tried first; common suffixes are found anyway |
| | Alert only for pairs listed by | Either list | All pairs / CSM / FMM / Either / Both |
| Timeframes | Scan M1 … W1 | M5, M6, M10, M12, M15, M20, M30 on | at least one needed |
| SMA setup | SMA period | 20 | minimum 2 |
| | Trend: SMA higher / lower than N candles ago | 5 | |
| | Touch: the engulfing candle or the N−1 before it | 3 | 1 = the engulfing candle only |
| | Engulfing must close on the trend side of the SMA | on | |
| | Keep BUY / SELL in the grid for N candles | 5 | 1–10 |
| Stochastic filter (1.01) | BUY only after the line was below the low level, SELL above the high level | on | |
| | %K period / Slowing | 5 / 3 | StochDivergence's `KPeriod` / `Slowing` |
| | SELL: the line above / BUY: the line below | 80 / 20 | 0 ≤ low < high ≤ 100 |
| | ... on the engulfing candle or the N−1 before it | 3 | |
| Engulfing (CandleSetups) | `EngulfRule` | Original | |
| | `EB_SkipIfOutside` | off | CandleSetups: on |
| | `EB_CloseWithinXpct`, `EB_MinBodyPct`, `EB_MaxBodyPct`, `EB_SizeRatioPct`, `EB_TolerancePips`, `EB_MustBreak`, `EB_PrevOppColor` | 40, 0, 100, 100, 2, off, off | CandleSetups' |
| Outside bars | `OutsideRule`, `OB_CloseWithinXpct`, `OB_MinBodyPct`, `OB_MaxBodyPct` | Original, 40, 0, 100 | only with `EB_SkipIfOutside` |
| Scanning & alerts | Rescan every N seconds | 5 | minimum 2 |
| | Popup alert / Push notification | on / off | |
| | Print the signals to the Experts log | on | |
| Panel | X / Y offset, font size | 10 / 25 / 9 | |
| | Colours | | background, border, header, info, pair, BUY / older BUY, SELL / older SELL, touch, up / down arrows, dim, scrollbar |
| | Template for charts opened from the panel | `regular currency pair ltf fx (clean)` | "" = none; Fusion only, other terminals open with MT5's default |

## Names it uses in the terminal

| Name | What | Lifetime |
|---|---|---|
| `SES_*` | chart objects (panel) | deleted when the indicator is removed |
| `SES_A_<symbol>_<tf>` | global variable: last alerted candle per pair / timeframe | persistent (MT5 keeps unused global variables 4 weeks) |
| `SES_S_<chart id>` | global variable: scroll position | temporary; deleted when the indicator is removed |
| `CSM_L_*`, `FMMH1_L_*` | read only: the lists CSM and FMM publish | theirs |
| Market Watch | the resolved pairs are selected; nothing else is added | |

These don't collide with any other indicator in this repo, so all can run on one terminal.

## Code map

| Section in `SmaEngulfScanner.mq5` | Functions |
|---|---|
| Lifecycle | `OnInit`, `OnDeinit`, `OnCalculate` (does nothing), `OnTimer` |
| Interaction | `OnChartEvent` (mouse move / wheel, chart change, scroll buttons, track, cell click), `OpenChart`, `TemplatePath` |
| Pairs | `LoadBrokerSymbols`, `TrySymbol`, `ScanSymbol`, `ResolveRow`, `InitRow`, `ParseSymbols` (from `Include/FxMomentumMatrix.mqh`); `Trim`, `Upper`, `SuffixOk` from `Include/IndexSessions.mqh` |
| Lists | `ReadLists`, `ListLive`, `ListValue`, `UsesCsm`, `UsesFmm`, `Allowed`, `ListsUsable`, `ModeText`, `MissingText`, `CheckPause` |
| Scanning | `Scan`, `BarsNeeded`, `EvalCell` (SMA and stochastic per bar), `SignalAt`, `StochReached`, `TrendAt`, `Touched` |
| Engulfing (CandleSetups port) | `BodyPct`, `InBody`, `CloseTop`, `CloseBot`, `EngulfAt` |
| Alerts | `CheckNew`, `IsFresh`, `StochText`, `ListsAgree`, `SendAlerts`, `PrintSignals` |
| Panel | `DrawPanel`, `MeasureFont`, `CX`, `EnsureObject`, `IsUsed`, `CreateRect`, `CreateButton`, `CreateLabel` |
| Helpers | `AddTf`, `ScrollBy`, `InPanel`, `ScrollGv`, `SetTimer`, `ListsLine`, `ListsTip`, `ListMark`, `ListColor`, `ListTip`, `PairTip`, `CellText`, `CellColor`, `CellTip`, `CandleTime`, `TfName` |

Data:
- `PairRow`: one pair: names, broker symbol, digits, pip, CSM / FMM list values.
- `Cell`: one pair × timeframe: state, trend, SMA, stochastic, and the signal's direction, age, time, outside flag and stochastic extreme. Stored row-major in `g_cells`.

## Keeping it in sync

- **CandleSetups** (separate repo `galibuddinahmed-create/CandleSetups`): `EngulfAt` and its helpers are a port of the engulfing and outside-bar parts of its `Detect()`. If its engulfing rule or defaults change, port the change here. Keep the input names, so settings read the same in both.
- **StochDivergence:** the stochastic in `EvalCell` is its Sto Main formula (MT5's Stochastic, Low/High). If StochDivergence's formula changes, port it here. If its default %K / slowing change, change `InpStochK` / `InpStochSlowing` too.
- **CurrencyStrengthMatrix and FxMomentumMatrix_H1:** the scanner reads the global variables their `PublishList` writes. Keep the names (`CSM_L_`, `FMMH1_L_`, `<PAIR>`, `TIME`), the values (+1 / −1 / 0) and the heartbeat. If FMM's prefix changes, change `GV_FMM` here.
- **TrendPatternScanner:** the alert rules (`CheckNew`, `IsFresh`, start-up silence), `OpenChart` / `TemplatePath` and the scrollbar come from there. A fix to one usually belongs in both.
- **FxMomentumMatrix:** the pair lookup is a copy of its `Include/FxMomentumMatrix.mqh` functions.

## Known behaviour and pitfalls

- **Weekends:** nothing alerts; the last candles aren't fresh.
- **Non-standard timeframes:** M6, M10, M12 and M20 are built by the terminal from M1. The first load after a restart can take a few retries (the info line shows "loading").
- **One CSM and one FMM per terminal:** a second instance writes the same global variables, and removing either deletes them until the other writes again (within 5 s). CSM in "Chart timeframe" mode publishes the list for its chart's timeframe.
- **Lists change during the day:** a pair can leave a list right after its signal closed; it alerted if it was on the list at the scan that saw the signal.
- **FMM's RANGE rows count** as listed: they're in UPTRENDS / DOWNTRENDS, only dimmed.
- **Touch on the forming candle:** `touch` can appear and disappear within a candle; signals use closed candles only.
- **Panel width:** with more than 7 timeframes on, rows pass 70 characters and may be cut off at 150% scaling.
- **Old CSM / FMM:** before CSM 2.92 / FMM 1.07 they published nothing, so the lists show `off`. Remove and re-add them, or restart the terminal, if a chart still runs the old build.

## Design decisions

| Decision | Why |
|---|---|
| New indicator, not a mode of TrendPatternScanner | Different symbols (a fixed 28-pair list, not Market Watch), a different trend (SMA slope, not TSM), the SMA touch, and a grid instead of a hit list. Separate prefixes let both run together. |
| SMA computed from `CopyRates`, no `iMA` | 28 pairs × 7+ timeframes would be 196+ handles to wait on; 30 closes per cell is cheap and matches MT5's SMA exactly. |
| Trend = SMA slope (Galib's choice) | It's what Galib sees on the chart (the Bollinger middle line), with nothing extra to load. |
| CandleSetups' engulfing rule (Galib's request) | So the scanner agrees with the arrows Galib knows. Ported, not `iCustom`: CandleSetups draws bitmaps and has no buffers to read, and 196 hidden copies would be heavy. |
| `EB_SkipIfOutside` off (Galib's choice) | An engulfing that also takes out the previous high and low is still a pullback entry; CandleSetups only hides it to avoid two arrows on one candle. |
| Lists via global variables written by CSM and FMM | Galib keeps both open. Recomputing their lists here would need their inputs copied and kept equal; reading their panels' text would break with any layout change. A heartbeat shows when one isn't running. |
| Either list by default (Galib's choice) | More alerts than requiring both. "Both" is one input away. |
| Alerts pause when no list is usable | In list mode an alert means "on the list"; alerting on everything because a list went missing would break that. The header and one popup say so. |
| Grid of every pair (Galib's choice) | Shows where pullbacks are building (`touch`) before a signal, not only finished signals. |
| Stochastic filter (1.01, Galib's request) | Only pullbacks that pushed StochDivergence's blue line to overbought (SELL) / oversold (BUY). Recomputed, not `iCustom`: 196 hidden StochDivergence copies would each draw lines and alert, and the formula needs only 7 bars. |
| Stochastic window = the touch window, 3 candles (Galib's choice) | Ties the stochastic extreme to the same pullback as the SMA touch. |
| Engulfings failing the stochastic are hidden (Galib's choice) | The grid then shows only full setups. Grey stays for "on no list". |
| `touch` needs the stochastic too (1.01) | `touch` means "an engulfing now would signal". Without the stochastic it would light up on pullbacks that can't signal. |

## Testing a change

There is no way to run MT5 from a script, so test on a chart after deploying.

1. `deploy.ps1` ends with `0 errors, 0 warnings` in every terminal.
2. With CurrencyStrengthMatrix and FxMomentumMatrix_H1 open, add the scanner to any chart. Within seconds the grid shows 28 pairs × 7 timeframes, `··` clears, and the lists line shows `CSM live | FMM live`.
3. The `C` column matches CSM's POTENTIAL TRADES (▲ for BUY rows, ▼ for SELL rows); the `F` column matches FMM's UPTRENDS / DOWNTRENDS. F3 (Global Variables) shows `CSM_L_*` and `FMMH1_L_*`, with `_TIME` updating.
4. Click a cell: the chart opens on that timeframe with Bollinger Bands (20). The middle line's slope over the last 5 candles matches ▲ / ▼; candles marked `touch` / `BUY n` reached it as described. Add CandleSetups (default inputs) to that chart: each BUY / SELL candle carries its yellow EB arrow, or a white OB arrow when it's also an outside bar.
5. On the same chart, with StochDivergence (5,3,3) on it: for each BUY, the blue line was below 20 on the engulfing candle or one of the 2 before it; for each SELL, above 80. The cell tooltip's `stoch` value is the Data Window's Sto Main on one of those 3 candles (the lowest for a BUY, the highest for a SELL), rounded. Turn the stochastic filter off: more BUY / SELL appear, and the header loses `+ STO 20/80`.
6. Remove FMM: the lists line shows `FMM off`, the `F` column shows `?`, and CSM-listed pairs still alert. Remove CSM too: `PAUSED`, everything grey, and one popup (after the first minute). Add one back: one "resumed" popup.
7. When an allowed BUY / SELL candle closes, one popup appears within the rescan interval. Reloading the indicator doesn't repeat it. At the weekend nothing alerts.
8. Set "Alert only for pairs listed by" to All pairs: nothing is grey for list reasons, and the lists line says the lists are ignored.
9. Make the chart short: a scrollbar appears; the wheel, the arrows and the track scroll; the chart doesn't scroll while the mouse is over the panel; a click still opens the pair shown.
10. The Experts log prints the BUY / SELL list when it changes, with `(not on the lists)` where the mode wouldn't alert.
