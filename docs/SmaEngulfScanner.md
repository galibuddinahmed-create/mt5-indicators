# SmaEngulfScanner: design and maintenance notes

Everything needed to change this indicator safely: what it does, how each part works, why it works that way, and what to test. User-facing basics are in the [README](../README.md#smaengulfscanner). Version history is in [CHANGELOG.md](../CHANGELOG.md).

Current version: **1.66** (`#property version` in `SmaEngulfScanner.mq5`). Object prefix `SES_`.
## Purpose

Galib trades pullbacks in the direction of the bigger picture. On the BUY side (price above today's pivot point and the 20 SMA higher than 5 candles ago, since 1.26), price pulls back to the 20 SMA (or within a hair of it) and StochDivergence's blue line reaches 20 or below. Then a bullish engulfing closes at or beyond the 78.6% fib level of its own range, with the blue line still below 50 on that candle (1.33). The SELL side is the mirror case, with the blue line at 80 or above, and above 50 on the engulfing candle. The trigger also closes on the trade side of the M30 EMA 200: above it for a BUY, below for a SELL. Once the day has reached DailyPivots' R3 or S3, nothing more on that pair until the next day. The scanner watches for that on the 28 FX pairs, and since 1.40 the SGD pairs and gold:

- **Panel:** a grid of every pair × every timeframe turned on. Each cell shows a pullback that's ready (`touch`) or a BUY / SELL. Each row also shows the daily bias and the CSM / FMM lists.
- **Alert:** an MT5 popup when a BUY / SELL candle closes, and (since 1.04, on by default) a push to the MT5 app on Galib's phone.
- **List mode:** alerts only for pairs that CurrencyStrengthMatrix (CSM) and FxMomentumMatrix_H1 (FMM) both list in the alert's direction (since 1.12; before, either one). Galib keeps both open next to the scanner.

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
| Alert window (1.08) | popups and pushes only from an hour before the London open (07:00 London in 1.22 and since 1.27; 06:00 in 1.23–1.26; the Asian (Tokyo) open, 09:00 Tokyo, before) to an hour before the London close (15:00 London since 1.17; the close itself, 16:00 London, before), following the clock changes. Monday to Friday only since 1.10. In 1.28–1.34, on a busy day (FXVolIndex's Today above 1.0) they carried on to 2 hours before the New York close (15:00 New York), and from 1.29 stopped for the day after the first full hour from 15:00 London that read 1.0 or below. Off by default since 1.35 (Galib's choice), so alerts stop at 15:00 London. |
| Mondays (1.25, 1.34) | off by default in 1.25–1.33: on Mondays nothing alerted and nothing went to the alert log, so Ledger didn't record that day's setups (Galib's request). On by default again since 1.34 (Galib's request, `InpMondays`). The grid shows them either way. |
| Volatility filter tried and undone (1.31, 1.32) | 1.31 replaced the alert window with a per-currency FXVolIndex filter (both currencies above 1.0) and quiet hours 22:00–02:00 MT5. On Galib's 78 M5–M30 trend continuation trades it kept the weaker ones (−0.38R against +0.36R for this window), so 1.32 went back to 1.30's rules ([below](#tried-and-undone-the-volatility-filter-131)). |
| Forward test, not backtest (1.13) | the system is discretionary, so Galib judges it on live trading only. The scanner logs every alert (1.20; every signal in 1.13–1.19), and Ledger records each as an accepted or a rejected trade. |
| Lists going missing (1.10) | a list counts as off only after a minute without updates, so the PC waking up or CSM / FMM reloading gives no "paused / resumed" notice |
| Pivot stop (1.09) | no signal on a pair once its day's high has reached DailyPivots' Fibonacci R3 or its low S3, in either direction, until the next day (Galib's rule) |
| EMA filter (1.11) | a BUY only if the trigger closes above the 200 EMA of the M30 chart, a SELL only below it (Galib's filter). The templates' white Moving Average is that line: 200, Exponential, Close. |
| Trend straightness filter (1.58) | linear regression `R²` of the last 30 candle closes (`InpTrendR2Bars`) must slope in the trade direction with `R² >= 0.30` (`InpTrendR2Min`) to filter choppy/sideways price action (`InpTrendR2Filter`, on). |
| Pullback & trend quality filters (1.59) | four toggleable filters (only B on by default since 1.71; A, C, D off by default, Galib's request): A) room to prior 20-bar swing ≥ `0.80R` (`InpFilterSwingRoom`, off), B) trigger candle range ≤ `1.50 × ATR(14)` (`InpMaxTriggerFilter`, on), C) prior 15 bars reached ≥ `2.0 SD` trend-side Bollinger Band (`InpFilterOuterBand`, off), D) close ≥ `3.0` entry ATRs past M30 EMA 200 (`InpFilterEmaClear`, off). |
| Built-in CSM & FMM synced (1.60) | synced `SesCsm` (`InpMinRawSd = 0.50`, dampening quiet days) to CSM 3.40 and `SesFmm` (`M15 + H1`, reducing CSM overlap) to FxMomentumMatrix_H1 1.17. |
| Dashboard redesign (1.62) | smart active-first row sorting (`InpSmartSort`), clickable `[Eligible]` / `[All]` header toggle (`InpEligibleOnly`), Recent Alerts strip (last 3 session alerts, click-to-open), `GAP` column (CSM spread / IMM VALUE), shaded header + accent bar, zebra rows, status pills, and tinted `BUY`/`SELL`/`touch` cell pills. |
| Stricter Eligible list (1.63) | `EligibleDir` excludes symbols that already hit R3/S3 today (`InpPivotStop`) or whose live price is on the wrong side of M30 EMA 200 (`InpEmaFilter`) from the Eligible count, tooltip, and Eligible-only view (Galib's request). |
| Trendline break (1.24) | the panel and every alert say whether the pattern closed through a trendline, weak or strong. "Alert only when the pattern broke a trendline" is off by default, so the same signals alert as before and the forward test stays comparable. |
| Panel | grid of all 28 pairs × the timeframes turned on |
| Default timeframes | `M5, M6, M10, M12, M20` (`M30` off since 1.64 via `InpScanM30`; `M15` off since 1.65 via `InpScanM15`; `M20` restored in 1.66, Galib's request; 1.44–1.48 also `M3` on indices only) |
| Trigger | CandleSetups' engulfing rule (GitHub `galibuddinahmed-create/CandleSetups`, 3.10) with its defaults. Its outside-bar rule is an option (1.02), off by default since 1.03. |
| Engulfing that is also an outside bar | alerts too: `EB_SkipIfOutside` is off (CandleSetups' default is on) |
| Engulfed candle the opposite colour (1.18, undone in 1.19) | 1.18 required it (`EB_PrevOppColor` on). It dropped his EURCAD M6 winner of 23 Oct, which no other timeframe would have alerted. So 1.19 turned it off again by default (CandleSetups' default). It stays an input. |
| List mode default (1.61) | `CSM only` (`SRC_CSM` via `InpListSource`, renamed from `InpPairSource` so existing charts switch from `Both`). Either list 1.00–1.11; Both 1.12–1.60 (remains an option). |
| Stochastic filter (1.01, 1.33) | StochDivergence's blue line (Sto Main, 5,3,3) at or below 20 for a BUY, at or above 80 for a SELL (strictly beyond until 1.32), on the trigger candle or one of the 2 before it. Since 1.33 (Galib's choice) the trigger candle's own line must also be below 50 for a BUY, above 50 for a SELL ([below](#at-or-beyond-and-the-signal-candle-past-50-133)). |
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
             ├─ UpdateLists()                          CSM's and FMM's lists, built here (1.36)
             ├─ for each pair found
             │    ├─ CopyRates(D1, 10 bars)            today's PP, bias, R3 / S3 (D column)
             │    ├─ UpdateEma()                       M30 EMA200, recomputed when an M30 bar closes
             │    └─ for each timeframe turned on
             │         ├─ CopyRates(shift 0 .. BarsNeeded-1)
             │         ├─ EvalCell()                   PP, SMA, stochastic, direction, R3 / S3 hit, newest signal, its trendline break, touch
             │         ├─ CheckNew()                   signal on the last closed candle, allowed by the lists (and the trendline setting)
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
- **SGD pairs and gold (1.40, `InpExtraPairs`, on; Galib's request):** after `InpSymbols` come AUDSGD, CHFSGD, EURSGD, GBPSGD, NZDSGD, SGDJPY, USDSGD, XAUUSD, XAUEUR and XAUAUD (`SES_EXTRA`, a copy of FxMomentumMatrix 1.12's `FMM_EXTRA`), the ones the broker has. Any it lacks are left out with one Experts-log line, not shown as `n/a`, as in FMM. Fusion has all 10 (38 rows); FTMO has USDSGD and the 3 gold pairs (32).
- **XAGUSD (1.47, the same input; Galib's request):** silver follows them in `SES_EXTRA` (= FxMomentumMatrix 1.15's `FMM_EXTRA`), with its lists from CSM 3.20 (XAG in `CurrencyStrengthExtra.mqh`, its other 7 comparisons filled through USD) and FMM's momentum. Fusion and FTMO have it: 39 pair rows on Fusion, 33 on FTMO. Fusion also has XAGEUR and FTMO XAGEUR and XAGAUD; they weren't asked for. Nothing is tuned for it, and it isn't in the replay counts below.
- **ZAR and MXN pairs (1.41–1.45; removed in 1.46, Galib's request):** USDZAR, EURZAR, USDMXN and EURMXN followed them in `SES_EXTRA` (FxMomentumMatrix 1.13's `FMM_EXTRA`), with lists from CSM 3.10. 1.46 took them out with CSM 3.11 and FMM 1.14: back to 38 pair rows on Fusion and 32 on FTMO, as in 1.40.
- **USDMXN and EURMXN again (1.53, the same input; Galib's request):** they follow XAGUSD in `SES_EXTRA` (= FxMomentumMatrix 1.16's `FMM_EXTRA`), with lists from CSM 3.30 (MXN back in `CurrencyStrengthExtra.mqh`, from USDMXN and EURMXN, its other 6 comparisons filled through USD) and FMM's momentum, and the pairs' alert window, since 1.54 from the London open (below). The ZAR pairs stay out. 41 pair rows on Fusion, 34 on FTMO (it has no EURMXN). On the replays they add about 0.3 alerts a day in the pairs' window: USDMXN 6 and EURMXN 3 in the 1.41 replay's 30 days (14 September – 23 October), and 0.24 and 0.03 a day on Fusion's caches from 21 September to 13 November (`research/ses_test/ses_zm_hours.js`; few days on the short timeframes).
- **Alerts a day with the extra pairs** (replay, 1.33 rules, both lists, 07:00–15:00 London, Monday to Friday, 14 September – 23 October, n=30 days; `research/ses_test/ses_extra_daily.js` and `ses_extra_daily_zm.js`, not in git):

  | Pairs | Mean | Median | Middle half | Lowest–highest |
  |---|---|---|---|---|
  | the 28 | 10.6 | 10 | 5–15 | 1–29 |
  | + SGD pairs (7) | 2.2 | 2 | 0–3 | 0–9 |
  | + gold (3) | 0.3 | 0 | 0 | 0–2 |
  | + ZAR / MXN pairs (4) | 0.7 | 0 | 0–1 | 0–5 |
  | all 42 (Fusion) | 13.8 | 12 | 8–18 | 2–38 |

  - **By pair** over the 30 days: NZDSGD 18, CHFSGD 14, GBPSGD 14, USDZAR 12, AUDSGD 8, SGDJPY 8, USDMXN 6, XAUUSD 6, EURMXN 3, the rest 1–2 each.
  - **On FTMO** (USDSGD, the gold pairs, USDZAR and USDMXN) the extras add about 1 a day.
  - **Since 1.46** the ZAR / MXN row is gone: about 13.1 a day in all on this replay (Fusion, without the indices). Since 1.53 USDMXN and EURMXN are back: 9 of that row's 22 alerts.
  - **Data:** the SGD / gold counts come from the 1.40 run. MT5 has since rewritten those pairs' minute caches, so the 28 were replayed again; they matched on all 30 days (317 alerts).
  - **Same rules:** pattern, direction, stochastic, EMA, R3 / S3 and lists work as on the 28; nothing was tuned for them.
  - **Pip-based tolerances** (`EB_TolerancePips`, `HM_TolerancePips`) use CandleSetups' pip: 10 points on a 3- or 5-digit quote, else 1 point, as CandleSetups does on those charts.
- **IndexMomentumMatrix's indices (1.42, `InpIndices`, on; Galib's request):** after the pairs come US500, NAS100, US30, US2000, GER40 and UK100 (`SES_INDICES`, IMM 2.12's `InpIndexList` default; 1.42–1.44 also had EU50, FRA40, E35 and HK50, dropped in 1.45, and 1.45–1.55 JP225 and AUS200, dropped in 1.56, both at Galib's request), the ones the broker has, in that order and not sorted in among the pairs. Any it lacks are left out with one Experts-log line. Fusion has all 6. The row limit is 60 (`MAX_PAIRS`).
  - **Lookup** (`ResolveIndexRow`, a copy of IMM's `ResolveRow`): the name, then `Include/IndexSessions.mqh`'s canonical name and aliases (`KnownIndex`, `g_kName`, `g_kAlias`), each with `InpSymbolSuffix` and bare, then with any suffix the broker uses (`ScanSymbol`). `UseSymbol` (shared with `ResolveRow`) selects it and sets digits and pip.
  - **Pip (1.48, `InpIndexPipPct` 0.01):** the candle rules' tolerances (`EB_TolerancePips`, `HM_TolerancePips`, `PB_ClearPips`) count in a pip of 0.01% of the signal candle's close (`PatternPip`), about what a pip is on the pairs (EURUSD 0.009%, USDJPY 0.006%). Index quotes have 1 or 2 digits, so CandleSetups' pip was one quote point, and the 2-pip engulfing tolerance was 0.02 points on JPN225 at 60,000; now it is 12 points (at mid-November prices US500 1.5, NAS100 5.6, US30 10.5, GER40 5.4, UK100 2.2, AUS200 1.8). 0 = CandleSetups' pip.
  - **List:** IMM's momentum and, since 1.43, its TODAY reading, not CSM / FMM (List mode, below). **Hours:** the index's own cash session (Alert window, below).
  - **Same setup rules** as the pairs (pattern, direction, stochastic, M30 EMA 200, R3 / S3, Bollinger rule, trendline); nothing was tuned for indices. The pip-based tolerances are 1 point on their 1- or 2-digit quotes.
- **Oil (1.50, `InpOil`, on; Galib's request):** after the indices come XTIUSD (WTI) and XBRUSD (Brent), the ones the broker has (`SES_OIL`), as index rows. Everything above applies (lookup, pip, list, TODAY, their own session); no rule or setting is new.
  - **Lookup:** `Include/IndexSessions.mqh` 1.10 knows them, with other brokers' names (USOIL, WTI, XTI, USOUSD, WTIUSD / UKOIL, BRENT, XBR, UKOUSD, BRENTUSD), so FTMO's USOIL.cash / UKOIL.cash are found.
  - **Session:** `NY 03:00-14:30`, 08:00 London to the NYMEX settlement (14:30 New York), New York weekdays. TODAY's opening range is 03:00–03:30 New York (08:00–08:30 London) and its VWAP runs from 03:00. The tooltips say "session", not "cash session" (`IsOilRow`).
  - **Pip:** `PatternPip` gives $0.01 at oil's prices, the same as CandleSetups' pip on a 3-digit quote.
  - **Why this session:** oil moves from the London open to the settlement. On Fusion's hourly bars (November 2025 – October 2026) every London hour from 08:00 to 19:59 averaged above oil's average hour, with the peak at 14:00–16:00 London; before and after it was 0.5–0.9 of an average hour, and the 22:00 London bar holds the daily reopen gap. The minimum spread ($0.02) is 7–11% of an M5 bar's range in those hours and 13–29% outside (`research/ses_test/oil_hours.js`, `oil_spreads.js`). NYMEX's day session alone (09:00–14:30 New York) gave 4 alerts in 71 weekdays.
  - **Why IMM and TODAY:** Run through the test that picked TODAY for the indices (`research/imm_test/oil_twostep.js`, `imm_twostep.js` on oil's M15 export, 2022–2026): in this session TODAY was on 69% of the time and right 67% of it, and caught 75% of oil's trend legs in the same session, 1.75 hours after they began, with 58% of the move still ahead; IMM's arrow was right 75% of the time it showed. On the indices (IMM 2.09's test): 73% right, 57% caught, 1.5 hours, 55% ahead. As on the indices, neither predicted the next hour (49–51% the right way).
  - **How many:** On FxHistoryExport 1.40's Fusion export (`research/ses_test/ses_oil_daily.js`, the JavaScript copy): 10 August – 16 November 2026 (71 weekdays, M1 bars for TODAY) gave 28 alerts, 0.39 a day (XTIUSD 0.23, XBRUSD 0.17), on 16 of the 71 days, most of them 04:00–08:00 New York (09:00–13:00 London); TODAY kept 28 of the 34 that IMM's momentum allowed. July 2025 – November 2026 (no M1 for TODAY, and no M6 / M12): 0.38 a day in the session with IMM agreeing, 0.09–0.86 by month. The two oils alerted the same way within 30 minutes 5 times out of 16.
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
| Stochastic (1.01, 1.33) | with `InpStochFilter` (on): the blue line at or below `InpStochLow` (20) for a BUY / at or above `InpStochHigh` (80) for a SELL on candle `i` or one of the `InpStochBars − 1` (2) before it, and (`InpStochSigSide`, on, 1.33) below / above `InpStochMid` (50) on candle `i` itself (`StochReached`, below) |
| Bollinger rule (1.07) | with `InpBandRule` (on): invalid if the trigger candle touches the middle band (`low ≤ SMA ≤ high`) and the upper or lower band (`high ≥ SMA + 2σ` or `low ≤ SMA − 2σ`). σ = standard deviation of the last `InpMAPeriod` closes, as MT5's Bollinger Bands; 2 = `InpBandDev` (`BandInvalid`). |
| Pivot stop (1.09) | with `InpPivotStop` (on): no signal if candle `i`'s day had reached its R3 (high) or S3 (low) by the close of candle `i`, either direction ([below](#pivot-stop-pivotextremehit-dayr3s3-109)) |
| EMA filter (1.11) | with `InpEmaFilter` (on): a BUY's trigger closes above the M30 EMA 200, a SELL's below it; exactly on it fails ([below](#ema-filter-updateema-emaat-emasideok-111)) |
| Signal | BUY = BUY side + bullish trigger + close side + close in its range + Bollinger rule + stochastic + touch + the day hasn't reached R3 / S3 + above the M30 EMA 200; SELL = the mirror. With a 3- / 4-candle trigger, the stochastic and touch windows stretch to cover the whole pattern. |

What each cell shows (`EvalCell`), the first match wins:

| State | Text | When |
|---|---|---|
| `CELL_SIGNAL` | `BUY` / `SELL`, with `+` for a strong trendline break or `~` for a weak one (1.24), and `n` from the second candle on (`BUY+ 3`) | the newest signal among the last `InpShowBars` (5) closed candles; `n` = candles closed since. A trigger that fails any rule, the stochastic included, isn't a signal and isn't shown. |
| `CELL_TOUCH` | `▲ touch` / `▼ touch` | everything but the trigger is in place. The direction is on (last closed candle). Price is at the SMA on the forming candle or within the last `InpTouchBars − 1` closed candles. The stochastic reached its level on the forming candle or within the last `InpStochBars − 1` closed ones, and the forming candle's line is below 50 for a BUY / above 50 for a SELL (1.33). A trigger closing now would count. Today hasn't reached R3 / S3 (1.09). The forming candle is on the trade side of the M30 EMA 200 (1.11). The forming candle is used only for this display, never for a signal. |
| `CELL_TREND` | `▲` / `▼` / `─` with both (the default since 1.26) or the SMA slope; `·` with the daily bias alone | no setup. With both, `─` means no direction on that timeframe: the two disagree, so no signal can come. With the daily bias alone the direction is the same on every timeframe, so it's in the `D` column instead. Once today reached R3 / S3, the tooltip says so (1.09). |
| `CELL_LOADING` | `··` | no history yet |
| `CELL_NA` | `n/a` | pair not at this broker |
| `CELL_OFF` (1.44) | empty | a pair's M3 cell while M3 is on for the indices only: never scanned, dim; a click opens the next timeframe |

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

**`InpTlOnly` (off by default):** a signal with no break gets no popup, push or log line, the same as a pair not on the lists (`Notifies`). Its cell turns grey, its tooltip says why, the header's count leaves it out, and the lists line reads `Eligible: 6/28 pairs, on both lists + TL`. Weak and strong both count.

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

- **`StochReached(sto, i, dir)`:** for a BUY, the lowest value on candle `i` and the `InpStochBars − 1` before it must be at or below `InpStochLow`. For a SELL, the highest must be at or above `InpStochHigh`. Until 1.32 it had to be strictly below / above, so exactly 20 or 80 didn't count.
- **The signal candle (1.33, `InpStochSigSide` / `InpStochMid`):** candle `i`'s own value must also be below `InpStochMid` (50) for a BUY, above it for a SELL. Exactly 50 doesn't count. The `touch` display applies it to the forming candle.
- **Off:** with `InpStochFilter` off, it always passes and the alert leaves out the stochastic.
- **Shown:** the alert and the log give the qualifying low / high (`stoch 86`). The cell tooltip gives it with the level, plus the line's value on the last closed candle. Since 1.33 the tooltip also gives the signal candle's own value (`and 62 on the signal candle (above 50)`). The alert, push and alert log still give the extreme alone, so the alert CSV's columns don't change.
- **Matching the chart:** use StochDivergence with the same %K and slowing. If the chart's StochDivergence uses other settings, set `InpStochK` / `InpStochSlowing` to them.

#### At or beyond, and the signal candle past 50 (1.33)

**What changed (Galib's choice, 7 November):**
- **At or beyond:** the window's extreme now counts at exactly 80 / 20 too. Until 1.32 it had to be strictly beyond.
- **The signal candle:** the trigger candle's own line must be above 50 for a SELL, below 50 for a BUY (`InpStochSigSide`, on; `InpStochMid`, 50). Exactly 50 doesn't count. The window still has to reach 80 / 20, on the trigger candle or the 2 before it.

**On the replay** (`research/ses_test/ses_dir_rule.js`, direction Both, both lists, 07:00–15:00 London, Tuesday to Friday, 15 September – 30 October, n=28 days; `SES_RULES=1.32` gives the old rule on the same run):

| Rule | Alerts a day | 95% range | Grid, lists ignored |
|---|---|---|---|
| 1.26–1.32 (strictly beyond 80 / 20) | 11.2 | 8.6–13.9 | 102 |
| 1.33 | 9.6 | 7.5–12.0 | 91 |

- **The two parts:** at or beyond alone adds about 1 signal a day on the grid (`ses_variants.js`, 1–23 October: 104 against 103). The 50 rule removes about 11% (93).
- **Busy days** (after 15:00 London) aren't in these figures. The rule applies to them too (not measured).

**On the logged alerts** (`ses_sto_taken.js`, 26 October – 5 November). The replay reproduces every logged stochastic extreme to within 0.15.
- **Alerts:** 152 of the 169 with bars in the caches would still alert (90%): SELL 88 of 97, BUY 64 of 72.
- **Galib's taken setups:** all 36 would still alert. At least one alert of each passes.
- **Ledger's 100 listed setups:** 8 would drop. Ledger's what-if R is −0.02R for those (not enough data) against −0.07R for the 92 kept. That is Ledger's fixed rule (inference).

**On his 37 trend continuation trades** (`ses_replay.js`, `ses_variants.js`): no change. The same 23 signal on the entry candle and 26 within 2 candles (36 of the 37 still have bars in the caches).

**The forward test splits at 1.33.** The 50 rule only removes signals. At or beyond adds only those whose extreme sat exactly on 80 / 20. So an alert before 1.33 compares with later ones only if its signal candle's line was on the right side of 50; `ses_sto_taken.js` lists each one's value.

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

### List mode (`UpdateLists`, `Allowed`, `ListState`, `ListsPaused`, `CheckPause`)

**Built in since 1.36 (Galib's request):** the scanner builds CurrencyStrengthMatrix's POTENTIAL TRADES and FxMomentumMatrix_H1's UPTRENDS / DOWNTRENDS itself, so neither indicator has to run. Until 1.35 it read the global variables they publish (below).
- **The same code:** it includes `Include/CurrencyStrengthCore.mqh` (and since 1.40 `Include/CurrencyStrengthExtra.mqh`, CSM 3.00's SGD and XAU) and `Include/IndexMomentumCore.mqh` unchanged, each inside its own namespace (`SesCsm`, `SesFmm`). The two files use the same global names (`g_tfPrim`, `g_useMTF` …), so one program can't include both any other way. A change to either file changes the scanner's lists as it changes the indicators'.
- **The settings:** the inputs those files read are constants in the namespaces, equal to CSM 3.01's and FMM_H1 1.12's defaults (the same values as CSM 2.93's and FMM 1.11's, with SGD / XAU and the extra pairs on):
  - a 14-bar log return over ATR(14), EMA(3) across bars, 65% H1;
  - CSM blends H4, z-scores the 8 currencies (cap 10) and lists a gap of at least 1.0; since 1.40 SGD and XAU are scored as a 9th member against the 8 (real pairs, or filled from two legs through a hub), without changing the 8's values;
  - FMM blends H2 and lists a VALUE of at least 0.5 either way.

  They are also the settings on Galib's FTMO charts (chart01 CSM, chart02 FMM, checked 10 November 2026). If he changes them on a chart, the scanner doesn't follow: change the constant.
- **The list rules on top, copied:**
  - CSM's `ComputeScanner` as `SesCsm::BuildList`: every strong (> 0) vs weak (< 0) currency of the 10 (1.40; the 8 until 1.39) with a gap of at least 1.0, as the real pair `CSX_FindPair` finds (`FindTradablePair` until 1.39), so an SGD / gold pair only if the broker has it. For the 28 the list is the same as 1.39's. `InpScanCount` is 0, so there's no cap.
  - FMM's `SectionOf` as `SesFmm::ListOf`: +1 at VALUE ≥ +0.5, −1 at ≤ −0.5.
- **Loading, as the indicators:**
  - CSM's list is built only once `CalculateStrength` has stopped loading: every pair on H1 and H4, or 60 s. SGD and XAU get a value once each of their comparisons has data, or 60 s (`CSX_Calculate`, 1.40); until then their pairs aren't listed, as in CSM.
  - FMM's once every pair found (since 1.40 the SGD / gold rows too, as in FMM 1.12) has momentum on H1 and H2, or 60 s (`FMM_LOAD_TIMEOUT`, FxMomentumMatrix.mqh's `LOAD_TIMEOUT`).
  - Until then the list isn't live.
- **Pairs:** CSM's part resolves its 28 pairs its own way (`CS_Init`: the bare name, or with its suffix), as the indicator does. FMM's part uses the scanner's rows, whose lookup (`ResolveRow`) is FMM's own. Since 1.40 also the SGD / gold pairs (1.41–1.45: and ZAR / MXN; 1.47 XAGUSD; 1.53 the MXN pairs again): CSM's part resolves those itself (`CSX_Init`), and one unified index (`CSX_PairName`: 0–27 the 28, 28–40 the 13 extra pairs since 1.53) maps a row to both lists. Other rows can't be listed.
- **Index rows (1.42, Galib's request):** no CSM or FMM list covers an index, so an index row goes by IndexMomentumMatrix's momentum instead, whatever `InpPairSource` says (All pairs still lets everything through): a BUY needs VALUE ≥ +0.5, a SELL ≤ −0.5 (`SesFmm::ListOf`, IMM's arrow / MOVE gate), and since 1.43 IMM's TODAY the same way (below). `Allowed` decides it.
  - **The math:** IMM 2.09's defaults are `IndexMomentumCore.mqh` on M15 + H1, with the other settings equal to `SesFmm`'s constants (ROC 14, ATR 14, EMA 3, 65%, line 0.5). MQL5 includes a file only once, so a second namespace can't hold IMM's copy (a test compile on 15 November refused it). `ImmCalc` runs `SesFmm::IMC_CalcMomentum` with `g_tfPrim` / `g_tfConf` switched to `IMM_TF_PRIM` / `IMM_TF_CONF` (M15 / H1) and back. Each index row's ATR handles are on M15 / H1 (`InitLists`), so the VALUE is IMM's exactly.
  - **TODAY (1.43, Galib's choice: both must agree):** `Include/IndexCashTrend.mqh`, included unchanged, the same reading as IMM 2.09's TODAY column. UP: price above the high of the cash session's first 30 minutes (`InpRangeMinutes`, a constant here equal to IMM's input) and above the session VWAP (M1 bars, tick volume). DOWN: below both. Mixed otherwise.
    - **Each scan:** `UpdateLists` follows IMM's `Recalc` order: `UpdateSession` (open and quoting within 15 minutes), then `ICT_Update`. It sets `PairRow.today`: +1 UP, −1 DOWN, 0 when mixed, waiting or closed.
    - **Live:** it reads the M1 bars up to the live price, as IMM shows it, at the scan that decides the alert.
    - **Hours:** TODAY says `wait` for the first 30 minutes and reads nothing outside cash hours. So an index alerts only in its cash session after its first 30 minutes, whatever `InpIndexCashOnly` says.
    - **Tried and undone (1.51):** 1.51 (17 November, Galib's request) let the index and oil rows go by TODAY's opening range alone, without the VWAP (`InpTodayVwap`, off), after a replay showed the VWAP alone stopped 2 of 79 index setups (`research/ses_test/ses_index_vwap.js`, 6 July – 19 October, 8 indices). The next day he asked for the older version back, so 1.52 is 1.50's code: TODAY needs both again, and the input is gone, so a chart that saved it doesn't keep it. Fusion's chart was still running 1.50 meanwhile (its heartbeat), so no logged alert used 1.51's rule; 1.51 would have logged `IMM + opening range`.
  - **Loading:** IMM's rule: every index found has M15 and H1 momentum, or 60 s (`IMM_LOAD_TIMEOUT`). Until then `g_immLive` is false and the index rows are grey. It gets the same heartbeat (`g_immBeat`, checked in `ListsUpdatedSince`). TODAY (1.43) is worked out in the same `UpdateLists` and has no loading state of its own: while its M1 bars load it reads `?` (waiting), which blocks that index's alerts.
  - **FX-only states:** CSM's / FMM's states, `ListsPaused`, `MissingText` and the paused popup are unchanged. An IMM that's off greys the index rows and pauses nothing.
  - **No check:** IMM publishes no list, so `InpListCheck` doesn't cover indices.
- **When:** at the start of every scan (`UpdateLists`): every second in a minute's first 15 seconds, otherwise every `InpRescanSeconds`.
  - **Heartbeat:** a live list gets the scan's time as its heartbeat. So `ListsUpdatedSince` still waits for the first build after a candle was seen closed, a second later, as it waited for CSM's / FMM's first update.
  - **Cost:** 112 ATR handles (H1, H4, H2) for the 28, up to 52 more for the 13 extra pairs (SGD / gold 1.40, XAGUSD 1.47, USDMXN / EURMXN 1.53; 14 with ZAR / MXN in 1.41–1.45), and about 220 small copies a scan, more with the extra pairs and their filled crosses.
- **Check against the indicators (`InpListCheck`, on; `CheckLists`):** while CSM or FMM still run in the same terminal, the scanner compares every pair each time one of them published in the same second as its own build.
  - **Experts log:** a difference goes there with the numbers behind it (the two currencies' strengths and gap, or the VALUE), once a pair per 10 minutes. A count goes there every hour.
  - **Tooltip:** the lists tooltip gives the totals since start-up.
  - **Read:** both use the forming H1 bar, so a pair right at the line can differ when a tick comes between the two calculations. Anything else is a bug.
  - **Older indicators (1.40):** a pair the indicator doesn't publish, such as the SGD / gold pairs from a CSM before 3.00 or an FMM before 1.12, is skipped.

**Until 1.35** CSM (2.92+) and FMM (1.07+) published their lists as temporary terminal global variables on every recalc, and the scanner read them. Since 1.36 only the check reads them:

| Variable | Value | Published by |
|---|---|---|
| `CSM_L_<PAIR>` | +1 listed as BUY, −1 as SELL, 0 not listed | CurrencyStrengthMatrix `PublishList`, from POTENTIAL TRADES as shown (the `InpScanCount` cap applies) |
| `CSM_L_TIME` | local time of the last update | |
| `FMMH1_L_<PAIR>` | +1 UPTRENDS, −1 DOWNTRENDS (RANGE rows included), 0 otherwise | FxMomentumMatrix `PublishList` |
| `FMMH1_L_TIME` | local time of the last update | |

`<PAIR>` is the 6-letter name (`EURUSD`), not the broker symbol, so suffixes don't matter. The scanner looks up its own pair names, so a pair it lists under a different name (`NAS100=...`) is never on a list.

- **A list is live** (1.36) once its data has loaded. Until 1.35: while its `_TIME` was at most 30 s old (`LIST_STALE`). It wasn't live when its indicator wasn't running, is still loading (neither publishes while loading), or has its list turned off (CSM's `Show POTENTIAL TRADES list`).
- **`InpPairSource`** sets when a BUY (+1) / SELL (−1) may alert:

  | Value | Allowed when |
  |---|---|
  | All pairs | always |
  | CSM only | CSM is live and has the pair this way |
  | FMM only | FMM is live and has the pair this way |
  | Either (default until 1.11) | CSM or FMM does |
  | **Both (default since 1.12)** | both do |

- **Ready, loading, off (1.10, `ListState`; the lists line said live / wait / off until 1.36):** a list that isn't live (ready) gets `LIST_GRACE` (60 s) to come back before it counts as off. It is timed from the first scan that found it not live (`g_csmLost`, `g_fmmLost`).
  - **loading** (`wait` until 1.36): not live for less than a minute. Its alerts wait: a pair it lists isn't allowed yet. A signal that is still the last closed candle alerts once the list is back.
  - **off:** not live for a minute or more.
  - **Why:** when the PC wakes from sleep, CSM's and FMM's last updates are hours old until their 1-second timers run again, a few seconds later. Before 1.10 the scanner's timer sometimes ran first and popped up "alerts paused" and, seconds later, "alerts resumed", and could push both. This happened twice on Saturday 24 October, at the PC's 02:50 and 07:46 wakes (Experts log and Windows' power log). Reloading CSM or FMM could do the same, since they delete their variables when they unload.
  - **Gaps in the scanner's own reading:** if it didn't read the lists for more than a minute (PC asleep, terminal frozen), the minute starts again. A PC that wakes, sleeps and wakes again before the lists update doesn't count its sleep as missing time.
- **When lists are missing:** the header's lists line shows each list as `ready`, `loading` or `off` (1.37; `live`, `wait` or `off` until 1.36, which read as if CSM and FMM were running), and `PAUSED` when the lists the mode needs are off (`ListsPaused`). With Both, that is either list off (until 1.35, CSM and FMM both had to run). With Either, it is both off. The line is amber while a list it needs is off. When it goes `PAUSED`, one popup says alerts are paused, and another says when they resume. Start-up gets the same minute.
- **Grid:** signals and touches that the mode wouldn't alert on are grey. A pair with neither direction allowed has a grey name; the lists line counts the others as eligible (1.39; the header in 1.38). The `C` / `F` columns show `▲` / `▼` / `·`, or `?` when that list isn't live.

## Alerts (`CheckNew`, `IsFresh`, `SendAlerts`)

A signal alerts only when **all** of these hold:

1. **It's on the last closed candle** (`sigAge == 0`).
2. **The list mode allows it** (`Allowed`, within `Notifies`, which with `InpTlOnly` on also needs a trendline break, 1.24), by lists worked out after the candle closed (1.14).
   - **Waiting for fresh lists:** the scanner notes when it first sees a signal's candle closed (`Cell.seenTime`, `seenAt`). It decides only once each live list the mode uses has a heartbeat newer than that (`ListsUpdatedSince`). With CSM 2.93 / FMM 1.11 that was a second or two; with older builds up to 5 s. Since 1.36 it's the next scan's build, a second later.
   - **Lists built:** at the start of each scan (read until 1.35).
   - **Late joins:** a pair that joins a list later used to alert while the candle was fresh. Example: CADCHF M10 / M12 alerted at 15:15:32 on 26 October, 5 and 3 minutes after their candles closed, when CADCHF joined both lists. Since 1.15 that's item 7.
3. **The candle is fresh:** it closed less than one bar ago in server time (TrendPatternScanner's `IsFresh`). Weekend and late-loaded candles are shown but never alerted.
4. **It hasn't alerted before:** `SES_A_<symbol>_<tf>` stores the open time of the last candle alerted for that pair and timeframe.
5. **Not start-up silence:** the first time a pair / timeframe is ever seen on a terminal (no global variable yet), during start-up, it is recorded silently. Start-up ends when a scan finishes with nothing pending, or after 12 retries.
6. **Inside the alert window** (1.08, Monday to Friday since 1.10, no Mondays by default in 1.25–1.33, [below](#alert-window-inalertwindow-108)). A signal outside it is recorded as alerted, so it doesn't fire when the window opens.
7. **Within 15 seconds of the close** (1.15, Galib's choice; 60 s in 1.15, 15 s since 1.16): `InpAlertWithin` seconds after the candle closed, by `TimeTradeServer`.
   - **Later:** a pair that joined the lists after the close, or a scanner that has just started or woken. The signal is recorded as alerted and logged with the fate `late`, without a popup or push.
   - **Why:** Galib enters at the next candle's open, so an alert minutes after the close can't be taken as his setup.
   - **15 s (1.16):** the scanner scans every second for the first 15 s of each minute (`CLOSE_SECONDS`), so a signal is decided in time as long as the next candle's first price arrives within about 10 s. The lists then update within 5 s. A quiet pair whose first price comes later is logged `late`.
   - **0** = no limit (1.14's behaviour: alert while the candle is the last closed one).

Output:

- **Popup** (`InpAlerts`, on): `SMA engulf: M15 EURUSD BUY | engulfing after SMA20 touch, above PP, SMA rising, stoch 14 | trendline STRONG | CSM buy, FMM up`.
  - The trigger is `engulfing`, `outside bar` or `engulfing + outside bar`.
  - The trendline part reads `trendline STRONG`, `trendline weak` or `no trendline break` (1.24, `TlText`).
  - The direction reads `above PP` / `below PP` (daily bias), `SMA rising` / `SMA falling` (slope), or both (`DirText`).
  - `stoch 14` is the blue line's low (BUY) / high (SELL) in the window; it's left out with the filter off.
  - The last part names the lists that have the pair this way; it's left out in "All pairs" mode.
- **Push to the phone** (`InpPush`, on since 1.04): see [below](#phone-notifications-sendpushes-104).
- **Experts log** (`InpPrintToLog`, on): every BUY / SELL in the grid with its trigger, close position (`close 91%`), direction and stochastic, and `(not on the lists)` where the mode wouldn't alert. It's printed when that list changes.

### Alert window (`InAlertWindow`, 1.08)

Popups and pushes go out only from **an hour before the London open** (`InpLondonOpen` 08:00 − `InpStartMinutes` 60 = 07:00 London time, since 1.27; 120, so 06:00, in 1.23–1.26) to **an hour before the London close** (`InpLondonClose` 16:00 − `InpStopBefore` 60 = 15:00 London time, since 1.17). `InpAlertWindow` turns the window off.

**A candle closing at the window's end (1.55, Galib's request):** the window is judged at the scan, a second or so after a candle closes, so until 1.54 a pair's candle closing exactly at 15:00 London (19:00 UAE) was checked after the window had ended and got the fate "quiet hours". Since 1.55 `ClosedAtWindowEnd` lets it through when the candle closed inside the window, at its end at the latest, and the scan comes within `InpAlertWithin` (15 s; 15 when that is 0) of its close. Later than that it is "quiet hours" as before; the "late" rule still applies. The start doesn't change: a candle closing at 07:00 London already alerted. Index rows keep their cash session. On Fusion's cached bars (`research/ses_test/ses_end_close.js`, the 28 pairs, both lists, 14 September – 23 October, 30 weekdays; not in git) that adds 12 alerts to the window's 317, about 0.4 a day: M30 4, M5 2, M15 2, and 1 each on M6, M10, M12 and M20. The replays before 1.55 count closes before 15:00 only (`ses_extra_daily.js` has `SES_END_INCL=1` for this).

**USDMXN and EURMXN from the London open (1.54, `InpMxnStartMinutes` 0; Galib's request):** the MXN pairs start at 08:00 London, an hour after the other pairs, and stop with them at 15:00. `RowAlertWindow` adds `MxnStarted` for those rows (`IsMxnRow`, `SES_MXN`): inside the window, not before `InpMxnStartMinutes` before the London open. A setup between 07:00 and 08:00 gets the fate "quiet hours", as one outside the window. It can only start later than the window, never earlier. On the replay (`research/ses_test/ses_zm_hours.js`, Fusion's caches, 21 September – 13 November) the MXN pairs had 1 of their 4 listed setups in 07:00–08:00 London: about 0.24 alerts a day instead of 0.26.

**Index rows: their cash session (1.42, `InpIndexCashOnly`, on; Galib's choice):** an index alerts only while its own cash session is open, Monday to Friday, and not on a Monday that is off. The sessions are IMM's, from `Include/IndexSessions.mqh` (`g_kSess`):
- US500, NAS100, US30 and US2000: 09:30–16:00 New York;
- GER40: 09:00–17:30 Frankfurt;
- UK100: 08:00–16:30 London;
- JP225 (09:00–15:30 Tokyo) and AUS200 (10:00–16:00 Sydney) until 1.55.

They are in exchange time with each zone's daylight saving (`ParseSessSpec`, `LastSession`, `UpdateServerOffset`). `RowAlertWindow` decides per row: a pair uses `InAlertWindow`, an index `CashOpen`. A signal outside gets the fate "quiet hours", as a pair's outside the window. Off = the pairs' window. The info line still shows the pairs' window; an index's name tooltip shows its session and when it next opens or closes (`CashText`). Since 1.43 IMM's TODAY must agree too, and it reads only in cash hours, so even with `InpIndexCashOnly` off an index alerts only in its cash session, after its first 30 minutes.

**Before the London open (1.22 an hour, 1.23–1.26 two hours, 1.27 an hour again; Galib's requests):** 1.08–1.21 opened the window at the Tokyo open (09:00 Tokyo, 04:00 UAE), because Galib then looked for trades from the Asian open on. 1.22 opened it an hour before the London open (07:00 London), 1.23 two hours before, and 1.27 an hour before again.
- **In UAE time:** 11:00–19:00 while the UK is on winter time (26 October 2026 – 28 March 2027), 10:00–18:00 while it's on summer time (1.23–1.26: 10:00 / 09:00).
- **Checked (1.27)** with the JavaScript copy of `WindowOn` / `NextWindow` at 13 times: on Tuesday 10 Nov `quiet till 11:00` at 10:59 and `alerts till 19:00` at 11:00; all through Monday 9 Nov and after Friday 13 Nov's window `quiet till Tue 11:00`; Tuesday 30 Mar 2027 10:00–18:00; with Mondays on, `quiet till Mon 11:00` after Friday.
- **Checked (1.23)** with the same copy: on 29 Oct `quiet till 10:00` at 09:30 and `alerts till 19:00` at 10:00 and 14:00; on Friday 30 Oct after the window, `quiet till Mon 10:00` (window Mon 2 Nov 10:00–19:00); Friday 26 Mar 2027 10:00–19:00; Monday 29 Mar 2027 09:00–18:00.
- **On the replay** (15–23 October, summer time, so 09:00–18:00 UAE; `research/ses_test/ses_lists.js`, `SES_START=60` for 1.22's start, `SES_OPEN=tokyo` for 1.21's): "Both lists" 15.1 alerts a day, from 19 pairs on average (1.22: 14.0; 1.21: 23.4); "Either list" 28.6 (1.22: 26.2; 1.21: 42.8).
- **On the replay, 1.27** (`research/ses_test/ses_dir_rule.js`, Both, Tuesday to Friday, 15 September – 30 October, n=28 days; `SES_START` sets the start): 11.2 alerts a day (95% range 8.6–13.9), against 12.0 (95% range 9.4–14.8) with 1.23–1.26's 06:00 start. In the real alert logs (26 October – 4 November), 8 of 102 alerts came between 06:00 and 07:00 London.
- **Galib's trades:** of the 70 in Ledger from 16 to 29 October, 30 were entered before 07:00 London (26 before 06:00); those would get no alert now. None were after 15:00 London.

**An hour before the London close (1.17):** Galib takes no new trades in the London session's last hour, so alerts stop `InpStopBefore` (60) minutes before the London close, at 15:00 London time.
- **In UAE time:** 19:00 while the UK is on winter time (26 October 2026 – 28 March 2027), 18:00 while it's on summer time.
- **Why it changed:** on 26 October, the day after the UK clock change, alerts came until 19:36 UAE. The London close had moved to 20:00 UAE, an hour later than Galib expected.
- **On the replay** (12–23 October, summer time): the 18:00–19:00 UAE hour held about 1.4 "Both lists" alerts a day, and none of his 37 trades (all entered by 16:00 UAE).

**Busy days (1.28, Galib's request; off by default since 1.35, `InpBusyDays`):** after 15:00 London, alerts carry on until 2 hours before the New York close (`InpNyClose` 17:00 − `InpNyStopBefore` 120 = 15:00 New York time) while FXVolIndex's Today reading is above 1.0 (`InpVolAbove`). On any other day they stop at 15:00 London, as in 1.17–1.27.
- **The reading:** FXVolIndex's Today row: the day so far, from server midnight, against the same hours on its last 20 baseline days, the median of the 28 pairs. 1.0 = a normal day so far. FXVolIndex 1.01 publishes it every second as the terminal global variables `FXV_TODAY` (−1 = no reading) and `FXV_TIME` (its heartbeat, local time). `ReadLists` reads them with the lists, under the same 30 s heartbeat rule; `VolBusy` is the test.
- **Checked at each alert:** Today must be above 1.0 at the time. In 1.28 that was all, so alerts could stop and start again. On the replay Today moved by only 0.01–0.05 over those hours on most days, and was above 1.0 at 15:00 London on 14 of 28 days.
- **A quiet hour ends the day (1.29, Galib's request):** alerts stop for the rest of the day after the first full clock hour from 15:00 London whose own reading is 1.0 or below (`InpVolAbove`). That reading is the hour's bar in FXVolIndex's Last 12h strip: its smoothed last-hour ratio at the hour's end. Galib chose it over the Today row, which barely moves after 15:00.
  - **Which hours:** finished ones that start at 15:00 London or later (`QuietHourSince`). The 14:00–15:00 hour doesn't count, and each hour is judged at its end, so 15:00–16:00 alerts depend on Today alone.
  - **From FXVolIndex 1.02:** it publishes the strip's finished hours, newest first: `FXV_HN` (how many), `FXV_H<i>` (the reading), `FXV_HT<i>` (the hour's start, GMT), and `FXV_UPTO` (the GMT end of the last bar it has read). Nothing is kept in the scanner, so a reload mid-evening still knows.
  - **On the hour:** a candle that closes as an hour ends (16:00, 17:00 …) waits until FXVolIndex has read that hour, which it does 5 s into the next M5 bar (`VolCaughtUp`), so the hour that just ended counts for it. After 10 s (`FXV_WAIT`) it goes ahead anyway. In the busy part, alerts on the hour therefore come about 6 s after the close instead of 1–3 s; other candles aren't held.
- **Without FXVolIndex:** if it isn't running in the same terminal, is still loading, or its heartbeat is older than 30 s, alerts stop at 15:00 London. Global variables belong to one terminal, so FXVolIndex must be on a chart in the terminal that runs the scanner. On FTMO it is (chart02, beside the scanner's chart03).
- **In UAE time:** to 00:00 while the US is on winter time (1 November 2026 – 14 March 2027), 23:00 while it's on summer time, also in the weeks when only the US has changed its clocks. On New York close servers (Fusion, FTMO) 15:00 New York is 22:00 MT5 time all year.
- **Why the Today row** (Galib's choice): it moves slowly, so the busy part doesn't switch on and off. The chip (the last hour) changes about 27 times a day.
- **Why from 15:00 and not 16:00** (Galib's choice): on a normal day the London session's last hour stays quiet, as since 1.17; only a busy day opens it.
- **Checked (1.29)** with the same JavaScript copy at 30 times: 1.28's 21 below, plus Tuesday 10 Nov with the hour 15:00–16:00 GMT at 1.20 (alerts at 20:30 UAE), at 0.95 (`cooled off: quiet till 11:00` from 20:00:30; still alerting at 19:59, before it finished), and 16:00–17:00 at exactly 1.00 (off). A quiet 14:00–15:00 GMT hour doesn't count, nor one in the London part, and the next day starts afresh. Friday after a quiet hour: `cooled off: quiet till Tue 11:00`. Tuesday 30 Mar 2027 (UK summer time): a quiet 14:00–15:00 GMT hour ends it, `cooled off: quiet till 10:00`.
- **Checked (1.28)** with a JavaScript copy of `WindowOn` / `NextWindow` / `InAlertWindow` / `WindowState` at 21 times:
  - Tuesday 10 Nov: `alerts till 19:00 (busy: 00:00)` at 18:59, or `(no FXVolIndex)`. At 19:00 `busy day: alerts till 00:00` with Today 1.10, `not busy: quiet till 11:00` with 1.00. `no FXVolIndex: ...` / `no vol reading: ...` without a reading. No alerts from 00:00.
  - Friday 13 Nov: `not busy: quiet till Tue 11:00`; busy, alerts till 00:00, then `quiet till Tue 11:00`. Monday stays quiet with Mondays off.
  - Tuesday 27 Oct 2026 and 23 Mar 2027, when only the US is on summer time: to 23:00. Tuesday 30 Mar 2027: 10:00–18:00, busy to 23:00.
  - With busy days off: 19:00 as before.
- **On the replay** (`research/ses_test/ses_vol_window.js`, direction Both, both lists, Tuesday to Friday, 15 September – 30 October, n=28 days; FXVolIndex's Today from `research/fxvol_test/fxv_rules.js` at the last M5 bar closed by each candle's close):
  - 15:00 London – 15:00 New York held 4.1 alerts a day (95% range 2.8–5.4) on all days.
  - With the Today rule: 1.3 a day (95% range 0.4–2.3), so 12.4 a day in all (95% range 9.7–15.2) instead of 11.2.
  - The 35 alerts it lets through came on 8 of the 28 days, 0 to 10 a day; by London hour 15:00 10, 16:00 5, 17:00 7, 18:00 5, 19:00 8.
  - **With 1.29's stop:** 0.6 a day (95% range 0.1–1.2), so 11.8 a day in all (95% range 9.2–14.5). 17 of the 35 remain, on 6 days; by London hour 15:00 10, 17:00 4, 18:00 3. Of the 14 days busy at 15:00 London, a quiet hour ended 7: at 16:00 London on 3, 17:00 on 2, 18:00 and 19:00 on 1 each. The hours' readings are the strip bars from `fxv_rules.js` (EMA(3) over the 48 open M5 slots before each hour's end).
  - **Inference:** this counts alerts, not results. Nothing here says whether busy-day alerts trade better or worse, and none of Galib's 70 trades from 16 to 29 October were entered after 15:00 London.
- **Off by default (1.35, Galib's choice):** "Busy days" (`InpBusyDays`, off) replaced `InpVolExtend` (on), so a chart that saved the old setting, FTMO's chart03 among them, loads busy days off. Alerts stop at 15:00 London every day.
  - **Why:** on 7 November Galib asked whether the busy days make sense or a plain 15:00 London cut is better. `research/ses_test/ses_after_close.js` (not in git) replayed 1.34's alerts (Both, both lists, Monday to Friday, 15 September – 30 October, n=35 days) from 07:00 London to 15:00 New York. Each was scored with Ledger's what-if rule (in at the first price after the alert, stop 2 points past the alert candle), with Fusion's spread for that pair and London hour (SpreadSentinel, 8–13 October) and $4.50 a lot commission. At a 1.4R target, 95% ranges resampling days:

    | Alerts | n | Expectancy | 95% range |
    |---|---|---|---|
    | 07:00–15:00 London | 378 | −0.09R | −0.29 to +0.10 |
    | after 15:00 London, all | 154 | −0.27R | −0.45 to −0.07 |
    | after 15:00, kept by 1.29's rule | 25 | −0.33R | under 30 |
    | after 15:00, cut by it | 129 | −0.26R | −0.44 to −0.04 |
    | after 15:00, Today above 1.0 | 61 | −0.41R | −0.70 to −0.15 |

  - **Read:** alerts after the London close did worse than the window's, and FXVolIndex didn't pick better ones (kept minus cut −0.07R, 95% −0.66 to +0.39). Later hours did worse still (19:00 London on: −0.64R, n=20), partly because smaller candles mean stops of about 3 pips, so spread and commission take 18–19% of 1R against 11% in the window.
  - **Check:** the window's −0.09R matches Ledger's own what-if on the logged alerts at 1.4R (−0.09R, n=85).
  - **Limits:** a mechanical rule that can't copy Galib's choices; 6 days of spread logs. Galib's own trades after 15:00 London: 2 (+1.58R on a busy day, −0.92R).

- **Clock changes:** both ends are in London time; `ZoneOffsetSec` comes from IndexSessions.
  - London is GMT+1 from the last Sunday of March to the last Sunday of October, GMT+0 otherwise. (1.08–1.21's start was in Tokyo time, GMT+9 all year.)
  - The window is worked out in GMT from the PC's clock (`TimeGMT`), so the broker's own switch (Fusion GMT+3 → GMT+2 on 1 November) doesn't move it.
- **Mondays (`InpMondays`, on since 1.34; `WindowDay`, `MondayOff`):** 1.25 (Galib's request) turned Mondays off by default: no notifications on Mondays, and Ledger shouldn't record that day's setups. 1.34 (Galib's request, 7 November) turned them on by default again.
  - **The input's name:** 1.25–1.33 had "No alerts on Mondays" (`InpNoMonday`, on). 1.34 replaced it with "Alerts on Mondays" (`InpMondays`, on), so a chart that saved the old setting, FTMO's chart03 among them, loads Mondays on. A changed default alone would have kept them off there.
  - **What Mondays add:** on the replay (1.33 rules, both lists, 07:00–15:00 London, 15 September – 30 October), Mondays would send 15.4 alerts a day (n=7 Mondays) against 9.6 on Tuesday to Friday (n=28), 10.8 a day over all weekdays (95% range 8.6–13.2, n=35). That is about 40% more a week.
    - **When:** the mornings match other days. The extra comes 12:00–15:00 London, about 8 alerts against 3.
    - **Why:** the lists start Monday thin and fill during the day: 4.9 pairs on both lists at 07:00 London to 9.4 at 14:00, against 6.7–7.8 on other days (FMM's list 5.9 → 12.5). The stochastic rule also lets 45% of Monday's candidates through, against 35%.
    - **Script:** `research/ses_test/ses_monday.js` (not in git).
  - **Galib's Monday trades** before 1.34: 7 M5–M30 decisions at −0.33R, 5 of them before 07:00 London, so 2 in these hours. Not enough data.
  - **With it off:** Monday has no window, so `CheckNew` treats its signals like quiet hours: recorded as alerted, no popup, push or `LogAlert` line. Ledger's setups come only from that log, so none appear. They don't fire on Tuesday either.
    - **Still on:** the grid, the tooltips, the Experts log and the Ledger heartbeat. A trade Galib places on a Monday is still recorded by Ledger as a trade, through its own bridge.
    - **"Alerts paused / resumed":** silent all Monday (`CheckPause` returns early). A pause that lasts is told once Monday ends in London.
    - **Which Monday:** the London date, like the window. With the default hours that's Monday 11:00–19:00 UAE in UK winter time; alerts resume Tuesday 11:00. With `InpAlertWindow` off, the same London date is off, and the info line says `no alerts on Mondays`.
    - **Panel:** `quiet till Tue 11:00` from Friday's close and all through Monday. The info tooltip says "Tuesday to Friday". With Mondays on: `quiet till Mon 11:00` and "Monday to Friday".
  - **Past records:** Ledger has 15 setups from Monday 26 October (22 alerts in the log) and none from 2 November.
  - **Checked (1.25)** with a JavaScript copy of `WindowDay` / `NextWindow` / `WindowState` / `MondayOff` at 17 times from 1 Nov 2026 to 30 Mar 2027, across the UK clock change, with the setting on and off. 1.34 changes only the input's name and default.
- **Monday to Friday (1.10, `WindowDay`):** there is no window on Saturday or Sunday. A window belongs to its London date, which is also its GMT date (`WindowOn`'s `day`; its Tokyo date in 1.10–1.21). So the week's alerts run from Monday 07:00 to Friday 15:00 London time.
  - **Why:** BUY / SELL alerts can't fire at the weekend anyway, because Friday's last candles are never fresh. But before 1.10 the "alerts paused / resumed" notice could still be pushed on Saturday or Sunday between 04:00 and 19:00 UAE.
  - **Holidays** (Christmas, New Year) aren't known. With no new candles nothing can alert then either.
- **Earlier windows in UAE time** (GMT+4 all year): to the London close itself (1.08–1.16), 04:00–19:00 while the UK is on summer time, 04:00–20:00 in winter. 1.17–1.21 ended an hour earlier: 04:00–18:00 / 04:00–19:00. 1.17's end was checked with the JavaScript copy (alerts till 19:00 on 26 Oct, till 18:00 on 29 Mar 2027), and 1.10's weekend rule at 16 times from 23 Oct 2026 to 29 Mar 2027.
- **Outside the window:** the grid still shows every signal and touch, the log still prints them, and each signal is recorded as alerted, so nothing fires when the window opens. The "alerts paused / resumed" notice still pops up on the PC but isn't pushed.
- **Panel:** the info line shows `alerts till 19:00` inside the window and `quiet till 11:00` outside, on the PC's clock (`WindowState`). The day is added when the next window is more than a day away: after Friday's window and at the weekend it shows `quiet till Mon 11:00` (`Tue` with Mondays off). Its tooltip gives the current or next window, e.g. `next Mon 11:00-19:00` (`NextWindow`, `WindowText`).
  - **With busy days on** (off by default since 1.35): inside the window `alerts till 19:00 (busy: 00:00)` (`(no FXVolIndex)` without it). After 19:00 `busy day: alerts till 00:00` on a busy day, otherwise `not busy: quiet till 11:00` (`no FXVolIndex: ...`, `no vol reading: ...`; 1.28), and `cooled off: quiet till 11:00` once an hour has read 1.0 or below (1.29). The tooltip adds `, on busy days to 00:00`, FXVolIndex's Today now and those hours' readings.
- **On the replay** (12–23 October, 1.11 rules):
  - **"Both lists" (default since 1.12):** 29 alerts a day inside the window of 44, i.e. M5 9, M6 8, M10 4, M12 3, M15 3, M20 2, M30 1. Days ranged from 7 (22 October) to 58 (14 October).
  - **"Either list":** 48 alerts a day inside the window of 78, i.e. M5 15, M6 13, M10 6, M12 5, M15 5, M20 3, M30 2. On earlier runs: 1.09 49 of 78, and 1.08 (before the pivot stop) 68 of 113, both on 13–23 October. All 37 of Galib's trades were entered inside it.

#### Tried and undone: the volatility filter (1.31)

**What it was:** 1.31 (6 November, Galib's request) dropped this window, Mondays off and busy days. Instead, an alert went out only when both of the pair's currencies read above 1.0 in FXVolIndex 1.04 (`FXV_C_<CCY>`: each currency's last hour against normal for that hour). None went out for candles closing 22:00–02:00 MT5 time. 1.32 went back to 1.30's rules, unchanged. 1.31's code is at commit `de0203e`.

**It ran on FTMO** from about 05:22 UAE on 6 November until the chart reloaded 1.32. Its first 6 alerts came at 03:30 MT5, all on M15: AUDCHF, AUDUSD, NZDCHF and NZDJPY SELL, and EURAUD and GBPAUD BUY. All were outside 1.30's hours. They stay in the alert log and in Ledger, so leave them out when comparing with 1.30's sample.

**Why it was undone (Galib's choice):** on his own M5–M30 trend continuation trades (Ledger, 13 October – 5 November, n=78 decisions, +0.07R overall), each version's rules were applied at the entry (`research/ses_test/ses_version_compare.js`). The R per decision is the mean of its fills, which reproduces Ledger's net +5.3R.

| Rules | Would alert | Expectancy | 95% range | Would drop |
|---|---|---|---|---|
| 1.30 (07:00–15:00 London, Tuesday to Friday, busy days) | 47 | +0.36R | −0.03 to +0.75 | 31 at −0.38R |
| 1.31 (both currencies above 1.0, quiet 22:00–02:00 MT5) | 29 | −0.38R | −0.74 to +0.02 | 49 at +0.33R |

- **Where they disagree:** the 33 trades only 1.30 alerts made +0.61R (95% range +0.14 to +1.08). The 15 only 1.31 alerts made −0.52R (−1.00 to −0.02; under 30, not enough data).
- **What 1.30 drops:** 25 trades entered before 07:00 London (−0.39R) and 6 on Mondays (−0.33R).
- **His scanner setups** (Ledger's 36 taken, `ses_ccy_taken.js`): 1.31 would have alerted 18 of them, at −0.42R, against +0.18R for the other 18.
- **Ledger's what-if on 100 setups:** about the same either way, −0.05R alerted against −0.08R dropped. That is Ledger's fixed rule (inference).
- **Ledger's own session test:** Asia −0.09R (n=46), London +0.26R (n=28, not enough data). No session differs after its adjustment.
- **Inference:** for these pullback setups the hour mattered more than how busy the currencies were. 1.31's figure is relative to each hour, so it let busy Asian hours through. Treat this as a lean, not proof:
  - 3½ weeks of trades;
  - several cuts;
  - 1.30's 07:00 start was set on 5 November, after most of these trades.

**Replay:** 1.31 would have sent about 10.6 alerts a day (Monday to Friday, 15 September – 30 October, `ses_ccy_vol.js`) against 1.30's 11.8 (Tuesday to Friday). It kept 42% of 1.30's alerts.

**Other scripts** (`research/ses_test/`, not in git): `ses_ccy_trades.js` and `ses_ccy_tc.js`.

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
  | `list_mode` | the mode then, e.g. `CSM and FMM lists`; on an index `IMM + TODAY` (1.43; `IMM list` in 1.42; `IMM + opening range` in 1.51 with its VWAP off, none logged) |

- **Not logged:** signals that didn't alert (not on the lists, no trendline break with `InpTlOnly` on, quiet hours, Mondays with `InpMondays` off, late, start-up, alerts off), signals older than a candle, touches.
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

- **What goes out:** one short line per new BUY / SELL, e.g. `EURUSD M15 BUY (above PP, SMA rising, sto 14, TL strong, CSM+FMM)` (or `TL weak`, `no TL`; 1.24, `TlShort`), under the same rules as the popup ([Alerts](#alerts-checknew-isfresh-sendalerts)). The "alerts paused / resumed" notices go out too.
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
▎ SMA20 ENGULF v1.62   2 BUY                   [Eligible 9] [All 49]
▎ [CSM list] [alerts till 19:00] [Push ON] [Ledger OK]   Scan 09:41:05
────────────────────────────────────────────────────────────────────────
LAST 14:35 GBPCHF M5  BUY+  C+F · R2 0.68 · gap +1.8             OPEN ›
────────────────────────────────────────────────────────────────────────
PAIR    D C F   GAP  M5      M6      M10     M12     M15     M20     M30
AUDCAD  ▲ ▲ ▲  +1.8  [BUY+]  ·       [▲touch]·       ·       ·       ·
AUDCHF  ▼ ▼ ·  -1.4  ·       [SELL~2]·       ·       ·       ·       ·
──── INDICES & OIL  (C = TODAY · F = IMM) ──────────────────────────────
NAS100  ▲ ▲ ▲  +1.2  ·       ·       ·       ·       ·       ·       ·
────────────────────────────────────────────────────────────────────────
+ strong ~ weak TL | n bars ago | touch: SMA20 | GAP: CSM spread (IMM on idx)
```

| Part | Detail |
|---|---|
| Header (1.62) | Bold title + version (`SMA20 ENGULF v1.62`), allowed BUY/SELL counts, clickable `[Eligible n]` / `[All N]` view toggle pills, compact color-coded status pills (`CSM list`, session window, `Push`, `Ledger`), and right-aligned `Scan` time. |
| Recent Alerts (1.62) | Last 3 alerts fired this session with time, symbol, TF, `BUY`/`SELL`, `C+F`/`C`/`F` list agreement, `R²`, and `GAP`/`VALUE`. Click any alert row to open that exact chart & timeframe. |
| Smart Sort & Dividers (1.62) | Floats active `BUY`/`SELL` signals first, then `touch` pullbacks, then eligible symbols sorted by `|GAP|`, separated into FX/Extras, `INDICES & OIL`, and `NOT ON LIST` (`[All]` mode). |
| Columns (1.62) | PAIR (8), D (2), C (2), F (2), GAP (6, CSM spread or IMM VALUE), one 8-character column per timeframe (75+ characters with 7 TFs). |
| Colours | BUY lime on the last closed candle, sea green after; SELL tomato, then salmon; touch amber; D / C / F green ▲, red ▼; grey = not allowed by the lists, no trendline break with `InpTlOnly` on, no setup, loading, and the D mark once today reached R3 / S3 (1.09) or while the bid is on the other side of the M30 EMA 200 from the bias (1.11). C / F `?`: grey while that list waits, amber when it's off. With Both or the SMA slope rule, the arrows in the cells are dim green / red. |
| Tooltips | pair: broker symbol (or the names tried); D: BULLISH / BEARISH, today's PP and R3 / S3, and whether they were hit, the M30 EMA 200 and which side the price is on; C / F: what the list says; cell: the state, the trigger, its day's PP, the SMA and its slope, the stochastic (and since 1.33 its value on the signal candle), the M30 EMA 200 at its close, the signal candle's time, the trendline break (`TlTip`), whether it's on the lists |
| Click | a timeframe cell opens that pair / timeframe; the pair name (or D / C / F) opens the first timeframe. A chart that's already open is brought to the front, untouched. A new chart gets the template of the list the setup is on ([below](#which-template-a-new-chart-gets-templatefor-105)). TrendPatternScanner's `OpenChart` / `TemplatePath`. Since 1.57, 3 s after it opens, a new chart's candle colours are checked: in the click-to-open templates a candle's body and outline share one colour (Bar up = Bull candle, Bar down = Bear candle), and when they don't, the template is applied once more (`Include/ChartTemplateCheck.mqh`: `TCK_Add`, `TCK_Check` on the timer). If they are still crossed after that, an Experts-log line says so. |
| Fit and scroll | the panel stops `InpY` above the chart's bottom edge (FxMomentumMatrix 1.05's rule). Rows that don't fit scroll: wheel 3 rows, arrows 1, track a page; chart scrolling pauses while the mouse is over the panel. Redrawn on `CHARTEVENT_CHART_CHANGE`. |

### Which template a new chart gets (`TemplateFor`, 1.05)

CSM and FMM open charts with different templates, and the scanner follows the list the setup is on (Galib's request):

| The cell's direction is on | Template | Default |
|---|---|---|
| CSM's list (whether or not FMM's is too) | `InpTemplateCsm` | `regular currency pair ltf (clean)`: CSM's OPEN-button template, with PairStrengthSpread |
| only FMM's list | `InpTemplateFmm` | `regular currency pair ltf fx (clean)`: FMM's template, with FxMomentumPanel |
| an index (1.42) | `InpTemplateIndex` | `regular index template (clean)`: IndexMomentumMatrix's template |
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

**How it draws:** objects are created once and updated in place (`EnsureObject`); objects not used in the current layout are deleted at the end of `DrawPanel`. Each row slot is `SES_r<slot>_<part>`: `n` pair, `d` bias, `c` / `f` the list marks, `t<k>` timeframe k. Scrolling only changes their text, colour and tooltip. Character positions come from Consolas' measured width (`MeasureFont`, `CX`), as in FxMomentumMatrix.

## Inputs

| Group | Input | Default | Notes |
|---|---|---|---|
| Pairs | Pairs | the 28 majors | `NAME=BROKERSYMBOL` forces a name |
| | Add the SGD pairs, gold, XAGUSD, USDMXN and EURMXN (1.40; XAGUSD 1.47; MXN 1.53; also ZAR / MXN in 1.41–1.45) | on | `InpExtraPairs`: the 13 the broker has, after `InpSymbols` |
| | Add IMM's indices (1.42) | on | `InpIndices`: IMM's 6 (12 until 1.44, 8 until 1.55) the broker has, after the pairs, IMM's momentum and (1.43) TODAY as their list |
| | Indices alert only in their cash session (1.42) | on | `InpIndexCashOnly`; off = the pairs' alert hours, but TODAY (1.43) still needs the cash session |
| | Add oil (1.50) | on | `InpOil`: XTIUSD and XBRUSD the broker has, after the indices, as index rows (IMM's momentum and TODAY, their session 03:00–14:30 New York) |
| | Indices: a pip for the candle rules' tolerances, % of the close (1.48) | 0.01 | `InpIndexPipPct`: the pip `EB_TolerancePips`, `HM_TolerancePips` and `PB_ClearPips` count in on the index rows; 0 = CandleSetups' pip (one quote point there) |
| | Pairs in alphabetical order (1.30) | on | `InpSortPairs`; off = the order listed |
| | Broker suffix | "" | tried first; common suffixes are found anyway |
| | Alert only for pairs listed by | Both lists (1.12; Either before) | All pairs / CSM / FMM / Either / Both |
| | Compare the lists with CSM / FMM when they run (1.36) | on | `InpListCheck`: differences and an hourly count in the Experts log, totals in the lists tooltip |
| Timeframes | Scan M1 … W1 | M5, M6, M10, M12, M15, M20, M30 on | at least one needed |
| | Scan M3 on the indices only (1.44) | off (on in 1.44–1.48) | `InpM3Indices` (1.49; `InpIndexM3` before, renamed so a saved "on" doesn't carry over): an M3 column for the index rows; the pairs' M3 cells stay empty and unscanned. Off with no index rows (none at the broker, or `InpIndices` off). "Scan M3" (`InpM3`) scans the pairs on M3 too |
| Setup | BUY / SELL direction from (1.02; `InpDirFrom`, named `InpDirRule` until 1.25) | Both (since 1.26) | Daily bias / SMA slope / Both |
| | SMA period | 20 | minimum 2 |
| | SMA slope rule: SMA higher / lower than N candles ago | 5 | only with SMA slope or Both |
| | Touch: the trigger candle or the N−1 before it | 3 | 1 = the trigger candle only |
| | Touch counts within this many ATR(14) of the SMA (1.03) | 0.15 | 0 = must reach it |
| | Trigger candle must close on the trade side of the SMA | on | |
| | Trigger must close at or beyond this fib % of its own range (1.06) | 78.6 | 0 = off; 78 works too |
| | Keep BUY / SELL in the grid for N candles | 5 | 1–10 |
| Stochastic filter (1.01) | BUY only after the line reached the low level, SELL the high level | on | |
| | %K period / Slowing | 5 / 3 | StochDivergence's `KPeriod` / `Slowing` |
| | SELL: the line at or above / BUY: the line at or below | 80 / 20 | 0 ≤ low < high ≤ 100; strictly beyond until 1.32 |
| | ... on the trigger candle or the N−1 before it | 3 | |
| | ...and the signal candle's own line past the middle level (1.33) | on | |
| | Middle level: a SELL's signal candle above it, a BUY's below it | 50 | 0–100 |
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
| Trend straightness filter (1.58) | Filter out choppy / sideways price action (`InpTrendR2Filter`) | on | `R²` of closes in trade direction |
| | Candles for the trend straightness line / Minimum `R²` | 30 / 0.30 | `InpTrendR2Bars` (5–200), `InpTrendR2Min` (0.00–1.00) |
| Pullback & trend quality filters (1.59) | A: require open room to the recent swing (`InpFilterSwingRoom`) | off (1.71) | `InpSwingRoomBars` (20), `InpSwingRoomMinR` (0.80R) |
| | B: skip oversized trigger candles (`InpMaxTriggerFilter`) | on | `InpMaxTriggerAtr` (1.50 ATR) |
| | C: prior impulse reached outer BB (`InpFilterOuterBand`) | off (1.71) | `InpOuterBandBars` (15), `InpOuterBandDev` (2.0 SD) |
| | D: clearance from M30 EMA (`InpFilterEmaClear`) | off (1.71) | `InpEmaClearAtr` (3.0 entry ATRs) |
| Trendline break (1.24) | Alert only when the pattern broke a trendline | off | weak or strong; `InpTlOnly` |
| | The line starts at least / at most this many candles before the break | 3 / 11 | `InpTlMinBars`, `InpTlMaxBars` |
| | Wicks that may go through the line before the break | 2 | `InpTlMaxPierce` |
| | The move along the line is at least this many ATR(14) | 2.0 | `InpTlMinMoveAtr` |
| | A break has at least this % of the candle's body past the line | 10 | `InpTlMinPastPct` |
| | Strong: at least this % of the body past the line, and a body this many times the average of the 5 candles before | 50 / 1.2 | `InpTlStrongPct`, `InpTlLargeBody` |
| Scanning & alerts | Rescan every N seconds | 5 | minimum 2 |
| | Popup alert / Push to your phone | on / on | push on by default since 1.04; needs MT5's notification settings |
| | Print the signals to the Experts log | on | |
| | Alert log: every alert to a CSV (1.13; alerts only since 1.20) | on | `Common\Files\SmaEngulfScanner\<server>_alerts.csv` |
| | Ledger link: a heartbeat for Ledger, and Ledger's status on the info line (1.21) | on | [Ledger link](#ledger-link-linktick-writestatus-readledger-121) |
| | Alerts only Monday to Friday, around the London session (1.08) | on | daylight saving followed; Monday to Friday since 1.10 |
| | Alerts on Mondays too (1.34) | on | off: no popup, push or alert-log line on Mondays, so nothing reaches Ledger; `InpMondays`. In 1.25–1.33 "No alerts on Mondays" (`InpNoMonday`, on) |
| | London open / London close, London time (1.22; "Tokyo open" 09:00 Tokyo before) | 08:00 / 16:00 | `HH:MM` |
| | Start alerts this many minutes before the London open (1.22; `InpStartMinutes`, named `InpStartBefore` until 1.26) | 60 (120 in 1.23–1.26) | alerts start 07:00 London; 0 = at the open |
| | ...and stop them this many minutes before the London close (1.17) | 60 | alerts end 15:00 London; 0 = at the close |
| | USDMXN / EURMXN: start alerts this many minutes before the London open (1.54) | 0 | `InpMxnStartMinutes`: the MXN pairs start at 08:00 London; never earlier than the window |
| | Busy days: after that, carry on while FXVolIndex says today is busier than normal (1.28) | off | `InpBusyDays` (1.35; `InpVolExtend`, on, in 1.28–1.34); needs FXVolIndex 1.01+ in the same terminal |
| | ...busier: FXVolIndex's Today above this (1.0 = normal); an hour at or below it ends the day (1.28; the hour 1.29) | 1.0 | `InpVolAbove`; Today must be above it, and a finished hour from 15:00 London at or below it stops alerts for the day |
| | ...until the New York close, New York time (1.28) | 17:00 | `InpNyClose`; US daylight saving followed |
| | ...less this many minutes (1.28) | 120 | `InpNyStopBefore`; busy days end 15:00 New York |
| | Alert only within N seconds of the candle close (1.15) | 15 (60 in 1.15) | later ones are logged as `late`, no popup / push; 0 = no limit |
| Panel | X / Y offset, font size | 10 / 25 / 9 | |
| | Eligible-only start / Smart sort (1.62) | on / on | `InpEligibleOnly`, `InpSmartSort` |
| | Colours | | background, border, accent (`InpAccentColor`), header, info, pair, BUY / older BUY, SELL / older SELL, touch, up / down arrows, dim, scrollbar |
| | Click: template when CSM lists the pair that way (also when FMM does) (1.05) | `regular currency pair ltf (clean)` | CSM's template |
| | Click: template when only FMM lists it (1.05) | `regular currency pair ltf fx (clean)` | FMM's template |
| | Click: template for an index (1.42) | `regular index template (clean)` | `InpTemplateIndex`, IMM's template |
| | Click: template when no list has it (`InpTemplate`) | `regular currency pair ltf fx (clean)` | "" = none. Before 1.05 the only template input. A terminal without the template opens with MT5's default |

1.02 renamed the "SMA setup" group to "Setup" and reworded some labels; the input variables kept their names.

## Names it uses in the terminal

| Name | What | Lifetime |
|---|---|---|
| `SES_*` | chart objects (panel) | deleted when the indicator is removed |
| `SES_A_<symbol>_<tf>` | global variable: last alerted candle per pair / timeframe | persistent (MT5 keeps unused global variables 4 weeks) |
| `SES_S_<chart id>` | global variable: scroll position | temporary; deleted when the indicator is removed |
| `Common\Files\SmaEngulfScanner\<server>_alerts.csv` | the alert log (1.20; `<server>.csv` held every signal in 1.13–1.19) | kept; appended to, never cleared |
| `Common\Files\SmaEngulfScanner\<server>_scanner.json` | the heartbeat for Ledger (1.21; `.tmp` while being written) | rewritten every 10 s |
| `Common\Files\SmaEngulfScanner\ledger.txt` | read only: Ledger's heartbeat (Ledger 1.10+) | Ledger's |
| `CSM_L_*`, `FMMH1_L_*` | read only, while CSM / FMM run: the list check (1.36; the lists themselves until 1.35) | theirs |
| `FXV_TODAY`, `FXV_TIME` | read only: FXVolIndex's Today and its heartbeat (1.28) | FXVolIndex's |
| `FXV_UPTO`, `FXV_HN`, `FXV_H<i>`, `FXV_HT<i>` | read only: how far FXVolIndex has read, and its finished hours (1.29) | FXVolIndex's |
| Market Watch | the resolved pairs and indices are selected; nothing else is added | |

These don't collide with any other indicator in this repo, so all can run on one terminal.

## Code map

| Section in `SmaEngulfScanner.mq5` | Functions |
|---|---|
| Lifecycle | `OnInit`, `OnDeinit`, `OnCalculate` (does nothing), `OnTimer` |
| Interaction | `OnChartEvent` (mouse move / wheel, chart change, scroll buttons, track, cell click), `TemplateFor`, `ClickText`, `OpenChart`, `TemplatePath`; `TCK_Add`, `TCK_Check`, `TCK_ColoursOk` (1.57, `Include/ChartTemplateCheck.mqh`) |
| Pairs | `LoadBrokerSymbols`, `TrySymbol`, `ScanSymbol`, `ResolveRow`, `InitRow`, `UseSymbol`, `AddCand`, `ResolveIndexRow` (1.42), `IsOilRow` (1.50), `ParseSymbols` (from `Include/FxMomentumMatrix.mqh`, with its SGD / gold rows since 1.40, XAGUSD since 1.47 and USDMXN / EURMXN since 1.53 (ZAR / MXN in 1.41–1.45), `SES_EXTRA`); `Trim`, `Upper`, `SuffixOk` from `Include/IndexSessions.mqh` |
| Lists | `ImmCalc`, `ImmState`, `ImmTip`, `IndexListText` (1.42), `TodayMark`, `TodayColor`, `TodayTip`, `ImmTodayNow` (1.43), `InitLists`, `UpdateLists` (1.36; `ReadLists` until 1.35; also FXVolIndex's Today, 1.28), `SesCsm::BuildList` (10 currencies since 1.40), `SesCsm::PairWhy` (1.40), `SesFmm::ListOf`, `CheckLists`, `CheckText` (1.36), `VolBusy` (1.28), `GvOr`, `QuietHourSince`, `VolCaughtUp`, `VolTip` (1.29), `ListBeat`, `ListsUpdatedSince` (1.14), `EligibleCount`, `EligibleText`, `RuleShort` (1.39), `ListValue`, `ListState`, `CsmState`, `FmmState`, `StateText` (1.10; ready / loading since 1.37), `UsesCsm`, `UsesFmm`, `Allowed`, `ListsPaused` (1.10, was `ListsUsable`), `ModeText`, `MissingText`, `CheckPause` |
| Scanning | `Scan` (daily bars, today's bias and R3 / S3), `BarsNeeded`, `DayPP`, `DayR3S3` (1.09), `PivotExtremeHit` (1.09), `UpdateEma`, `EmaAt`, `EmaSideOk`, `EmaName` (1.11), `EvalCell` (PP, SMA, stochastic and ATR per bar), `SignalAt`, `DirAt`, `StochReached`, `TrendAt`, `TrendR2At`, `TrendR2Ok` (1.58), `SwingRoomAt`, `SwingRoomOk`, `TriggerSizeAtr`, `TriggerSizeOk`, `OuterBandAt`, `OuterBandOk`, `EmaClearAtr`, `EmaClearOk` (1.59), `Touched` (with the tolerance), `ClosePct` |
| Triggers (CandleSetups port) | `BodyPct`, `InBody`, `CloseTop`, `CloseBot`, `PatternsAt`, `EngulfOf`, `IndecisionAt` (1.07), `PatternText`, `TriggerText` (1.07), `DirText`, `TolText` |
| Trigger and Bollinger rules (1.07) | `TriggerAt`, `BandInvalid`, `PatternPip` (1.48: the index rows' pip) |
| Trendline break (1.24) | `TlBreakAt`, `TlWick`, `TlMark`, `TlText`, `TlShort`, `TlTip`, `Notifies` |
| Alerts | `CheckNew` (returns the fate since 1.13), `IsFresh`, `StochText`, `ListsAgree`, `ListsShort`, `SendAlerts`, `PrintSignals` |
| Alert log (1.13; alerts only since 1.20) | `LogAlert` (was `LogSignal`), `IsoTime`, `LogServer`, `LogList` |
| Ledger link (1.21) | `LinkTick`, `CountToday`, `WriteStatus`, `TerminalId`, `ReadLedger`, `LedgerState`, `VersionNewer`, `LedgerText`, `LedgerTip` |
| Phone (1.04) | `QueuePush`, `PushState`, `PushProblem`, `PushHowTo`, `SendPushes` |
| Alert window (1.08) | `RowAlertWindow`, `CashOpen`, `CashText` (1.42), `IsMxnRow`, `MxnStarted`, `MxnStartText`, `HasMxnRows` (1.54), `ClosedAtWindowEnd` (1.55), `WindowOn`, `WindowDay` (1.10), `MondayOff` (1.25), `NextWindow` (1.10), `InAlertWindow`, `PcTime`, `WindowText`, `QuietTill` (1.28), `WindowState`; `CandleTime` for the day; `ZoneOffsetSec`, `DayStart`, `ParseHHMM` from `Include/IndexSessions.mqh` |
| Panel | `DrawPanel`, `MeasureFont`, `CX`, `EnsureObject`, `IsUsed`, `CreateRect`, `CreateButton`, `CreateLabel` |
| Helpers | `AddTf`, `BuildTfs`, `CellOff` (1.44), `ScrollBy`, `InPanel`, `ScrollGv`, `SetTimer`, `CloseSeconds` (1.14), `DirRuleText`, `BiasMark`, `BiasColor`, `BiasTip`, `ListsLine`, `ListsTip`, `ListMark`, `ListColor`, `ListTip`, `PairTip`, `CellText`, `CellColor`, `CellTip`, `CandleTime`, `TfName` |

Data:
- `PairRow`: one pair: names, broker symbol, digits, pip, CSM / FMM list values, today's PP and bias, today's R3 / S3 and whether today reached one (`extHit`), and the EMA filter's line: the last 512 closed M30 bars' EMA (`emaVal`, `emaTime`, `emaN`, `emaLast`, `emaOk`) and the EMA and side now (`emaNow`, `emaSide`).
- `Cell`: one pair × timeframe: state, direction, SMA slope, SMA, stochastic, and the signal's direction, age, time, trigger bits, stochastic extreme and its value on the signal candle (`sigStoBar`, 1.33), PP, close position in its range, indecision candles (`sigMid`), the M30 EMA at its close (`sigEma`), the candle's close / high / low (`sigPx`, `sigHi`, `sigLo`), the trendline break (`tlState`, `tlBars`, `tlPast`, `tlSize`, `tlAnchor`, `tlAnchorAt`, `tlLine`, 1.24), the last candle written to the log (`logged`), and when the age-0 signal candle was first seen closed (`seenTime`, `seenAt`, 1.14). Stored row-major in `g_cells`.

## Keeping it in sync

- **CandleSetups** (separate repo `galibuddinahmed-create/CandleSetups`): `PatternsAt`, `EngulfOf`, `IndecisionAt` and their helpers are a port of the engulfing, outside-bar, pin-bar and hanging-man parts of its `Detect()`. If those rules or their defaults change, port the change here. Keep the input names, so settings read the same in both. One departure on the index rows only (1.48): their pip is `PatternPip`'s, not CandleSetups' one quote point.
- **DailyPivots:** the daily bias is its rule, close against `(H + L + C) / 3` of the day before (`DayPP`). If DailyPivots' PP or bias rule changes, change `DayPP` / `DirAt` / the `D` column too. `DayR3S3` is its Fibonacci R3 / S3, the same rule as `Include/DailyPivotHit.mqh` (CSM's and FMM's PIVOT); if that changes, change both.
- **The templates' 200 EMA:** the EMA filter's defaults (200, Exponential, Close, M30) are the white Moving Average in both LTF templates, read on the M30 chart. If Galib changes that line or the chart he reads it on, change `InpEmaPeriod` / `InpEmaTf`.
- **StochDivergence:** the stochastic in `EvalCell` is its Sto Main formula (MT5's Stochastic, Low/High). If StochDivergence's formula changes, port it here. If its default %K / slowing change, change `InpStochK` / `InpStochSlowing` too.
- **CurrencyStrengthMatrix and FxMomentumMatrix_H1 (1.36):** the scanner includes `CurrencyStrengthCore.mqh` and `IndexMomentumCore.mqh` and copies the list rules on top (CSM's `ComputeScanner`; FMM's `SectionOf` and loading rule). Since 1.40 also `CurrencyStrengthExtra.mqh`, unchanged, and CSM 3.00's loop over the 10 currencies. `SES_EXTRA` is a copy of FMM's `FMM_EXTRA` (and CSX's `g_pairsX`): if that pair set changes, change it too.
  - **Math changes** in either include change the scanner's lists with the indicators'. `deploy.ps1` recompiles the scanner too, since its text names both.
  - **By hand:** a change to the list rules or to the indicators' defaults must be copied into `SesCsm` / `SesFmm`. A new input in an include stops the scanner compiling until it's added there.
  - **The check** reads the global variables their `PublishList` writes: keep the names (`CSM_L_`, `FMMH1_L_`, `<PAIR>`, `TIME`), the values (+1 / −1 / 0) and the heartbeat. If FMM's prefix changes, change `GV_FMM` here.
- **FXVolIndex:** busy days read the `FXV_TODAY` / `FXV_TIME` its `Publish` writes (1.01+), and since 1.29 `FXV_UPTO`, `FXV_HN`, `FXV_H<i>`, `FXV_HT<i>` (1.02+). Keep the names, the values (its Today ratio and strip bars, 1.0 = normal, −1 = none; times in GMT) and the heartbeat. After a change to its Today rule, update `research/fxvol_test/fxv_rules.js` and rerun `ses_vol_window.js`.
- **TrendPatternScanner:** the alert rules (`CheckNew`, `IsFresh`, start-up silence), `OpenChart` / `TemplatePath` and the scrollbar come from there. A fix to one usually belongs in both.
- **FxMomentumMatrix:** the pair lookup is a copy of its `Include/FxMomentumMatrix.mqh` functions.
- **IndexMomentumMatrix (1.42):** the index rows use IMM 2.09's defaults: `SES_INDICES` is its `InpSymbols` default, `IMM_TF_PRIM` / `IMM_TF_CONF` its timeframes, and the rest `SesFmm`'s constants (equal to IMM's). If IMM's defaults change, change these. `ResolveIndexRow` copies IMM's `ResolveRow`. The aliases, sessions and daylight saving come from `Include/IndexSessions.mqh`, shared, so a change there reaches the scanner. Since 1.43 TODAY is `Include/IndexCashTrend.mqh`, included unchanged, so a rule change there changes the index alerts too; keep `InpRangeMinutes` (a constant here) equal to IMM's input.
- **Oil (1.50):** the oil rows' names, aliases and session are `Include/IndexSessions.mqh`'s oil entries, shared with IndexMomentumMatrix, IndexMomentumPanel and SesCompanion; SesCompanion's `SES_OIL` copies `SES_OIL`. Their JavaScript copy is `research/ses_test/ses_oil_daily.js` (`ses_variants.js` reads the export with `SES_EXPORT`); if the index rules or the oil session change, change it too and rerun it.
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
| 1.26–1.32 (+ the SMA slope agrees with the daily bias; 1 Nov run, bars older than a timeframe's own cache built from M1) | 23 / 37 | 26 / 37 | 108 (1.25 on the same run: 152) |
| **1.33** (+ stochastic at or beyond 80 / 20, and the signal candle's line past 50; 7 Nov run, 1–23 October, 16.5 trading days) | **23 / 37** | **26 / 37** | **93** (1.26–1.32 on the same run: 103) |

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
- **With the 1.08 alert window** (Tokyo open to London close): 48 a day ([above](#alert-window-inalertwindow-108)).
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
- **One CSM and one FMM per terminal (until 1.35; since 1.36 only for the check):** a second instance writes the same global variables, and removing either deletes them until the other writes again (within 5 s). CSM in "Chart timeframe" mode publishes the list for its chart's timeframe.
- **Lists change during the day:** a pair can leave a list after its signal closed; it alerted if it was on the lists' first update after the close (1.14; before, the update before the close).
- **FMM's RANGE rows count** as listed: they're in UPTRENDS / DOWNTRENDS, only dimmed.
- **Touch on the forming candle:** `touch` can appear and disappear within a candle; signals use closed candles only.
- **Panel width:** with more than 7 timeframes on, rows pass 70 characters and may be cut off at 150% scaling. In 1.44–1.48 the indices' M3 column made 8 by default (78 characters); since 1.49 it is off by default.
- **Old CSM / FMM:** before CSM 2.92 / FMM 1.07 they published nothing, so the lists show `off`. Remove and re-add them, or restart the terminal, if a chart still runs the old build.
- **Saved inputs:** a chart keeps the inputs saved by an earlier version; only new inputs take their defaults. A chart that had 1.02 keeps outside bars **on**, and one that had 1.00–1.03 keeps push **off**. Remove and re-add the indicator (or reset the inputs) to get 1.04's defaults. 1.26 renamed the direction input (`InpDirRule` to `InpDirFrom`) so that charts pick up Both on reload; a chart set by hand to another rule goes to Both too. It worked: Galib's FTMO chart saved `InpDirFrom=2` after reloading. 1.27 renamed the alert start (`InpStartBefore` to `InpStartMinutes`) the same way, so a saved 120 or a hand-set value goes back to 60.
- **Pushes need the PC and the terminal running:** they come from the terminal, not from a server. With the scanner in two terminals, both push.
- **The alert window trusts the PC's clock** (its time zone and time). A wrong PC clock moves the window; the broker's clock doesn't matter.
- **PC sleep:** while the PC sleeps nothing scans and nothing alerts; a signal that closed during the sleep is stale on waking and never alerts. On waking, the lists line may show `loading` for a few seconds. Windows put this PC to sleep after being idle at 23:50 UAE on Friday 23 October, with the market still open. For alerts during the week, set sleep to "Never" while plugged in.
- **Busy minutes:** at the turn of an hour many timeframes close together, so several signals can wait a few pushes. A push can arrive up to a minute after the popup.

## Design decisions

| Decision | Why |
|---|---|
| Direction from both the daily bias and the SMA slope (1.26, Galib's choice) | Galib wants fewer alerts. It removes about 1 in 5 on the replay and none of the trades the lists let through. It splits the forward test, which Galib accepted. The input was renamed so charts that had saved Daily bias load it without a manual step. |
| Mondays off through the alert window, not in Ledger (1.25, Galib's request) | Ledger's setups come only from the alert log, so not writing the line keeps Monday out of Ledger with no change there. Using the window's rule means a Monday signal is also never sent late on Tuesday. |
| Mondays on again under a new input name (1.34, Galib's request) | MT5 keeps a chart's saved inputs, so a changed default alone would have left FTMO's chart03 (`InpNoMonday=true`) with Mondays off. A new name loads the new default there, as `InpStartMinutes` did in 1.26. The forward test gains Monday alerts from 1.34; Tuesday to Friday are unchanged. |
| Trendline break inside the scanner, off as a filter by default (1.24, Galib's choice) | He wants it on the dashboard and in the notifications he already reads, not on a separate indicator. Off by default keeps the same signals alerting during the forward test. |
| Trendline rule read from his own charts (1.24) | The settings were chosen on hand lines read from his screenshots and checked once on later ones, never on trade outcomes, so strong / weak describes the break without claiming to predict the result. |
| New indicator, not a mode of TrendPatternScanner | Different symbols (a fixed 28-pair list, not Market Watch), a different trend (here the daily bias, not TSM), the SMA touch, and a grid instead of a hit list. Separate prefixes let both run together. |
| SMA computed from `CopyRates`, no `iMA` | 28 pairs × 7+ timeframes would be 196+ handles to wait on; 30 closes per cell is cheap and matches MT5's SMA exactly. |
| Direction from the daily bias (1.02–1.25, Galib's choice after the Ledger review) | All 37 trend continuation trades followed it; the SMA slope turned against one of them on a deep pullback. The slope stays as an option (1.00–1.01's rule, Galib's first choice). |
| Bias of each candle's own day, from its close | A signal is judged at its candle, as Galib would have seen DailyPivots' label then, not by today's price. |
| CandleSetups' engulfing rule (Galib's request) | So the scanner agrees with the arrows Galib knows. Ported, not `iCustom`: CandleSetups draws bitmaps and has no buffers to read, and 196 hidden copies would be heavy. |
| Outside bars as triggers: on in 1.02, off since 1.03 (Galib's choices) | Galib tags his triggers "engulfing / outside bar pattern", so 1.02 added CandleSetups' Original outside-bar rule. The replay showed they added no trade, so Galib turned them off. |
| A quiet hour ends the busy day (1.29, Galib's request) | Galib wants the evening's alerts only while the market stays busy. Today is a day-long average and hardly moves after 15:00, so it can't tell when the afternoon fades; the hourly strip can. Once off, it stays off for the day (his words: "turns off for the day"), so one quiet hour isn't followed by alerts in a brief burst after it. Hours are judged when they finish, the same bars he sees in FXVolIndex's strip. |
| Busy days off by default under a new input name (1.35, Galib's choice) | The replay scored alerts after 15:00 London at −0.27R against −0.09R in the window, and the busy days' alerts no better than the rest. A new name loads the new default on charts that saved `InpVolExtend=true`, as for Mondays in 1.34. |
| Busy days carry on to 15:00 New York (1.28, Galib's request) | On a day FXVolIndex calls busier than normal, Galib wants the New York afternoon's signals too. The busy test is FXVolIndex's own Today reading, read from the terminal rather than recomputed, so the panel and the scanner always agree. Without it the window ends as before, so a missing FXVolIndex can't add alerts. The end follows New York's clock (2 hours before its 17:00 close), not London's. |
| Alerts end an hour before the London close (1.17, Galib's rule) | No new trades in the London session's last hour. Kept in London time with its daylight saving, as before, so it's 19:00 UAE in winter and 18:00 in summer, rather than a fixed UAE time. |
| Alerts start before the London open (1.22 an hour, 1.23–1.26 two hours, 1.27 an hour; Galib's requests) | Galib now starts looking for trades before London opens instead of at the Asian open. Kept in London time, like the end, so the window is 07:00–15:00 London all year (11:00–19:00 UAE in winter, 10:00–18:00 in summer). A start and a stop input mirror each other, so either hour can be moved without editing times. |
| Alert window from the Tokyo open to the London close (1.08–1.21, Galib's request) | Galib doesn't trade from the London close to the next Asian open. Session times in each city's own time follow the UK clock change by themselves; fixed UAE hours wouldn't. The broker's DST switch doesn't move it either. On the replay it kept 68 of 113 alerts a day and every one of his trades. |
| EMA filter on the M30 EMA 200, judged at the trigger's close (1.11, Galib's filter) | It is how Galib reads the bigger trend on his M30 chart. Taking the EMA the M30 chart shows at that moment (its forming bar's) means the scanner agrees with what he would have seen when the trigger closed. Computed from bars rather than 28 `iMA` handles, as the SMA is; the seed is gone after 1,000 bars. On the replay it rejected none of his 37 trades and cut 17% of signals, but only 2% of "Either list" alerts: the lists mostly hold back the same pairs already. |
| No signals once the day reached R3 / S3 (1.09, Galib's rule) | The day's move is spent by then. Either level stops both directions, as Galib put it. Judged at each trigger's close, so the grid doesn't rewrite signals that already alerted. On the replay it cut about 18% of signals and 31% of "Either list" alerts, and none of his trades. Fibonacci levels, as his template's DailyPivots and CSM's / FMM's PIVOT. |
| A minute before a list counts as off (1.10, after the false notices of 24 Oct) | Two indicators' timers can't be ordered, and after a sleep the scanner's often runs first. A minute covers the PC waking and CSM / FMM reloading (a few seconds each). A list that's really gone still pauses alerts, a minute later. While a list waits, its alerts wait rather than go out on its old values: after a sleep those can be hours old. |
| No alert window at the weekend (1.10, Galib's request) | The market is closed, so a notice then can only be about the PC or the terminal. Weekdays are taken from the date of each window (Tokyo in 1.10–1.21, London since 1.22), so Monday's window is the week's first and Friday's the last. |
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
| IMM's indices as rows, IMM's momentum as their list, each in its cash session (1.42, Galib's choices) | He asked to add IMM. CSM and FMM don't cover indices, so IMM's momentum stands in for them, by FMM's rule (IMM's arrow at 0.5). Indices move in their cash hours, which mostly fall outside the pairs' 07:00–15:00 London (US 14:30–21:00 London, Asia before 07:00). Rows after the pairs keep the FX block as it was. The timeframe switch in `ImmCalc` is the only way to reuse the core with IMM's timeframes, since MQL5 includes a file once. |
| An index needs IMM's momentum and TODAY to agree (1.43, Galib's choice) | He asked why the scanner didn't use IMM's new TODAY reading, and chose both over TODAY alone. TODAY was his pick in IMM 2.09 for quick cash-hours trend detection: the side to look for his pattern on. With both, an index alerts only in its cash session after its first 30 minutes, and less often than with either alone. The pair wasn't replayed: IMM's two-step test (`research/imm_test/imm_twostep.js`) had TODAY alone and EARLY / RUN, not VALUE ≥ 0.5 with TODAY. |
| M3 for the indices only (1.44, Galib's request) | His reason: indices move differently from FX. A check on Fusion's M1 bars (14 September – 9 October, 10 indices in cash hours against 7 pairs in 07:00–15:00 London; `research/ses_test/tempo_check.js`, not in git) found an index candle covers the same share of its day as an FX candle on the same timeframe (M3 7.5% against 7.2%, M5 9.8% against 9.4%), and the smallest spread in each bar is a median 8% of an index M3 candle's range (E35 36%, HK50 20%). In the 1.42 replay, though, 49% of the index alerts came on M5 against 31% of the FX ones (n=45 against 391). He chose to add it. The pairs' M3 cells stay empty (`CELL_OFF`), so the pairs' signals and alerts don't change; the panel is 8 characters wider. The alert memory is keyed by symbol and timeframe, so the new column doesn't re-alert old signals. Nothing was replayed on M3. |
| EU50, FRA40, E35 and HK50 dropped (1.45, Galib's request) | His choice, made in IndexMomentumMatrix 2.10's default list, which `SES_INDICES` copies (SesCompanion 1.12 follows). In the replays they gave 7 of the 26 index alerts on M5–M30 (1.43, 26 days) and 6 of the 14 on M3 (14 September – 9 October). The pairs, the other indices and the rules don't change. |
| A second look at charts opened from the grid (1.57) | MT5 now and then applies a template to a brand-new chart with two candle colours crossed: on 1 December an AUDCAD M6 chart opened from the grid had red outlines and turquoise bodies on every candle (Bar up and Bear candle swapped), although the template, the saved charts and every other template say turquoise up and red down, and the indicators had all loaded. Nothing in the indicators sets chart colours. Applying the template again restores what the file says, without the scanner knowing the colours itself (MQL5 can't read `Profiles\Templates`). It is checked against the templates' own rule, body = outline per direction, and tried once, so a template with other colours costs at most one extra apply and a log line. The check is a shared include, ready for the other scanners that open charts. |
| JP225 and AUS200 dropped (1.56, Galib's request) | His choice, made in IndexMomentumMatrix 2.12's default list too (`SES_INDICES` copies it; SesCompanion 1.18 and FXVolIndex 1.11 follow). Their cash sessions are in Asian hours, 01:00–08:30 UAE. In Fusion's alert log they gave 7 of the 23 index alerts from 16 November to 1 December (JP225 4, AUS200 3), all between 01:25 and 03:45 UAE; on the 6 July – 19 October replay (`research/ses_test/ses_index_vwap.js`) JP225 gave 5 of 46 and AUS200 none. The pairs, the other indices, oil and the rules don't change. The two stay in `IndexSessions.mqh`, so IndexMomentumPanel still reads their charts. |
| ZAR and MXN removed (1.46, Galib's request) | His choice, made in CurrencyStrengthMatrix 3.11 and FxMomentumMatrix 1.14 too, so the three keep one list of extra pairs. Each extra currency is measured against the 8 alone, so no other pair's list changes. On the 1.41 replay the 4 pairs gave 0.7 alerts a day (USDZAR 12, USDMXN 6, EURMXN 3 in 30 days). |
| XAGUSD added (1.47, Galib's request) | With CurrencyStrengthMatrix 3.20 and FxMomentumMatrix 1.15, so the three keep one list. Only XAGUSD, as asked. XAG is a 3rd extra currency, measured against the 8 alone, so no other pair's list changes. Not tested on exports as the SGD / gold pairs were. |
| USDMXN and EURMXN again (1.53, Galib's request) | He asked how many alerts the four ZAR / MXN pairs would add in London and New York hours (about 1 a day, `research/ses_test/ses_zm_hours.js`), then for the two MXN pairs back in the pairs' own window. With CurrencyStrengthMatrix 3.30 and FxMomentumMatrix 1.16, so the three keep one list. MXN is a 4th extra currency, measured against the 8 alone, so no other pair's list changes. They tested the same as the 28 in FxMomentumMatrix 1.13's test. |
| A candle closing at 15:00 London alerts (1.55, Galib's request) | He asked whether SES alerts at exactly 19:00 UAE; it didn't, because the window is checked when the closed candle is scanned. He wanted those alerts, with the 15-second rule. Judging every alert by its candle's close (BandReversalScanner 1.05) would also move the start; only the end was asked for, so `ClosedAtWindowEnd` covers the end alone and keeps the 15-second limit. About 0.4 alerts a day on the replay. |
| The MXN pairs from the London open (1.54, Galib's request) | His choice: the London open (08:00 London) instead of the Frankfurt open (07:00 London), where the other pairs' window starts. An input of its own rather than a list of per-pair hours, as only these two differ. On the replay (`research/ses_test/ses_zm_hours.js`, Fusion's caches, 21 September – 13 November) the MXN pairs had 1 of their 4 listed setups in 07:00–08:00 London: about 0.24 alerts a day instead of 0.26. MXN alerts from 1.53 between 07:00 and 08:00 London (none on 19 November) are outside 1.54's hours. |
| M3 on the indices off by default (1.49, Galib's request) | His choice, the day after 1.44 turned it on. The input is renamed (`InpM3Indices`, was `InpIndexM3`) so a chart that saved "on" doesn't keep scanning M3; the code for it stays. The title says 7 TF again and the panel is back to 70 characters. |
| Oil as index rows, 08:00 London – 14:30 New York (1.50, Galib's request) | Oil is one instrument priced in dollars, so CSM has nothing to rank it against. IMM's momentum and TODAY measure an instrument on its own and already serve the indices, so nothing new was tuned; on oil they describe trends about as well as on the indices (Oil, above). The session is where oil moves, the London open to the NYMEX settlement; NYMEX hours alone gave almost no setups. Both oils are rows: they move together, but their setups rarely line up. |
| TODAY's VWAP kept (1.52, Galib's choice) | 1.51 dropped the VWAP from the index rows' TODAY on his request, after a replay showed it alone stopped 2 of 79 setups; a day later he asked for the older version back. 1.52 restores 1.50's code rather than flipping 1.51's input, because a chart keeps an input's saved value: with the input gone, every chart is on the same rule. |
| A pip of 0.01% of the close on the index rows (1.48, Galib's request) | A JPN225 M3 SELL on 16 November (06:03 server time) passed every rule but the engulfing: the 06:00 candle was a 2.5-point red doji, and the engulfing candle, opening at its close, has to reach its open. CandleSetups' 2-pip tolerance forgives a doji of up to 2 pips on a pair, but on a 2-digit index quote it was 0.02 points. In price terms a pip is 0.006–0.015% on the pairs, so 0.01% keeps the same slack; it is still tighter in candle sizes (12 points is 15% of that bar's 80-point ATR). On Fusion's cached bars (`research/ses_test/ses_index_daily.js` with `SES_INDEX_PIP=0` against the default; not in git) the index setups on M5–M30, 2–16 November, went from 121 to 206, and those in cash hours with IMM's momentum that way from 12 to 22; on M3, 6–16 November, from 4 to 10. TODAY wasn't applied (no 1-minute bars for most indices), so fewer reach an alert. The pairs don't change. |
| SGD pairs and gold as rows, with their lists (1.40, Galib's request) | CSM 3.00 and FMM 1.12 added them, and he wanted the scanner to follow. Including `CurrencyStrengthExtra.mqh` unchanged keeps the SGD / XAU values the indicator's. SGD and XAU never move the 8's strengths, so the 28 pairs' lists and signals are as before; only rows are added. The rules aren't tuned for them. |
| Eligible pairs on the lists line (1.38 in the header, Galib's request; on the lists line since 1.39, also his choice) | He wanted to see how many pairs can alert. BandReversalScanner 1.01 shows it at the start of its lists line, so 1.39 does the same, with the same words and tooltip, and the header has pairs × timeframes again. The line stays under 70 characters (70 when paused). Eligible goes by the lists alone, the same rule as the bright names; the daily bias, EMA and R3 / S3 can still stop a signal on an eligible pair, and the `D` column shows those. |
| `ready` / `loading` and `(built in)` on the lists line (1.37) | With the lists built in, 1.36's `CSM live | FMM live` read as if the two indicators were running; Galib asked why it still said live. The words now describe the built-in lists. |
| Lists built in with the indicators' own include files (1.36, Galib's request) | He wants the scanner to work alone. Including the two math files unchanged keeps the lists the indicators' by construction, where a copy could drift; namespaces let both files live in one program. The list rules on top are a few lines, copied; the live check against the indicators catches a slip. |
| Lists via global variables written by CSM and FMM (1.00–1.35) | Galib keeps both open. Recomputing their lists here would need their inputs copied and kept equal; reading their panels' text would break with any layout change. A heartbeat shows when one isn't running. |
| Both lists by default (1.12, Galib's choice; Either list 1.00–1.11) | Galib first chose Either for more alerts. In his trading hours the replay gave Either about 48 alerts a day and Both about 29, so he switched to Both. It still alerts on 23 of the 27 trades the scanner catches; the other 4 had FMM just under its gate. Either is one input away. |
| Alerts pause when no list is usable | In list mode an alert means "on the list"; alerting on everything because a list went missing would break that. The header and one popup say so. |
| Grid of every pair (Galib's choice) | Shows where pullbacks are building (`touch`) before a signal, not only finished signals. |
| Stochastic filter (1.01, Galib's request) | Only pullbacks that pushed StochDivergence's blue line to overbought (SELL) / oversold (BUY). Recomputed, not `iCustom`: 196 hidden StochDivergence copies would each draw lines and alert, and the formula needs only 7 bars. |
| Stochastic window = the touch window, 3 candles (Galib's choice) | Ties the stochastic extreme to the same pullback as the SMA touch. |
| Signal candle past 50, at or beyond 80 / 20 (1.33, Galib's choice) | Galib's rule (7 November): the engulfing candle's own line must still be above 50 for a SELL, below 50 for a BUY, and a line exactly on 80 / 20 counts. It was checked on his trades and alerts before release, not tuned on them ([above](#at-or-beyond-and-the-signal-candle-past-50-133)). |
| Triggers failing the stochastic are hidden (Galib's choice) | The grid then shows only full setups. Grey stays for "on no list". |
| `touch` needs the direction and the stochastic too (1.01) | `touch` means "a trigger now would signal". Without them it would light up on pullbacks that can't signal. |

## Testing a change

There is no way to run MT5 from a script, so test on a chart after deploying.

1. `deploy.ps1` ends with `0 errors, 0 warnings` in every terminal.
2. Add the scanner to any chart; CurrencyStrengthMatrix and FxMomentumMatrix_H1 don't need to run (1.36). Within seconds the grid shows 28 pairs × 7 timeframes, `··` clears, and the lists line shows `CSM ready | FMM ready` (`loading` for a few seconds while H4 / H2 load). The lists line's `Eligible: n/28 pairs, on both lists` equals the number of bright pair names (with Both, the rows whose `C` and `F` show the same arrow), and its tooltip names them, each `(BUY only)` / `(SELL only)`; `?/28` while loading (1.39).
3. With CSM and FMM open too: the `C` column matches CSM's POTENTIAL TRADES (▲ for BUY rows, ▼ for SELL rows); the `F` column matches FMM's UPTRENDS / DOWNTRENDS.
   - **Experts log:** it says the scanner is checking against them.
   - **Lists tooltip:** it counts the comparisons, with `none differed`.
   - **A difference:** a `list check:` line names the pair, with its numbers (expected only for a value right at the line).
   - **M3 (1.44, off by default since 1.49):** with "Scan M3 on the indices only" on, an M3 column sits before M5. The pairs' M3 cells are empty and dim, with a tooltip saying why; clicking one opens the pair on M5. The index rows fill it as the other columns. The title says 8 TF. With "Scan M3" on, the pairs fill it too.
   - **Oil (1.50):** on Fusion, XTIUSD and XBRUSD rows come after the indices (FTMO: USOIL.cash and UKOIL.cash). The name tooltip says "oil" and "session NY 03:00-14:30"; `F` / `C` follow IMM's momentum and TODAY; outside 08:00 London – 14:30 New York they don't alert. With "Add oil" off, the rows are gone.
   - **Index pip (1.48):** on Fusion, JPN225 M3 shows a SELL at 06:03 on 16 November (with `InpIndexPipPct` 0 it doesn't). A pair's cells don't change.
   - **Indices (1.42):** Fusion shows 6 index rows after the pairs (since 1.56; 8 in 1.45–1.55), then the 2 oil rows. With IndexMomentumMatrix open, each index's `F` arrow and tooltip VALUE match it. US500's name tooltip says closed before 09:30 New York and open after. An index signal in its session alerts with `IMM up/down`; outside it, it only shows. Clicking an index cell opens the index template. Since 1.43 each index's `C` mark matches IMM's TODAY column (▲ for `↑ UP`, ▼ for `↓ DOWN`, `?` for `wait`, `-` for `·`). An alert needs `C` and `F` the same way, and popups end `IMM up +0.62, TODAY UP`.
   - **Window end (1.55):** a pair signal on a candle that closes at 15:00 London (19:00 UAE in winter) alerts at about 19:00:01 local, and is in the alert log with that time. The info line's tooltip says "A candle that closes at the window's end still alerts, within 15 s of its close".
   - **MXN start (1.54):** USDMXN's name tooltip says "alerts from the London open (08:00 London), not before", and the info line's tooltip says when they start. An MXN signal closing between 07:00 and 08:00 London shows in the grid but doesn't alert.
   - **SGD / gold (1.40), XAGUSD (1.47), MXN (1.53):** on Fusion the grid has 41 pair rows (FTMO 34: USDSGD, the gold pairs, XAGUSD and USDMXN; 42 / 34 with ZAR / MXN in 1.41–1.45), and the Experts log names any extra pair the broker lacks. With CSM 3.00+ and FMM 1.12+ open, those rows' `C` / `F` match their lists, and the hourly check counts them.
4. Hover a cell: the tooltip names the template. Click a cell whose `C` mark agrees with its direction: the chart opens with CSM's template (PairStrengthSpread top-right). Click one where only `F` agrees: FMM's template (FxMomentumPanel). Either way it opens on that timeframe with Bollinger Bands (20) and DailyPivots. The `D` column matches DailyPivots' "Daily bias" label, and its tooltip's PP matches the PP line. Candles marked `touch` / `BUY n` reached the middle line as described, on the BUY side of the PP (SELL: below). Add CandleSetups (default inputs): each BUY / SELL candle carries its yellow EB or white OB arrow.
5. On the same chart, with StochDivergence (5,3,3) on it: for each BUY, the blue line was at or below 20 on the trigger candle or one of the 2 before it; for each SELL, at or above 80. On the trigger candle itself it was below 50 for a BUY, above 50 for a SELL (1.33; the tooltip's second figure). The cell tooltip's `stoch` value is the Data Window's Sto Main on one of those 3 candles (the lowest for a BUY, the highest for a SELL), rounded. Turn the stochastic filter off: more BUY / SELL appear, and the header loses `+ STO 20/80`.
   - **Close rule:** draw a Fibonacci on a BUY candle from its low to its high (SELL: high to low). The close is at or beyond the 78.6% line, and the tooltip's "closed at n% of its range" matches. Set the close level to 0: more BUY / SELL appear.
   - **Bollinger rule:** no BUY / SELL candle touches both the middle band and an outer band. Turn the rule off: a few more appear, and those do.
   - **3- / 4-candle engulfing:** a tooltip that says "engulfing after 1 / 2 indecision candles" has CandleSetups pin bars / hanging men (with CandleSetups set to `PB_ClearPips` 0) between an opposite-colour candle and the engulfing, which engulfs that first candle.
   - **EMA filter:** open an M30 chart of a BUY / SELL pair. Its white Moving Average is the M30 EMA 200, and the signal candle's close (on its own timeframe) was above it for a BUY, below for a SELL. The cell tooltip's EMA value matches the Data Window's Moving Average on the M30 bar that was forming then, to within a few points. Hover `D`: it gives the EMA now; where it says "no BUYs now" / "no SELLs now", the D mark is grey and no `touch` shows. Turn "BUY only if the trigger closes above the EMA..." off: signals on the wrong side appear.
   - **Pivot stop:** on a pair whose day has reached DailyPivots' R3 or S3 line (Fibonacci), the `D` mark is grey and its tooltip says "hit today" with the same R3 / S3 as the chart's labels. No `touch` and no BUY / SELL after the candle that reached the line; a BUY / SELL from before it stays. Turn "No signals once the day's high reached R3..." off: the later ones appear.
6. With the default Both, cells with no setup show ▲ / ▼ / ─, and a signal's tooltip reads `below PP 1.16600, SMA falling`. Set "BUY / SELL direction from" to Daily bias: those cells show `·` (1.02–1.25's behaviour). Turn "Outside bars count as triggers" on: outside bars signal too, named in the tooltip and alert. Set the touch tolerance to 0: only candles that reach the middle line count.
7. Remove CSM and FMM (1.36): nothing changes. The lists line still shows `CSM ready | FMM ready`, the `C` / `F` columns keep their marks, and alerts carry on; only the lists tooltip's comparison counts stop growing. Reload the scanner: `loading` and a grey `?` in `C` / `F` for a few seconds, and no popup. (Until 1.35, removing FMM showed `FMM wait`, then `FMM off` and, with Both, `PAUSED` and one popup.)
   - **Sleep:** put the PC to sleep for a few minutes and wake it: the lists line may show `loading` for a few seconds, and no "paused / resumed" popup or push comes.
8. When an allowed BUY / SELL candle closes, one popup appears within the rescan interval, and a push reaches the phone's MT5 app (Messages) within about a minute. Reloading the indicator doesn't repeat either. At the weekend nothing alerts.
   - **Alert window:** in UAE time the info line shows `quiet till 11:00` before 11:00 and `alerts till 19:00` from 11:00 to 19:00 (UK winter time; 10:00 / 18:00 in UK summer time, 1.27), then `quiet till 11:00` again. A BUY / SELL that closes in the quiet hours shows on the grid but gives no popup or push, and nothing fires at 11:00. Turn the window off: it alerts at any hour.
   - **Busy days off (1.35):** at 19:00 UAE (UK winter time) the info line says `quiet till 11:00`, and nothing alerts after it, whatever FXVolIndex says. The info tooltip has no busy-day sentence.
   - **Busy days (1.28; turn "Busy days" on to check):** with FXVolIndex on a chart in the same terminal, F3 shows `FXV_TODAY` (its Today tooltip's figure) and `FXV_TIME` updating every second. Hover the info line: the tooltip gives Today now. At 19:00 UAE (UK winter time) the info line says `busy day: alerts till 00:00` when Today is above 1.00, else `not busy: quiet till 11:00`. Remove FXVolIndex: within 30 s it says `no FXVolIndex`, and nothing alerts after 19:00. F3 also shows `FXV_HN` and, for each finished hour, `FXV_H<i>` equal to that bar's tooltip figure (1.29). After the first strip bar from 15:00 London (19:00 UAE in UK winter time) at 1.00 or below, the info line says `cooled off: quiet till 11:00` for the rest of the day, even if later hours are busy.
   - **Timing (1.14–1.16):** alerts come 1–3 s after the candle close (compare the CSV's `logged_pc` with the candle's close). A pair that joins the lists more than 15 s after its close gives no popup or push, and its CSV line says `late`.
   - **Weekend:** after Friday's window and at the weekend the info line shows `quiet till Mon 11:00`; the tooltip says `next Mon 11:00-19:00`. Nothing is pushed until Monday 11:00 UAE. With "Alerts on Mondays" off (1.25–1.33's default): `quiet till Tue 11:00` all through Monday, and nothing until Tuesday 11:00.
   - **Mondays (1.34):** on a chart that had 1.33, Inputs shows "Alerts on Mondays too" on, and on Monday a BUY / SELL in 11:00–19:00 UAE gives a popup, a push and an alert-log line.
   - In a terminal without notifications set up: one popup explains the fix, and the info line shows `PUSH NOT SET UP`. After setting it up (Tools > Options > Notifications, Test), the info line shows `push on` within a scan.
9. Set "Alert only for pairs listed by" to All pairs: nothing is grey for list reasons, and the lists line says the lists are ignored.
10. Make the chart short: a scrollbar appears; the wheel, the arrows and the track scroll; the chart doesn't scroll while the mouse is over the panel; a click still opens the pair shown.
11. The Experts log prints the BUY / SELL list when it changes, with `(not on the lists)` where the mode wouldn't alert.
   - **Alert log:** after the next alert, `Common\Files\SmaEngulfScanner\FusionMarkets-Demo_alerts.csv` has a line for it with the same pair, timeframe and side; its `alert_utc` is the popup's time minus 4 hours. A grey (not on the lists) signal or one in the quiet hours adds no line. Reloading the scanner doesn't add a second line.
   - **Ledger link (1.21):** with Ledger 1.10+ running, the info line ends with `Ledger OK` within 10 s, and Ledger's sidebar shows `Scanner 1.21 · live` (`SMA engulf · live` since Ledger 1.17, which also reads BandReversalScanner). An alert appears on Ledger's Rejected trades within a second or two. Quit Ledger: `LEDGER OFF` (orange) within about a minute. `FusionMarkets-Demo_scanner.json`, beside the alert log, is rewritten every 10 s.
12. After a rule change, update and rerun `research/ses_test/ses_replay.js`, `ses_variants.js` and `ses_lists.js` and compare with the tables above.
