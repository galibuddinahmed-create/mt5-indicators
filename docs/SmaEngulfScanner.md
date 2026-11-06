# SmaEngulfScanner: design and maintenance notes

Everything needed to change this indicator safely: what it does, how each part works, why it works that way, and what to test. User-facing basics are in the [README](../README.md#smaengulfscanner). Version history is in [CHANGELOG.md](../CHANGELOG.md).

Current version: **1.31** (`#property version` in `SmaEngulfScanner.mq5`). Object prefix `SES_`.
## Purpose

Galib trades pullbacks in the direction of the bigger picture. On the BUY side (price above today's pivot point and the 20 SMA higher than 5 candles ago, since 1.26), price pulls back to the 20 SMA (or within a hair of it) and StochDivergence's blue line goes below 20. Then a bullish engulfing closes at or beyond the 78.6% fib level of its own range. The SELL side is the mirror case, with the blue line above 80. The trigger also closes on the trade side of the M30 EMA 200: above it for a BUY, below for a SELL. Once the day has reached DailyPivots' R3 or S3, nothing more on that pair until the next day. The scanner watches for that on the 28 FX pairs:

- **Panel:** a grid of every pair × every timeframe turned on. Each cell shows a pullback that's ready (`touch`) or a BUY / SELL. Each row also shows the daily bias and the CSM / FMM lists.
- **Alert:** an MT5 popup when a BUY / SELL candle closes, and (since 1.04, on by default) a push to the MT5 app on Galib's phone.
- **List mode:** alerts only for pairs that CurrencyStrengthMatrix (CSM) and FxMomentumMatrix_H1 (FMM) both list in the alert's direction (since 1.12; before, either one). Galib keeps both open next to the scanner.
- **Volatility filter (1.31):** alerts only when both of the pair's currencies are busier than normal for the hour in FXVolIndex, and never for candles closing 22:00–02:00 MT5 time. This replaced the alert hours around the London session.

Decisions Galib made (2026-10-23):

| Decision | Choice |
|---|---|
| Direction (1.02, 1.26) | since 1.26, both must agree (Galib's choice): the daily bias, DailyPivots' rule (close above today's PP = BUY side, below = SELL side), and the SMA slope (higher / lower than 5 candles ago). 1.02–1.25 used the daily bias alone and 1.00–1.01 the slope alone; each stays an option. |
| Touch | the trigger candle, the candle before it, or the one before that reached the SMA (the last 3 candles) |
| Touch tolerance (1.03) | within 0.15 ATR(14) of the SMA counts as a touch; the stochastic stays strict (80 / 20) |
| Close rule (1.06) | the trigger closes at or beyond the 78.6% fib level of its own range (Galib's trading rule) |
| 3- and 4-candle engulfing (1.07) | a candle, then 1 or 2 indecision candles (CandleSetups' pin bars or hanging men, either way), then an engulfing of the first candle counts as an engulfing (Galib's definition) |
| Pin bars in it (1.07) | CandleSetups' rule with the tip just clearing the last 5 candles (0 pips; CandleSetups uses 10) |
| Bollinger rule (1.07) | a trigger that touches the middle band and the upper or lower band is invalid |
| Windows with a longer pattern (1.07) | the SMA touch and the stochastic may be anywhere in the pattern, from the engulfed candle to the trigger |
| Close side (Galib's clarification, 1.07) | a SELL's trigger closes below the 20 SMA, a BUY's above: `InpCloseTrendSide`, on since 1.00 |
| Alert hours (1.08–1.30, replaced in 1.31) | popups and pushes only around the London session: from the Tokyo open (1.08–1.21), later an hour or two before the London open (1.22–1.30), to an hour before the London close (15:00 London since 1.17), Monday to Friday (1.10). Busy days ran to 15:00 New York (1.28–1.30). |
| Volatility filter (1.31) | an alert only when both of the pair's currencies read above 1.0 in FXVolIndex: each currency's last hour against normal for that hour (Galib's choice over a per-currency Today). Without FXVolIndex, no alerts (Galib's choice). |
| Quiet hours (1.31) | no alerts for candles closing from 22:00 to 02:00 MT5 time, every day: the only time rule left (Galib's rule) |
| No Mondays (1.25–1.30) | on Mondays nothing alerted and nothing went to the alert log, so Ledger didn't record that day's setups (Galib's request). Gone in 1.31: Mondays alert again. |
| Forward test, not backtest (1.13) | the system is discretionary, so Galib judges it on live trading only. The scanner logs every alert (1.20; every signal in 1.13–1.19), and Ledger records each as an accepted or a rejected trade. |
| Lists going missing (1.10) | a list counts as off only after a minute without updates, so the PC waking up or CSM / FMM reloading gives no "paused / resumed" notice |
| Pivot stop (1.09) | no signal on a pair once its day's high has reached DailyPivots' Fibonacci R3 or its low S3, in either direction, until the next day (Galib's rule) |
| EMA filter (1.11) | a BUY only if the trigger closes above the 200 EMA of the M30 chart, a SELL only below it (Galib's filter). The templates' white Moving Average is that line: 200, Exponential, Close. |
| Trendline break (1.24) | the panel and every alert say whether the pattern closed through a trendline, weak or strong. "Alert only when the pattern broke a trendline" is off by default, so the same signals alert as before and the forward test stays comparable. |
| Panel | grid of all 28 pairs × the timeframes turned on |
| Default timeframes | every MT5 timeframe from M5 to M30: M5, M6, M10, M12, M15, M20, M30 |
| Trigger | CandleSetups' engulfing rule (GitHub `galibuddinahmed-create/CandleSetups`, 3.10) with its defaults. Its outside-bar rule is an option (1.02), off by default since 1.03. |
| Engulfing that is also an outside bar | alerts too: `EB_SkipIfOutside` is off (CandleSetups' default is on) |
| Engulfed candle the opposite colour (1.18, undone in 1.19) | 1.18 required it (`EB_PrevOppColor` on). It dropped his EURCAD M6 winner of 23 Oct, which no other timeframe would have alerted. So 1.19 turned it off again by default (CandleSetups' default). It stays an input. |
| List mode default (1.12) | both lists: CSM has the pair as a buy / sell and FMM under UPTRENDS / DOWNTRENDS, in the alert's direction. Either list until 1.11. |
| Stochastic filter (1.01) | StochDivergence's blue line (Sto Main, 5,3,3) below 20 for a BUY, above 80 for a SELL, on the trigger candle or one of the 2 before it |
| Triggers that fail only the stochastic (1.01) | hidden: the cell shows the touch / nothing as if there were none |

**Why the daily bias (1.02):** Galib's 37 "trend continuation" trades from 16 to 23 October (Ledger, one screenshot each) all went with DailyPivots' daily bias and with CSM's POTENTIAL BUY / SELL (FxMomentumPanel's arrow on 23 Oct). On a deep pullback the 20 SMA can flatten or turn with it, and the slope rule rejected one trade he took (NZDCAD M12, 19 Oct). See [Tested on Galib's trades](#tested-on-galibs-trades-102111).

**Why both (1.26):** Galib's choice on 1 November, for fewer alerts: about 12 a day instead of about 15 on the replay ([below](#direction-rules-on-the-alerts-126)). The slope's one miss among Galib's 37 trades, NZDCAD M12, was already blocked by the lists, so the same 23 of them still alert.

**The forward test splits here.** Alerts logged before 1.26 used the daily bias alone. Both only ever removes signals, so an earlier alert compares with later ones only if the SMA slope agreed at its candle (`research/ses_test/ses_dir_rule.js` lists the ones it didn't).

The FX template `regular currency pair ltf fx (clean)` has Bollinger Bands (20, 2) and DailyPivots. The Bollinger middle line is the 20 SMA on close, the line this scanner uses, and DailyPivots' corner label shows the same daily bias as the `D` column.

## How a scan works

```
OnInit ──> pairs resolved, first scan after 1 s
OnTimer ─> Scan() ─> DrawPanel() ─> set next timer
             │
             ├─ ReadLists()                            CSM_L_* / FMMH1_L_* / FXV_* global variables
             ├─ for each pair found
             │    ├─ CopyRates(D1, 10 bars)            today's PP, bias, R3 / S3 (D column)
             │    ├─ UpdateEma()                       M30 EMA200, recomputed when an M30 bar closes
             │    └─ for each timeframe turned on
             │         ├─ CopyRates(shift 0 .. BarsNeeded-1)
             │         ├─ EvalCell()                   PP, SMA, stochastic, direction, R3 / S3 hit, newest signal, its trendline break, touch
             │         ├─ CheckNew()                   signal on the last closed candle, allowed by the lists and FXVolIndex (and the trendline setting)
             │         └─ LogAlert()                   each alert to the alert CSV, for Ledger (1.20)
             ├─ CheckPause()                           popup when list mode has had no list for a minute
             ├─ SendAlerts()                           popup per signal, one combined push
             └─ PrintSignals()                         Experts log, only when the signals change
```

### Timer

Since 1.14 the timer fires every second, and `OnTimer` decides whether to scan:

| When | Scan |
|---|---|
| After loading | at once |
| The first 15 seconds of each minute, server time (`CloseSeconds`, `CLOSE_SECONDS`; 10 in 1.14–1.15), when every M1–M30 candle closes | every second |
| Some history still loading (`g_pending > 0`), fewer than 12 retries so far | every 5 s (or the rescan interval if that is shorter); only these scans count as retries |
| Otherwise | every `Rescan every N seconds` (default 5, minimum 2) |

**Why (1.14):** before, the scanner scanned every 5 s and CSM / FMM recalculated every 5 s, on unrelated clocks.
- **Delay:** an alert came 0–6 s after its candle closed (measured on 26 October in the 1.13 signal log).
- **Stale lists:** a signal closing on the hour could be judged with the lists of the hour before. EURCHF M30 alerted at 08:00:00 UAE as "CSM buy, FMM up", and both lists had dropped it by 08:00:05, at their first recalc with the new H1 bar.
- **Now:** CSM (2.93) and FMM (1.11) recalc every second in the first 5 seconds of each minute, and the scanner waits for that update ([Alerts](#alerts-checknew-isfresh-sendalerts), item 2). An alert comes about 1–3 s after its candle closes, with the lists of the new candle.

### Pairs

- `InpSymbols` is the same 28-pair default as FxMomentumMatrix_H1. `NAME=BROKERSYMBOL` forces a broker name.
- **Order (1.30, `InpSortPairs`, on; Galib's request):** the rows are in alphabetical order, AUDCAD to USDJPY, whatever order `InpSymbols` lists them in (`ParseSymbols` sorts the names after dropping duplicates and the ones past `MAX_PAIRS`). Sorting in code rather than changing the default string also reorders charts that saved the old list. Off = the order listed, as in 1.00–1.29. Nothing else depends on the row order: alert IDs, global variables and the log use the pair's name.
- Names are resolved as in FxMomentumMatrix (`LoadBrokerSymbols`, `TrySymbol`, `ScanSymbol`, `ResolveRow`, copied): the forced name, the name with `InpSymbolSuffix`, the bare name, then any broker suffix by IMM's `SuffixOk` rule.
- Only resolved names are selected in Market Watch.
- A pair that isn't found shows `n/a` in every cell, and the Experts log names it.

### Bars

`CopyRates(sym, tf, 0, BarsNeeded())` returns a non-series array: the forming candle is last, the last closed candle is next to last.

- **Count:** `BarsNeeded()` is the larger of two counts, 30 with the defaults:
  - SMA: `InpShowBars + max(InpSlopeBars, InpTouchBars − 1) + InpMAPeriod`. The oldest signal candle checked needs the SMA `InpSlopeBars` and `InpTouchBars − 1` candles further back, and each SMA needs `InpMAPeriod` closes.
  - Stochastic: `InpShowBars + InpStochBars + InpStochK + InpStochSlowing − 2`, which is 14.
  - Touch tolerance's ATR: `InpShowBars + InpTouchBars + 14`, which is 22.
  - The touch and stochastic windows are at least the longest pattern (`InpMaxMiddle + 2`, 4 candles), and its oldest indecision candle looks back `PB_ClearBars` / `HM_MinTrendBars` (5) candles (1.07).
- **Daily bars:** the last 10 (`D1_BARS`) per pair per scan, for the pivot points and R3 / S3.
- **M30 bars (1.11):** with the EMA filter on, the last 1,000 closed M30 bars (5 × the EMA period) per pair, only when a new M30 bar has closed (`UpdateEma`). Until they are there, the pair counts as pending and gives no signals.
- **The day's own bars (1.09):** only when a trigger's day has reached R3 / S3 by now, `PivotExtremeHit` reads that timeframe's highs / lows from the day's open to the trigger (`CopyHigh` / `CopyLow`), to see whether the level was reached before the trigger closed.
- **Not all bars yet:** the cell keeps its last state (`··` at first) and counts as pending. Without daily bars, the whole pair is pending, unless the direction comes from the SMA slope alone.

### Rules (`EvalCell`, `SignalAt`, `DirAt`, `TrendAt`, `Touched`)

For a closed candle `i`:

| Part | Rule |
|---|---|
| SMA | the plain average of the last `InpMAPeriod` closes (20), as MT5's Moving Average (Simple, Close) and the Bollinger middle line. No `iMA` handles. |
| Direction (1.02) | `InpDirFrom`, below (`DirAt`). Default since 1.26: the daily bias and the SMA slope of candle `i` agree. |
| Trigger | CandleSetups' engulfing in the direction, or its outside bar if `InpOutsideTrigger` is on (`PatternsAt`, below). Since 1.07 also a 3- or 4-candle engulfing (`TriggerAt`, [below](#3--and-4-candle-engulfing-triggerat-indecisionat-107)). |
| Touch | BUY side: `low ≤ SMA + tol` on candle `i` or one of the `InpTouchBars − 1` candles before it. SELL side: `high ≥ SMA − tol`. A wick through the SMA counts. `tol` = `InpTouchTolAtr` (0.15) × ATR(14) of that candle (1.03); 0 = the SMA must be reached. |
| Close side | with `InpCloseTrendSide` (on): a BUY closes above the SMA, a SELL below |
| Close in its range (1.06) | with `InpCloseFib` (78.6): a fib on the trigger candle, from its low to its high for a BUY, from its high to its low for a SELL; the close is at or beyond that level. BUY: `close ≥ low + 0.786 × (high − low)`; SELL: `close ≤ high − 0.786 × (high − low)` (`ClosePct`). 0 = off. Stricter than CandleSetups' own "close in the top 40%". |
| Stochastic (1.01) | with `InpStochFilter` (on): the blue line below `InpStochLow` (20) for a BUY / above `InpStochHigh` (80) for a SELL on candle `i` or one of the `InpStochBars − 1` (2) before it (`StochReached`, below) |
| Bollinger rule (1.07) | with `InpBandRule` (on): invalid if the trigger candle touches the middle band (`low ≤ SMA ≤ high`) and the upper or lower band (`high ≥ SMA + 2σ` or `low ≤ SMA − 2σ`). σ = standard deviation of the last `InpMAPeriod` closes, as MT5's Bollinger Bands; 2 = `InpBandDev` (`BandInvalid`). |
| Pivot stop (1.09) | with `InpPivotStop` (on): no signal if candle `i`'s day had reached its R3 (high) or S3 (low) by the close of candle `i`, either direction ([below](#pivot-stop-pivotextremehit-dayr3s3-109)) |
| EMA filter (1.11) | with `InpEmaFilter` (on): a BUY's trigger closes above the M30 EMA 200, a SELL's below it; exactly on it fails ([below](#ema-filter-updateema-emaat-emasideok-111)) |
| Signal | BUY = BUY side + bullish trigger + close side + close in its range + Bollinger rule + stochastic + touch + the day hasn't reached R3 / S3 + above the M30 EMA 200; SELL = the mirror. With a 3- / 4-candle trigger, the stochastic and touch windows stretch to cover the whole pattern. |

What each cell shows (`EvalCell`), the first match wins:

| State | Text | When |
|---|---|---|
| `CELL_SIGNAL` | `BUY` / `SELL`, with `+` for a strong trendline break or `~` for a weak one (1.24), and `n` from the second candle on (`BUY+ 3`) | the newest signal among the last `InpShowBars` (5) closed candles; `n` = candles closed since. A trigger that fails any rule, the stochastic included, isn't a signal and isn't shown. |
| `CELL_TOUCH` | `▲ touch` / `▼ touch` | everything but the trigger is in place. The direction is on (last closed candle). Price is at the SMA on the forming candle or within the last `InpTouchBars − 1` closed candles. The stochastic is beyond its level on the forming candle or within the last `InpStochBars − 1` closed ones. A trigger closing now would count. Today hasn't reached R3 / S3 (1.09). The forming candle is on the trade side of the M30 EMA 200 (1.11). The forming candle is used only for this display, never for a signal. |
| `CELL_TREND` | `▲` / `▼` / `─` with both (the default since 1.26) or the SMA slope; `·` with the daily bias alone | no setup. With both, `─` means no direction on that timeframe: the two disagree, so no signal can come. With the daily bias alone the direction is the same on every timeframe, so it's in the `D` column instead. Once today reached R3 / S3, the tooltip says so (1.09). |
| `CELL_LOADING` | `··` | no history yet |
| `CELL_NA` | `n/a` | pair not at this broker |

### Direction (`DirAt`, `DayPP`, `InpDirFrom`, 1.02)

| `InpDirFrom` | BUY side (+1) when | SELL side (−1) when |
|---|---|---|
| Daily bias (1.02–1.25) | candle `i` closed above its day's PP | below it |
| SMA slope | `sma[i] > sma[i − InpSlopeBars]` (1.00–1.01's trend) | lower |
| **Both** (default since 1.26) | both say BUY | both say SELL |

Equal values (close at the PP, flat SMA) give no direction.

- **The PP is DailyPivots':** `(H + L + C) / 3` of the day before, not rounded (`DayPP`). DailyPivots' bias label compares the chart's last close with the same number. Standard and Fibonacci pivots share the PP, so DailyPivots' pivot type doesn't matter.
- **Which day:** each candle uses the PP of its own day. `EvalCell` walks the 10 daily bars, so a candle from yesterday uses yesterday's PP. A candle older than the daily bars copied has no PP and no direction.
- **`D` column:** today's bias from the current bid against today's PP, as DailyPivots shows it now (`PairRow.bias`, `.pp`; `BiasMark`, `BiasColor`, `BiasTip`). `?` while daily bars load.
- **The slope** is still computed for every cell (`Cell.slope`) and shown in the tooltip.

### Pivot stop (`PivotExtremeHit`, `DayR3S3`, 1.09)

Galib doesn't take a pattern on a day that has already reached R3 or S3: the day's move is spent. With `InpPivotStop` (on), a trigger is no signal if its day had reached either level by the trigger's close.

- **The levels:** DailyPivots' Fibonacci R3 / S3 (the template's DailyPivots runs `InpMode` = Fibonacci): PP ± 1.000 × the day before's range, rounded to the pair's digits as DailyPivots' labels (`DayR3S3`, the rule of `Include/DailyPivotHit.mqh`). A high that touches the shown R3 line counts.
- **Either level, either direction:** a BUY is blocked after S3 as well as R3, a SELL after R3 as well as S3. That is the literal rule ("if S3 or R3 is hit for that day").
- **By the trigger's close:** `PivotExtremeHit` finds the trigger's day in the daily bars and takes R3 / S3 from the day before. If the whole day so far hasn't reached them, it's a quick no. Otherwise it reads the timeframe's highs / lows from the day's open to the trigger. So a signal that closed before the hit stays a signal (and alerted), and later ones don't appear.
- **The day** is the broker's (server) day, as DailyPivots' D1 bars: on Fusion it starts at 00:00 server time, 01:00 UAE (02:00 from 1 November). R3 / S3 reset then.
- **Today's state:** `Scan` sets `PairRow.extHit` from today's D1 high / low. While it's set, the `D` mark is grey, its tooltip adds "hit today, so no new signals on this pair until tomorrow", `touch` doesn't show, and cells with no setup say "R3 / S3 already hit today" (`BiasColor`, `BiasTip`, `CellTip`).
- **On the replay** (13–22 October, full days): 86 of 224 pair-days (38%) reached R3 or S3 (35 R3, 51 S3), half of them by about 11:00 server time. The rule cut signals from 224 to 183 a day (lists ignored) and "Either list" alerts from 113 to 78. None of Galib's 37 trades was on a day that had already reached R3 / S3 ([below](#tested-on-galibs-trades-102111)).

### EMA filter (`UpdateEma`, `EmaAt`, `EmaSideOk`, 1.11)

Galib takes a bullish pattern only above the 200 EMA of the M30 chart and a bearish one only below it, judged by the signal candle's close. With `InpEmaFilter` (on), a BUY's trigger must close above that EMA and a SELL's below it.

- **The line:** MT5's Moving Average with period `InpEmaPeriod` (200), Exponential, Close, on `InpEmaTf` (M30). Both LTF templates draw it as the white line. On an M30 chart it is the same line as here; on an M5 chart the white line is the M5 EMA 200, a different line.
- **Computed here, no `iMA` handle:**
  - **When:** each pair's EMA is worked out again only when a new M30 bar has closed (`UpdateEma`, at most once every 30 minutes).
  - **How:** over the last 5 × 200 = 1,000 closed M30 bars, seeded with the oldest close, as MT5 seeds its EMA. After 1,000 bars the seed's weight is (1 − 2/201)^1000 ≈ 0.00005, under 0.1 pip on any pair, so it is MT5's line.
  - **Kept:** the last 512 values (`EMA_KEEP`, about 10 days of M30).
- **At the signal candle's close (`EmaAt`):** the EMA the M30 chart shows when the trigger closes, i.e. its forming M30 bar's EMA at that close: EMA of the last M30 bar closed before then + 2/201 × (close − that EMA).
  - **An M5 trigger closing at 10:05:** the M30 bar 10:00 is forming, so it is the 09:30 bar's EMA moved by the trigger's close.
  - **A trigger closing at 10:30:** the 10:00 M30 bar closes with that same close, so the result is that bar's own EMA.
  - **M12 / M20 triggers** closing mid-bar work the same way.
- **Strictly:** a close exactly on the EMA fails both ways.
- **Panel:**
  - `touch` needs the forming candle on the trade side too.
  - The `D` mark turns grey while the bid is on the other side of the EMA from the daily bias, since no signal can come then. Its tooltip gives the EMA ("M30 EMA200 1.12196: price below it, so no BUYs now").
  - A signal's tooltip gives the EMA at its close; a no-setup cell says when the EMA blocks it.
- **Loading:** until a pair's 1,000 M30 bars are there, it is pending (`loading` in the info line) and gives no signals, rather than signals the filter couldn't check.
- **On the replay** (12–23 October, ses_test):
  - **Your trades:** all 37 entry candles closed on the trade side of the M30 EMA 200, so it rejected none; still 24 / 27.
  - **Raw signals:** 184 → 153 a day with the lists ignored (−17%).
  - **Alerts:** "Either list" 80 → 78 a day; inside the alert hours 50 → 48.
  - **Why so few alerts go:** a pair on CSM's or FMM's list in a direction is mostly already on that side of the M30 EMA 200, so the filter mainly cuts signals the lists were already holding back.

### Trendline break (`TlBreakAt`, 1.24)

Galib tags "short term trendline break" on 92 of his 119 decisions. The scanner now reports it for each signal. It never makes or removes a signal; only `InpTlOnly` affects whether one alerts.

**How he draws them.** From all 112 Ledger screenshots on 1 November (66 distinct charts show a hand line; bar counts by eye, about ±1):

- **Against the trade:** rising lines with sells, falling lines with buys, covering only the latest counter-move.
- **Anchor:** the wick tip of that move's extreme on most lines. On about 1 in 6 he skips an older, more extreme wick for a newer swing.
- **Length:** usually 3–11 candles from anchor to break, median 5–6.
- **Angle:** steep, touching only 0–3 candles, with up to 5 wicks through. Almost no candle closes through before the break.
- **Reversal and continuation:** built the same way, so the rule doesn't separate them. There are only 4 hand-drawn reversal lines: not enough data to say they behave differently.
- **Caveat:** the selected dots suggest some lines were adjusted around the entry, so a few may be fitted with hindsight.

**The rule, for a SELL (a BUY is the mirror):**

| Step | Rule |
|---|---|
| Candles checked | the pattern, from the first candle after the engulfed one to the trigger, oldest first (`EvalCell`). The first to break a line counts. It must close the trade's way. |
| Anchor | a swing low `InpTlMinBars` (3) to `InpTlMaxBars` (11) candles back: at or below the 2 candles before it, with no later candle at or below it |
| Size | the highest high since is at least `InpTlMinMoveAtr` (2.0) × ATR(14) above the anchor |
| Line | from the anchor's wick tip, the steepest line with every close above it and at most `InpTlMaxPierce` (2) wicks under |
| Which anchor | the oldest one whose line this candle breaks |
| Break | the close is below the line, with at least `InpTlMinPastPct` (10) % of the body past it |
| Strong | at least `InpTlStrongPct` (50) % of the body past the line, and a body at least `InpTlLargeBody` (1.2) × the average of the 5 candles before. Anything else is weak. |

- **Engulfing isn't a strength test,** because every scanner trigger already engulfs.
- **Cost:** it runs only on a signal candle. `BarsNeeded` covers the lookback and stays at 30 bars with the defaults.
- **Not drawn:** the scanner has no chart overlay. The tooltip gives the anchor's time and price so the line can be found.
- **Not in the alert log:** the CSV is unchanged, because Ledger reads it and its parser isn't in this repo.

**`InpTlOnly` (off by default):** a signal with no break gets no popup, push or log line, the same as a pair not on the lists (`Notifies`). Its cell turns grey, its tooltip says why, the header's count leaves it out, and the lists line reads `Alerts: CSM and FMM lists + TL`. Weak and strong both count.

**Tested** (`research/tlb_test/`, not in git, on Fusion's cache files):

| Test | Result |
|---|---|
| Hand lines, 15–23 Oct, used to choose the settings | a break on the same candle on 23 of 29 (79%); anchor within 1 candle on 22 of those 23; 15 strong |
| Hand lines, 26–30 Oct, checked once, not tuned on | 30 of 35 (86%); anchor within 1 candle on 29 of those 30; 22 strong. Reversal lines: 2 of 4, not enough data. |
| How often it fires, 15–23 Oct on the tuning pairs and timeframes | 36 of 100 candles; 42% of engulfing candles, by a simple body check |
| The 91 alerts in the alert log, 26–30 Oct | 55 strong (60%), 19 weak (21%), 17 none (19%). `InpTlOnly` would have removed those 17. |
| Ledger's 99 setups by whether taken, by the first alert's candle | taken: 22 strong, 4 weak, 3 none. Rejected: 22, 21, 9. Missed: 9, 6, 3. |

What-if R on those 99 setups (the journal's per-setup figure; the group means and bootstrap ranges are worked out in `tl_alerts.js`, inference only):

| Group | n | What-if R | 95% range |
|---|---|---|---|
| Strong | 53 | +0.002 | −0.344 to +0.359 |
| Weak | 31 | +0.041 | −0.394 to +0.482 |
| Any break | 84 | +0.016 | −0.248 to +0.300 |
| No break | 15 | not enough data (−0.460) | −1.000 to +0.087 |

Strong and weak describe how a break looks. On these setups strong doesn't show better results than weak. The settings were chosen on the hand lines, never on outcomes. If they change, change `research/tlb_test/tl_rules.js` too and rerun.

### 3- and 4-candle engulfing (`TriggerAt`, `IndecisionAt`, 1.07)

Galib also counts an engulfing that comes one or two candles late. For a SELL:
1. a bullish candle (the engulfed candle);
2. 1 or 2 (`InpMaxMiddle`, 0–2) indecision / rejection candles: each a CandleSetups pin bar or hanging man, pointing either way;
3. a bearish candle that engulfs the first candle by `EngulfRule` (CandleSetups' engulfing, with the first candle in the place of the previous one; `EngulfOf`).

A BUY is the mirror: bearish candle, indecision candles, bullish engulfing. `TriggerAt` tries the ordinary 2-candle engulfing first, then 1 indecision candle, then 2.

**Pin bars and hanging men** are CandleSetups' `Detect()` rules, ported with its input names (`IndecisionAt`):

| Pattern | Rule (either way; CandleSetups' defaults) |
|---|---|
| Pin bar | the outer wick is at least `PB_MinOuterWickPct` (50) % of the range, the close is in the other `PB_CloseWithinXpct` (50) %, and the tip is beyond the lowest low / highest high of the `PB_ClearBars` (5) candles before by `PB_ClearPips`. **`PB_ClearPips` is 0 here** (Galib's choice; CandleSetups: 10, which on M5–M30 is often 2+ ATR). `PB_CheckColor` off. |
| Hanging man | the inner wick is at least `HM_MinInnerWickPct` (50) % of the range, the close is in the `HM_CloseWithinXpct` (50) % at its end, the candle is at the extreme of the `HM_MinTrendBars` (5) before (within `HM_TolerancePips`, 2), and the close before is above / below the close 5 candles back. |

- **The rest of the rules apply to the engulfing candle** (the trigger): close side, close in its range, Bollinger rule. The stochastic and the touch may be anywhere from the engulfed candle to the trigger, or within their usual 3 candles, whichever is longer.
- **Text:** "engulfing after 1 indecision candle" / "after 2 indecision candles" in tooltips, alerts and the log (`TriggerText`).
- **On the replay:** about 2 more signals a day across the 28 pairs × M5–M30, and none of Galib's 37 trades. His two entries with no 2-candle engulfing don't fit the pattern either.

### Touch tolerance (`EvalCell`, `Touched`, 1.03)

On Galib's trades, price often turned a fraction of a pip before the middle band: 4 of the 37 missed it by 0.1–0.7 pips (0.02–0.13 ATR). A touch therefore counts within `InpTouchTolAtr` × ATR(14) of the SMA.

- **ATR:** the average true range of the last 14 bars (max(high, previous close) − min(low, previous close)), as MT5's ATR, computed in `EvalCell` for every bar. The tolerance uses the ATR of the candle being checked.
- **Why ATR, not pips:** it scales with the pair and the timeframe. On the four near-miss trades (M5–M12), 0.15 ATR was roughly 0.4–1 pip.
- **0.15:** the smallest of 0.10 / 0.15 / 0.20 that lets all four near-miss touches count. Three of those trades then signal; the fourth also missed the stochastic. 0.10 caught one; 0.20 caught no more than 0.15 and gave more signals ([table](#tested-on-galibs-trades-102111)).
- **The stochastic stays strict** (Galib's choice): its near-misses (77.9–79.8, 20.8–21.7) aren't let in.
- **`touch` in the grid** uses the same tolerance. The tooltips say "touch (within 0.15 ATR)" (`TolText`).

### Stochastic filter (`EvalCell`, `StochReached`, 1.01)

The line is StochDivergence's **Sto Main**, the blue (CornflowerBlue) line in Galib's templates, with its default settings (5, 3, 3). It's recomputed in `EvalCell` with StochDivergence's formula, the same as MT5's built-in Stochastic on Low/High:

- `HH` / `LL` = highest high / lowest low of the last `InpStochK` (5) bars;
- main = 100 × Σ(close − LL) / Σ(HH − LL) over the last `InpStochSlowing` (3) bars, 100 when the range is 0.

Each value needs only `InpStochK + InpStochSlowing − 1` (7) bars, so a short copy gives exactly the chart's value. %D (the red dotted signal line) isn't used.

- **`StochReached(sto, i, dir)`:** for a BUY, the lowest value on candle `i` and the `InpStochBars − 1` before it must be below `InpStochLow`. For a SELL, the highest must be above `InpStochHigh`. Strictly below / above: exactly 20 or 80 doesn't count.
- **Off:** with `InpStochFilter` off, it always passes and the alert leaves out the stochastic.
- **Shown:** the alert and the log give the qualifying low / high (`stoch 86`). The cell tooltip gives it with the level, plus the line's value on the last closed candle.
- **Matching the chart:** use StochDivergence with the same %K and slowing. If the chart's StochDivergence uses other settings, set `InpStochK` / `InpStochSlowing` to them.

### Triggers: CandleSetups' rules (`PatternsAt`, `BodyPct`, `InBody`, `CloseTop`, `CloseBot`)

A port of `Detect()` in CandleSetups 3.10 (separate repo, `CandleSetups.mq5`): its engulfing and outside-bar parts. `PatternsAt` returns the bullish and bearish patterns of a candle as bits (`PAT_ENGULF`, `PAT_OUTSIDE`). The input names, the enum values and labels, and the defaults are CandleSetups'. The one exception is `EB_SkipIfOutside`, which is off here. `EB_PrevOppColor` (the engulfed candle must be the opposite colour) was on by default in 1.18 only.

| `EngulfRule` | Bullish engulfing (bearish is the mirror) |
|---|---|
| **Original** (default) | body ≥ `EB_SizeRatioPct` % (100) of the previous body, body top ≥ previous body top − tol and body bottom ≤ previous body bottom + tol (tol = `EB_TolerancePips`, 2 pips), body % of range within `EB_MinBodyPct`…`EB_MaxBodyPct`, close in the top `EB_CloseWithinXpct` % (40) of the range. Options: `EB_MustBreak` (close above the previous high), `EB_PrevOppColor` (previous candle bearish). |
| Close beyond previous open | previous candle bearish, this one bullish, close > previous open (= TrendPatternScanner's default) |
| Strict | previous bearish, open ≤ previous close, close ≥ previous open, not identical (= TrendPatternScanner's strict) |
| Either | Close OR Original |

| `OutsideRule` | Bullish outside bar (bearish is the mirror); the candle's high ≥ the previous high and low ≤ the previous low, not an identical range |
|---|---|
| **Original** (default) | body % of range within `OB_MinBodyPct`…`OB_MaxBodyPct`, close in the top `OB_CloseWithinXpct` % (40) of the range. The candle's colour doesn't matter. |
| Scanner | a bullish candle |
| Either | Scanner OR Original |

- **Outside bars as triggers:** `InpOutsideTrigger`, added on in 1.02, off by default since 1.03 (Galib's choice). On, an outside bar in the direction signals like an engulfing. On Galib's 37 trades they added no trade and about 11 signals a day.
- **Text:** the tooltip, alert and log say `engulfing`, `outside bar` or `engulfing + outside bar` (`PatternText`).
- **Pip:** worked out per symbol, `SYMBOL_POINT` × 10 on 3- and 5-digit symbols, else one point. This is CandleSetups' rule, which uses the chart's `_Digits`.
- **`EB_SkipIfOutside`:** when on, a candle that also passes the outside-bar rule isn't an engulfing. That matches where CandleSetups draws a yellow EB arrow and not a white OB arrow. With outside bars as triggers the candle still signals, as an outside bar.
- **Not ported:** pin bars, the other patterns, levels, combos, `*_MustFollow`, the session hours, the bar-height filters and the follow-colour filters. At CandleSetups' defaults those filters pass everything.

### List mode (`ReadLists`, `Allowed`, `ListState`, `ListsPaused`, `CheckPause`)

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
  | Either (default until 1.11) | CSM or FMM does |
  | **Both (default since 1.12)** | both do |

- **Live, wait, off (1.10, `ListState`):** a list that isn't live gets `LIST_GRACE` (60 s) to come back before it counts as off. It is timed from the first scan that found it not live (`g_csmLost`, `g_fmmLost`).
  - **wait:** not live for less than a minute. Its alerts wait: a pair it lists isn't allowed yet. A signal that is still the last closed candle alerts once the list is back.
  - **off:** not live for a minute or more.
  - **Why:** when the PC wakes from sleep, CSM's and FMM's last updates are hours old until their 1-second timers run again, a few seconds later. Before 1.10 the scanner's timer sometimes ran first and popped up "alerts paused" and, seconds later, "alerts resumed", and could push both. This happened twice on Saturday 24 October, at the PC's 02:50 and 07:46 wakes (Experts log and Windows' power log). Reloading CSM or FMM could do the same, since they delete their variables when they unload.
  - **Gaps in the scanner's own reading:** if it didn't read the lists for more than a minute (PC asleep, terminal frozen), the minute starts again. A PC that wakes, sleeps and wakes again before the lists update doesn't count its sleep as missing time.
- **When lists are missing:** the header's lists line shows each list as `live`, `wait` or `off`, and `PAUSED` when the lists the mode needs are off (`ListsPaused`). With Both, that is either list off, so CSM and FMM must both run. With Either, it is both off. The line is amber while a list it needs is off. When it goes `PAUSED`, one popup says alerts are paused, and another says when they resume. Start-up gets the same minute.
- **Grid:** signals and touches that the mode wouldn't alert on are grey. A pair with neither direction allowed has a grey name. The `C` / `F` columns show `▲` / `▼` / `·`, or `?` when that list isn't live.

## Alerts (`CheckNew`, `IsFresh`, `SendAlerts`)

A signal alerts only when **all** of these hold:

1. **It's on the last closed candle** (`sigAge == 0`).
2. **The list mode allows it** (`Allowed`, within `Notifies`, which with `InpTlOnly` on also needs a trendline break, 1.24, and since 1.31 both currencies busy, `VolOk`), by lists worked out after the candle closed (1.14).
   - **Waiting for FXVolIndex (1.31):** also until FXVolIndex has read the bar the candle closed on (`VolCaughtUp`, [below](#volatility-filter-and-quiet-hours-131)).
   - **Waiting for fresh lists:** the scanner notes when it first sees a signal's candle closed (`Cell.seenTime`, `seenAt`). It decides only once each live list the mode uses has a heartbeat newer than that (`ListsUpdatedSince`). With CSM 2.93 / FMM 1.11 that's a second or two; with older builds up to 5 s.
   - **Lists read:** at the start of each scan.
   - **Late joins:** a pair that joins a list later used to alert while the candle was fresh. Example: CADCHF M10 / M12 alerted at 15:15:32 on 26 October, 5 and 3 minutes after their candles closed, when CADCHF joined both lists. Since 1.15 that's item 7.
3. **The candle is fresh:** it closed less than one bar ago in server time (TrendPatternScanner's `IsFresh`). Weekend and late-loaded candles are shown but never alerted.
4. **It hasn't alerted before:** `SES_A_<symbol>_<tf>` stores the open time of the last candle alerted for that pair and timeframe.
5. **Not start-up silence:** the first time a pair / timeframe is ever seen on a terminal (no global variable yet), during start-up, it is recorded silently. Start-up ends when a scan finishes with nothing pending, or after 12 retries.
6. **Not in the quiet hours** (1.31, [below](#volatility-filter-and-quiet-hours-131)): the candle closed before 22:00 or from 02:00 MT5 time. A signal in them is recorded as alerted, so it doesn't fire when they end. 1.08–1.30 had an alert window around the London session instead.
7. **Within 15 seconds of the close** (1.15, Galib's choice; 60 s in 1.15, 15 s since 1.16): `InpAlertWithin` seconds after the candle closed, by `TimeTradeServer`.
   - **Later:** a pair that joined the lists after the close, or a scanner that has just started or woken. The signal is recorded as alerted and logged with the fate `late`, without a popup or push.
   - **Why:** Galib enters at the next candle's open, so an alert minutes after the close can't be taken as his setup.
   - **15 s (1.16):** the scanner scans every second for the first 15 s of each minute (`CLOSE_SECONDS`), so a signal is decided in time as long as the next candle's first price arrives within about 10 s. The lists then update within 5 s. A quiet pair whose first price comes later is logged `late`.
   - **0** = no limit (1.14's behaviour: alert while the candle is the last closed one).

Output:

- **Popup** (`InpAlerts`, on): `SMA engulf: M15 EURUSD BUY | engulfing after SMA20 touch, above PP, SMA rising, stoch 14 | trendline STRONG | EUR 1.32x, USD 1.15x | CSM buy, FMM up`.
  - The trigger is `engulfing`, `outside bar` or `engulfing + outside bar`.
  - The trendline part reads `trendline STRONG`, `trendline weak` or `no trendline break` (1.24, `TlText`).
  - The direction reads `above PP` / `below PP` (daily bias), `SMA rising` / `SMA falling` (slope), or both (`DirText`).
  - `stoch 14` is the blue line's low (BUY) / high (SELL) in the window; it's left out with the filter off.
  - `EUR 1.32x, USD 1.15x` are the two currencies' FXVolIndex figures (1.31, `VolText`); left out with the volatility filter off.
  - The last part names the lists that have the pair this way; it's left out in "All pairs" mode.
- **Push to the phone** (`InpPush`, on since 1.04): see [below](#phone-notifications-sendpushes-104).
- **Experts log** (`InpPrintToLog`, on): every BUY / SELL in the grid with its trigger, close position (`close 91%`), direction and stochastic, and `(not on the lists)` where the mode wouldn't alert, or `(no alert: USD not busy)` where the volatility filter stops it (1.31). It's printed when that list changes.

### Volatility filter and quiet hours (1.31)

Galib's request (6 November): replace the alert hours with FXVolIndex's figures. "If both of the currencies in the pair have more than 1x volatility, then I should receive a notification. If not, then no notification. The only time filter will be 22 to 2 MT5 time every day." Since 1.31 a BUY / SELL notifies only when:

- **Both currencies are busy (`InpVolFilter`, on; `VolOk`):** both of the pair's currencies read above 1.00 (`InpVolAbove`) in FXVolIndex.
  - **The figure:** each currency's last hour against normal for that hour. It is the median of the currency's 7 pairs, each pair's ratio smoothed with FXVolIndex's EMA(3). FXVolIndex's WHO'S MOVING box shows the same figure (`g_ccyMed`), and since its 1.04 it publishes it every second as `FXV_C_<CCY>` (−1 = none). Galib chose it over a per-currency Today.
  - **1.0 means normal for that hour,** not busy in general. A quiet Asian hour that's busier than usual Asian hours counts as busy, and a London hour quieter than a usual London hour doesn't.
  - **Rounded as shown:** a figure counts once rounded to 2 decimals (`CcyBusy`), so a currency at `1.00x` on FXVolIndex's panel isn't busy.
  - **The currencies:** the pair name's first and last 3 letters (`PairVol`). A pair with a currency FXVolIndex doesn't have never alerts while the filter is on.
- **Not in the quiet hours (`InpQuietHours`, on; `InQuietHours`):** the candle closed before 22:00 or from 02:00 MT5 time (`InpQuietFrom` / `InpQuietTo`, server time), every day. A candle closing at 22:00 is quiet, one closing at 02:00 alerts. On Fusion and FTMO that's 23:00–03:00 UAE while the broker is on GMT+3 and 00:00–04:00 on GMT+2 (since 1 November).

**What's gone:** the window around the London session (1.08–1.30), Mondays off (1.25–1.30) and busy days (1.28–1.30), with their nine inputs. Mondays alert again and reach the alert log, so Ledger records Monday setups again. Signals on the grid are unchanged.

**The sample splits at 1.31** (Galib's choice). The setup rules are the same, but which signals alert isn't: alerts can now come at any hour from 02:00 to 22:00 MT5, on Mondays too, and pairs with a quiet currency drop out. Compare 1.31's alert log only with itself, or replay the earlier rules on it.

**Talking without delay:**
- **FXVolIndex 1.04 recalculates 1 s into each M5 bar** (5 s before; a recalculation takes 25–50 ms). It writes the 8 figures, then `FXV_UPTO` (the GMT end of the last bar read), then `FXV_TIME`. The scanner reads `FXV_UPTO` first and the figures after, so a fresh `FXV_UPTO` always comes with fresh figures.
- **Each signal waits for the bar its candle closed on (`VolCaughtUp`).** It is decided once `FXV_UPTO` has reached the last 5-minute boundary at or before the candle's close: for an M5, M10, M15, M20 or M30 close, the M5 bar that just ended. M6 and M12 closes off the 5-minute grid need nothing new.
- **Timing:** with CSM's and FMM's own wait, an alert still comes about 2–3 s after the close. If FXVolIndex hasn't caught up after 10 s (`FXV_WAIT`), the scanner decides on its last figures and prints `FXVolIndex hadn't read the bar to ...` to the Experts log, once per bar.

**Without FXVolIndex** (Galib's choice: no alerts). FXVolIndex is handled like a list: `live`, `wait` (no heartbeat for 30 s), `off` after a minute (`FxvState`).
- **Off:** `PAUSED` on the lists line, the info line shows `NO FXVOLINDEX` in amber, and one popup says "alerts paused, nothing from FXVolIndex". Another says when it's back.
- **Running but with no reading** (loading, the first half hour after a weekend, market closed, or a version before 1.04): no alerts and no popup, so weekends stay silent. The info line shows `FXV no reading`.
- **Terminal:** global variables belong to one terminal, so FXVolIndex must be on a chart in the terminal that runs the scanner. On FTMO it is (chart02, beside the scanner's chart03).

**A blocked signal isn't recorded** as alerted, the same as a pair not on the lists. If the figures turn while the candle is still the last closed one, it can still alert, within the 15 s limit (`InpAlertWithin`). Later than that it's `late` and silent.

**On the panel (`AlertState`, `VolMark`):**
- **Info line:**
  - `quiet till 02:00 MT5 · 04:00 PC` in the quiet hours;
  - `NO FXVOLINDEX` / `FXV wait` / `FXV no reading`;
  - otherwise the busy currencies, busiest first: `busy: EUR GBP JPY`, `busy: 5 of 8` with more than 4, or `busy: none`.

  Its tooltip gives the rule, each currency's figure now and the quiet hours on the PC's clock.
- **`V` column:** `●` both currencies above the level, `·` not both, `?` no reading (amber when FXVolIndex is off). Its tooltip names both figures and which one is short.
- **Grey:** cells and pair names the filter stops, as for the lists, and they leave the header's buy / sell count.
- **Lists line:** `+ vol` after the mode.
- **Alerts:** the popup gains `| EUR 1.32x, USD 1.15x`, the push `, vol 1.32/1.15`. The Experts log marks blocked signals `(no alert: USD not busy)`, `(no alert: no FXVolIndex)` or `(no alert: no vol reading)`.
- **Notices:** "alerts paused / resumed" pushes go out Monday to Friday outside the quiet hours (`PushHours`); popups always.

**Checked** with JavaScript copies of `InQuietHours`, `CcyBusy` and the 5-minute rule (27 cases):
- **Quiet hours:** closes at 21:55, 21:59, 02:00, 02:05 and 12:00 alert; 22:00, 23:30, 00:00, 01:55 and 01:59 are quiet. A 13:00–14:00 setting works the same way without wrapping past midnight.
- **Rounding:** 1.004 and 1.00 aren't busy; 1.006 and 1.01 are.
- **Waiting:** an M5 close at 10:05 waits for `FXV_UPTO` 10:05; M6 at 10:06 needs 10:05 and M12 at 10:12 needs 10:10, both already read.

**On the replay** (`research/ses_test/ses_ccy_vol.js`, not in git; Fusion's cache files, direction Both, both lists, 15 September – 30 October; each currency's figure from `research/fxvol_test/fxv_rules.js` at the last M5 bar closed by the candle's close):
- **Alerts a day:**
  - Monday to Friday (n=35 days): 10.6 a day (95% range 7.2–14.1), from 0 to 35 a day.
  - Tuesday to Friday (n=28): 10.5 (95% range 7.1–14.2), against 1.30's 11.8 (95% range 9.2–14.5) on the same days.
  - Mondays alone (n=7): 11.0, too few days for a range worth quoting.
- **What each rule removes:** of 1,075 signals on the lists, the quiet hours remove 119 (11%). Of the 956 left, the volatility rule keeps 370 (39%).
- **Overlap with 1.30:** of 1.30's 330 alerts (Tuesday to Friday), 1.31 keeps 139 (42%); 154 of 1.31's 293 come at hours 1.30 didn't alert.
- **By MT5 hour** (candle close):

  | Hour | 00 | 01 | 02 | 03 | 04 | 05 | 06 | 07 | 08 | 09 | 10 | 11 | 12 | 13 | 14 | 15 | 16 | 17 | 18 | 19 | 20 | 21 | 22 | 23 |
  |---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
  | 1.31 alerts | 0 | 0 | 17 | 27 | 23 | 15 | 38 | 16 | 15 | 26 | 18 | 20 | 34 | 19 | 25 | 6 | 11 | 17 | 2 | 9 | 14 | 18 | 0 | 0 |
  | on the lists | 39 | 43 | 42 | 45 | 63 | 48 | 62 | 60 | 31 | 55 | 52 | 50 | 73 | 39 | 60 | 48 | 48 | 44 | 31 | 36 | 37 | 32 | 18 | 19 |

- **How often a pair passes:** both currencies are above 1.0 in 43% of open 5-minute slots outside the quiet hours, from 34% (USDJPY, NZDJPY) to 50% (EURGBP). Each currency on its own: 45% (JPY) to 57% (EUR, AUD).
- **Galib's trades** (`ses_ccy_trades.js`; Ledger's 79 FX decisions from 16 to 29 October, 78 of them on the 28 pairs):
  - **Both currencies above 1.0 at entry:** 24 of 78 (31%, 95% range 22–42%).
  - **The level:** with 0.95 it would be 30 of 78, with 0.9 42, with 0.8 63.
  - **Quiet hours:** none were entered between 22:00 and 02:00 MT5.

  So at the default level the filter would have alerted on about a third of the setups he took. This counts entries, not results: the 24 are too few to compare outcomes with the other 54 (not enough data).

**Before 1.31** (kept for the forward test's history):
- **1.08–1.21:** the window ran from the Tokyo open (09:00 Tokyo) to the London close. 1.17 ended it an hour before the close (15:00 London).
- **1.22–1.27:** it started before the London open: an hour before (07:00 London) in 1.22 and 1.27, two hours before in 1.23–1.26. It was worked out in London time with its daylight saving, Monday to Friday (1.10).
- **1.25:** Mondays were off: no popup, push or alert-log line, so Ledger had no Monday setups.
- **1.28:** on a busy day (FXVolIndex's Today above 1.0), alerts carried on to 15:00 New York.
- **1.29:** a busy day ended after the first finished hour from 15:00 London at 1.0 or below.
- **Replay figures** (Tuesday to Friday, 15 September – 30 October):
  - 1.27's window: 11.2 alerts a day;
  - 1.29's busy days: 0.6 more, so 11.8 in all.
- **Galib's trades** (70 from 16 to 29 October): 30 were entered before 07:00 London, and none after 15:00 London.

### Alert log (`LogAlert`, 1.13; alerts only since 1.20)

Galib's system is discretionary, so he tests it forward, not on history. With `InpLogSignals` (on), every alert (popup / push sent) goes into a CSV. Ledger reads it and records each alert as an accepted or a rejected trade; that part is built in Ledger, not here.

- **The file:** `Common\Files\SmaEngulfScanner\<trade server>_alerts.csv`, on this PC `C:\Users\galib\AppData\Roaming\MetaQuotes\Terminal\Common\Files\SmaEngulfScanner\FusionMarkets-Demo_alerts.csv`.
  - Shared by every terminal on the PC, one file per server (`LogServer`).
  - Appended to; never cleared.
  - Opened, written and closed for each line, so it can be read (or opened in Excel) while MT5 runs.
- **When a line is written:** when `CheckNew` sends the alert, so exactly once per pair, timeframe and candle (its global variable stops repeats, also across reloads).
- **1.13–1.19** logged every new signal, alerted or not, to `<trade server>.csv`, with a `fate` column. On 27 October that file was archived as `FusionMarkets-Demo_all_signals_26-27Oct.csv`. Its 22 alerts of 26 October were converted into the new file, the times from its UTC+3 server / UTC+4 PC clocks.
- **Columns:**

  | Column | What |
  |---|---|
  | `alert_id` | `PAIR-TF-yyyymmddhhmm`, the signal candle's open in UTC, e.g. `EURCHF-M30-202610260330`; unique per alert, for Ledger to key on |
  | `alert_utc` | when the alert went out, UTC (as Ledger's trade times) |
  | `alert_pc` | the same on the PC's clock (UAE) |
  | `candle_open_utc` | the signal candle's open, UTC; it closes one timeframe later. Converted from server time with the server's offset at that moment (Fusion: UTC+3 until 1 November, then UTC+2), so it stays right across the broker's clock change. |
  | `pair`, `symbol`, `tf`, `side` | e.g. `EURUSD`, `EURUSD`, `M5`, `SELL` |
  | `trigger` | `engulfing`, `engulfing after 1 indecision candle`, ... (`TriggerText`) |
  | `close`, `high`, `low` | the signal candle |
  | `close_pct` | where it closed in its range (BUY from the low, SELL from the high) |
  | `sma`, `ema`, `stoch`, `pp` | SMA 20 and M30 EMA 200 at its close, the stochastic's extreme in its window, its day's PP |
  | `csm`, `fmm` | each list for the pair: `+1` buy / uptrend, `-1` sell / downtrend, `0` not listed, `?` not live |
  | `list_mode` | the mode then, e.g. `CSM and FMM lists` |

- **Not logged:** signals that didn't alert (not on the lists, no trendline break with `InpTlOnly` on, a currency not busy (1.31), quiet hours, Mondays in 1.25–1.30, late, start-up, alerts off), signals older than a candle, touches.
- **27 October:** Fusion's MT5 had loaded the scanner at 07:44, before 1.20 was deployed (08:13). Deploying copies and compiles the files but doesn't reload a copy already on a chart, so the old copy wrote that day's 46 alerts to the old `FusionMarkets-Demo.csv`. Ledger 1.10 reads the old file's "alert" rows too (same ids), and 1.21's link shows a stale copy on both sides.

### Ledger link (`LinkTick`, `WriteStatus`, `ReadLedger`, 1.21)

Galib's request: the scanner and Ledger talk to each other constantly, and alerts reach Ledger instantly. An indicator can't use sockets or `WebRequest` (EAs and scripts only), so the channel stays files in `Common\Files\SmaEngulfScanner`, which both can reach. Ledger watches the folder for changes, so an alert is in its journal about a second after `LogAlert` closes the file.

- **`<trade server>_scanner.json`** (here → Ledger): a heartbeat every `BEAT_SECONDS` (10) from `OnTimer`, and right after each alert. JSON: `v`, `scanner` (`SES_VERSION`), `server`, `terminal` (the data folder's name, which Ledger matches to the MT5 windows it sees open), `started`, `sent`, `last_scan`, `alerts_today` (since this PC's midnight), `last_alert_id`, `last_alert_utc`, `alert_log` (`InpLogSignals`). Times are UTC in ms, as Ledger's. Written to `.tmp`, then `FileMove` over the old one, so Ledger never reads half a file; no account number.
- **`ledger.txt`** (Ledger → here): `key=value` lines, as MQL5 has no JSON parser: `v`, `ledger` (its version), `sent`, `scanner_installed` (the newest SmaEngulfScanner `#property version` Ledger finds in the terminals' `MQL5\Indicators`), and per server `<server>.last_alert`, `.last_alert_utc`, `.received`, `.alerts_today`. Ledger rewrites it every 10 s and as soon as it reads new alerts. Read here every 10 s; while Ledger is replacing it the open fails and the last values stay.
- **The info line** ends with Ledger's state (`LedgerState`), in the warning colour unless it is OK. The tooltip says what to do:

  | Shows | When |
  |---|---|
  | `Ledger OK` | Ledger wrote `ledger.txt` in the last `LEDGER_FRESH` (60) s and has the last alert, or that alert is under `LEDGER_LAG` (30) s old |
  | `LEDGER OFF` | no `ledger.txt`, or none for over a minute (Ledger closed, or older than 1.10). Alerts still go to the log; Ledger reads them when it starts |
  | `LEDGER BEHIND` | the last alert is over 30 s old and Ledger's newest is older |
  | `RESTART MT5` | Ledger found a newer version installed than `SES_VERSION`: MT5 is still running the old copy |

- **Ledger's side** (built in Ledger 1.10): a sidebar line, red with a Windows notification when the heartbeat stops while this terminal is open, when an old copy without the link writes the logs, when `InpLogSignals` is off, or when a newer version is installed; and a prompt asking why when an alert's window passes with no trade.
- `InpLedgerLink` (on) turns the heartbeat and the info line part off, for a PC without Ledger.
- `SES_VERSION` must equal `#property version`: Ledger compares the version it finds on disk with the one the heartbeat reports.

### Phone notifications (`SendPushes`, 1.04)

MT5's `SendNotification` sends a push to the MT5 app of the MetaQuotes ID entered in the terminal: **Tools > Options > Notifications**, "Enable Push notifications" ticked, the ID from the phone app's settings, **Test** to check. The indicator can't set this itself; only the terminal the scanner runs in needs it. On this PC, Fusion has it (checked 2026-10-23); the other four terminals don't.

- **What goes out:** one short line per new BUY / SELL, e.g. `EURUSD M15 BUY (above PP, SMA rising, sto 14, TL strong, vol 1.32/1.15, CSM+FMM)` (or `TL weak`, `no TL`; 1.24, `TlShort`; the two currencies' figures since 1.31, `VolShort`), under the same rules as the popup ([Alerts](#alerts-checknew-isfresh-sendalerts)). The "alerts paused / resumed" notices go out too.
- **Queue and limits:** MT5 allows at most 10 pushes a minute and 255 characters each. Lines queue up (`QueuePush`); every scan sends one push at most, at least 6 s (`PUSH_GAP`) after the last. Each push carries as many queued lines as fit, prefixed `SMA engulf:`.
  - If MT5 answers "too frequent" (`ERR_NOTIFICATION_TOO_FREQUENT`), the same lines go out next time.
  - Any other error is printed to the Experts log and those lines are dropped.
- **Not set up:** every scan checks `TERMINAL_NOTIFICATIONS_ENABLED` and `TERMINAL_MQID` (`PushState`). If either is missing:
  - one popup says what's wrong and how to fix it (`PushProblem`, `PushHowTo`);
  - the info line shows `PUSH NOT SET UP` in amber, with the fix in its tooltip;
  - the queue is emptied, so no backlog arrives once it's fixed.
- **Working:** the info line shows `push on`.
- **Off:** `InpPush` off, and nothing about push is shown.

## Panel

```
SMA20 ENGULF + STO 20/80  |  28 pairs x 7 TF  |  2 buy  1 sell
Alerts: CSM and FMM lists + vol  |  CSM live  |  FMM live
Scan 09:41:05  |  push on  |  busy: EUR GBP JPY  |  Ledger OK
PAIR   D C F V  M5      M6      M10     M12     M15     M20     M30
AUDCAD ▲ ▲ ▲ ●  BUY+    ·       ▲ touch ·       ·       ·       ·
AUDCHF ▼ · ▼ ·  ·       SELL~ 2 ·       ·       ▼ touch ·       ·
AUDJPY ▲ · · ·  ·       ·       ·       ·       ·       ·       ·
...
+ strong ~ weak TL break | n candles ago | touch: SMA20 | D C F V
```

| Part | Detail |
|---|---|
| Header | SMA period, `+ STO 20/80` while the stochastic filter is on, pairs × timeframes, the BUY / SELL count the lists allow. Tooltip: the direction rule, the trigger and its close rule, the touch tolerance and the stochastic settings. |
| Lists line | the mode (`+ vol` with the volatility filter, 1.31) and each list's state, `live` / `wait` / `off` (1.10; amber when a list the mode needs, or FXVolIndex, is off); tooltip explains |
| Info | last scan (local time), history still loading, `push on` / `PUSH NOT SET UP` (amber; tooltip: the fix), the alert state (1.31, `AlertState`): `quiet till 02:00 MT5 · 04:00 PC`, `busy: EUR GBP JPY`, `NO FXVOLINDEX` (amber) …; "click a cell to open" with the volatility filter off; `Ledger OK` |
| Columns | PAIR (7), D (2), C (2), F (2), V (2; 1.31), one 8-character column per timeframe: 70 characters with 7 timeframes. 1.31 moved D / C / F one character left to make room for V. |
| Colours | BUY lime on the last closed candle, sea green after; SELL tomato, then salmon; touch amber; D / C / F green ▲, red ▼; grey = not allowed by the lists, no trendline break with `InpTlOnly` on, no setup, loading, and the D mark once today reached R3 / S3 (1.09) or while the bid is on the other side of the M30 EMA 200 from the bias (1.11). C / F `?`: grey while that list waits, amber when it's off. V (1.31): `●` near-white when both currencies are busy, grey `·` when not, `?` amber while FXVolIndex is off. Grey cells and names also mean the volatility filter stops the pair (1.31). With Both or the SMA slope rule, the arrows in the cells are dim green / red. |
| Tooltips | pair: broker symbol (or the names tried); D: BULLISH / BEARISH, today's PP and R3 / S3, and whether they were hit, the M30 EMA 200 and which side the price is on; C / F: what the list says; V: both currencies' figures and which is short (1.31, `VolSentence`); cell: the state, the trigger, its day's PP, the SMA and its slope, the stochastic, the M30 EMA 200 at its close, the signal candle's time, the trendline break (`TlTip`), whether it's on the lists, the volatility figures (1.31) |
| Click | a timeframe cell opens that pair / timeframe; the pair name (or D / C / F) opens the first timeframe. A chart that's already open is brought to the front, untouched. A new chart gets the template of the list the setup is on ([below](#which-template-a-new-chart-gets-templatefor-105)). TrendPatternScanner's `OpenChart` / `TemplatePath`. |
| Fit and scroll | the panel stops `InpY` above the chart's bottom edge (FxMomentumMatrix 1.05's rule). Rows that don't fit scroll: wheel 3 rows, arrows 1, track a page; chart scrolling pauses while the mouse is over the panel. Redrawn on `CHARTEVENT_CHART_CHANGE`. |

### Which template a new chart gets (`TemplateFor`, 1.05)

CSM and FMM open charts with different templates, and the scanner follows the list the setup is on (Galib's request):

| The cell's direction is on | Template | Default |
|---|---|---|
| CSM's list (whether or not FMM's is too) | `InpTemplateCsm` | `regular currency pair ltf (clean)`: CSM's OPEN-button template, with PairStrengthSpread |
| only FMM's list | `InpTemplateFmm` | `regular currency pair ltf fx (clean)`: FMM's template, with FxMomentumPanel |
| neither list, or "All pairs" mode | `InpTemplate` | `regular currency pair ltf fx (clean)` ("" = MT5's default chart) |

- **The cell's direction** is the signal's for a BUY / SELL; otherwise the cell's direction (the trigger candle's bias or the SMA slope, as `InpDirFrom` says); otherwise today's bias.
- **Which lists count:** only those the alert mode uses ("FMM only" never picks CSM's template). A list that isn't live counts as not listing the pair.
- **Galib's choices:** CSM's template when both lists have the pair; FMM's otherwise.
- **With "Both lists" (the default since 1.12),** every setup that alerts is on CSM's list, so its chart opens with CSM's template. FMM's template is only for cells that just FMM lists.
- **The tooltip** of every cell names the template a click will use (`ClickText`).
- **Templates are read** from `MQL5\Profiles\Templates` of the terminal. In a terminal without the template, the chart opens with MT5's default and the Experts tab logs "could not apply template".
- **No scanner in the templates:** they must not contain the scanner itself, or each chart opened from the panel would start another one. Neither does.
- **No ZScoreReversion (2026-11-01, Galib's choice):** it was on these templates from 2026-10-31 and came off all of them, so a chart opened from the panel no longer shows it. The scanner needed no change, because it applies templates by name. A chart that's already open keeps the panel until it's closed or its template is applied again, as a click only brings it to the front.

**Width:** Galib's display runs at 150% scaling. Rows past about 70 characters are cut off at the chart edge. Each timeframe adds 8 characters, so with more than 7 turned on, the panel needs a wide chart or a smaller font.

**How it draws:** objects are created once and updated in place (`EnsureObject`); objects not used in the current layout are deleted at the end of `DrawPanel`. Each row slot is `SES_r<slot>_<part>`: `n` pair, `d` bias, `c` / `f` the list marks, `v` the volatility mark (1.31), `t<k>` timeframe k. Scrolling only changes their text, colour and tooltip. Character positions come from Consolas' measured width (`MeasureFont`, `CX`), as in FxMomentumMatrix.

## Inputs

| Group | Input | Default | Notes |
|---|---|---|---|
| Pairs | Pairs | the 28 majors | `NAME=BROKERSYMBOL` forces a name |
| | Pairs in alphabetical order (1.30) | on | `InpSortPairs`; off = the order listed |
| | Broker suffix | "" | tried first; common suffixes are found anyway |
| | Alert only for pairs listed by | Both lists (1.12; Either before) | All pairs / CSM / FMM / Either / Both |
| Timeframes | Scan M1 … W1 | M5, M6, M10, M12, M15, M20, M30 on | at least one needed |
| Setup | BUY / SELL direction from (1.02; `InpDirFrom`, named `InpDirRule` until 1.25) | Both (since 1.26) | Daily bias / SMA slope / Both |
| | SMA period | 20 | minimum 2 |
| | SMA slope rule: SMA higher / lower than N candles ago | 5 | only with SMA slope or Both |
| | Touch: the trigger candle or the N−1 before it | 3 | 1 = the trigger candle only |
| | Touch counts within this many ATR(14) of the SMA (1.03) | 0.15 | 0 = must reach it |
| | Trigger candle must close on the trade side of the SMA | on | |
| | Trigger must close at or beyond this fib % of its own range (1.06) | 78.6 | 0 = off; 78 works too |
| | Keep BUY / SELL in the grid for N candles | 5 | 1–10 |
| Stochastic filter (1.01) | BUY only after the line was below the low level, SELL above the high level | on | |
| | %K period / Slowing | 5 / 3 | StochDivergence's `KPeriod` / `Slowing` |
| | SELL: the line above / BUY: the line below | 80 / 20 | 0 ≤ low < high ≤ 100 |
| | ... on the trigger candle or the N−1 before it | 3 | |
| Engulfing (CandleSetups) | `EngulfRule` | Original | |
| | `EB_SkipIfOutside` | off | CandleSetups: on |
| | `EB_CloseWithinXpct`, `EB_MinBodyPct`, `EB_MaxBodyPct`, `EB_SizeRatioPct`, `EB_TolerancePips`, `EB_MustBreak`, `EB_PrevOppColor` | 40, 0, 100, 100, 2, off, off | CandleSetups' (`EB_PrevOppColor` was on in 1.18 only) |
| Outside bars (CandleSetups) | Outside bars count as triggers too (1.02) | off | on in 1.02, off since 1.03 |
| | `OutsideRule`, `OB_CloseWithinXpct`, `OB_MinBodyPct`, `OB_MaxBodyPct` | Original, 40, 0, 100 | CandleSetups' |
| Engulfing after indecision candles (1.07) | Up to this many pin bars / hanging men between the engulfed candle and the engulfing | 2 | 0–2; 0 = ordinary 2-candle engulfing only |
| | `PB_CloseWithinXpct`, `PB_MinOuterWickPct`, `PB_ClearBars`, `PB_ClearPips`, `PB_CheckColor` | 50, 50, 5, **0**, off | CandleSetups' names and defaults, except `PB_ClearPips` (CandleSetups: 10) |
| | `HM_CloseWithinXpct`, `HM_MinInnerWickPct`, `HM_MinTrendBars`, `HM_TolerancePips` | 50, 50, 5, 2 | CandleSetups' |
| Bollinger rule (1.07) | Invalid if the trigger touches the middle band and an outer band | on | |
| | Bollinger deviation | 2.0 | the period is the SMA period (20), as the template's Bollinger Bands (20, 2) |
| Daily pivots (1.09) | No signals once the day's high reached R3 or its low S3 (DailyPivots' Fibonacci) | on | either level stops both directions until the next day |
| EMA filter (1.11) | BUY only if the trigger closes above the EMA, SELL only below it | on | |
| | EMA period / EMA timeframe | 200 / M30 | MT5's Moving Average, Exponential, Close; period 2–1000 |
| Trendline break (1.24) | Alert only when the pattern broke a trendline | off | weak or strong; `InpTlOnly` |
| | The line starts at least / at most this many candles before the break | 3 / 11 | `InpTlMinBars`, `InpTlMaxBars` |
| | Wicks that may go through the line before the break | 2 | `InpTlMaxPierce` |
| | The move along the line is at least this many ATR(14) | 2.0 | `InpTlMinMoveAtr` |
| | A break has at least this % of the candle's body past the line | 10 | `InpTlMinPastPct` |
| | Strong: at least this % of the body past the line, and a body this many times the average of the 5 candles before | 50 / 1.2 | `InpTlStrongPct`, `InpTlLargeBody` |
| Volatility filter (FXVolIndex) and quiet hours (1.31) | Alert only when both currencies are busier than normal (FXVolIndex's last hour) | on | `InpVolFilter`; needs FXVolIndex 1.04+ in the same terminal |
| | ...busier: each currency's figure above this (1.0 = normal for the hour) | 1.0 | `InpVolAbove` (1.28–1.30: FXVolIndex's Today); compared at 2 decimals |
| | No alerts in the quiet hours (MT5 time, every day) | on | `InpQuietHours` |
| | Quiet hours from / to, MT5 time | 22:00 / 02:00 | `InpQuietFrom`, `InpQuietTo`; a candle closing at the start is quiet, one closing at the end alerts |
| Scanning & alerts | Rescan every N seconds | 5 | minimum 2 |
| | Popup alert / Push to your phone | on / on | push on by default since 1.04; needs MT5's notification settings |
| | Print the signals to the Experts log | on | |
| | Alert log: every alert to a CSV (1.13; alerts only since 1.20) | on | `Common\Files\SmaEngulfScanner\<server>_alerts.csv` |
| | Ledger link: a heartbeat for Ledger, and Ledger's status on the info line (1.21) | on | [Ledger link](#ledger-link-linktick-writestatus-readledger-121) |
| | Alert only within N seconds of the candle close (1.15) | 15 (60 in 1.15) | later ones are logged as `late`, no popup / push; 0 = no limit |
| Panel | X / Y offset, font size | 10 / 25 / 9 | |
| | Colours | | background, border, header, info, pair, BUY / older BUY, SELL / older SELL, touch, up / down arrows, dim, scrollbar |
| | Click: template when CSM lists the pair that way (also when FMM does) (1.05) | `regular currency pair ltf (clean)` | CSM's template |
| | Click: template when only FMM lists it (1.05) | `regular currency pair ltf fx (clean)` | FMM's template |
| | Click: template when no list has it (`InpTemplate`) | `regular currency pair ltf fx (clean)` | "" = none. Before 1.05 the only template input. A terminal without the template opens with MT5's default |

1.02 renamed the "SMA setup" group to "Setup" and reworded some labels; the input variables kept their names. 1.31 removed the alert window's inputs (`InpAlertWindow`, `InpNoMonday`, `InpLondonOpen`, `InpLondonClose`, `InpStartMinutes`, `InpStopBefore`, `InpVolExtend`, `InpNyClose`, `InpNyStopBefore`); a chart that saved them drops them on reload.

## Names it uses in the terminal

| Name | What | Lifetime |
|---|---|---|
| `SES_*` | chart objects (panel) | deleted when the indicator is removed |
| `SES_A_<symbol>_<tf>` | global variable: last alerted candle per pair / timeframe | persistent (MT5 keeps unused global variables 4 weeks) |
| `SES_S_<chart id>` | global variable: scroll position | temporary; deleted when the indicator is removed |
| `Common\Files\SmaEngulfScanner\<server>_alerts.csv` | the alert log (1.20; `<server>.csv` held every signal in 1.13–1.19) | kept; appended to, never cleared |
| `Common\Files\SmaEngulfScanner\<server>_scanner.json` | the heartbeat for Ledger (1.21; `.tmp` while being written) | rewritten every 10 s |
| `Common\Files\SmaEngulfScanner\ledger.txt` | read only: Ledger's heartbeat (Ledger 1.10+) | Ledger's |
| `CSM_L_*`, `FMMH1_L_*` | read only: the lists CSM and FMM publish | theirs |
| `FXV_C_<CCY>`, `FXV_UPTO`, `FXV_TIME` | read only: each currency's figure (1.31; FXVolIndex 1.04+), how far FXVolIndex has read, and its heartbeat. 1.28–1.30 also read `FXV_TODAY`, `FXV_HN`, `FXV_H<i>`, `FXV_HT<i>`. | FXVolIndex's |
| Market Watch | the resolved pairs are selected; nothing else is added | |

These don't collide with any other indicator in this repo, so all can run on one terminal.

## Code map

| Section in `SmaEngulfScanner.mq5` | Functions |
|---|---|
| Lifecycle | `OnInit`, `OnDeinit`, `OnCalculate` (does nothing), `OnTimer` |
| Interaction | `OnChartEvent` (mouse move / wheel, chart change, scroll buttons, track, cell click), `TemplateFor`, `ClickText`, `OpenChart`, `TemplatePath` |
| Pairs | `LoadBrokerSymbols`, `TrySymbol`, `ScanSymbol`, `ResolveRow`, `InitRow`, `ParseSymbols` (from `Include/FxMomentumMatrix.mqh`); `Trim`, `Upper`, `SuffixOk` from `Include/IndexSessions.mqh` |
| Lists | `ReadLists` (also FXVolIndex, 1.28; its currency figures since 1.31), `GvOr`, `ListBeat`, `ListsUpdatedSince` (1.14), `ListValue`, `ListState`, `CsmState`, `FmmState`, `StateText` (1.10), `UsesCsm`, `UsesFmm`, `Allowed`, `ListsPaused` (1.10, was `ListsUsable`), `ModeText`, `MissingText` (FXVolIndex too, 1.31), `CheckPause` |
| Volatility filter (1.31) | `FxvState`, `CcyIndex`, `PairVol`, `CcyBusy`, `VolOk`, `VolBlock`, `FigText`, `VolText`, `VolShort`, `VolSentence`, `VolMark`, `VolColor`, `FxvNow`, `VolCaughtUp` (1.29; every hour since 1.31) |
| Scanning | `Scan` (daily bars, today's bias and R3 / S3), `BarsNeeded`, `DayPP`, `DayR3S3` (1.09), `PivotExtremeHit` (1.09), `UpdateEma`, `EmaAt`, `EmaSideOk`, `EmaName` (1.11), `EvalCell` (PP, SMA, stochastic and ATR per bar), `SignalAt`, `DirAt`, `StochReached`, `TrendAt`, `Touched` (with the tolerance), `ClosePct` |
| Triggers (CandleSetups port) | `BodyPct`, `InBody`, `CloseTop`, `CloseBot`, `PatternsAt`, `EngulfOf`, `IndecisionAt` (1.07), `PatternText`, `TriggerText` (1.07), `DirText`, `TolText` |
| Trigger and Bollinger rules (1.07) | `TriggerAt`, `BandInvalid` |
| Trendline break (1.24) | `TlBreakAt`, `TlWick`, `TlMark`, `TlText`, `TlShort`, `TlTip`, `Notifies` |
| Alerts | `CheckNew` (returns the fate since 1.13), `IsFresh`, `StochText`, `ListsAgree`, `ListsShort`, `SendAlerts`, `PrintSignals` |
| Alert log (1.13; alerts only since 1.20) | `LogAlert` (was `LogSignal`), `IsoTime`, `LogServer`, `LogList` |
| Ledger link (1.21) | `LinkTick`, `CountToday`, `WriteStatus`, `TerminalId`, `ReadLedger`, `LedgerState`, `VersionNewer`, `LedgerText`, `LedgerTip` |
| Phone (1.04) | `QueuePush`, `PushState`, `PushProblem`, `PushHowTo`, `SendPushes` |
| Quiet hours (1.31) | `InQuietHours`, `LocalHM`, `PushHours`, `AlertState`; `ParseHHMM` from `Include/IndexSessions.mqh`. 1.08–1.30's alert window (`WindowOn`, `WindowDay`, `MondayOff`, `NextWindow`, `InAlertWindow`, `PcTime`, `WindowText`, `QuietTill`, `WindowState`, `VolBusy`, `QuietHourSince`, `VolTip`) was removed. |
| Panel | `DrawPanel`, `MeasureFont`, `CX`, `EnsureObject`, `IsUsed`, `CreateRect`, `CreateButton`, `CreateLabel` |
| Helpers | `AddTf`, `ScrollBy`, `InPanel`, `ScrollGv`, `SetTimer`, `CloseSeconds` (1.14), `DirRuleText`, `BiasMark`, `BiasColor`, `BiasTip`, `ListsLine`, `ListsTip`, `ListMark`, `ListColor`, `ListTip`, `PairTip`, `CellText`, `CellColor`, `CellTip`, `CandleTime`, `TfName` |

Data:
- `PairRow`: one pair: names, broker symbol, digits, pip, CSM / FMM list values, today's PP and bias, today's R3 / S3 and whether today reached one (`extHit`), and the EMA filter's line: the last 512 closed M30 bars' EMA (`emaVal`, `emaTime`, `emaN`, `emaLast`, `emaOk`) and the EMA and side now (`emaNow`, `emaSide`).
- `Cell`: one pair × timeframe: state, direction, SMA slope, SMA, stochastic, and the signal's direction, age, time, trigger bits, stochastic extreme, PP, close position in its range, indecision candles (`sigMid`), the M30 EMA at its close (`sigEma`), the candle's close / high / low (`sigPx`, `sigHi`, `sigLo`), the trendline break (`tlState`, `tlBars`, `tlPast`, `tlSize`, `tlAnchor`, `tlAnchorAt`, `tlLine`, 1.24), the last candle written to the log (`logged`), and when the age-0 signal candle was first seen closed (`seenTime`, `seenAt`, 1.14). Stored row-major in `g_cells`.

## Keeping it in sync

- **CandleSetups** (separate repo `galibuddinahmed-create/CandleSetups`): `PatternsAt`, `EngulfOf`, `IndecisionAt` and their helpers are a port of the engulfing, outside-bar, pin-bar and hanging-man parts of its `Detect()`. If those rules or their defaults change, port the change here. Keep the input names, so settings read the same in both.
- **DailyPivots:** the daily bias is its rule, close against `(H + L + C) / 3` of the day before (`DayPP`). If DailyPivots' PP or bias rule changes, change `DayPP` / `DirAt` / the `D` column too. `DayR3S3` is its Fibonacci R3 / S3, the same rule as `Include/DailyPivotHit.mqh` (CSM's and FMM's PIVOT); if that changes, change both.
- **The templates' 200 EMA:** the EMA filter's defaults (200, Exponential, Close, M30) are the white Moving Average in both LTF templates, read on the M30 chart. If Galib changes that line or the chart he reads it on, change `InpEmaPeriod` / `InpEmaTf`.
- **StochDivergence:** the stochastic in `EvalCell` is its Sto Main formula (MT5's Stochastic, Low/High). If StochDivergence's formula changes, port it here. If its default %K / slowing change, change `InpStochK` / `InpStochSlowing` too.
- **CurrencyStrengthMatrix and FxMomentumMatrix_H1:** the scanner reads the global variables their `PublishList` writes. Keep the names (`CSM_L_`, `FMMH1_L_`, `<PAIR>`, `TIME`), the values (+1 / −1 / 0) and the heartbeat. If FMM's prefix changes, change `GV_FMM` here.
- **FXVolIndex:** the volatility filter reads the `FXV_C_<CCY>` its `Publish` writes (1.04+; the WHO'S MOVING box's `g_ccyMed`), `FXV_UPTO` (1.02+) and the heartbeat `FXV_TIME`. Keep the names, the values (1.0 = normal for the hour, −1 = none; `FXV_UPTO` in GMT), the write order (figures before `FXV_UPTO`) and the heartbeat. `FXV_BAR` assumes its M5 bars. After a change to its per-pair ratio or currency median, update `research/fxvol_test/fxv_rules.js` (`ccyMedians`) and rerun `research/ses_test/ses_ccy_vol.js`.
- **TrendPatternScanner:** the alert rules (`CheckNew`, `IsFresh`, start-up silence), `OpenChart` / `TemplatePath` and the scrollbar come from there. A fix to one usually belongs in both.
- **FxMomentumMatrix:** the pair lookup is a copy of its `Include/FxMomentumMatrix.mqh` functions.
- **The replay test** (`research/ses_test/`, not in git) repeats the rules in JavaScript. After a rule change, change it there too and rerun it ([below](#tested-on-galibs-trades-102111)).
- **The trendline replay** (`research/tlb_test/`, not in git): `tl_rules.js` is a copy of `TlBreakAt`. After changing one, change the other and rerun `tl_replay.js` and `tl_alerts.js`.

## Tested on Galib's trades (1.02–1.11)

`research/ses_test/` (not in git) replays the rules in Node on Fusion's MT5 cache files (`bases\FusionMarkets-Demo\history\<pair>\cache\<TF>.hc`, read-only; reader `research/imm_test/hc_read.js`).

- `ses_replay.js`: per trade, the rules at the candle that closed just before the entry, and what failed.
- `ses_variants.js`: rule variants against the trades, and the signals per day they would give.
- `ses_lists.js`: CSM's and FMM's lists replayed at every signal, and the alerts per day each list mode lets through ([below](#with-the-csm--fmm-lists)).
- `ses_dir_rule.js`: signals and alerts per day under each direction rule, checked against the real alert log ([below](#direction-rules-on-the-alerts-126)). `ses_both_trades.js`: which of the 37 trades Both loses. `stitch_check.js`: bars built from the M1 cache against each timeframe's own cache.

**Trades:** Galib's 37 Ledger trades tagged "trend continuation", 16–23 October 2026, Fusion demo account ("mistake trades" left out). Entry times are UTC; Fusion's server is UTC+3 in October, checked against the screenshots' candle countdowns. The replayed lists agree with all 37 (below).

**Signals per day** count every signal on the 28 pairs × M5–M30 with the CSM / FMM lists ignored, from 12 to 23 October: 9.5 trading days (weekdays in server time). All rows below come from the same run (25 October, 1.11).
- **Why 12 October:** MT5 trims its cache files as time passes, and which bars it keeps moves from run to run. `ses_variants.js` counts from the first day every series covers: 13 October on 24 October, 12 October on 25 October.
- **Earlier runs:**
  - The CHANGELOG's counts for 1.02–1.03 (276–289 a day) came from 1–23 October and aren't comparable with these.
  - Those for 1.06–1.07 used 7.5 trading days (5/7 of the calendar days; the window has only one weekend) and were 13% too high; corrected 24 Oct.
  - The 13–23 October counts (1.06–1.10) differ from these by 1–3 a day.

| Rules | Signal on the candle before the entry | ... or one of the 2 before that | Signals per day |
|---|---|---|---|
| 1.01 (SMA slope, engulfings, exact touch) | 22 / 37 | 25 / 37 | 337 |
| 1.02 (daily bias, outside bars too, exact touch) | 23 / 37 | 26 / 37 | 315 |
| 1.03–1.05 (daily bias, engulfings, touch within 0.15 ATR) | 26 / 37 | 29 / 37 | 320 |
| 1.06 (+ close at or beyond the 78.6% fib of its range) | 24 / 37 | 27 / 37 | 249 |
| 1.06 with the close level at 78 | 24 / 37 | 27 / 37 | 252 |
| 1.06 with the close level at 61.8 | 26 / 37 | 29 / 37 | 317 |
| 1.06 + Bollinger rule | 24 / 37 | 27 / 37 | 222 |
| 1.06 + 3- / 4-candle engulfing | 24 / 37 | 27 / 37 | 250 |
| 1.07–1.08 (both) | 24 / 37 | 27 / 37 | 223 |
| 1.07 with CandleSetups' 10-pip pin bars | 24 / 37 | 27 / 37 | 223 |
| 1.07 with up to 1 indecision candle | 24 / 37 | 27 / 37 | 223 |
| 1.09–1.10 (+ no signal once the day reached R3 / S3) | 24 / 37 | 27 / 37 | 184 |
| 1.11–1.17, 1.19–1.25 (+ trigger closes on the trade side of the M30 EMA 200) | 24 / 37 | 27 / 37 | 153 |
| 1.18 only (+ the engulfed candle the opposite colour; 27 Oct run, 13–23 October) | 22 / 37 | 25 / 37 | 104 (1.17 on the same run: 150) |
| **1.26** (+ the SMA slope agrees with the daily bias; 1 Nov run, bars older than a timeframe's own cache built from M1) | **23 / 37** | **26 / 37** | **108** (1.25 on the same run: 152) |

Variants tried on earlier versions (1–23 October counts, so the per-day numbers are on the older scale):
- **Touch tolerance (on 1.03):** 0.10 ATR: 24 / 27 trades; 0.20 ATR: 26 / 29, more signals than 0.15. Outside bars added no trade.
- **Stochastic (on 1.03):** 78 / 22 would catch 30 / 33. Not used: Galib keeps it strict.
- **Stochastic (on 1.02):** 75 / 25: 27 / 30 trades; window 5: 24 / 27. Both gave far more signals.

At the entry candle:
- **Direction:** the daily bias agreed with all 37 trades, the SMA slope with 36. The one it disagreed with, NZDCAD M12 SELL of 19 Oct, is the only trade 1.26 loses, and the "Both lists" mode already blocked it.
- **Trigger:** 32 had an engulfing (CandleSetups' Original rule). The 8 outside bars were all engulfings too, so outside bars added no trade here.
- **Other rules:** 36 closed on the trade side of the SMA, 28 had the stochastic beyond 80 / 20 within 3 candles, and 32 had touched the SMA within 3 candles exactly.
- **Close position (1.06):** 34 closed at or beyond 78.6% of their range. The other three closed at 72% (EURUSD M15, 23 Oct), 77% (USDCAD M30, 23 Oct) and 36% (EURCAD M6, which had no engulfing anyway).

1.07's Bollinger rule rejected none of the 37 entry candles, and the 3- / 4-candle engulfing added none. 1.09's pivot stop rejected none either: no entry came after its day had reached R3 / S3. Nor did 1.11's EMA filter: every entry candle closed on the trade side of the M30 EMA 200. So the misses are 1.06's. 1.18's colour rule added two more (below); 1.19 dropped the rule again.

The 10 trades 1.19 misses (12 with 1.18):
- **Stochastic short of 80 / 20 (6):** 77.9–79.8 for SELLs, 20.8 / 21.7 for BUYs, and one at 74.5. Kept out on purpose (strict stochastic).
- **Closed below the 78.6% level (2):** the EURUSD M15 and USDCAD M30 trades above. A 78 level drops them too.
- **No engulfing (2):** on the entry candle.
- **Engulfed a same-colour candle (2, 1.18 only):**
  - EURCAD M6 SELL, 23 Oct (+2.65 R in Ledger): the candle it engulfed was bearish. No other timeframe (M4–M30) gave a SELL in the hour before the entry, even without the rule, so 1.18 lost it outright.
  - EURNZD M3 SELL, 20 Oct (−1 R): M3 isn't scanned by default anyway.

Before 1.03, four more trades missed the SMA by 0.1–0.7 pips (0.02–0.13 ATR); the 0.15 ATR tolerance lets their touches count.

The tolerance was picked by looking at these same trades, so these numbers flatter it a little. The close rule is Galib's own rule, not tuned.

### With the CSM / FMM lists

`ses_lists.js` rebuilds both lists at the close of every 1.11 signal, as the live indicators would have shown them:
- **Bars:** closed H1 / H2 / H4 bars come from their caches; the forming bar is built from the M5 bars closed by then.
- **Lag:** on M6 / M12 closes the forming bar lags by at most 4 minutes. On the other timeframes it's exact.
- **FMM:** IndexMomentumCore's momentum, 65% H1 + 35% H2, with UPTRENDS / DOWNTRENDS at ±0.5.
- **CSM:** CurrencyStrengthCore's strengths (H1 + H4, z-scored, smoothed), with POTENTIAL TRADES at a gap of 1.0 or more.
- **Defaults:** both indicators' default inputs.

**Checked against the screenshots:**
- **CSM:** PairStrengthSpread's strengths at three moments on 16 October match to 0.01 (USD −0.97 / CHF +0.58, USD −0.94 / CHF +0.43, NZD +1.55 / USD −0.98).
- **FMM:** FxMomentumPanel's values at three of four moments on 23 October match to 0.01. The fourth, EURCAD at 11:33, is 0.09 off: that screenshot was taken during a sharp drop the latest M5 bar didn't include yet.

| Alert mode | Alerts per day | M5 | M6 | M10 | M12 | M15 | M20 | M30 | Per pair per day |
|---|---|---|---|---|---|---|---|---|---|
| All pairs (lists ignored) | 153 | 46 | 39 | 20 | 15 | 14 | 10 | 8 | 5.4 |
| CSM only | 63 | 19 | 16 | 9 | 6 | 6 | 4 | 3 | 2.2 |
| FMM only | 59 | 18 | 15 | 9 | 6 | 5 | 3 | 3 | 2.1 |
| Either list (default until 1.11) | 78 | 24 | 20 | 11 | 8 | 7 | 5 | 4 | 2.8 |
| **Both lists (default since 1.12)** | **44** | **14** | **11** | **6** | **5** | **4** | **2** | **2** | **1.6** |

These are 1.11's rules on 12–23 October (9.5 trading days).
- **1.17 / 1.19 vs 1.18, the colour rule on** (27 Oct run, 13–23 October, inside 1.17's alert hours, 04:00–18:00 UAE in UK summer time):
  - **"Both lists":** 18.7 alerts a day (M5 6.0, M6 4.8, M10 2.7, M12 1.8, M15 1.8, M20 0.9, M30 0.7), against 27.9 with 1.17's rules on the same run.
  - **Other modes:** CSM only 24, FMM only 26, Either 32; lists ignored 68.
  - **All hours:** 1.18 gives 104 signals a day with the lists ignored (1.17: 150) and 29 with "Both lists" (1.17: 43).
  - **The table above** is 1.11's.
- **1.10, before the EMA filter, same window:** 184 lists ignored, 64 CSM only, 60 FMM only, 80 Either, 44 Both. The filter cuts 17% of all signals but only 2% of "Either list" alerts, and almost none of "Both lists". A pair a list has in a direction is nearly always on that side of the M30 EMA 200 already.
- **1.08, before the pivot stop (13–23 October):** 224 lists ignored, 89 CSM only, 93 FMM only, 113 Either, 69 Both. The pivot stop takes out a bigger share of the listed alerts (Either −31%) than of all signals (−18%). Likely because a listed pair is moving strongly, and a strong day reaches R3 / S3 more often.
- **Per day (Either):** between 35 and 104 a day on full days (12–22 October); 44 on the half day of 23 October.
- **By hour:** spread over all 24 server hours, about 2–5 an hour, with no quiet session.
- **Galib's 37 trades:** CSM's list had the pair the trade's way for all 37, FMM's for 32. "Either list" and "CSM only" would have let all of them alert; "Both lists" would have blocked 5.
  - **Of the 27 the scanner catches,** "Both lists" keeps 23. The 4 it drops are GBPAUD M5 (22 Oct), AUDCHF M30 (21 Oct), EURNZD M12 (19 Oct) and NZDCAD M12 (19 Oct).
  - **Why they drop:** CSM agreed on all four, and FMM's value pointed the right way but was under its 0.5 gate (0.37–0.45).
  - **Ledger:** three of them lost (−1 R each) and one made +0.46 R.
- **With the 1.08 alert window** (Tokyo open to London close): 48 a day (its history is [above](#volatility-filter-and-quiet-hours-131), under "Before 1.31").
- **Not counted:**
  - Alerts are also capped at one per pair, timeframe and candle, and none at start-up; these hardly change the count.
  - Lists that aren't running pause alerts entirely.

### Direction rules on the alerts (1.26)

`ses_dir_rule.js` replays 15 September to 30 October, Tuesday to Friday (n=28 days), 28 pairs × M5–M30, with 1.25's other defaults. Bars older than a timeframe's own cache are built from the M1 cache; where both exist, 565,770 of 565,772 bars are identical.

| Per day | Daily bias (1.25) | **Both (1.26)** |
|---|---|---|
| **Alerts** (06:00–15:00 London, 1.23–1.26's hours, both lists) | 14.9 (95% range 11.8–18.1) | **12.0** (95% range 9.4–14.8) |
| Quietest to busiest day, alerts | 2 to 36 | 1 to 29 |
| Signals in the alert window, lists ignored | 56 | 41 |
| Signals all day, lists ignored | 144 | 102 |

- **By period (Both):** 9.5 a day in September, 13.4 in each half of October.
- **Checked against real alerts:** on the 4 days in the alert log (26, 28, 29 and 30 Oct), the Daily bias replay gave 49 alerts in the window against 52 real ones, 46 of them the same. On 27 Oct, whose alerts went to the older log, it found 27 of Ledger's 31 setups.
- **The real alerts themselves:** the SMA slope agreed on 69 of the 91 logged alerts (76%), so Both would have removed 22. Some of the 91 came from Monday and from earlier, wider alert hours.
- **SMA slope alone gives the same alerts as Both here:** when the slope went against the daily bias, the lists never agreed with it (0 of 228 signals in the window).
- **Limits:** 28 days is a short sample, so this is a rough size. The rule dropping alerts more than 15 seconds after the close isn't replayed. This counts alerts and says nothing about results.

## Known behaviour and pitfalls

- **Weekends:** nothing alerts; the last candles aren't fresh.
- **Non-standard timeframes:** M6, M10, M12 and M20 are built by the terminal from M1. The first load after a restart can take a few retries (the info line shows "loading").
- **Daily bias near the PP:** when price sits on today's PP, the direction can change from one candle to the next, and the `D` column with it. The signal uses its own candle's close.
- **New day:** at the server's midnight the PP, R3 and S3 change and the pivot stop clears. Signal candles from yesterday keep yesterday's PP and R3 / S3.
- **EMA filter on higher timeframes:** a signal is checked against the M30 EMA at its close, and only the last 512 M30 bars (about 10 days) are kept. With D1 or W1 turned on, signals older than that can't be checked and don't show.
- **EMA filter, the chart's white line:** on an M5 or M6 chart the templates' white Moving Average is that chart's own EMA 200, not the M30 one the scanner uses. Compare on an M30 chart, or with the D tooltip.
- **Pivot stop, Fibonacci only:** the scanner always uses DailyPivots' Fibonacci R3 / S3. With DailyPivots set to Standard pivots, the R3 / S3 lines on the chart are different levels.
- **Pivot stop after a signal:** a signal that closed before the day reached R3 / S3 stays in the grid and has alerted; only later triggers are stopped.
- **One CSM and one FMM per terminal:** a second instance writes the same global variables, and removing either deletes them until the other writes again (within 5 s). CSM in "Chart timeframe" mode publishes the list for its chart's timeframe.
- **Lists change during the day:** a pair can leave a list after its signal closed; it alerted if it was on the lists' first update after the close (1.14; before, the update before the close).
- **FMM's RANGE rows count** as listed: they're in UPTRENDS / DOWNTRENDS, only dimmed.
- **Touch on the forming candle:** `touch` can appear and disappear within a candle; signals use closed candles only.
- **Panel width:** with more than 7 timeframes on, rows pass 70 characters and may be cut off at 150% scaling.
- **Old CSM / FMM:** before CSM 2.92 / FMM 1.07 they published nothing, so the lists show `off`. Remove and re-add them, or restart the terminal, if a chart still runs the old build.
- **Saved inputs:** a chart keeps the inputs saved by an earlier version; only new inputs take their defaults. A chart that had 1.02 keeps outside bars **on**, and one that had 1.00–1.03 keeps push **off**. Remove and re-add the indicator (or reset the inputs) to get 1.04's defaults. 1.26 renamed the direction input (`InpDirRule` to `InpDirFrom`) so that charts pick up Both on reload; a chart set by hand to another rule goes to Both too. It worked: Galib's FTMO chart saved `InpDirFrom=2` after reloading. 1.27 renamed the alert start (`InpStartBefore` to `InpStartMinutes`) the same way, so a saved 120 or a hand-set value goes back to 60. 1.31 kept `InpVolAbove`'s name with a new meaning (each currency's figure instead of Today), so a saved 1.0 stays 1.0.
- **Pushes need the PC and the terminal running:** they come from the terminal, not from a server. With the scanner in two terminals, both push.
- **The quiet hours follow the broker's clock** (MT5 time, the candle's close; 1.31). A broker in another time zone moves them in real time; 1.08–1.30's window followed the PC's clock and London's instead.
- **FXVolIndex in the same terminal** (1.31): without it nothing alerts. In the first half hour after a weekend and while it loads it has no reading, so nothing alerts then either (the first half hour is in the quiet hours anyway).
- **1.0 is normal for that hour** (1.31): the filter compares each hour with the same hour on past days, so it lets through a busy Asian hour and stops a quiet London one. Galib's own entries from 16–29 October had both currencies above 1.0 on 24 of 78.
- **PC sleep:** while the PC sleeps nothing scans and nothing alerts; a signal that closed during the sleep is stale on waking and never alerts. On waking, the lists line shows `wait` for a few seconds. Windows put this PC to sleep after being idle at 23:50 UAE on Friday 23 October, with the market still open. For alerts during the week, set sleep to "Never" while plugged in.
- **Busy minutes:** at the turn of an hour many timeframes close together, so several signals can wait a few pushes. A push can arrive up to a minute after the popup.

## Design decisions

| Decision | Why |
|---|---|
| Volatility filter instead of alert hours (1.31, Galib's request) | Galib wants alerts when the pair's currencies are moving, not at set hours. Both currencies must be busy, so a pair moves because both sides do, not because one currency is in the news. The sample splits there, which he accepted. |
| Each currency's last hour, read from FXVolIndex (1.31, Galib's choice) | It is the figure FXVolIndex already shows per currency, so the panel and the scanner always agree, and it changes with the session as a time filter would. Read from the terminal, not recomputed: 28 pairs × 20 days of M5 bars stay in one indicator. FXVolIndex recalculates 1 s into each bar and the scanner waits for that bar, so a signal is judged on the bar it closed on. |
| No FXVolIndex, no alerts (1.31, Galib's choice) | An alert means "both currencies busy"; alerting on everything when that can't be known would break it, as with a missing list. The same minute of grace and pause notices as the lists. |
| Quiet hours 22:00–02:00 MT5 (1.31, Galib's rule) | The rollover and the hours around it: spreads widen and the market is thin. In MT5 time as Galib gave it, judged by the candle's close so the edges are exact. |
| Direction from both the daily bias and the SMA slope (1.26, Galib's choice) | Galib wants fewer alerts. It removes about 1 in 5 on the replay and none of the trades the lists let through. It splits the forward test, which Galib accepted. The input was renamed so charts that had saved Daily bias load it without a manual step. |
| Mondays off through the alert window, not in Ledger (1.25–1.30, Galib's request; gone in 1.31) | Ledger's setups come only from the alert log, so not writing the line keeps Monday out of Ledger with no change there. Using the window's rule means a Monday signal is also never sent late on Tuesday. |
| Trendline break inside the scanner, off as a filter by default (1.24, Galib's choice) | He wants it on the dashboard and in the notifications he already reads, not on a separate indicator. Off by default keeps the same signals alerting during the forward test. |
| Trendline rule read from his own charts (1.24) | The settings were chosen on hand lines read from his screenshots and checked once on later ones, never on trade outcomes, so strong / weak describes the break without claiming to predict the result. |
| New indicator, not a mode of TrendPatternScanner | Different symbols (a fixed 28-pair list, not Market Watch), a different trend (here the daily bias, not TSM), the SMA touch, and a grid instead of a hit list. Separate prefixes let both run together. |
| SMA computed from `CopyRates`, no `iMA` | 28 pairs × 7+ timeframes would be 196+ handles to wait on; 30 closes per cell is cheap and matches MT5's SMA exactly. |
| Direction from the daily bias (1.02–1.25, Galib's choice after the Ledger review) | All 37 trend continuation trades followed it; the SMA slope turned against one of them on a deep pullback. The slope stays as an option (1.00–1.01's rule, Galib's first choice). |
| Bias of each candle's own day, from its close | A signal is judged at its candle, as Galib would have seen DailyPivots' label then, not by today's price. |
| CandleSetups' engulfing rule (Galib's request) | So the scanner agrees with the arrows Galib knows. Ported, not `iCustom`: CandleSetups draws bitmaps and has no buffers to read, and 196 hidden copies would be heavy. |
| Outside bars as triggers: on in 1.02, off since 1.03 (Galib's choices) | Galib tags his triggers "engulfing / outside bar pattern", so 1.02 added CandleSetups' Original outside-bar rule. The replay showed they added no trade, so Galib turned them off. |
| A quiet hour ends the busy day (1.29–1.30, Galib's request) | Galib wants the evening's alerts only while the market stays busy. Today is a day-long average and hardly moves after 15:00, so it can't tell when the afternoon fades; the hourly strip can. Once off, it stays off for the day (his words: "turns off for the day"), so one quiet hour isn't followed by alerts in a brief burst after it. Hours are judged when they finish, the same bars he sees in FXVolIndex's strip. |
| Busy days carry on to 15:00 New York (1.28–1.30, Galib's request) | On a day FXVolIndex calls busier than normal, Galib wants the New York afternoon's signals too. The busy test is FXVolIndex's own Today reading, read from the terminal rather than recomputed, so the panel and the scanner always agree. Without it the window ends as before, so a missing FXVolIndex can't add alerts. The end follows New York's clock (2 hours before its 17:00 close), not London's. |
| Alerts end an hour before the London close (1.17–1.30, Galib's rule) | No new trades in the London session's last hour. Kept in London time with its daylight saving, as before, so it's 19:00 UAE in winter and 18:00 in summer, rather than a fixed UAE time. |
| Alerts start before the London open (1.22 an hour, 1.23–1.26 two hours, 1.27–1.30 an hour; Galib's requests) | Galib now starts looking for trades before London opens instead of at the Asian open. Kept in London time, like the end, so the window is 07:00–15:00 London all year (11:00–19:00 UAE in winter, 10:00–18:00 in summer). A start and a stop input mirror each other, so either hour can be moved without editing times. |
| Alert window from the Tokyo open to the London close (1.08–1.21, Galib's request) | Galib doesn't trade from the London close to the next Asian open. Session times in each city's own time follow the UK clock change by themselves; fixed UAE hours wouldn't. The broker's DST switch doesn't move it either. On the replay it kept 68 of 113 alerts a day and every one of his trades. |
| EMA filter on the M30 EMA 200, judged at the trigger's close (1.11, Galib's filter) | It is how Galib reads the bigger trend on his M30 chart. Taking the EMA the M30 chart shows at that moment (its forming bar's) means the scanner agrees with what he would have seen when the trigger closed. Computed from bars rather than 28 `iMA` handles, as the SMA is; the seed is gone after 1,000 bars. On the replay it rejected none of his 37 trades and cut 17% of signals, but only 2% of "Either list" alerts: the lists mostly hold back the same pairs already. |
| No signals once the day reached R3 / S3 (1.09, Galib's rule) | The day's move is spent by then. Either level stops both directions, as Galib put it. Judged at each trigger's close, so the grid doesn't rewrite signals that already alerted. On the replay it cut about 18% of signals and 31% of "Either list" alerts, and none of his trades. Fibonacci levels, as his template's DailyPivots and CSM's / FMM's PIVOT. |
| A minute before a list counts as off (1.10, after the false notices of 24 Oct) | Two indicators' timers can't be ordered, and after a sleep the scanner's often runs first. A minute covers the PC waking and CSM / FMM reloading (a few seconds each). A list that's really gone still pauses alerts, a minute later. While a list waits, its alerts wait rather than go out on its old values: after a sleep those can be hours old. |
| No alert window at the weekend (1.10–1.30, Galib's request; since 1.31 the pause notices are pushed Monday to Friday only) | The market is closed, so a notice then can only be about the PC or the terminal. Weekdays are taken from the date of each window (Tokyo in 1.10–1.21, London since 1.22), so Monday's window is the week's first and Friday's the last. |
| No alert more than 15 s after the close (1.15 at 60 s, 1.16 at 15 s; Galib's choice) | He enters at the next candle's open; an alert that comes minutes later, when a pair joins the lists, isn't his setup any more. The log keeps it (`late`), so the forward test can still look at them. |
| Scan and recalc together as candles close (1.14, Galib's request) | Galib wants the alert as soon as the candle closes, judged by the lists he sees then. Recalculating every second for the first few seconds of each minute costs CSM and FMM 5 extra recalcs a minute and the scanner 10 scans; the rest of the minute stays on the 5 s cycle. Waiting for the lists' first update after the close costs a second or two and stops on-the-hour alerts using the hour before's lists. |
| A heartbeat each way through files (1.21, Galib's request) | Galib wants the two to talk constantly and alerts in Ledger at once. An indicator can't open sockets, and files in Common\Files already reach Ledger; Ledger watching the folder makes it near instant. On 27 October neither side noticed that MT5 was still running a copy from before 1.20, so each side now shows the other's state and versions. |
| Alerts only in the CSV, with an ID and UTC times (1.20, Galib's request) | Ledger will record each alert as an accepted or a rejected trade, so the file holds exactly the alerts. The ID and UTC times let Ledger key and match them, across the broker's 1 November clock change. |
| A CSV of every new signal, alerted or not (1.13–1.19) | Galib tests forward only: backtests can't copy his discretion. Logging the signals the lists or the hours held back too lets him compare later. Examples: trades he took from an alert against those he found himself, or what "Either" would have added to "Both". One plain file in Common\Files can be opened in Excel and joined with Ledger. |
| Push on by default, queued (1.04, Galib's request) | Galib wants the alerts on his phone through the MT5 app. Queuing to MT5's 10-a-minute limit and packing lines into 255 characters means no signal is cut off. Before 1.04 a scan's signals went in one push, cut at 255 characters. |
| 3- / 4-candle engulfing with CandleSetups' pin bars / hanging men (1.07, Galib's definition) | Galib counts an engulfing that follows 1–2 indecision candles. CandleSetups' rules keep "indecision" the same as the arrows he knows. Pin bars need 0 pips clearance here: CandleSetups' 10 pips is about 2 ATR on M5. Either direction counts (Galib's choice). |
| Bollinger rule (1.07, Galib's rule) | A trigger that already spans from the middle band to an outer band has used up the move. On the replay it cut 12% of signals and none of Galib's trades. Middle plus either outer band (Galib's choice). |
| Close at or beyond the 78.6% fib of the trigger's range (1.06, Galib's rule) | Galib only takes triggers that close near their extreme. On the replay it dropped 2 of his 37 trades (closes at 72% and 77%) and about 22% of signals. An input, so 78 or another level can be used. |
| Touch tolerance 0.15 ATR, strict stochastic (1.03, Galib's choice) | Price often turned a fraction of a pip before the middle band; Galib reads that as a touch. He wants the stochastic to really reach 80 / 20. ATR scales the tolerance across pairs and timeframes. |
| `EB_PrevOppColor` off again (1.19, Galib's choice) | 1.18 turned it on (row below), but that dropped his EURCAD M6 winner of 23 Oct with nothing else alerting it. Off by default; on is one input away. |
| `EB_PrevOppColor` on (1.18 only, Galib's strict requirement then) | A bearish engulfing means a bearish candle engulfing a bullish one; CandleSetups' default also counted a big candle swallowing a smaller one of the same colour. On the replay it cut about a third of signals and alerts. It dropped two of his trades: EURCAD M6 on 23 Oct (+2.65 R), and EURNZD M3, which isn't scanned. |
| `EB_SkipIfOutside` off (Galib's choice) | An engulfing that also takes out the previous high and low is still a pullback entry; CandleSetups only hides it to avoid two arrows on one candle. |
| Lists via global variables written by CSM and FMM | Galib keeps both open. Recomputing their lists here would need their inputs copied and kept equal; reading their panels' text would break with any layout change. A heartbeat shows when one isn't running. |
| Both lists by default (1.12, Galib's choice; Either list 1.00–1.11) | Galib first chose Either for more alerts. In his trading hours the replay gave Either about 48 alerts a day and Both about 29, so he switched to Both. It still alerts on 23 of the 27 trades the scanner catches; the other 4 had FMM just under its gate. Either is one input away. |
| Alerts pause when no list is usable | In list mode an alert means "on the list"; alerting on everything because a list went missing would break that. The header and one popup say so. |
| Grid of every pair (Galib's choice) | Shows where pullbacks are building (`touch`) before a signal, not only finished signals. |
| Stochastic filter (1.01, Galib's request) | Only pullbacks that pushed StochDivergence's blue line to overbought (SELL) / oversold (BUY). Recomputed, not `iCustom`: 196 hidden StochDivergence copies would each draw lines and alert, and the formula needs only 7 bars. |
| Stochastic window = the touch window, 3 candles (Galib's choice) | Ties the stochastic extreme to the same pullback as the SMA touch. |
| Triggers failing the stochastic are hidden (Galib's choice) | The grid then shows only full setups. Grey stays for "on no list". |
| `touch` needs the direction and the stochastic too (1.01) | `touch` means "a trigger now would signal". Without them it would light up on pullbacks that can't signal. |

## Testing a change

There is no way to run MT5 from a script, so test on a chart after deploying.

1. `deploy.ps1` ends with `0 errors, 0 warnings` in every terminal.
2. With CurrencyStrengthMatrix and FxMomentumMatrix_H1 open, add the scanner to any chart. Within seconds the grid shows 28 pairs × 7 timeframes, `··` clears, and the lists line shows `CSM live | FMM live`.
3. The `C` column matches CSM's POTENTIAL TRADES (▲ for BUY rows, ▼ for SELL rows); the `F` column matches FMM's UPTRENDS / DOWNTRENDS. F3 (Global Variables) shows `CSM_L_*` and `FMMH1_L_*`, with `_TIME` updating.
4. Hover a cell: the tooltip names the template. Click a cell whose `C` mark agrees with its direction: the chart opens with CSM's template (PairStrengthSpread top-right). Click one where only `F` agrees: FMM's template (FxMomentumPanel). Either way it opens on that timeframe with Bollinger Bands (20) and DailyPivots. The `D` column matches DailyPivots' "Daily bias" label, and its tooltip's PP matches the PP line. Candles marked `touch` / `BUY n` reached the middle line as described, on the BUY side of the PP (SELL: below). Add CandleSetups (default inputs): each BUY / SELL candle carries its yellow EB or white OB arrow.
5. On the same chart, with StochDivergence (5,3,3) on it: for each BUY, the blue line was below 20 on the trigger candle or one of the 2 before it; for each SELL, above 80. The cell tooltip's `stoch` value is the Data Window's Sto Main on one of those 3 candles (the lowest for a BUY, the highest for a SELL), rounded. Turn the stochastic filter off: more BUY / SELL appear, and the header loses `+ STO 20/80`.
   - **Close rule:** draw a Fibonacci on a BUY candle from its low to its high (SELL: high to low). The close is at or beyond the 78.6% line, and the tooltip's "closed at n% of its range" matches. Set the close level to 0: more BUY / SELL appear.
   - **Bollinger rule:** no BUY / SELL candle touches both the middle band and an outer band. Turn the rule off: a few more appear, and those do.
   - **3- / 4-candle engulfing:** a tooltip that says "engulfing after 1 / 2 indecision candles" has CandleSetups pin bars / hanging men (with CandleSetups set to `PB_ClearPips` 0) between an opposite-colour candle and the engulfing, which engulfs that first candle.
   - **EMA filter:** open an M30 chart of a BUY / SELL pair. Its white Moving Average is the M30 EMA 200, and the signal candle's close (on its own timeframe) was above it for a BUY, below for a SELL. The cell tooltip's EMA value matches the Data Window's Moving Average on the M30 bar that was forming then, to within a few points. Hover `D`: it gives the EMA now; where it says "no BUYs now" / "no SELLs now", the D mark is grey and no `touch` shows. Turn "BUY only if the trigger closes above the EMA..." off: signals on the wrong side appear.
   - **Pivot stop:** on a pair whose day has reached DailyPivots' R3 or S3 line (Fibonacci), the `D` mark is grey and its tooltip says "hit today" with the same R3 / S3 as the chart's labels. No `touch` and no BUY / SELL after the candle that reached the line; a BUY / SELL from before it stays. Turn "No signals once the day's high reached R3..." off: the later ones appear.
6. With the default Both, cells with no setup show ▲ / ▼ / ─, and a signal's tooltip reads `below PP 1.16600, SMA falling`. Set "BUY / SELL direction from" to Daily bias: those cells show `·` (1.02–1.25's behaviour). Turn "Outside bars count as triggers" on: outside bars signal too, named in the tooltip and alert. Set the touch tolerance to 0: only candles that reach the middle line count.
7. Remove FMM: the lists line shows `FMM wait` and a grey `?` in the `F` column, then after a minute `FMM off` (amber). With Both (the default), that is also `PAUSED`, everything grey, and one popup; add FMM back: one "resumed" popup. With Either, CSM-listed pairs still alert, and only removing CSM too pauses. Change CSM's chart timeframe: `CSM wait` for a few seconds and no popup.
   - **Sleep:** put the PC to sleep for a few minutes and wake it: the lists line may show `wait` for a few seconds, and no "paused / resumed" popup or push comes.
8. When an allowed BUY / SELL candle closes, one popup appears within the rescan interval, and a push reaches the phone's MT5 app (Messages) within about a minute. Reloading the indicator doesn't repeat either. At the weekend nothing alerts.
   - **Quiet hours (1.31):** from 22:00 MT5 time the info line shows `quiet till 02:00 MT5 · 04:00 PC` (03:00 PC while the broker is on GMT+3); a BUY / SELL closing then shows on the grid but gives no popup or push, and nothing fires at 02:00. A candle closing at 02:00 alerts. Turn "No alerts in the quiet hours" off: alerts at any hour.
   - **Volatility filter (1.31):** with FXVolIndex 1.04 on a chart in the same terminal, F3 shows `FXV_C_USD` … `FXV_C_CHF`, each equal to that currency's figure in FXVolIndex's WHO'S MOVING box, and `FXV_TIME` updating every second. The info line lists the currencies above 1.00 (`busy: ...`); each row's V mark is `●` only when both its currencies are among them, and its tooltip gives both figures. A BUY / SELL on a `·` pair is grey and gives no popup or push; the Experts log says `(no alert: USD not busy)`. An alert's popup names both figures. Remove FXVolIndex: `FXV wait` within 30 s, then after a minute `NO FXVOLINDEX` (amber), `PAUSED` and one popup; add it back: one "resumed" popup.
   - **Timing (1.14–1.16; 1.31):** alerts come 2–3 s after the candle close (compare the CSV's `logged_pc` with the candle's close). A pair that joins the lists more than 15 s after its close gives no popup or push, and its CSV line says `late`.
   - **Weekend and Monday (1.31):** nothing alerts at the weekend (no fresh candles) and no pause notice is pushed. On Monday from 02:00 MT5 alerts go out as on any day, and reach the alert log and Ledger.
   - In a terminal without notifications set up: one popup explains the fix, and the info line shows `PUSH NOT SET UP`. After setting it up (Tools > Options > Notifications, Test), the info line shows `push on` within a scan.
9. Set "Alert only for pairs listed by" to All pairs: nothing is grey for list reasons, and the lists line says the lists are ignored.
10. Make the chart short: a scrollbar appears; the wheel, the arrows and the track scroll; the chart doesn't scroll while the mouse is over the panel; a click still opens the pair shown.
11. The Experts log prints the BUY / SELL list when it changes, with `(not on the lists)` where the mode wouldn't alert.
   - **Alert log:** after the next alert, `Common\Files\SmaEngulfScanner\FusionMarkets-Demo_alerts.csv` has a line for it with the same pair, timeframe and side; its `alert_utc` is the popup's time minus 4 hours. A grey (not on the lists) signal or one in the quiet hours adds no line. Reloading the scanner doesn't add a second line.
   - **Ledger link (1.21):** with Ledger 1.10+ running, the info line ends with `Ledger OK` within 10 s, and Ledger's sidebar shows `Scanner 1.21 · live`. An alert appears on Ledger's Rejected trades within a second or two. Quit Ledger: `LEDGER OFF` (orange) within about a minute. `FusionMarkets-Demo_scanner.json`, beside the alert log, is rewritten every 10 s.
12. After a rule change, update and rerun `research/ses_test/ses_replay.js`, `ses_variants.js` and `ses_lists.js` and compare with the tables above.
