# MT5 indicators

MetaTrader 5 indicators. Each `.mq5` is the source; the `.ex5` next to it is the compiled copy.

| File | What it does |
|---|---|
| `TrendPatternScanner.mq5` | Scans every Market Watch symbol on M5, M6, M10, M12, M15, M20, M30 and H1 for bullish / bearish engulfing and outside bars on the last closed candle, and lists only the ones that point the same way as the TSMomentum v4 trend (bull patterns in an uptrend, bear patterns in a downtrend). The TSM v4 trend engine is built in. |
| `EngulfingOutsideScanner.mq5` | The original pattern scanner: engulfings on H2 to W1, no trend filter. Its engulfings follow SmaEngulfScanner's rules (2.80): CandleSetups' engulfing closing at or beyond the 78.6% fib of its range, including the 3- and 4-candle engulfing. Since 2.90 it lists them only when StochDivergence's blue line is above 50 (bearish) / below 50 (bullish; 80 / 20 in 2.90), on the engulfing candle itself since 2.93, and outside bars are off by default. Its list shows the signals on each timeframe's latest closed candle (2.97), and a tab per timeframe holds that timeframe's last 30 (2.96), with a countdown to that timeframe's candle close under it (2.98). Guide: [docs/EngulfingOutsideScanner.md](docs/EngulfingOutsideScanner.md). |
| `SmaEngulfScanner.mq5` | A grid of the 28 FX pairs (and since 1.40 the SGD pairs and gold, since 1.42 IndexMomentumMatrix's indices, since 1.47 XAGUSD, since 1.53 USDMXN and EURMXN again) × the timeframes you pick (M5 to M30 by default). Each cell shows a pullback to the 20 SMA (`touch`) or a BUY / SELL: an engulfing (CandleSetups' rule) closing at or beyond the 78.6% fib of its range, after price touched the SMA (within 0.15 ATR), in the daily bias' direction (DailyPivots: above / below today's PP), with StochDivergence's blue line at or below 20 (BUY) / at or above 80 (SELL) and, on the engulfing candle itself, below / above 50, closing on the trade side of the M30 EMA 200, and nothing once the day has reached R3 / S3. It alerts when one closes; by default only for pairs CurrencyStrengthMatrix and FxMomentumMatrix_H1 both list that way, lists it builds itself with their code (since 1.36, so neither has to run). See [SmaEngulfScanner](#smaengulfscanner). |
| `SesCompanion.mq5` | A companion panel for SmaEngulfScanner, top right: when SES alerts (the pairs' alert window and each index's cash session, open or closed with the time left) and today's high / medium economic news for its currencies from MT5's calendar, actual against forecast or a countdown. Click a row for details. See [SesCompanion](#sescompanion). |
| `BandReversalScanner.mq5` | SmaEngulfScanner turned around for reversals in the Asian session: the same grid, but a BUY / SELL is a close outside a wide Bollinger Band (width at least 1.5x its 100-candle average) followed by an engulfing back the other way, with the blue line at 20 / 80. It alerts from the Asia open to an hour before the Frankfurt open and from the London close to an hour before the New York rollover, by default only for pairs on neither CSM's nor FMM's list, and Ledger picks up its alerts. See [BandReversalScanner](#bandreversalscanner). |
| `TSMomentum_v4.mq5` | Time Series Momentum for one chart: return-based trend t-stat with adaptive lookback, Baz et al. conviction signal, and a two-state trend (UPTREND / DOWNTREND or NO TREND) with a dashboard. |
| `StochDivergence.mq5` | Stochastic (5,3,3) with regular and hidden divergence: arrows in the indicator window, trendlines on price and oscillator. Non-repainting and light enough to load from a template without lag. |
| `DailyPivots.mq5` | Today's daily pivot points (Fibonacci by default, or standard) as full-width lines, a bullish / bearish bias label with yesterday's H / L / C, and round-number lines (00 and 50 levels) spaced to suit each symbol. Needs `Include/RoundNumberStep.mqh`. |
| `CandleCountdown.mq5` | Time left until the current candle closes, next to the candle (at the bid) and/or in a chart corner. Counts every second even without ticks, turns orange-red in the last 30 seconds, optional sound. |
| `CandleFib.mq5` | Fibonacci levels on one candle with one key: hover the mouse over a candle and press F for levels from exactly its high to its low (0 at the end it opened, 138.2 / 161.8 extensions the way it closed). F on it again, or Shift+F anywhere, removes them. See [CandleFib](#candlefib). |
| `CurrencyStrengthMatrix.mq5` | Ranks the 8 major currencies by strength (ATR-normalized log-return across all 28 pairs, z-scored, H1 + H4 blend or the chart's timeframe), plus SGD, XAU (gold), since 3.20 XAG (silver) and since 3.30 MXN again, from their pairs with the missing ones filled from crosses (since 3.00; the 8's values don't change), with bars, a MARKET line (QUIET / NORMAL / ACTIVE: the 28 pairs' last-hour M15 candle size as a % of their usual over the past week, rollover hour left out), plus a POTENTIAL TRADES column: every pair whose strong currency is above 0, weak currency below 0 and gap at least the minimum, with the furthest daily Fibonacci pivot hit today in the trade direction (R1-R3 for buys, S1-S3 for sells, DailyPivots' levels), ADX, stretch and an OPEN button per row (new charts get the template `regular currency pair ltf (clean)`, Fusion only, set by an input). A list longer than the strength column scrolls with the mouse wheel or page arrows (since 3.01). It publishes the POTENTIAL TRADES list for SmaEngulfScanner. Needs `Include/CurrencyStrengthCore.mqh` and `Include/CurrencyStrengthExtra.mqh`. |
| `PairStrengthSpread.mq5` | Compact top-right panel for the chart's own pair (the 28 FX pairs, the SGD and gold pairs since 1.40, XAGUSD since 1.43, USDMXN and EURMXN since 1.44): base and quote strength, and a status line with their gap and whether they're in opposite phases (POTENTIAL BUY / SELL, GAP < min, BOTH STRONG / WEAK). Same numbers as CurrencyStrengthMatrix. Needs `Include/CurrencyStrengthCore.mqh` and `Include/CurrencyStrengthExtra.mqh`. |
| `IndexMomentumMatrix.mq5` | CurrencyStrengthMatrix for equity indices: per index a momentum value (14-bar return in ATR units, M15 + H1) and a move state (EARLY / RUN / PULL / EXT / RANGE), strongest up to strongest down, around the clock, with a dot while the cash session is open and, in cash hours, which way the session is trending (TODAY: the first 30 minutes' range and the session VWAP). See [IndexMomentumMatrix](#indexmomentummatrix). |
| `IndexMomentumPanel.mq5` | Compact top-right panel for the chart's own index, PairStrengthSpread's design for IndexMomentumMatrix: momentum on M15 and H1, a status chip with the move state (↑ EARLY / RUN / PULL / EXT, RANGE, NO CLEAR MOVE), today's pivot level and the blended value, the time to the index's cash close (amber in the last 30 minutes), and in cash hours IMM's TODAY with how long it has held. Same numbers as IndexMomentumMatrix. Needs `Include/IndexMomentumCore.mqh`, `Include/IndexSessions.mqh`, `Include/IndexCashTrend.mqh` and `Include/DailyPivotHit.mqh`. |
| `FxMomentumMatrix_H1.mq5` | IndexMomentumMatrix for the 28 major FX pairs on H1 + H2, plus the SGD pairs and gold the broker has (since 1.12; they test the same as the 28) XAGUSD (since 1.15; not tested) and USDMXN and EURMXN (since 1.16; they tested the same as the 28 in 1.13), with thresholds tested on Fusion's and FTMO's FX data. Pairs moving up go under UPTRENDS and pairs moving down under DOWNTRENDS. Each shows its momentum value, move state and the furthest daily Fib pivot hit today (CurrencyStrengthMatrix's PIVOT), and a footer counts the pairs with no clear move. The panel sits top-left and scrolls when the pairs don't fit. Clicking a pair opens it with `regular currency pair ltf fx (clean)`. It publishes its UPTRENDS / DOWNTRENDS for SmaEngulfScanner. Need `Include/FxMomentumMatrix.mqh`, `Include/IndexMomentumCore.mqh`, `Include/IndexSessions.mqh` and `Include/DailyPivotHit.mqh`. See [FxMomentumMatrix](#fxmomentummatrix). |
| `FxMomentumMatrix_HTF.mq5` | FxMomentumMatrix_H1 on H12 candles (a D1 blend is optional), for the higher-timeframe picture: the same panel without the PIVOT column (since 1.10), click-to-open and published list (`FMMHTF_L_*`), with thresholds from its own test (gate 0.75, ADX 23). Needs the same four include files. See [FxMomentumMatrix](#fxmomentummatrix). |
| `FxMomentumPanel.mq5` | Compact top-right panel for the chart's own FX pair, PairStrengthSpread's design for FxMomentumMatrix_H1. It shows today's furthest daily pivot hit (R1–R3 / S1–S3), momentum on H1 and H2, and a status chip with the move state (↑ EARLY / RUN / PULL / EXT, RANGE, NO CLEAR MOVE) and the blended value. Same numbers as FxMomentumMatrix_H1. It's in `regular currency pair ltf fx (clean)`. Needs `Include/IndexMomentumCore.mqh` and `Include/DailyPivotHit.mqh`. |
| `FXVolIndex.mq5` | FX volatility for the whole market, from the 28 major and minor pairs, as a panel in words. It shows the last hour against normal for this time of day (QUIET / NORMAL / BUSY … and heating up / cooling / settling / waking up), whether the move is broad or one currency's, the last 12 hours as small bars, what this hour is usually like, and Day / Week / Month gauges showing where FX volatility sits in its year (1.07). The same gauges follow for SmaEngulfScanner's other symbols in four groups (SGD · MXN, metals, indices, oil), each read against its own past (1.07; gauges since 1.08). Since 1.10 each section also says whether DailyPivots' S3 to R3 range is narrow or wide and expanding or contracting. Each row has its figure beside it, and a click opens its details under the panel (1.03). Its Today reading and hourly bars also tell SmaEngulfScanner when to keep alerting after London (1.01–1.02), and since 1.06 it writes its daily figures for Ledger, which tags each trade with the week's and month's volatility. See [FXVolIndex](#fxvolindex). |
| `ZScoreReversion.mq5` | Compact top-right panel: how far price is from its 20 SMA as a z-score (±2 = the Bollinger Bands (20, 2)), and how often this symbol's past candles with a z like now's touched the SMA (the middle band) within 10 candles, with the number of cases, next to how often a random walk made from the same candles did. History, not a forecast. See [ZScoreReversion](#zscorereversion). |
| `Scripts/RoundNumberAudit.mq5` | Script: writes the round-number spacing DailyPivots would use for every broker symbol to `MQL5\Files\RoundNumberAudit.csv`. |
| `Scripts/OpenAllCharts.mq5` | Script: opens one chart per Market Watch symbol on a chosen timeframe (H4 by default) with a template on each, optionally closing every other chart first. See [OpenAllCharts](#openallcharts). |
| `Scripts/IndexHistoryExport.mq5` | Script: loads the IndexMomentumMatrix indices' history from the broker (M15 from 2022 by default) and writes it to CSV for testing IMM outside MT5. See [IndexHistoryExport](#indexhistoryexport). |
| `Scripts/FxHistoryExport.mq5` | Script: the same for the 28 major FX pairs, any list of timeframes in one run (H12 and D1 from 2000 by default), for testing FxMomentumMatrix outside MT5. Since 1.20 the pair set "SGD pairs and gold" exports those 10 on M15, H12 and D1 in one go, since 1.30 "ZAR and MXN pairs" the 4 exotic ones, and since 1.40 "Oil" XTIUSD and XBRUSD on M1, M5, M15, H1 and D1. See [FxHistoryExport](#fxhistoryexport). |
| `Scripts/SpreadAudit.mq5` | Script: measures the usual spread of every broker symbol (median of the last 28 days' M1 bars) and writes it to `MQL5\Files\SpreadAudit-<server>.csv`, in points, as a % of the daily range and in basis points, so spreads compare across pairs, indices and metals. See [SpreadAudit](#spreadaudit). |
| `Scripts/SessionSpreads.mq5` | Script: measures a list of symbols' real spreads from every quote of the last 10 weekdays, by session (Asia, London, London + New York, New York afternoon, rollover hour) and by London hour, in pips, $ per lot and as a % of the daily ATR. Defaults to the SGD, MXN, ZAR and NOK pairs and gold. See [SessionSpreads](#sessionspreads). |
| `Experts/RolloverClose.mq5` | EA: closes every open trade on the account 10 minutes before the 17:00 New York rollover, Monday to Friday, and keeps retrying until the rollover if a close fails. See [RolloverClose](#rolloverclose). |
| `Include/RoundNumberStep.mqh` | Shared round-number spacing rule used by DailyPivots and RoundNumberAudit. |
| `Include/CurrencyStrengthCore.mqh` | Shared currency-strength engine for the 8 major currencies, used by CurrencyStrengthMatrix and PairStrengthSpread (so both always show the same values) and by SmaEngulfScanner's and BandReversalScanner's built-in CSM list. |
| `Include/CurrencyStrengthExtra.mqh` | SGD, XAU (gold), XAG (silver) and MXN on the core's scale, for CurrencyStrengthMatrix, PairStrengthSpread and SmaEngulfScanner. Each is measured against the 8 through its real pairs; missing pairs are built from two real legs through USD (or another currency), with an estimated ATR. Kept outside the 8, so the core's values don't change. |
| `Include/IndexMomentumCore.mqh` | Shared momentum and move-state engine used by IndexMomentumMatrix and IndexMomentumPanel, so both always show the same values. FxMomentumMatrix uses it too, with its own defaults. |
| `Include/FxMomentumMatrix.mqh` | Everything in FxMomentumMatrix_H1 and FxMomentumMatrix_HTF except the inputs: symbols, sections, panel. |
| `Include/DailyPivotHit.mqh` | Which of today's daily Fibonacci pivots (DailyPivots' levels) a symbol has reached, CurrencyStrengthMatrix's rule. Shared by FxMomentumMatrix and FxMomentumPanel. |
| `Include/ChartTemplateCheck.mqh` | A second look at a chart a scanner just opened with a template (SmaEngulfScanner 1.57): when MT5 has crossed its candle colours, the template is applied once more. |
| `Include/IndexSessions.mqh` | Index names, broker aliases, cash sessions and DST rules, shared by IndexMomentumMatrix, IndexMomentumPanel and IndexHistoryExport. |
| `Include/IndexCashTrend.mqh` | The cash-hours trend side (the first 30 minutes' range and the session VWAP) behind IndexMomentumMatrix's TODAY and IndexMomentumPanel's today row, so both show the same reading. |
| `Templates/regular currency pair (clean).tpl` | Chart template that TrendPatternScanner, EngulfingOutsideScanner and OpenAllCharts apply: Bollinger Bands, moving average, CandleCountdown, DailyPivots, StochDivergence and CandleFib, no saved drawings. Not deployed by `deploy.ps1`; the setup kit installs it, or copy it to that terminal's `MQL5\Profiles\Templates`. |
| `Templates/regular currency pair ltf (clean).tpl` | Chart template that CurrencyStrengthMatrix's OPEN button applies: DailyPivots, StochDivergence, CandleCountdown, PairStrengthSpread and CandleFib, no saved drawings. Not deployed by `deploy.ps1`; to use it in another terminal, copy it to that terminal's `MQL5\Profiles\Templates`. |
| `Templates/regular currency pair ltf fx (clean).tpl` | The same template with FxMomentumPanel in place of PairStrengthSpread, everything else unchanged. FxMomentumMatrix applies it when you click a pair. Fusion only; copy it to another terminal's `MQL5\Profiles\Templates` to use it there. |
| `Templates/regular index template (clean).tpl` | Chart template that IndexMomentumMatrix applies when you click an index: Bollinger Bands, moving average, CandleCountdown, DailyPivots, StochDivergence, IndexMomentumPanel and CandleFib, no saved drawings. Not deployed by `deploy.ps1`; copy it to another terminal's `MQL5\Profiles\Templates` to use it there. |

## Install

On this PC, run the deploy script (see below). It installs into every MT5 terminal at once.

On another PC or a VPS, use **MT5 Kit Installer.exe**. It holds everything you added to Fusion except TradeRelay: these indicators and scripts, your EAs (QuickLot Panel, SpreadSentinel, RolloverClose), services (LedgerBridge), include files and the 4 `(clean)` chart templates.

1. Here, run `deploy.ps1` first, then build the installer:
   ```
   powershell -ExecutionPolicy Bypass -File .\make-kit.ps1
   ```
   It writes `dist\MT5 Kit Installer.exe` (one file, about 3 MB). It leaves out MetaQuotes's own files, logs, `MQL5\Files`, chart profiles and `Libraries`. `-From FTMO` builds it from another terminal.
2. Copy the exe to the other PC. Start each MT5 there once, so it makes its data folder.
3. Double-click the exe. It lists every MT5 on the PC with what each lacks ("38 to install", "up to date"). Tick the ones you want and press **Install**.
   - It skips files a terminal already has, so running it again is safe. Tick "Also replace files that differ" to update older versions or edited templates too.
   - Each program is compiled with that terminal's MetaEditor. If that fails (an old MT5 build), it keeps the kit's `.ex5` and says so in the log.
   - A terminal somewhere unusual (portable, another drive): drag its data folder onto the exe.
   - If Windows says "Windows protected your PC" (the exe isn't signed): **More info > Run anyway**.
4. Restart MT5. Start services by hand once: Navigator > Services > right-click > Start.

It works on this PC too: it fills in what the other terminals here lack.

## Updating

This folder is the master copy. Copies in `Documents` and in the terminals are overwritten by the deploy script, so don't edit them there.

1. Edit the `.mq5` in this folder.
2. Bump `#property version` in the file and add a line to [CHANGELOG.md](CHANGELOG.md).
3. Deploy:
   ```
   powershell -ExecutionPolicy Bypass -File .\deploy.ps1
   ```
   This copies every changed indicator into `MQL5\Indicators` of every MT5 terminal on the PC and compiles it there (scripts from `Scripts\` go to `MQL5\Scripts`, EAs from `Experts\` to `MQL5\Experts`; include files from `Include\` go to `MQL5\Include`, and a changed include recompiles everything that uses it). If all terminals compile with 0 errors, it copies the `.ex5` back here and the `.mq5` + `.ex5` into Documents. Unchanged indicators are skipped.
   - `-Name TrendPatternScanner`: only that indicator (several: `-Name DailyPivots,RoundNumberAudit`).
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
| `make-kit.ps1`, `Kit/Installer.cs` | builds MT5 Kit Installer.exe (see [Install](#install)) |
| `CHANGELOG.md` | version history per indicator |
| `CLAUDE.md` | notes for Claude Code: workflow and conventions |
| `docs/` | design and maintenance notes per indicator |

## TrendPatternScanner

Attach it to any chart. The panel lists one row per pattern:

```
TF   Symbol     Pattern         Time      Ago      Trend
M15  EURAUD     Bear Engulfing  Fri 23:30 6h 18m   DOWNTREND t-1.84
M20  AUS200     Bull Outside    Fri 22:20 7h 23m   UPTREND t+2.39
```

- Click a row to open that symbol and timeframe. A new chart gets your template (default `regular currency pair (clean)`); a chart that's already open is just brought to the front.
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
| Template for charts opened from the list | `regular currency pair (clean)` | applied to charts the scanner opens; "" = none (EngulfingOutsideScanner has the same input) |

To check a row against TSM: click it, add `TSMomentum_v4` with default inputs to the chart that opens, and its headline (UPTREND / DOWNTREND / NO TREND) should match the Trend column.

Full details (how scanning, the trend engine and alerts work, every input, design decisions, known issues, test checklist): [docs/TrendPatternScanner.md](docs/TrendPatternScanner.md).

## SmaEngulfScanner

Pullback entries on the 28 FX pairs, in the direction of the daily bias with the 20 SMA sloping the same way. Above today's pivot point (DailyPivots' BULLISH) with the SMA rising, price dips to the 20 SMA (or within a hair of it) and StochDivergence's blue line reaches 20 or below. Then a bullish engulfing closes with the blue line still below 50: BUY. Below the pivot point with the SMA falling it's the mirror case, with the blue line at 80 or above, and above 50 on the engulfing candle: SELL. Attach it to any chart (the chart's symbol doesn't matter):

```
SMA20 ENGULF + STO 20/80  |  28 pairs x 7 TF  |  2 buy  1 sell
Eligible: 6/28 pairs, on both lists  |  CSM ready  |  FMM ready
Scan 09:41:05  |  push on  |  alerts till 19:00  |  Ledger OK
PAIR    D C F  M5      M6      M10     M12     M15     M20     M30
AUDCAD  ▲ ▲ ▲  BUY+    ▲       ▲ touch ▲       ─       ▲       ▲
AUDCHF  ▼ · ▼  ▼       SELL~ 2 ─       ▼       ▼ touch ▼       ▼
```

| Column / cell | Means |
|---|---|
| `D` | the daily bias now, as DailyPivots' label shows it: ▲ above today's PP (BUY side), ▼ below (SELL side) |
| `▲` / `▼` / `─` | no setup on that timeframe. The arrow is its direction; `─` means the daily bias and the SMA slope disagree there, so no signal can come. |
| `▲ touch` | BUY side, price reached the SMA (within 0.15 ATR) and the blue line went below 20, in the last 2 closed candles or on the current one: an engulfing now would count |
| `BUY` / `SELL 2` | a bullish / bearish engulfing on the BUY / SELL side of the PP. It closes on that side of the SMA and at or beyond the 78.6% fib level of its own range, after price touched the SMA and the blue line reached 20 / 80 on it or the 2 candles before. On the engulfing candle itself the line is below 50 for a BUY, above 50 for a SELL (1.33). The number is candles closed since (none = the last closed candle). |
| `BUY+` / `BUY~` | the pattern broke a trendline: `+` strong, `~` weak. No mark = no break. |
| grey | not on the lists (below), or no trendline break with "Alert only when the pattern broke a trendline" on: no alert |

- **Direction (Both must agree since 1.26):** the trigger candle's close against its own day's PP, and the 20 SMA higher or lower than 5 candles ago, must point the same way. On the replay that gives about 12 alerts a day instead of about 15 (Tuesday to Friday, n=28 days). "BUY / SELL direction from" can switch back to the daily bias alone (1.02–1.25) or the SMA slope alone (1.00–1.01).
- **The trigger is CandleSetups' engulfing** (Original, same inputs and defaults). An engulfing that is also an outside bar counts too (`EB_SkipIfOutside` off). The engulfed candle may be either colour (`EB_PrevOppColor` off, CandleSetups' default). 1.18 required the opposite colour, but that lost your EURCAD M6 winner of 23 October, so 1.19 turned it off again. Turn it on to require a bullish candle before a bearish engulfing (and the reverse). Outside bars on their own are off by default; "Outside bars count as triggers too" turns them on.
- **3- and 4-candle engulfing:** a candle, then 1 or 2 indecision candles, then an engulfing of the first candle counts too. Indecision candles are CandleSetups' pin bars or hanging men, either way. Pin bars here only need their tip beyond the last 5 candles (CandleSetups wants 10 pips more). Tooltips say "engulfing after 2 indecision candles".
- **Bollinger rule:** a trigger that touches the middle band and the upper or lower band is invalid.
- **M30 EMA 200:** a BUY's trigger must close above the 200 EMA of the M30 chart, a SELL's below it. That's the white Moving Average in your templates (200, Exponential, Close) as it shows on M30. On an M5 chart the white line is the M5 EMA, a different line. Hover `D` for the EMA now; the `D` mark goes grey while price is on the wrong side for the bias. "BUY only if the trigger closes above the EMA..." turns it off; the period and timeframe are inputs.
- **R3 / S3 stop:** once a pair's day has reached DailyPivots' R3 or S3 (Fibonacci), no new BUY / SELL or `touch` on it until the next day, in either direction. Signals from before the hit stay. The `D` mark goes grey and its tooltip says so. On 13–22 October that happened on 38% of pair-days. "No signals once the day's high reached R3..." turns it off.
- **Trendline break (1.24):** every signal says whether its pattern closed through a trendline drawn the way you draw them: against the trade, from the swing's wick tip, as steep as it can be with every close on the far side and up to 2 wicks through.
  - **Strong or weak:** strong has at least half the body past the line and a body at least 1.2x the last 5 candles' average. Any other break is weak.
  - **Where it shows:** the cell's `+` or `~`, the popup (`trendline STRONG`, `trendline weak`, `no trendline break`) and the push (`TL strong`, `TL weak`, `no TL`). The tooltip names where the line starts, so you can find it on the chart.
  - **Only breaks:** "Alert only when the pattern broke a trendline" is off by default, so the same signals alert as before. On, a signal with no break stays grey with no alert. On the 91 alerts from 26–30 October it would have removed 17.
  - **Tested on your lines:** it found the break on the same candle on 30 of 35 hand-drawn lines from 26–30 October. Strong describes how the break looks; on your setups it doesn't show better what-if R than weak.
- **Close rule:** the engulfing must close at or beyond the 78.6% Fibonacci level of its own range. For a BUY that's measured from its low to its high; for a SELL, from its high to its low. Its tooltip shows where it closed ("closed at 91% of its range"). The level is an input (0 = off).
- **Touch tolerance:** price within 0.15 ATR(14) of the SMA counts as a touch. Your trades often turned a fraction of a pip before the middle band. Set it to 0 to require a real touch.
- **The stochastic is StochDivergence's blue Sto Main line** (5, 3, 3), recomputed by the scanner, so StochDivergence doesn't have to be on any chart. It's strict: triggers whose stochastic didn't reach 20 / 80 aren't shown. Since 1.33 the line must also be below 50 (BUY) / above 50 (SELL) on the engulfing candle: about 14% fewer alerts on the replay (9.6 a day against 11.2), and all 36 setups you took from the alerts would still have alerted. "Stochastic filter" inputs: off switch, %K / slowing, levels, the number of candles, and the 50 rule with its level.
- **Order (1.30):** the pairs are listed A–Z, AUDCAD to USDJPY. "Pairs in alphabetical order" off keeps the order of the pairs input.
- **How many alerts (1.19; hours 1.27, busy days 1.28):** replaying CSM's and FMM's lists on 13–23 October, the default "Both lists" mode gives about 43 signals a day across the 28 pairs, around the clock. About 28 of them fell in 1.17–1.21's alert hours (04:00–18:00 UAE then, UK summer time). **Since 1.27 (07:00–15:00 London, direction Both) about 11 a day reach you** (Tuesday to Friday, 15 September – 30 October replay), and busy days add about 0.6 (11.8 in all, since 1.29). "Either list" would give 76 around the clock. Without the lists it would be 150.
  - With the colour rule on (as in 1.18): 19 a day in your hours, 29 around the clock, 104 without the lists.
  - 1.11's numbers on 12–23 October: 29 in your hours, 44 around the clock, 153 without the lists. Without the EMA filter (1.10): 80 Either, 44 Both, 184 without the lists.
  - Before the R3 / S3 stop (1.08, 13–23 October) they were 113, 69 and 224.
- **Tested on your trades:** on Fusion's price history, 1.19 signals on the candle before the entry for 24 of the 37 trades, and within 2 candles for 27. The lists agreed with all 37 (CSM with all, FMM with 32).
  - **The colour rule (on in 1.18 only) would cost two trades:** EURCAD M6 SELL on 23 Oct (+2.65 R; no other timeframe alerted it), and EURNZD M3 SELL on 20 Oct (−1 R; M3 isn't scanned by default).
  - The Bollinger rule, the 3- / 4-candle engulfing, the R3 / S3 stop and the EMA filter didn't change which trades are caught. All 37 entries closed on the right side of the M30 EMA 200.
  - The Bollinger rule cut about 12% of signals, the R3 / S3 stop about 18%, and the EMA filter 17% (but only 2% of the alerts the lists let through).
  - Of the 10 trades it misses, 6 had the stochastic just short of 80 / 20, 2 closed below the 78.6% level (at 72% and 77%), and 2 had no engulfing.

  Details and variants are in the docs.
- **Lists (`C F`):** what CurrencyStrengthMatrix's POTENTIAL TRADES and FxMomentumMatrix_H1's UPTRENDS / DOWNTRENDS say about the pair now. By default (since 1.12) a BUY alerts only when both lists have the pair as a buy / uptrend, a SELL as a sell / downtrend. "Alert only for pairs listed by" switches to all pairs, CSM only, FMM only, or either list.
  - **Built in (1.36):** the scanner builds both lists itself with CSM's and FMM's own code (`CurrencyStrengthCore.mqh`, `IndexMomentumCore.mqh`, included unchanged) and their default settings, the same as on your FTMO charts. So neither indicator has to run. Until 1.35 both had to be open on the same terminal.
  - **SGD pairs and gold (1.40):** rows for AUDSGD, CHFSGD, EURSGD, GBPSGD, NZDSGD, SGDJPY, USDSGD, XAUUSD, XAUEUR and XAUAUD, the ones the broker has ("Add the SGD pairs and gold", on): 38 rows on Fusion, 32 on FTMO. Their `C` / `F` come from CSM 3.00's and FMM 1.12's own code, like the 28's, and the 28's lists don't change.
  - **XAGUSD (1.47):** silver joins them under the same input ("Add the SGD pairs, gold and XAGUSD"): 39 rows on Fusion, 33 on FTMO, with CSM 3.20's and FMM 1.15's lists. The setup rules are the same as for the 28.
  - **USDMXN and EURMXN (1.53):** back under the same input, with the pairs' alert window but, since 1.54, from the London open (08:00 London, "USDMXN / EURMXN: start alerts this many minutes before the London open", 0) instead of 07:00: 41 rows on Fusion, 34 on FTMO, with CSM 3.30's and FMM 1.16's lists. About 0.3 alerts a day on the replays.
  - **ZAR and MXN pairs (1.41–1.45):** USDZAR, EURZAR, USDMXN and EURMXN were rows too, until 1.46 took them out (with CSM 3.11 and FMM 1.14). The MXN pairs are back since 1.53.
  - **IMM's indices (1.42):** US500, NAS100, US30, US2000, GER40 and UK100, the ones the broker has, after the pairs ("Add IMM's indices", on): all 6 on Fusion (EU50, FRA40, E35 and HK50 were dropped in 1.45, JP225 and AUS200 in 1.56). CSM and FMM don't cover indices, so an index alerts when IndexMomentumMatrix's momentum points that way (VALUE +0.5 or more for a BUY, −0.5 or less for a SELL; the `F` column) and, since 1.43, its TODAY agrees (UP for a BUY: price above the high of the cash session's first 30 minutes and above its VWAP; DOWN for a SELL; the `C` column), both built in with IMM's code. Each index alerts only in its own cash session (US 09:30–16:00 New York, GER40 09:00–17:30 Frankfurt, UK100 08:00–16:30 London; "Indices alert only in their cash session", on), and with TODAY not in its first 30 minutes. Clicking one opens the index template. The setup rules are the same, except that since 1.48 the 2-pip tolerances count a pip as 0.01% of the index's price ("Indices: a pip ...", 0.01); before, a pip was one quote point, so the engulfing tolerance was 0.02 points on JPN225.
  - **Oil (1.50):** XTIUSD and XBRUSD, the ones the broker has, after the indices ("Add oil", on). They work exactly like the index rows: IMM's momentum and TODAY as their list, and alerts only in their session, 08:00 London to 14:30 New York (when oil moves, up to the NYMEX settlement). On Fusion's data that is about 0.4 alerts a day, mostly 09:00–13:00 London. FTMO's USOIL.cash / UKOIL.cash are found too.
  - **Checked against them:** while CSM or FMM still run, the scanner compares its lists with theirs. A `list check:` line in the Experts log names any pair that differed, with its numbers, and the lists tooltip counts the comparisons. A pair right at the line can differ for a second, because both use the forming H1 candle.
  - On your trades: of the 27 the scanner catches, "Both" still alerts on 23. On the other 4, FMM was just under its 0.5 threshold.
  - The header shows each list as `ready` once its H1 / H4 (CSM) or H1 / H2 (FMM) candles have loaded, `loading` before that, and after a minute `off` (1.37; `live` / `wait` / `off` until 1.36). When the lists the mode needs are off, alerts pause, with one popup.
  - **Eligible (1.38; on this line since 1.39, as in BandReversalScanner):** `Eligible: 6/28 pairs, on both lists` counts the pairs the lists let alert now, the bright names (with Both, `C` and `F` agree). Hover it for the pairs, each marked `(BUY only)` / `(SELL only)`. The daily bias, EMA and R3 / S3 can still stop a signal on one of them; the `D` column shows that.
- **Alerts:** one MT5 popup when a BUY / SELL candle closes, only while it's the latest closed candle. Reloading doesn't repeat an alert.
  - **Timing (1.14):** the alert comes about 1–3 seconds after the candle closes. In the first seconds of each minute the scanner checks every second and rebuilds the lists each time; it goes by the first build after the close (until 1.35, CSM's and FMM's first update), so the lists are the ones you see.
  - **Late joins (1.15–1.16):** no popup or push more than 15 seconds after the candle close. That's a pair that joined the lists after the close, like CADCHF on 26 October, 3–5 minutes late. Those signals go into the forward-test log as `late`. "Alert only within N seconds of the candle close" sets the limit (0 = none).
- **Alert log (alerts only since 1.20):** every alert also goes into `SmaEngulfScanner\FusionMarkets-Demo_alerts.csv` in MT5's Common\Files folder (`C:\Users\galib\AppData\Roaming\MetaQuotes\Terminal\Common\Files`), for Ledger to record as accepted or rejected trades.
  - **Each line:**
    - an alert ID like `EURCHF-M30-202610260330` (pair, timeframe, candle open in UTC);
    - the alert time in UTC and on your PC, and the candle's open in UTC;
    - pair, timeframe, side and trigger;
    - the candle's prices, SMA, EMA, stochastic, and what CSM and FMM said.
  - **Use:** open it in Excel any time.
  - **Switch:** "Alert log" turns it off.
  - **Before 1.20** the log held every signal, alerted or not. That file is archived as `FusionMarkets-Demo_all_signals_26-27Oct.csv`, and its 22 alerts of 26 October were copied into the new file.
- **Ledger link (1.21):** the scanner and Ledger check on each other every 10 seconds, through two small files beside the alert log. The info line ends with `Ledger OK`, or in orange:
  - `LEDGER OFF`: Ledger isn't running (or is older than 1.10). Alerts still go to the log and Ledger reads them when it starts.
  - `LEDGER BEHIND`: Ledger hasn't got the last alert after 30 seconds.
  - `RESTART MT5`: a newer scanner is installed than the one on this chart. Close and reopen MT5 to load it.

  Ledger shows the scanner in its sidebar the same way, and gets each alert about a second after it is sent. "Ledger link" turns this off.
- **Mondays (on by default since 1.34):** Mondays alert like the other days, so Ledger records their setups. On the replay they'd be the busiest day, about 15 alerts against 10, mostly from 12:00 London. "Alerts on Mondays too" off (1.25–1.33's default) stops them: nothing alerts or goes to the alert log on Mondays (London time), the grid still shows them, they don't fire on Tuesday, and the info line says `quiet till Tue 11:00`. 1.34 renamed the setting, so a chart that saved "No alerts on Mondays" loads Mondays on.
- **Alert hours:** popups and pushes only go out Monday to Friday (Tuesday to Friday with Mondays off), from an hour before the London open (07:00 London, since 1.27; two hours before in 1.23–1.26, an hour in 1.22, the Tokyo open before that) to an hour before the London close (15:00 London, since 1.17: no new trades in London's last hour). Since 1.55 a candle that closes exactly at 15:00 London (19:00 UAE in winter) alerts too, within 15 seconds of its close; until then it was checked a second after the window ended.
  - In UAE time that's 11:00–19:00 from 26 October to late March, and 10:00–18:00 while the UK is on summer time. The UK clock change is followed automatically.
  - "Start alerts this many minutes before the London open" and "...stop them this many minutes before the London close" set the hours (0 = at the open / close).
  - Outside those hours the grid still shows everything, and the info line says `quiet till 11:00`. After Friday's window it says `quiet till Mon 11:00` (`Tue` with Mondays off), and nothing reaches your phone at the weekend.
- **1.31's volatility filter, undone in 1.32:** for a few hours on 6 November, 1.31 alerted only when both of the pair's currencies were busier than normal in FXVolIndex, at any hour but 22:00–02:00 MT5. On your 78 M5–M30 trend continuation trades it kept the weaker ones: −0.38R a trade against +0.36R for these hours. 1.32 is back to these hours. Its 6 alerts (M15 at 03:30 MT5 on 6 November) stay in the log and in Ledger. Details: [docs](docs/SmaEngulfScanner.md#tried-and-undone-the-volatility-filter-131).
- **1.51's index rule without the VWAP, undone in 1.52:** on 17 November 1.51 let the index and oil rows alert on TODAY's opening range alone. 1.52 (your choice, the next day) is 1.50 again: price past the first 30 minutes' range and on the same side of the session VWAP. Fusion's chart stayed on 1.50 meanwhile, so no alert used 1.51's rule.
- **Busy days (1.28; off by default since 1.35):** alerts stop at 15:00 London (19:00 UAE) every day. With "Busy days" on, when FXVolIndex says the day so far is busier than normal (its Today row above 1.0), alerts carry on after 15:00 London until 2 hours before the New York close (15:00 New York): 00:00 UAE now, 23:00 while the US is on summer time.
  - **Why off (1.35):** on a replay of the alerts with Ledger's what-if rule and Fusion's costs (15 September – 30 October), those after 15:00 London averaged −0.27R against −0.09R in the window, and the ones the busy-day rule kept did no better than the ones it cut. Only 2 of your trades were after 15:00 London. 1.35 renamed the setting, so a chart that saved the old one loads busy days off.
  - **FXVolIndex must be on a chart in the same MT5** as the scanner (it is on FTMO). Without it, alerts stop at 15:00 London as before.
  - **A quiet hour ends the day (1.29):** after the first full hour from 15:00 London whose own bar in FXVolIndex's Last 12h strip is 1.0 or below, alerts stop for the rest of the day, even if later hours get busy. Each hour counts once it has finished (16:00, 17:00 …), so 15:00–16:00 alerts depend on Today alone. Today must also stay above 1.0.
  - **Info line:** `alerts till 19:00 (busy: 00:00)` in the day, then `busy day: alerts till 00:00`, `cooled off: quiet till 11:00` after a quiet hour, or `not busy: quiet till 11:00` (`no FXVolIndex` without it). The tooltip gives Today's figure and each hour's since 15:00 London.
  - **How many:** on the replay (Tuesday to Friday, 15 September – 30 October, n=28 days) it adds 0.6 alerts a day (95% range 0.1–1.2), on 6 of the 28 days; without the quiet-hour stop (1.28) it was 1.3. Today was above 1.0 at 15:00 London on 14 days, and a quiet hour ended 7 of those. None of your trades from 16 to 29 October were after 15:00 London, so there's no record yet of how these trade.
  - "Busy days: after that, carry on..." turns it on; the next three inputs set the level and the New York end.
  - On the replay (Tuesday to Friday, 15 September – 30 October) the 07:00 start gives 11.2 alerts a day, against 12.0 with 1.23–1.26's 06:00 start. 30 of your 70 trades from 16 to 29 October were entered before 07:00 London and would get no alert now (26 before 06:00).
  - Inputs set the times, or turn the window off.
- **On your phone:** each alert also goes to the MT5 app as a push, e.g. `SMA engulf: EURUSD M15 BUY (above PP, SMA rising, sto 14, TL strong, CSM+FMM)`.
  - **Setup:** in the terminal that runs the scanner, Tools > Options > Notifications: tick "Enable Push notifications", enter the MetaQuotes ID shown in the MT5 app on your phone, press Test. Fusion already has this.
  - **Info line:** `push on` when it works. If it isn't set up, it shows `PUSH NOT SET UP` and one popup says how to fix it.
  - **Limits:** MT5 allows 10 pushes a minute, so busy moments share pushes. The PC and terminal must be running.
  - "Push to your phone" turns it off.
- **Click a cell** to open that pair on that timeframe with the template of the list the setup is on. Both templates have Bollinger Bands (20), whose middle line is the same 20 SMA, and DailyPivots, which shows the same bias. A chart that's already open is just brought to the front. The tooltip names the template. Since 1.57, if MT5 opens the chart with its candle colours crossed (red outlines and turquoise bodies on every candle), SES applies the template again 3 seconds later.
  - **CSM's template** `regular currency pair ltf (clean)` when CSM lists the pair that way (also when FMM does);
  - **FMM's template** `regular currency pair ltf fx (clean)` when only FMM does, and when neither does;
  - one input for each (Fusion only).
- **Timeframes:** every MT5 timeframe from M1 to W1 has an on/off input; M5 to M30 are on. "Scan M3 on the indices only" (off since 1.49; on in 1.44–1.48) adds an M3 column for the indices alone, with the pairs' M3 cells left empty. Each extra timeframe makes the panel 8 characters wider.

Every rule, input, the list mode's global variables, and a test checklist: [docs/SmaEngulfScanner.md](docs/SmaEngulfScanner.md).

## SesCompanion

A companion panel for SmaEngulfScanner, on the right side of the chart (1.00, Galib's request). Add it to the same chart as the scanner; it changes nothing in SES.

- **When SES alerts:** a `PAIRS` row for the pairs' alert window (07:00–15:00 London, Monday to Friday) and one row per SES index the broker has, with its cash session (US 09:30–16:00 New York, Europe 09:00–17:30 Frankfurt, UK100 08:00–16:30 London, Asian indices in their hours), then (1.14) SES's oil rows with their session, 08:00 London to 14:30 New York. Each says `OPEN` with `closes 1h18`, or `closed` with `opens 0h48`, on your PC's clock with daylight saving.
- **News:** today's high and medium-impact events from MT5's economic calendar (the same as Toolbox > Calendar) for USD, EUR, GBP, JPY, AUD, NZD, CAD, CHF, SGD and MXN. A red `●` marks high impact. Released ones show the actual with the forecast (`3.4% f 3.2%`, green / red by what it means for the currency); coming ones count down (`in 2h48`). It shows up to 14 rows, fewer when the chart is short so the panel stays inside it (1.17); ▲ / ▼ scroll the rest.
- **Click any row** for a box with the details: the session in exchange and local time, or the event's country, times, actual / forecast / previous and source.
- **Settings:** its alert-hour inputs copy SmaEngulfScanner's (same names and defaults). If you change SES's alert window, change it here too. News impact, row count, corner and font are inputs. Display only: no alerts.

Design notes: [docs/SesCompanion.md](docs/SesCompanion.md).

## BandReversalScanner

SmaEngulfScanner turned around, for reversals in the Asian session (1.00). For a SELL, a candle closes above the upper Bollinger Band (20, 2) while the bands are wide, and the next candle engulfs it the other way. StochDivergence's blue line reached 80 around it and is still above 50 on the engulfing candle. The pair must be on neither CurrencyStrengthMatrix's nor FxMomentumMatrix_H1's list. A BUY is the mirror, below the lower band with the line at 20. Attach it to any chart:

```
BB REVERSAL + STO 20/80  |  28 pairs x 7 TF  |  1 buy  1 sell
Eligible: 15/28 pairs, on neither list  |  CSM ready  |  FMM ready
Scan 04:41:05  |  push on  |  alerts till 10:00  |  Ledger OK
PAIR    C F  M5      M6      M10     M12     M15     M20     M30
AUDCAD  · ·  SELL~   ·       ▼ band  ·       ·       ·       ·
AUDCHF  ▼ ▼  ·       BUY 2   ·       ·       ·       ·       ·
```

| Column / cell | Means |
|---|---|
| `▼ band` / `▲ band` | a candle closed above / below a wide band (the last closed candle, or 1–2 back with only pin bars / hanging men since) and the blue line reached 80 / 20: a bearish / bullish engulfing on this candle would count |
| `SELL` / `BUY 2` | the engulfing back after the close outside. The number is candles closed since (none = the last closed candle). |
| `SELL+` / `SELL~` | the pattern broke a trendline: `+` strong, `~` weak (SmaEngulfScanner's rule, information only) |
| grey | the list rule says no alert (by default: CSM or FMM lists the pair) |

- **The close outside:** the engulfed candle closes beyond the band. In a 3- or 4-candle engulfing (1–2 pin bars / hanging men before the engulfing, SmaEngulfScanner's rule) it may be one of those candles instead.
- **Wide bands:** at that candle, the band width (upper − lower) is at least 1.5x its own average over the 100 candles before. "Wide bands" sets the 1.5 (0 = any width); the tooltips show each one's ratio (`1.8x`).
- **The engulfing** is SmaEngulfScanner's: CandleSetups' engulfing closing at or beyond the 78.6% fib of its own range, with the same inputs and defaults. The stochastic is SmaEngulfScanner's too.
- **Bollinger rule (your choice):** an engulfing that touches both the middle band and an outer band doesn't count. The trade aims at the middle band, so an engulfing that has already got there has no move left. With bands at 1.5x it removed no alerts on the replay; it matters when "Wide bands" is set lower. "Invalid if the engulfing touches the middle band..." turns it off.
- **No trend rules:** no daily bias, SMA slope, SMA touch, M30 EMA 200 or R3 / S3 stop.
- **Lists:** by default only pairs that neither list has, either way. "Alert only for pairs" can switch to "Not on both lists", "Not on both lists the other way" (don't fade a trend both agree on) or all pairs. The lists are built in, as in SmaEngulfScanner, so neither indicator has to run.
- **Eligible pairs (1.01):** the second line counts the pairs the list rule lets alert right now (`Eligible: 15/28 pairs`), and its tooltip names them. The others have grey names. On the replay about 16 of the 28 were eligible during the Asian window (half the time 13–18, never fewer than 8).
- **Alert hours:** from the Asia open (09:00 Tokyo) to an hour before the Frankfurt open (07:00 Frankfurt), Monday to Friday. In UAE time that's 04:00–10:00 in winter and 04:00–09:00 while Europe is on summer time; the clock changes are followed. It ends an hour before SmaEngulfScanner's alerts start. A candle that closes exactly at 04:00 or 10:00 alerts too (1.05).
- **Late hours (1.06, on):** also from the London close (16:00 London) to an hour before the New York rollover (16:00 New York), Monday to Friday. In UAE time that's 20:00–01:00 in winter and 19:00–00:00 in summer (20:00–00:00 in the weeks when only New York is on summer time). It starts an hour after SmaEngulfScanner's alerts stop, and both edges count here too. "Late window too" turns it off. Late alerts come mostly with news: on the replay over a quarter of them came on two Fed afternoons (14:00–16:00 New York), so skip those. Outside the hours the grid still shows everything. "Alerts only in the Asian session" off sends alerts at any hour (1.03's default; the info line then says `alerts any hour`). 1.04 renamed the setting back, so a chart that saved 1.03's "any hour" loads the Asian hours.
- **How many alerts:** on the replay (15 September – 30 October, M5–M30), about 7 a day at 1.5x (95% range 4.8–9.0), mostly M5 and M6, and none on 5 of 34 days. At 1.25x about 11, at 2.0x about 3. The late hours add about 5 a day (half the days 2 or fewer, none on 11 of 34), mostly USD and CHF pairs and fewer on M5, so about 12 a day in all. At any hour it would be about 37 a day, 18 of them during SmaEngulfScanner's 07:00–15:00 London.
- **Alerts:** a popup (`Band reversal: M15 EURUSD SELL | engulfing after a close above the upper band (1.8x wide), stoch 86 | trendline weak | on neither list`) and a push, within 15 seconds of the close, once per candle.
- **Alert log:** every alert goes to `BandReversalScanner\<server>_alerts.csv` in MT5's Common\Files folder, with SmaEngulfScanner's ID format.
- **Ledger (1.02):** Ledger 1.17 or later reads the log within a second of each alert and shows the alerts on Rejected trades, labelled "Band reversal" and kept apart from SmaEngulfScanner's. The info line ends with `Ledger OK` while Ledger is receiving them; `LEDGER OFF`, `LEDGER BEHIND` or `RESTART MT5` (warning colour) say what is wrong. Ledger's Settings → Scanner alerts turns each scanner on or off.

Every rule, the replay table and what is copied from SmaEngulfScanner: [docs/BandReversalScanner.md](docs/BandReversalScanner.md).

## TSMomentum_v4

One chart, two states:

| State | When |
|---|---|
| UPTREND / DOWNTREND | turns on when the trend t-stat reaches 1.5, stays on until it falls below 1.0 or flips sign |
| NO TREND | otherwise: stand aside |

The panel also shows the BUY / SELL size (volatility-scaled, flat when conviction is against the trend), a trend and a conviction meter, and the lookback in use. Alerts fire when the state switches on a closed bar.

For EAs (`iCustom`, read shift 1): buffer 0 signal, 1 lookback return, 2 t-stat, 3 conviction, 4 trend state (+1 up, 0 none, -1 down), 5 lookback in bars.

## StochDivergence

Stochastic oscillator that marks divergences between price and the main line. How it works and what not to break when updating it: [docs/StochDivergence.md](docs/StochDivergence.md).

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
| displayAlert / emailAlert / pushAlert | on / off / off | fire once per new divergence, never for history; every template has all three off (popup since 2026-11-06) |
| MaxPivotDistance | 0 | max bars between the two swings, 0 = no limit (set 40-60 to drop very long lines) |
| MaxBars | 2000 | bars to calculate, 0 = all history |
| LogRebuilds | on | at most one line a minute in the Experts tab when MT5 forces a full recalculation, with the reason |

## DailyPivots

Attach it to any chart from M1 to H4 (on D1 and above it only draws round numbers). Full details (formulas, every input, code map, the round-number rule and why, audit data, known issues, test checklist): [docs/DailyPivots.md](docs/DailyPivots.md).

- **Pivots:** today's PP, R1-R3 and S1-S3 from yesterday's high, low and close, as full-width lines with labels next to the latest candle. Fibonacci by default (PP ± range × 0.382 / 0.618 / 1.000); set "Pivot type" to Standard for floor pivots. "View = Last N days" draws one segment per day instead.
- **Bias:** top-left, BULLISH when price is above PP and BEARISH below, with yesterday's H / L / C underneath.
- **Round numbers:** solid lines on 00 levels and dashed lines on 50 levels across the visible price range, with price labels. Spacing per symbol:

| Symbol type | Starts at | Example |
|---|---|---|
| Forex | 100 pips | EURUSD 1.1200 / 1.1250, USDJPY 158.00 / 158.50 |
| US30, NAS100, HK50 | fixed: a line every 500 points | US30 51500 / 52000 / 52500 |
| Other indices | 100 points | GER40 25100 / 25150 |
| Oil | $1 | XTIUSD 93.00 / 93.50 |
| Everything else | the power of ten closest to the average daily range | gold 4100 / 4150, BTC 81000 / 81500, Apple 340 / 345 |

It moves a power of ten when the 60-day average daily range doesn't fit (USDMXN 18.40 / 18.45, JPN225 68000 / 68500). The Experts tab logs the choice on load.

**Setting your own distance per instrument:** under the bias there is a **Round lines every [ ]** box showing the current distance between lines and where it comes from (`auto`, `saved` or `chart input`). Type a distance in price and press Enter, e.g. `500` on US30 or `0.005` on EURUSD. It's saved for that instrument on every chart and in every MT5 terminal on this PC (file `%APPDATA%\MetaQuotes\Terminal\Common\Files\DailyPivots_RoundLines.csv`, one `symbol,distance` line each, editable in Notepad). Type `auto` or clear the box to go back to automatic. The input "Distance between round lines, this chart only" overrides both on a single chart.

To see the spacing for every symbol at once, run the `RoundNumberAudit` script and open `MQL5\Files\RoundNumberAudit.csv`.

## CandleFib

Fibonacci levels on a candle, exactly on its high and low, without drawing them by hand. Attach it to the chart (or to your template) and leave it there.

- **F** with the mouse over a candle (anywhere in its column, at any height): levels from its high to its low. Each label shows the price and the level, e.g. `0.83008 23.6`.
- **F** over another candle moves them there; there is one fib at a time. **F** over the same candle, or **Shift+F** anywhere, removes them. They are an ordinary MT5 Fibonacci object, so you can also click them and press Delete.
- **Direction:** 0 is at the end where the candle opened, and the extensions run the way it closed.
  - Bearish candle: 0 at the high, 100 at the low, 138.2 / 161.8 below the low.
  - Bullish candle: 0 at the low, 100 at the high, 138.2 / 161.8 above the high.
- On the candle that is still forming, the levels follow its high and low until it closes.
- They show on the candle's own timeframe and the lower ones: an M15 candle's levels stay on M5, but not on H4. Switching timeframe keeps them; removing the indicator deletes them.
- Keys typed into an edit box (DailyPivots' box, QuickLot Panel's fields) are ignored.
- To have it on every chart, add it to a chart and save the template over the old one (right-click > Templates > Save Template).

| Input | Default | |
|---|---|---|
| Key | F | any letter or digit; Shift + the key removes the fib |
| Levels (%) | 0,23.6,38.2,50,61.8,78.6,100,138.2,161.8 | comma-separated |
| Level lines run this many bars right of the candle | 10 | |
| Run the level lines to the chart's right edge instead | off | |
| Level color / style / width | yellow / solid / 1 | |
| Line between the high and the low | red | the dashed diagonal between the two anchors |
| Also show it on lower timeframes | on | off = only on the candle's own timeframe |
| Reverse: 0 at the close end | off | on = 0 at the end where the candle closed, extensions the other way |

## ZScoreReversion

How far price has stretched from the 20 SMA, and how often it got back to it from there before. Attach it to any chart by hand, as it is on no template since 2026-11-01; it works on the chart's timeframe.

```
EURUSD        M15 · 10 bars
z     +2.14   n        138
↓ TO MEAN              64%
random walk 55%     +9 pts
```

| Row | |
|---|---|
| `z` | (close − SMA 20) ÷ the standard deviation of the same 20 closes, on the forming candle. +2 / −2 is exactly the upper / lower Bollinger band (20, 2), 0 the middle band. Green above the SMA, red below. |
| `n` | how many past candles on this symbol and timeframe (of the last 5000) had a z within 0.25 of now's, on the same side. Neighbouring candles overlap, so they aren't all independent cases. |
| chip | ↓ / ↑ points to the SMA. The %: how many of those n candles had a wick touch the SMA within the next 10 candles. Green from 70%, amber 50–70%, red below 50%. Hover for the count and the median number of candles it took. |
| random walk | the same % on a random walk made from this symbol's own candles, shuffled 20 times (same candle sizes, nothing pulling price back), and this symbol's gap to it in points. Green / red from ±10 points; smaller gaps are noise and stay grey. |

- **AT THE MEAN:** price is within 1 standard deviation of the SMA (z between −1 and +1); no % there.
- **FEW CASES:** fewer than 30 similar past candles (a big stretch, or short history); the % is grey.
- **What to expect** (Fusion's history, last 5000 candles, M15 / H1 / H4 of EURUSD, GBPJPY, AUDNZD, USDJPY, XAUUSD, EURGBP, NZDCAD, GER40, NAS100):
  - about 66% at z ±1.5, 56% at ±2 and 50% at ±2.5, after a median of about 5 candles;
  - single symbols range from 51–81% at ±1.5, 42–76% at ±2 and 35–70% at ±2.5.
- **What the % isn't:** the SMA moves toward price, so price "gets back" often even when nothing pulls it back. The random-walk line shows how much of the % is just that.
  - **Overall:** pooled over the 27 symbol / timeframe pairs above, the random walk scored 46–67% against the real 50–68%: on average only 1–3 points lower.
  - **The gap is this instrument's own part.** EURGBP (H1, H4), NZDCAD H4 and AUDNZD H4 above the SMA got back 12–23 points more often than their random walks, at every z tested (EURGBP H1 at z +2: 76% vs 56%). NAS100 H1 and gold H4 above the SMA got back 7–16 points less often, because they trended up.
  - **Noise:** with overlapping candles, a gap under about 10 points is noise, so the line shows it grey.
  - **Use it** to compare distances and instruments alongside your own setup (e.g. EngulfingOutsideScanner's engulfing at the band), not as a signal on its own.
- **Placement:** top-right, just under PairStrengthSpread, FxMomentumPanel or IndexMomentumPanel when one is on the chart. "Gap from chart's top edge" above 0 sets a fixed position instead.
- To have it on every chart, add it to a chart and save the template over the old one (right-click > Templates > Save Template).

| Input | Default | |
|---|---|---|
| Timeframe | chart's | |
| SMA / std dev length | 20 | 20 = the middle Bollinger band |
| Back at the mean = a wick touches the SMA within this many candles | 10 | |
| Past candles to count from | 5000 | |
| Similar past candles: z within +/- this of now's | 0.25 | |
| Below this \|z\|: AT THE MEAN | 1.0 | |
| Fewer similar candles than this: FEW CASES | 30 | |
| Gap from chart's top edge | 0 | 0 = under the other top-right panel, else pixels |

## IndexMomentumMatrix

CurrencyStrengthMatrix for indices: where the momentum is, which way, and what kind of move it is. Attach it to any chart (the chart's symbol doesn't matter). One row per index, strongest up at the top, strongest down at the bottom:

| Column | |
|---|---|
| VALUE | momentum: the 14-bar return in ATR units, smoothed, 65% M15 + 35% H1 (3.5 hours and 14 hours), with a DOWN / UP bar. The same math as CurrencyStrengthMatrix, but not ranked against the other indices: + is up, − is down |
| MOVE | `EARLY` (trend starting, within 3 ATR of EMA50), `RUN` (mid-trend), `PULL` (pulled back against the trend), `EXT` (more than 6 ATR stretched), `RANGE` (ADX below 23, no trend). CurrencyStrengthMatrix's POTENTIAL TRADES rules with thresholds fitted to indices, plus `—` with no arrow while \|VALUE\| is below 0.5, and EARLY / RUN only when ADX's +DI / −DI agree with the direction (else `PULL`) |
| ADX / STR | ADX(14) on M15, and the distance from EMA50 in ATRs |
| PIVOT | the furthest daily Fibonacci pivot today's price has reached in the row's direction (R1–R3 up, S1–S3 down), the same as CurrencyStrengthMatrix and FxMomentumMatrix and the DailyPivots lines |
| TODAY | cash hours only (2.09): `↑ UP` when price is above the high of the session's first 30 minutes and above the session VWAP, `↓ DOWN` when below both, `—` when mixed, `wait` for the first 30 minutes, `·` while the cash session is closed. The tooltip says since when. On Fusion's 2022–2026 data it caught 57% of cash-hour trends about 1.5 hours after they began, with more than half the move still ahead; it shows where a trend is running, not where price goes next |
| CASH | ● while the cash session is open; information only, VALUE and MOVE work around the clock |

- The panel sits top-right (since 2.11; top-left before). "Panel corner" under Display moves it. On a chart that also has IndexMomentumPanel, set one of the two to another corner.
- Click an index to open its M5 chart with `regular index template (clean)` (only in the Fusion terminal). A chart that's already open is just brought to the front.
- For the chart you're on, **IndexMomentumPanel** shows the same state in a small top-right panel, like PairStrengthSpread does for currency pairs, plus the time to that index's cash close and, in cash hours, a today row (`today ↑ UP  for 1h05`). If PairStrengthSpread is also on the chart, set one panel's "Gap from chart's top edge" so they don't overlap.
- Tested on Fusion's real M15 data (12 indices, 2022–2026, about a million readings). It finds 88% of real intraday trends, after a median 4.5 hours, with about 40% of the move still ahead. 76% of the time it shows a state, a real trend is running that way. Every year was the same, and so was data the settings were never tuned on. It shows where momentum is, not whether it will continue: the next 1–4 hours after a label were a coin flip. Details in the docs.
- For CSM's slower view (the H1 trend), set Primary H1 and Confirmation H4. "Momentum timeframe: Chart timeframe" measures on the chart's own timeframe instead.
- Symbol names are found automatically (Fusion's `EUSTX50` and `JPN225`, `.cash` suffixes and so on). If one shows `N/A`, add `NAME=BROKERSYMBOL` to the symbol list, e.g. `NAS100=USTEC`.
- FundingPips and FundedNext terminals aren't on this PC, so `deploy.ps1` doesn't install it there; copy `IndexMomentumMatrix.ex5` into their `MQL5\Indicators` by hand.

Every input, how each column is calculated, known behaviour and a test checklist: [docs/IndexMomentumMatrix.md](docs/IndexMomentumMatrix.md).

## FxMomentumMatrix

IndexMomentumMatrix for FX pairs: which pairs are trending up, which down, and what kind of move each is. Use it to pick pairs, then take the entry on M15 or M5. Attach it to any chart (the chart's symbol doesn't matter).

```
FX MOMENTUM H1
H1+H2 · LR14 · ATR14 · GMT+3 09:40               28/28
 #  PAIR      VALUE                MOVE      ADX   STR  PIVOT
UPTRENDS 4
 1  GBPJPY    +1.62 ██████████     ↑ RUN      31  +2.4  R2
 2  EURJPY    +1.21 ███████        ↑ EARLY    26  +1.1  R1
DOWNTRENDS 3
 1  AUDUSD    -1.44 █████████      ↓ RUN      28  +2.0  S1
NO CLEAR MOVE 21 pairs                      hover for the list
```

| Version | Momentum | MOVE, ADX, STR on | 14 bars = | In a section from | Typically in a section |
|---|---|---|---|---|---|
| `FxMomentumMatrix_H1` | 65% H1 + 35% H2 | H1 | 14 hours on H1, 28 on H2 | \|VALUE\| 0.5, ADX trending at 23 | about 1 pair in 3 |
| `FxMomentumMatrix_HTF` (1.09) | H12 alone (D1 blend optional) | H12 | 7 trading days | \|VALUE\| 0.75, ADX trending at 23 | about 4 pairs of 28 |

The M30 version (1.00–1.05) was removed in 1.06; Galib uses only H1.

- **UPTRENDS / DOWNTRENDS:** pairs whose VALUE is at least + / at most − the gate, strongest first. VALUE, MOVE, ADX and STR mean the same as in [IndexMomentumMatrix](#indexmomentummatrix). RANGE rows (ADX below the trending level) are dimmed.
- **PIVOT:** the furthest daily Fibonacci pivot the pair has reached today in its direction, as in CurrencyStrengthMatrix: R1 / R2 / R3 for uptrends (today's high), S1 / S2 / S3 for downtrends (today's low), `—` for not even R1 / S1 yet. The levels are DailyPivots'. Hover for the prices.
- **NO CLEAR MOVE:** the number of pairs below the gate; hover for the list with their values.
- **Long lists:** the panel never runs past the chart's bottom edge. When the pairs don't fit, the list scrolls with the mouse wheel over the panel (or the arrows on its right). The footer shows how many pairs are above and below.
- **Click a pair** to open its M5 chart with `regular currency pair ltf fx (clean)` (only in the Fusion terminal): the usual pair template with **FxMomentumPanel** instead of PairStrengthSpread. A chart that's already open is just brought to the front.
- **FxMomentumPanel** is the compact top-right panel for the chart's own pair, PairStrengthSpread's design with FxMomentumMatrix_H1's numbers:

  ```
  EURUSD          pivot R2
  H1    +1.40   H2    +0.85
  ↑ RUN               +1.21
  ```

  The title strip shows the furthest daily pivot hit today, as the PIVOT column does. Below it are momentum on H1 and H2, then the move state and the blended VALUE. Its inputs have FxMomentumMatrix_H1's names and defaults; keep them equal to see the same numbers.
- **Placement:** top-left.
- **Tested on Fusion's FX data** (28 pairs, Oct 2022 – Oct 2026, exported with [FxHistoryExport](#fxhistoryexport)). The settings were chosen on half the pairs up to 2024 by rules written down first. They held on the other pairs, on 2025, on 2026, and on FTMO's data (within about 1 point of Fusion's).
  - **What it shows:** it finds 96% of the hindsight trend legs (at least 3 H4 ATR and 8 hours) after a median 18 hours, with wrong-way labels 5% of the time.
  - **What it doesn't show:** shuffled, trendless prices score as well on these measures, so it isn't evidence of real trends. After a row turns EARLY / RUN, price moved slightly against the arrow over the next 1–2 hours.
  - **Use it to see where momentum is, not where price goes next.** Details in the docs.
- **HTF version** (1.08): the same panel on H12 candles (`FX MOMENTUM HTF`), for the higher-timeframe picture. It has no PIVOT column (since 1.10), so its panel is a little narrower. Both versions sit top-left; to run both on one chart, set one's corner to top-right.
  - **Tested the same way** (Fusion, Feb 2023 – Oct 2026, checked on FTMO). It finds 93% of the hindsight trend legs (at least 3 two-day ATR and 4 days) after a median 11 days, with wrong-way labels 2.5% of the time.
  - **Rougher numbers than H1:** at this scale there are only 150–200 legs a year, and 2025 and 2026 came out 8–11 points lower.
  - **Held on unseen history:** on 2020 – October 2022, which no setting was chosen on (H12 export), it passed within 5 points; 2020 alone was about as low as 2025–2026. The same caveats apply: shuffled prices score as well, and a fresh EARLY / RUN had no follow-through over the next 1–2 days (slightly against it in 2023–2026).
  - **H12 alone** (since 1.09; 1.08 blended in D1) is the test's own pick. For 1.08's slower H12 + D1 view (85% of the legs after about 15 days, a little more often right), turn "Blend a confirmation timeframe" on and set ADX trending to 20 and EXT to 5.5.
- **Broker names:** a broker suffix (`EURUSD.a`, `EURUSDm`) is found automatically. If a pair shows under "without data", add `NAME=BROKERSYMBOL` to the pair list.

Details: [docs/FxMomentumMatrix.md](docs/FxMomentumMatrix.md).

## FXVolIndex

How volatile the whole FX market is, in words. Attach it to any chart (the chart's symbol and timeframe don't matter); it sits top-right.

```
▌FX VOLATILITY                                                  ›
┌──────────────────────────────────────────────────────────────┐
│↑ BUSY · heating up                                    1.62x ›│
└──────────────────────────────────────────────────────────────┘
 Narrow: mostly JPY pairs.                       22/28 busy ›
 Last 12h   ▁▁▂▂▃▂▂▃▅▆▇█                                    ›
 Usually    Busy hour · peak 19:00 local, in 2h10      1.38x ›
 FX 28: WHERE IS IT?               low    normal    high
 Day        Lively day            ▕▁▁▁▁▁▁▁▁▁▁▁●▁▁▁▏    81st ›
 Week       Lively week           ▕▁▁▁▁▁▁▁▁▁▁●▁▁▁▁▏    78th ›
 Month      Average month         ▕▁▁▁▁▁▁●▁▁▁▁▁▁▁▁▏    52nd ›
 Pivots     Normal · contracting    ▃▂▃▅▅▄▄▆▂▄          0.99x ›
 SGD · MXN                         low    normal    high
 Day        Average day           ▕▁▁▁▁▁▁▁●▁▁▁▁▁▁▁▏    48th ›
 Week       Lively week           ▕▁▁▁▁▁▁▁▁▁▁▁●▁▁▁▏    80th ›
 Month      Lively month          ▕▁▁▁▁▁▁▁▁▁▁▁▁●▁▁▏    85th ›
 Pivots     Wide · expanding        ▃▃▄▄▅▄▅▆▆▇          1.41x ›
 METALS · INDICES · OIL: the same three gauges and Pivots row each
```

| Row | |
|---|---|
| chip | The last hour against normal for this time of day, the median of the 28 pairs: VERY QUIET, QUIET, NORMAL, BUSY, VERY BUSY or EXTREME. Then where it's heading: **heating up** (above normal, rising, red), **cooling** (above, falling, amber), **settling** (below, falling, blue) or **waking up** (below, rising, teal). "Normal" is the same hour on the last 20 weekdays, so the London and New York opens don't read busy just because they always are. |
| insight line | **Broad** when most pairs are busy (US data, risk-off). It names a currency when at least 5 of its pairs are busy (`Narrow: mostly JPY pairs.`). Otherwise it says whether most pairs are normal or quiet. |
| Last 12h | the chip's reading at the end of each of the last 12 trading hours; taller = busier, the faint line is normal |
| Usually | what this hour is normally like (the same 20 weekdays as the chip) and when the day's usual peak comes, in your PC's time (`Busy hour · peak 19:00 local, in 2h10`). The rollover hour (00:00 MT5) reads `Rollover hour`: spreads widen then, so it isn't counted |
| Day / Week / Month (1.07) | where FX 28's volatility sits in its own past year, as a bar from low to high with a marker and the percentile: today so far against the last 250 completed days (from 2 hours after server midnight), the last 5 days' volatility and the last 20 days' against their last 250 values. `Very calm` / `Calm` / `Average` / `Lively` / `Very lively` day, week or month. Until 1.06 these were the Today, This week and This year rows |
| Other groups (1.07, gauges since 1.08) | SmaEngulfScanner's other symbols in four groups, each with FX 28's Day / Week / Month gauges. **SGD · MXN:** the 7 SGD pairs, USDMXN and EURMXN. **Metals:** gold (3 crosses, counted once) and silver. **Indices:** SES's 6 (8 until 1.10). **Oil:** XTIUSD, XBRUSD. Day is today so far ranked among the group's own last 250 days, `Closed` in its breaks. Week and Month are its 5-day and 20-day volatility's rank in its own year. Every symbol is read against its own past in its own hours, then the group's median, because their volatility runs from 5% to 45% a year. Click a group for each symbol (FX 28: click its header for each currency), its usual busiest hour and its breaks |
| Pivots (1.10) | in every section: how wide today's S3 to R3 of [DailyPivots](#dailypivots) is (2 × yesterday's high − low) against its usual (the median of the 20 pivots before), **Narrow** (below 0.80x), **Normal** or **Wide** (from 1.25x), and whether the pivots are **expanding** or **contracting**: the last 3 pivots wider or narrower on average than the 3 before. The small bars are the last 10 pivots, today's on the right; the faint line is the usual width. Colours as the chip's: wide and expanding red, wide and contracting amber, narrow and contracting blue, narrow and expanding teal. From one day to the next the width rises about half the time, so it looks at 3 days, not 1. Each symbol against its own usual, then the section's median. "Show a Pivots row in each section" turns them off |

- **Figures (1.03):** each row's key figure is at its right in small grey type: the hour's ratio, busy pairs, this hour's usual level, Today, 5-day ÷ 20-day vol and the percentile.
- **Click for details (1.03):** click any row (the `›` marks them) and a box opens under the panel (above it in a bottom corner). Times are shown as `17:00 MT5 · 19:00 local`. Click another row to switch, or the same row or `×` to close.
- **For Ledger (1.06):** once a day it writes This week and This year, day by day for about the last 2 years, to `FXVolIndex\<server>_daily.csv` in MT5's Common\Files folder. Ledger 1.18 tags each trade with the figures for the day it opened (5-day and 20-day volatility, `Busier than the month`, `Calmer than most of the year` …), past trades included. It needs FXVolIndex on a chart in one terminal; the input "Daily figures to ..." turns it off.

  | Click on | Box |
  |---|---|
  | title | which pairs are in, the clock and what's published for SmaEngulfScanner |
  | chip | the last hour now, earlier and how long it's been rising or falling |
  | insight | the 8 currencies, busiest first |
  | Last 12h | every hour with its word, ratio, busy pairs and leading currency |
  | Usually | the usual busiest, second and quietest hours and a chart of the usual day |
  | Day | today so far, its rank and its busiest and quietest hours |
  | Week | its rank, 5-day and 20-day vol, and the last 5 days one by one |
  | Month | its rank, the year's low, high, a month and 3 months ago |
  | a group | each symbol (FX 28: each currency) now, today, week, month and 20-day vol; the usual busiest hour; when it's shut |
  | Pivots | today's width and the trend, the last 10 pivots day by day, then each currency (FX 28) or symbol with its S3 to R3 width as % of price, against its usual, and its own trend |
- **What it measures:** realized volatility from the pairs' bid bars (Rogers-Satchell), not implied volatility. It shows what the market is doing, not what comes next.
- **Tested on Fusion's data** (Aug – Oct 2026, 57 weekdays):
  - normal days read about 1.0 at every hour;
  - NFP read 2.9–3.2x on the release bar, with all pairs busy;
  - the chip reads NORMAL 78% of the time, BUSY 16%, QUIET 3%, VERY BUSY 2.5% and EXTREME 0.5%, and changes about every 50 minutes.
- **Broker names:** found automatically, with a prefix and suffix if needed; indices and oil through IndexMomentumMatrix's aliases (`US500.cash`, `USOIL.cash` …). `NAME=BROKER` in "Broker names it can't find" covers the rest. A pair that isn't found is left out, and the title shows `27 of 28`; a group symbol that isn't found is named in its group's box.
- **History:** it needs about 4 weeks of M5 history on each symbol, and for the Day gauge about a year of M15 on the 28 pairs. The first time, it may show LOADING for up to a minute, and the Day gauge shows the ratio until its year is in.
- **For SmaEngulfScanner (1.01–1.02):** it publishes Today and its finished hourly bars as global variables (`FXV_TODAY`, `FXV_H0` …, F3). While Today is above 1.0, the scanner keeps alerting after 15:00 London until 15:00 New York, and stops for the day after an hour at 1.0 or below. Keep it on a chart in the same MT5 as the scanner.
- **Which hours and weekdays move most:** [docs/FxVolatilityByHour.md](docs/FxVolatilityByHour.md), the same measure over four years.
  - **Busiest:** 15:00–18:00 MT5 (17:00–20:00 UAE now, 16:00–19:00 in summer).
  - **Quietest:** 22:00–00:00 and 06:00–08:00 MT5.
  - **Days:** Monday quietest; Wednesday to Friday busiest.

Every input, how each word is chosen, the replay and where it departs from the spec: [docs/FXVolIndex.md](docs/FXVolIndex.md).

## IndexHistoryExport

Script that loads the price history of the IndexMomentumMatrix indices from the broker's server and saves it as CSV, so IMM's math can be tested outside MT5 (`research/imm_test`, not in git).

1. Drag **IndexHistoryExport** (Navigator > Scripts) onto any chart and press **OK**.
2. Wait for "done" in the Experts tab. Each index can take a minute or two while the terminal downloads its history.
3. Repeat it in any other broker's terminal; each broker gets its own folder.

| Input | Default | |
|---|---|---|
| Indices | the 12 IMM indices | IMM names or broker symbols; broker names are found as in IMM (aliases, `.cash` and other suffixes); `NAME=BROKERSYMBOL` forces one |
| Timeframe | M15 | |
| Export from | 2022.01.01 | server time; the broker may have less |
| Max seconds per index | 180 | how long to wait for the server's history |

- **Output:** `%APPDATA%\MetaQuotes\Terminal\Common\Files\IMM_export\<server>\`.
  - One `<INDEX>_M15.csv` per index, named by IMM's name (`NAS100`, `EU50`, `JP225` ...). Columns: `t` (server time in seconds), `time`, `open`, `high`, `low`, `close`, `tick_volume`, `spread`.
  - `manifest.csv`: the broker symbol, number of bars, first and last bar and status for each index.
- **History length is capped by MT5's "Max bars in chart"** (Tools > Options > Charts). At 100,000 that's about 4 years of M15. The Experts tab says when an index hits the cap. For more, set it to Unlimited, restart MT5 and run the script again.
- Read-only: no orders and no chart changes. Only the indices it finds are added to Market Watch, the same ones IMM adds.

## FxHistoryExport

IndexHistoryExport for the 28 major FX pairs: saves their price history as CSV so FxMomentumMatrix's settings can be tested outside MT5 (`research/fmm_test`, not in git).

1. Drag **FxHistoryExport** (Navigator > Scripts) onto any chart and press **OK**. The defaults export H12 and D1 from 2000, or from as far back as the broker has.
2. Wait for "done" in the Experts tab. The first timeframe of each pair can take a few minutes while the terminal downloads its history; the next one is quick.
3. Repeat it in any other broker's terminal; each broker gets its own folder.

**M15 (the H1 version's test):** set Timeframes to `M15` and Export from to `2020.01.01`. First set **Tools > Options > Charts > Max bars in chart: Unlimited** and restart MT5: M15 from 2020 is about 170,000 bars per pair, and at the usual 100,000 the export stops around 2022. H12 and D1 from 2000 are under 15,000 bars, so they don't need it.

**The SGD pairs and gold (1.20, FxMomentumMatrix 1.12's test):** in the Fusion terminal, set **Pair set** to "SGD pairs and gold" and press **OK**. It exports AUDSGD, CHFSGD, EURSGD, GBPSGD, NZDSGD, SGDJPY, USDSGD, XAUUSD, XAUEUR and XAUAUD on M15, H12 and D1 from 2000 (or as far back as the broker has), into the same folder, with manifests named `manifest_sgd_gold_<TF>.csv`. At 100,000 max bars, M15 reaches back about 4 years, the same span as the 28's M15 export; with Unlimited it goes as far as the broker has.

**The ZAR and MXN pairs (1.30, FxMomentumMatrix 1.13 / CSM 3.10's test):** the same, with **Pair set** "ZAR and MXN pairs": USDZAR, EURZAR, USDMXN and EURMXN, manifests `manifest_zar_mxn_<TF>.csv`.

**Oil (1.40, for adding XTIUSD / XBRUSD to SmaEngulfScanner):** first set **Tools > Options > Charts > Max bars in chart: Unlimited** and restart MT5. Then set **Pair set** to "Oil" and press **OK**. It exports XTIUSD and XBRUSD on M1, M5, M15, H1 and D1, manifests `manifest_oil_<TF>.csv`. M1 and M5 start in 2025 at the earliest (about 130,000 M5 and 650,000 M1 bars each to now, so the first run takes a while); the rest from Export from. At 100,000 max bars, M1 reaches back only about 3 months. On a broker without XTIUSD / XBRUSD it looks for USOIL, UKOIL, WTI or BRENT (FTMO: USOIL.cash / UKOIL.cash) and still names the files XTIUSD / XBRUSD.

| Input | Default | |
|---|---|---|
| Pair set | Pairs and timeframes below | "SGD pairs and gold" (1.20), "ZAR and MXN pairs" (1.30) and "Oil" (1.40) ignore the next two inputs |
| Pairs | the 28 majors | `NAME=BROKERSYMBOL` forces a broker name |
| Broker suffix | "" | tried first; common suffixes are found anyway |
| Timeframes | H12,D1 | comma-separated MT5 names: M1 … M30, H1 … H12, D1, W1, MN1 (1.00: one timeframe, M15) |
| Export from | 2000.01.01 | server time; the broker may have less (1.00: 2020.01.01) |
| Max seconds per pair | 300 | how long to wait for the server's history (1.00: 180) |

- **Output:** `%APPDATA%\MetaQuotes\Terminal\Common\Files\FMM_export\<server>\`.
  - One `<PAIR>_<TF>.csv` per pair and timeframe (`EURUSD_H12.csv`, `EURUSD_D1.csv`), named without the broker suffix. Columns as IndexHistoryExport's.
  - `manifest_<TF>.csv` per timeframe: per pair, the broker symbol, bars, first and last bar, status, digits, point, and the server's GMT offset. If the broker's history starts after Export from, the status says when it starts. (1.00 wrote one `manifest.csv`; an old one is left alone.)
- The Experts tab warns at the start if "Max bars in chart" is too small, and per pair if it hit the cap.
- **Fusion's old history** has one bar a day before mid-October 2019, so its H12 (and anything below D1) is only real from then. D1 goes back to 2000 for most pairs (2010–2012 for some), with Sunday bars in 2008–2012.
- Read-only: no orders and no chart changes. Only the pairs it finds are added to Market Watch.

## SpreadAudit

Measures what each symbol at a broker usually costs to trade in spread, so you can compare the 28 FX pairs with exotics, metals, indices, energies and the rest.

1. Drag **SpreadAudit** (Navigator > Scripts) onto any chart and press **OK**.
2. Wait for "wrote ... symbols" in the Experts tab. Symbols whose M1 history isn't on this PC yet take a few seconds each to download.

| Input | Default | |
|---|---|---|
| All broker symbols | on | off = Market Watch only |
| Days of M1 history | 28 | |
| Max seconds per symbol | 30 | how long to wait for the server's history |

- **Output:** `MQL5\Files\SpreadAudit-<server>.csv`, one row per symbol:
  - `spread_med_pts`, `spread_mean_pts`, `spread_p90_pts`: median, mean and 90th percentile of the M1 bars' spreads, in points. The median skips the rollover and news spikes; the mean and 90th percentile show them.
  - `spread_now_pts`: the spread when the script ran.
  - `range_med`: the median daily high - low over the same days (server days with 60+ M1 bars).
  - `spread_pct_range`: the median spread as a % of that range, the fairest way to compare symbols with different prices and volatility.
  - `spread_bps`: the median spread in basis points of price.
- MT5 keeps one spread per bar, not every quote, so variable spreads (FX) read low: at FTMO, EURUSD's median is 0 points with a mean of 1.5. Fixed spreads (most CFDs) read true. Compare on the mean as well (`spread_mean_pts` × `point` ÷ `range_med`). Commission isn't included.
- Read-only: no orders and no chart changes. Symbols it adds to Market Watch are removed again; the Experts tab lists any that wouldn't go.

## SessionSpreads

Measures what a list of symbols really costs in spread, from every quote (not one spread per M1 bar, as SpreadAudit does), split by session. The default list is the SGD, MXN, ZAR and NOK pairs and gold, with EURUSD and GBPJPY for comparison.

1. Drag **SessionSpreads** (Navigator > Scripts) onto any chart of the broker you want to measure and press **OK**.
2. Wait for the table in the Experts tab (a few seconds per symbol; longer if the ticks have to be downloaded first).

| Input | Default | |
|---|---|---|
| Symbols to measure | the 23 SGD / XAU / MXN / ZAR / NOK symbols | comma-separated, exact broker names |
| Reference symbols | EURUSD, GBPJPY | marked `*` in the table |
| Weekdays of ticks | 10 | completed server days |
| Commission per lot, round trip | 0 | in the account currency; added to the % of ATR |
| Max seconds to wait for one day's ticks | 60 | |

- **How it counts:** each quote's spread counts for as long as it stood (at most 10 minutes), so a figure is the spread you'd see at a random moment in that session, not an average over quotes (which leans to the busy, tight moments).
- **Sessions,** each by its own city's clock: Asia 18:00 New York to 07:00 London; London 07:00-13:00; London + New York 13:00 London to 12:00 New York; New York afternoon 12:00-17:00; rollover 17:00-18:00 New York. **Usual** is every hour but the rollover.
- **Table** (Experts tab), cheapest first: median spread in pips for Usual and each session, the Usual 90th percentile (1 moment in 10 is wider), the Usual median's cost per lot in the account currency, the cost as a % of the 20-day daily ATR (the fair way to compare symbols), and quotes per day.
- **Pips:** 10 points for 3- and 5-digit quotes, so 0.0001 / 0.01; gold's pip is 0.10.
- **Files** in `Common\Files\SessionSpreads\`: `<server>_summary.csv` (median, mean and 90th percentile per session, cost, ATR) and `<server>_hourly.csv` (the same per London hour, with quotes per day).
- Commission isn't known to MT5 per symbol, so it's only counted if you enter it. Demo spreads may differ from a live account's.
- Read-only: no orders and no chart changes. Symbols it adds to Market Watch are removed again.

## RolloverClose

EA that closes every open trade on the account a few minutes before the New York rollover, so nothing is held through the rollover's swap and wide spreads.

1. Drag **RolloverClose** (Navigator > Expert Advisors) onto any one chart. On the **Common** tab tick **Allow Algo Trading**, then **OK**.
2. Turn on **Algo Trading** in the toolbar. The chart's top-left corner shows when it will close, in New York, server and PC time, and a countdown.
3. One chart per terminal is enough: it closes every symbol's trades. The terminal has to be running at that time (a VPS, or a PC left on).

| Input | Default | |
|---|---|---|
| Close this many minutes before the rollover | 10 | |
| Rollover, New York time | 17:00 | |
| Also delete pending orders | off | on = limit and stop orders go too |
| Max slippage when closing | 30 points | |
| Pop-up | on | when everything is closed, at the first close that fails, and at the rollover if something is still open |
| Push to your phone | on | the same messages, via the MT5 app |

- **When:** Monday to Friday (Friday's is the weekly close). 16:50 New York is 01:50 UAE in winter and 00:50 in U.S. summer time; on Fusion's server it's 23:50.
- **New York time** comes from the PC's clock and U.S. daylight saving, not from the broker, so it is right at any broker. Check the PC's clock is right.
- **From 16:50 to 17:00** it closes everything it finds, trades opened in those minutes too. A close that fails (market closed for that symbol, requote) is retried every 3 seconds until 17:00.
- **Logged** in the Experts tab: every trade it closes, with its lots and profit, and any close that failed.
- **Netting and hedging accounts** both work: it closes each position by ticket.

## OpenAllCharts

Script that opens a chart for every symbol in Market Watch with your template on each one.

1. In the Navigator (Ctrl+N), right-click **OpenAllCharts** > **Set Hotkey** to give it a key (e.g. Ctrl+Shift+H).
2. Press the hotkey (or double-click the script). A box shows the inputs; press **OK**.
3. Window > **Tile Windows** (Alt+R) to lay the charts out.

| Input | Default | |
|---|---|---|
| Only close charts (don't open new ones) | off | on = just close every chart (charts running an EA are kept if the setting below is on), including the one the script ran on, and open nothing |
| Timeframe | H4 | timeframe for every chart |
| Template name | `regular currency pair (clean)` | a template in `MQL5\Profiles\Templates`; `.tpl` is optional |
| Close all other charts first | on | closes the open charts and waits until they're gone before opening the rest, then closes the chart the script ran on, leaving one chart per symbol |
| Keep charts that run an Expert Advisor | on | charts with an EA (TradeJournalBridge, QuickLot Panel, FX Blue TradeCopy...) are never closed, including the one the script ran on |

- It opens the first symbol and loads the template on it before closing anything. If the template can't be loaded, it stops with an alert and closes nothing.
- MT5 allows at most 100 charts; extra symbols are skipped with an alert.
- A summary line goes to the Experts tab.
- The `(clean)` template is `regular currency pair` with the saved indicator drawings (pivot lines, divergence lines, countdown label) removed, so a drawing saved on one pair isn't pasted onto every chart. The setup kit installs it in other terminals.
