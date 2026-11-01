# TrendPatternScanner: design and maintenance notes

Everything needed to change this indicator safely: what it does, how each part works, why it works that way, and what to test. User-facing basics are in the [README](../README.md#trendpatternscanner); version history is in [CHANGELOG.md](../CHANGELOG.md).

Current version: **1.13** (`#property version` in `TrendPatternScanner.mq5`).

## Purpose

One panel that lists engulfing and outside bars that point the same way as the trend:

- **Patterns:** bullish / bearish engulfing and outside bars on the last closed candle, taken from `EngulfingOutsideScanner.mq5` 2.72. EngulfingOutsideScanner 2.80 moved to SmaEngulfScanner's engulfing rules; this scanner kept the old ones.
- **Trend:** the TSMomentum v4 trend state (UPTREND / DOWNTREND / NO TREND), taken from `TSMomentum_v4.mq5`.
- **Rule:** a bull pattern is listed when the trend on that symbol and timeframe is UPTREND; a bear pattern when it is DOWNTREND.
- **Where:** every symbol in Market Watch, on every MT5 timeframe from M5 to H1: M5, M6, M10, M12, M15, M20, M30, H1. The original scanner covers H2 to W1; the two are meant to run side by side.

Decisions the user made when it was built (2026-10-10):

| Decision | Choice |
|---|---|
| New indicator or replace the old scanner | New indicator; both originals stay |
| Timeframes | M5 to H1, every MT5 timeframe in between |
| Which trend counts | Every trending state counts. In 1.00 that meant the phases EMERGING, HEALTHY, OVEREXTENDED, PULLBACK, RE-ENTRY; since 1.10 TSM has only UPTREND / DOWNTREND, and both count. |

## How a scan works

```
OnInit ──> first scan after 1 s
OnTimer ─> Scan() ─> DrawPanel() ─> set next timer
             │
             ├─ for each Market Watch symbol (see "two scans in a row")
             │    └─ for each enabled timeframe
             │         ├─ CopyRates(shift 1..2)          last closed candle + the one before
             │         ├─ DetectPattern()                engulfing / outside / both / none
             │         ├─ TrendAt()                      trend on the pattern candle (cached)
             │         ├─ aligned? filter? -> add a Hit
             │         └─ CheckNew()                     queue an alert if new and fresh
             ├─ SortHits()
             ├─ SendAlerts()                             popup per hit, one combined push
             └─ PrintHits()                              Experts log, only when the list changes
```

### Timer

| When | Next scan |
|---|---|
| After loading | 1 s |
| Some history still loading (`g_pending > 0`), fewer than 12 retries so far | 5 s (or the rescan interval if that is shorter) |
| Otherwise | `Rescan every N seconds` (default 10, minimum 2) |

`g_pending` counts symbol/timeframe pairs whose candles or trend history weren't available yet. They are retried; they aren't shown until they load.

### Which symbols are scanned

`SymbolsTotal(true)` / `SymbolName(i, true)`: the Market Watch list at the moment of the scan.

**Two scans in a row:** after the first scan, a symbol is scanned only if it was also in Market Watch at the previous scan (`g_prevSyms`, `InList`). On the first scan after loading, every symbol is scanned straight away.

Why: scripts like `RoundNumberAudit` add every broker symbol to Market Watch for a second or two and then remove it. Without this rule the scanner picked those symbols up, downloaded their history and alerted on them (see [Known behaviour](#known-behaviour-and-pitfalls)).

Cost: a symbol you add to Market Watch while the scanner is running shows up one scan later (up to 10 s).

### Pattern rules (`DetectPattern`)

All rules compare the last closed candle (`cur`, shift 1) with the one before (`prev`, shift 2).

| Pattern | Rule |
|---|---|
| Direction | `cur` close > open is bullish, close < open bearish. A doji (close == open) is never a pattern. |
| Engulfing, "Close beyond previous open" (default) | `prev` is the opposite colour and `cur` closes beyond `prev`'s open. `cur` may open inside `prev`'s body (gaps are common on lower timeframes and indices). |
| Engulfing, "Strict: body engulfs previous body" | `prev` is the opposite colour, `cur`'s body covers `prev`'s body, and at least one side is strictly beyond. |
| Outside bar | `cur` high > `prev` high and `cur` low < `prev` low. Direction comes from `cur`'s colour. |
| Both | A candle can be engulfing and outside at once ("Engulf+Out", brighter colour). |

### Trend engine (`TrendAt` and the functions below it)

A port of the TSMomentum v4.10 trend state, so the scanner agrees with what TSM shows on the chart without loading hundreds of hidden TSM copies (see [Design decisions](#design-decisions)).

**Which bar:** the trend is read on the pattern candle itself (shift 1), the same bar TSM's panel shows in its default closed-bar mode.

**History used:** `Bars for the trend calculation` (5000) + warm-up − 1 closed bars, ending at the pattern candle. Warm-up (`g_needed`) = longest lookback + 1 = 289 with defaults. With 0 it uses all available history.

**Steps per bar** (`UpdateState`, `LookbackAt`, `ReturnTStat`, `ComputePhase`):

1. **Prefix sums** of 1-bar log returns, squared returns and absolute returns, so every rolling window is O(1).
2. **Adaptive lookback** (on by default): the Kaufman efficiency ratio over 96 bars (|net move| / path length), EMA-smoothed over 20 bars, is mapped geometrically onto 32...288 bars. A random-walk ratio (1/√96) gives the centre lookback of 96; a ratio of 0.5 or more gives 32 (clean trend); 0 gives 288 (chop).
3. **Trend t-stat** over that lookback: lookback log return / (bar-return std × √lookback). Roughly N(0,1) when there is no trend. The "Legacy" method (OLS of log price on time) is kept only for comparison; it is inflated and O(n) per bar.
4. **Trend state** with an entry / exit band:
   - It turns on (UP if t > 0, DOWN if t < 0) when |t| ≥ 1.5 and the lookback move is at least `Min move %` (0 = no minimum).
   - Once on, it stays on while t keeps its sign and |t| ≥ 1.0.
   - Otherwise it is NO TREND.

The state depends on the previous bar's state, so it is computed bar by bar from the start of the window.

**Results** (`TREND_OK`, `TREND_PENDING`, `TREND_NODATA`):

| Result | When | Effect |
|---|---|---|
| OK | enough history, last copied bar is the pattern candle | trend shown, filter applied |
| PENDING | history still downloading, or the copy doesn't end at the pattern candle yet | not shown this scan, retried |
| NODATA | history synchronized but shorter than the warm-up + 1 | shown only if the filter is off or "Also list filtered" is on, as "not enough history" |

**Cache:** one entry per `symbol|timeframe` (`g_tcKey`, `g_tcInfo`) holding the trend for one candle. It is reused until a new candle closes, so each pair is computed once per candle, and only for pairs that have a pattern.

**Matching TSM:** TSM starts its window earlier because its conviction signal needs a longer warm-up. The trend state re-syncs the first time |t| leaves the 1.0 to 1.5 band, long before the last bar, so both show the same state on the pattern candle. The t-stat can differ in the second decimal only if TSM has been on its chart for a long time with a different history start.

### Filter

`aligned` = trend is OK and not NO TREND, and the pattern direction matches it (bull with UP, bear with DOWN).

| `Only list patterns in the trend direction` | `Also list filtered patterns` | What is listed | What alerts |
|---|---|---|---|
| on (default) | off (default) | aligned only | aligned |
| on | on | aligned, then the rest dimmed at the bottom | aligned |
| off | (ignored) | every pattern, trend as information | every pattern |

`Passes()` is the single place that decides "listed in normal colours and alerted".

## Alerts (`CheckNew`, `IsFresh`, `SendAlerts`)

A pattern alerts only when **all** of these hold:

1. **It passes the filter** (`Passes`).
2. **The candle is fresh:** it closed less than one bar ago, by broker server time (`TimeTradeServer`). It is still the latest closed candle in real time. Older patterns stay in the panel but never alert.
3. **It hasn't alerted before:** a terminal global variable `TPS_A_<symbol>_<tf>` stores the open time of the last candle alerted for that pair. Reloading the indicator, switching charts or restarting the terminal doesn't repeat an alert.
4. **The scanner isn't in start-up silence:** the very first time a pair is ever seen on a terminal (no global variable yet) during start-up, it is recorded silently. Start-up ends when a scan finishes with nothing pending, or after 12 retries. This only matters on a terminal that has never run the scanner.
5. **The symbol has been in Market Watch for two scans** (see above), except on the first scan.

Output:

- **Popup** (`Popup alert`, on): one `Alert()` per pattern: `Trend pattern: M15 ZARJPY Bull Engulf+Out | UPTREND t+1.32`.
- **Push** (`Push notification`, off): one combined message per scan, cut to 255 characters (MT5's limit; MT5 also rate-limits pushes).

Why rule 2 exists (added in 1.11): on a Sunday the scanner alerted on Friday's candles for symbols it was seeing for the first time. Before 1.11 nothing checked a candle's age.

## Panel

```
TREND PATTERNS  |  31 sym x 8 TF  |  4 bull  2 bear  |  3 filtered
Scan 07:04:31  |  loading: 2  |  click a row to open
TF   Symbol     Pattern         Time      Ago      Trend
M15  EURAUD     Bear Engulfing  Fri 23:30 6h 18m   DOWNTREND t-1.84
M20  AUS200     Bull Outside    Fri 22:20 7h 23m   UPTREND t+2.39
Rows 1-20 of 45  |  mouse wheel or arrows to scroll
```

| Part | Detail |
|---|---|
| Header | symbols in Market Watch × timeframes, bull / bear counts of listed (aligned) patterns, filtered count when shown |
| Info | last scan time (local), history still loading, "filter off" when the filter is off |
| Columns | TF (4), Symbol (10), Pattern (15), Time (9), Ago (8), Trend (rest). About 70 characters a row. |
| Time | the pattern candle's **open** time in server time, as day + hh:mm (M5 to H1 patterns are always from the last few days) |
| Ago | time since the candle **closed**, in server time |
| Trend | `UPTREND` / `DOWNTREND` / `NO TREND` and the t-stat, or "not enough history" |
| Sort | listed (aligned) rows first, then newest candle close, then lower timeframe, then symbol A to Z |
| Colours | bull green, bull engulf+outside lime, bear salmon, bear engulf+outside tomato, filtered grey |
| Click a row | opens that symbol / timeframe in its own chart with the template from "Template for charts opened from the list" applied (`OpenChart`, `TemplatePath`), or brings an already open one to the front without touching it |
| Scrolling | appears when there are more rows than `Rows visible at once` (20). Wheel: 3 rows; arrows: 1 row; click the track: a page. The chart's own scrolling is paused while the mouse is over the panel. |

**Why the columns are in this order and this narrow (1.00):** the user's display runs at 150% scaling. The first layout was about 92 characters (about 950 px), and the time columns at the right end were cut off at the chart edge. Time now sits before Trend and rows are about 70 characters. Keep it that way: add width only at the end of the row, and keep labels short.

**How it draws:** objects are created once and updated in place (`EnsureObject`), never deleted and recreated, so scrolling doesn't flicker. Rows are named by screen slot (`TPS_row_0`, `TPS_row_1`, ...); scrolling only changes their text and colour. Objects not used in the current layout are deleted at the end of `DrawPanel`. Width is measured with `TextGetSize` over every row, so it doesn't jump while scrolling.

## Inputs

| Group | Input | Default | Notes |
|---|---|---|---|
| Timeframes | Scan M5, M6, M10, M12, M15, M20, M30, H1 | all on | at least one needed |
| Patterns | Show bullish patterns / Show bearish patterns | on / on | at least one needed |
| | Engulfing | on | |
| | Engulfing rule | Close beyond previous candle's open | or Strict body engulfs body |
| | Outside bar | on | at least one of engulfing / outside needed |
| Trend filter | Only list patterns in the trend direction | on | off = list everything |
| | Also list filtered patterns | off | dimmed, never alerted |
| | Bars for the trend calculation | 5000 | same as TSM's "Bars to calculate"; 0 = all history |
| Trend settings | Lookback | 96 | centre when adaptive |
| | Adapt lookback | on | |
| | Shortest / longest lookback | 32 / 288 | |
| | Efficiency-ratio window / smoothing / strong level | 96 / 20 / 0.5 | strong level must exceed 1/√window |
| | Log returns | on | for the lookback return (min move check, legacy t-stat) |
| | Price source | Close | |
| | t-stat method | Returns | Legacy = OLS, needs higher levels (~2.0 / 1.5) |
| | Trend turns on when \|t\| reaches | 1.5 | |
| | Trend stays on until \|t\| falls below | 1.0 | must be between 0 and the entry level |
| | Min lookback move % to turn on | 0 | 0 = off |
| Scanning & alerts | Rescan every N seconds | 10 | minimum 2 |
| | Popup alert / Push notification | on / off | |
| | Print the list to the Experts log | on | prints only when the list changes |
| Panel | X / Y offset, font size | 10 / 25 / 9 | |
| | Rows visible at once | 20 | minimum 5 |
| | Template for charts opened from the list (`InpOpenTemplate`) | `regular currency pair (clean)` | a template in `MQL5\Profiles\Templates`, with or without `.tpl`; "" = none. The setup kit installs this one; a terminal without it opens the chart with MT5's default. Until 1.12 `InpTemplate`, `regular currency pair` |
| | Colours | | background, border, header, info, bull, bull both, bear, bear both, filtered, scrollbar track and thumb |

The trend settings must match TSMomentum v4's defaults. If TSM's defaults change, change them here too.

## Names it uses in the terminal

| Name | What | Lifetime |
|---|---|---|
| `TPS_*` | chart objects (panel) | deleted when the indicator is removed |
| `TPS_A_<symbol>_<tf>` | global variable: last alerted candle per pair | persistent (MT5 keeps unused global variables 4 weeks) |
| `TPS_S_<chart id>` | global variable: scroll position, kept across reloads | temporary: cleared when the terminal closes or the indicator is removed |

These don't collide with `EngulfingOutsideScanner` (`EOS_`), `TSMomentum_v4` (`TSM4_`) or the others, so all can run on one terminal.

## Code map

| Section in `TrendPatternScanner.mq5` | Functions |
|---|---|
| Lifecycle | `OnInit`, `OnDeinit`, `OnCalculate` (does nothing; all work is on the timer), `OnTimer` |
| Interaction | `OnChartEvent` (mouse move / wheel, scroll buttons, track, row click), `OpenChart`, `TemplatePath` |
| Scanning | `Scan`, `DetectPattern`, `Passes` |
| Trend engine | `InitTrendEngine`, `TrendAt`, `CacheFind`, `AppliedPrice`, `ResizeState`, `WindowStd`, `UpdateState`, `LookbackAt`, `ReturnTStat`, `LegacyTrendTStat`, `MoveBigEnough`, `ComputePhase` |
| Alerts | `CheckNew`, `IsFresh`, `InList`, `SendAlerts`, `PrintHits` |
| Panel | `DrawPanel`, `EnsureObject`, `IsUsed`, `PushLine`, `CreateRect`, `CreateButton`, `CreateLabel` |
| Helpers | `AddTf`, `VisibleRows`, `ScrollBy`, `InPanel`, `ScrollGv`, `SetTimer`, `SortHits`, `HitLess`, `RowText`, `CandleTime`, `AgoText`, `RowColor`, `PatternName`, `TrendText`, `PhaseName`, `TfName` |

Data: `Hit` (one listed pattern: symbol, timeframe, pattern bits, direction, candle time, trend result, trend state, t-stat, aligned), `TrendInfo` (cached trend for one candle).

## Keeping it in sync

**With `TSMomentum_v4.mq5`:** the trend engine here is a copy. If TSM's trend math, its trend-state rule or its defaults change, port the change into these functions and inputs:

- `UpdateState`, `LookbackAt`, `ReturnTStat`, `LegacyTrendTStat`, `MoveBigEnough`, `ComputePhase`
- the validation and warm-up in `InitTrendEngine`
- the "Trend settings" inputs and their defaults

TSM's Baz conviction, volatility sizing and BUY / SELL signal are not ported: they don't affect the trend state.

**With `EngulfingOutsideScanner.mq5`:** the two share the outside-bar rule, the panel, the scrolling and the alert rules. A fix to one of those usually belongs in both. They shared the engulfing rules too, until EngulfingOutsideScanner 2.80 (Galib's choice: that scanner only). Differences:

| | EngulfingOutsideScanner | TrendPatternScanner |
|---|---|---|
| Engulfing | SmaEngulfScanner's (CandleSetups' Original by default, 3- / 4-candle engulfing, close at or beyond 78.6% of the range), since 2.80 | Close beyond previous open (default) or Strict, EngulfingOutsideScanner 2.72's |
| Timeframes | H2, H3, H4, H6, H8, H12, D1, W1 | M5, M6, M10, M12, M15, M20, M30, H1 |
| Trend filter | none | TSM trend |
| Columns | TF, Symbol, Pattern, Candle (date + time), Ago | TF, Symbol, Pattern, Time, Ago, Trend |
| Rescan | 60 s | 10 s |
| Start-up silence | first scan only | until nothing is pending |
| Prefixes | `EOS_`, `EOS_A_`, `EOS_S_` | `TPS_`, `TPS_A_`, `TPS_S_` |

## Known behaviour and pitfalls

- **`RoundNumberAudit` and Market Watch.** With `All broker symbols = true` (its default), the script adds every broker symbol (251 on Fusion Markets) to Market Watch one at a time and removes it again. On 2026-10-11 many weren't removed, probably because the scanners were reading their history at the time. Those symbols then stay in Market Watch and are scanned for real: crypto (BCHUSD, DOTUSD) trades at weekends and alerts with fresh candles. If the header shows hundreds of symbols, clean Market Watch (load a saved symbol set, or Hide All and add yours back). Since 1.11 the two-scans rule keeps the scanner away from symbols the script adds only briefly.
- **Weekends.** FX and indices don't alert at weekends (their last candles are stale). Crypto does, correctly.
- **Illiquid symbols.** MT5 creates a new candle only on the next tick. If a symbol has no tick for more than one bar after the pattern candle closes, the pattern can be found too late to count as fresh, and it is listed without an alert.
- **Non-standard timeframes.** M6, M10, M12 and M20 are built by the terminal from M1. The first load after a restart can take a few retries (the info line shows "loading").
- **History needed.** About 5,300 closed bars per symbol and timeframe (5000 + 289 warm-up). Less shows "not enough history" (counted as filtered).
- **Server time.** Time, Ago and freshness use broker server time; the "Scan" time in the info line is local time.
- **After a deploy.** MT5 normally reloads a running indicator when its `.ex5` is recompiled. On 2026-10-11 the terminal journal didn't confirm a reload after a command-line compile. If the panel still behaves the old way, remove and re-add the indicator, or restart the terminal.
- **Load.** A scan is cheap: 2 candles per pair, plus the trend (about 5,300 bars) only for pairs with a pattern, once per candle. Scanning hundreds of symbols on 8 timeframes still means a lot of history downloads on first load.

## Design decisions

| Decision | Why |
|---|---|
| Port TSM's trend engine instead of `iCustom(TSMomentum_v4)` | iCustom would mean about 240 hidden TSM instances (30 symbols × 8 timeframes), each needing about 30 positional parameters passed correctly. Left at defaults, each would draw its own panel and send push alerts. The port computes the same state only where there is a pattern. |
| Trend on the pattern candle (shift 1), not the candle before | Matches what the TSM panel shows in closed-bar mode, so a row can be checked against TSM on the chart. One candle barely moves a t-stat over 32 to 288 bars. |
| New indicator, not a change to EngulfingOutsideScanner | The user keeps using the original on H2 to W1. Separate prefixes let both run together without blocking each other's alerts. |
| Rescan every 10 s (60 s in the old scanner) | M5 candles close every 5 minutes; a pattern should appear within seconds. A scan reads only 2 candles per pair, so it is cheap. |
| Time before Trend, compact labels | 150% display scaling cut off the right end of wider rows. |
| Clean template by default, input renamed (1.13) | `regular currency pair` carries 420 saved drawings from the chart it was saved on, which would be pasted onto every chart opened. Renaming the input makes charts that saved the old template load the new default without being touched. |
| Template only on charts the scanner opens (1.12) | The user asked for clicked charts to arrive set up. An already open chart is only brought to the front, so lines drawn on it aren't wiped. One template for every symbol (the user's choice), named by an input. The template must not contain a scanner, or every clicked chart would start another one. |
| Alerts only for fresh candles (1.11) | Stops alerts on old candles found late: weekends, slow history downloads, symbols added for a moment. |
| Two scans in Market Watch before scanning (1.11) | Stops scripts that briefly add every broker symbol from causing scans, downloads and alerts. |
| Two-state trend instead of seven phases (1.10, follows TSM 4.10) | See TSMomentum_v4 4.10 in the changelog: the phases flickered and rarely reached RE-ENTRY; the entry / exit band cuts switches by about 60%. |

## Testing a change

There is no way to run MT5 from a script, so test on a chart after deploying.

1. `deploy.ps1` ends with `0 errors, 0 warnings` in every terminal.
2. Add the scanner to any chart. The panel fills within a few seconds; "loading" disappears.
3. Click a row: the chart opens. Add `TSMomentum_v4` with default inputs: its headline matches the row's Trend column.
4. Set `Also list filtered patterns` on: dimmed rows appear at the bottom, each with NO TREND, the opposite trend, or "not enough history".
5. Set `Only list patterns in the trend direction` off: every pattern is listed in normal colours, and the info line says "filter off".
6. Alerts: when a candle closes with an aligned pattern, one popup appears within the rescan interval. Reloading the indicator doesn't repeat it. At the weekend, FX and index symbols don't alert.
7. The Experts log (`MQL5\Logs\<date>.log` in the terminal's data folder) prints the list whenever it changes. Use it to check what the scanner saw.
8. Scroll with the wheel, the arrows and the track; the chart itself shouldn't scroll while the mouse is over the panel.
