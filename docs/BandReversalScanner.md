# BandReversalScanner: design and maintenance notes

Everything needed to change this indicator safely: what it does, how each part works, why it works that way, and what to test. User-facing basics are in the [README](../README.md#bandreversalscanner). Version history is in [CHANGELOG.md](../CHANGELOG.md).

Current version: **1.06** (`#property version` and `BRS_VERSION` in `BandReversalScanner.mq5`; keep them equal, as the heartbeat tells Ledger which copy runs). Object / global-variable prefix `BRS_`.

## Purpose

SmaEngulfScanner (SES) looks for trend continuations: a pullback to the 20 SMA, then an engulfing back with the trend, on pairs that CSM and FMM both list that way. Galib asked for the opposite, for **reversals in the Asian session** (11 November 2026): "instead of touch of 20 sma, i want candle close outside outer bb then the engulfing candle, i want the bb to be wide and i want the pair that isnt in both csm and fmm list."

For a SELL (a BUY is the mirror):

1. a candle closes **above the upper Bollinger Band** (20, 2) while the bands are **wide**;
2. the next candle is a **bearish engulfing** of it (or the engulfing comes 1–2 pin bars / hanging men later) that hasn't already reached the middle band from the upper one;
3. StochDivergence's blue line reached **80** around it and is still above 50 on the engulfing candle;
4. the pair is on **neither** CurrencyStrengthMatrix's nor FxMomentumMatrix_H1's list;
5. the engulfing closes between the **Asia (Tokyo) open and an hour before the Frankfurt open**, or (1.06) between the **London close and an hour before the New York rollover** (`InpAlertWindow`, off in 1.03 only; `InpLateWindow`).

It is a separate indicator, not a mode of SES. SES's rules are frozen for Galib's forward test, and SES is already 3,720 lines.

Decisions Galib made (2026-11-11):

| Decision | Choice |
|---|---|
| Which candle closes outside | the **engulfed candle**. In a 3- / 4-candle engulfing, it or one of the indecision candles after it, so any candle from the engulfed one to the one before the engulfing. |
| Wide bands | the band width (upper − lower) at that candle is at least `InpWideX` × its own average over the `InpWideBars` (100) candles before it: wider than usual for that chart. Galib picked this over a width in ATR or in pips, and 1.5× from the replay's alert counts (below) over 1.25×. |
| Lists | **on neither list** by default: CSM and FMM both leave the pair out, either way. "Not on both lists", "Not on both lists the other way" and "All pairs" are options (`InpListRule`). |
| Alert window | 1.00–1.02: 09:00 Tokyo (the Asian open, as SES 1.08–1.21 used it) to 07:00 Frankfurt time (an hour before its 08:00 open), Monday to Friday. 1.03 turned it off by default (Galib's choice, 11 Nov, after an EURUSD M5 BUY closed at 10:15 UAE, 15 minutes after the window, and didn't alert). **1.04 turned it back on** (Galib's choice, the same day): fading a close outside the band suits the quiet Asian hours, while at the Frankfurt and London opens and around US data it more often starts a move (inference, no outcomes). |
| Late window (1.06, 12 Nov) | a second window, **on by default** (`InpLateWindow`): 16:00 London (the London close) to 16:00 New York, an hour before the 17:00 rollover. Galib asked whether it was a good idea as an addition. Claude's view (inference, frequency only): the same quiet-market logic as Asia, after the big London players have left, and different pairs (USD and CHF lead); but its wide bands come mostly with news, and over a quarter of its replay alerts came on two Fed afternoons. Galib's choice: add it, on. The Asian window is unchanged. |
| Kept from SES | the stochastic 80 / 20 with the engulfing candle past 50, the close at or beyond 78.6% of its range, and the 3- / 4-candle engulfing |
| Bollinger rule (kept on Galib's second answer) | an engulfing that touches the middle band and an outer band is invalid, as in SES (`InpBandRule`). Galib trades mostly mean-reverting pairs in the Asian session that run to the outer end of their range and are then more likely to come back to the mean. The middle band is the target, so an engulfing that has already reached it has no move left. 1.00's first draft dropped it. |
| Dropped from SES | the direction rule (daily bias and SMA slope), the SMA touch, closing on the trade side of the SMA, the R3 / S3 stop, the M30 EMA 200. Galib's answer. |

Also dropped (Claude's choices, each easy to bring back):
- **Busy days / FXVolIndex:** they belonged to SES's London window.
- **The Ledger link:** dropped in 1.00, back in 1.02 (Galib asked for Ledger to pick up these alerts as it does SES's). See [Ledger link](#ledger-link-linktick-writestatus-readledger-102).
- **The check against the running CSM / FMM:** the lists are SES's code, which SES already checks.

Kept as information only: the **trendline break** (`TlBreakAt`, `InpTlOnly` off). Most of Galib's reversal trades in Ledger carry the "short term trendline break" tag. SES's rule was tuned on his hand lines, reversals included (`research/tlb_test/`). It never adds or removes a signal.

**Galib's reversal trades in Ledger:**
- **What there is:** 13 FX "reversal pattern" decisions to 5 November, most tagged "bounce from outside bollinger bands" and "stochastics above 80 for shorts or below 20 for longs for trend reversal trades". The stochastic tag's name says it is his reversal rule.
- **Why none were replayed:** all 13 are on H1–H12, and none is an M5–M30 entry inside this window, so there are no trades to check the scanner against (not enough data).

## How a scan works

```
OnInit ──> pairs resolved, lists set up, first scan after 1 s
OnTimer ─> Scan() ─> DrawPanel() ─> set next timer
             │
             ├─ UpdateLists()                          CSM's and FMM's lists, built here
             ├─ for each pair found, each timeframe turned on
             │    ├─ CopyRates(shift 0 .. BarsNeeded-1)   128 bars with the defaults
             │    ├─ EvalCell()                        bands, width, stochastic, newest signal, its trendline break, band state
             │    ├─ CheckNew()                        signal on the last closed candle, allowed by the lists
             │    └─ LogAlert()                        each alert to the alert CSV
             ├─ CheckPause()                           popup when a list has been off for a minute
             ├─ SendAlerts()                           popup per signal
             ├─ SendPushes()                           one combined push
             └─ PrintSignals()                         Experts log, only when the signals change
```

The timer is SES's: every second in the first 15 seconds of each minute (`CLOSE_SECONDS`), otherwise every `InpRescanSeconds` (5), and every 5 s while history loads.

## Rules (`EvalCell`, `SignalAt`, `BandCloseAt`, `WideRatio`)

For a closed candle `i`, SELL first, then BUY:

| Part | Rule |
|---|---|
| Bands | as MT5's Bollinger Bands: middle = SMA of the last `InpMAPeriod` (20) closes, upper / lower = middle ± `InpBandDev` (2) standard deviations of those closes (population, as MT5). No indicator handles. |
| Width ratio | `WideRatio(width, j)`: width at candle `j` over the plain average of the widths of the `InpWideBars` (100) candles before `j` (not including it). 0 when there aren't enough bars. |
| Trigger | SES's `TriggerAt`: CandleSetups' engulfing of candle `i − 1` (Original rule, SES's inputs and defaults), or an engulfing of the opposite-colour candle 1–2 (`InpMaxMiddle`) back with only pin bars / hanging men between (`IndecisionAt`). Outside bars only with `InpOutsideTrigger` (off). |
| Close outside | `BandCloseAt`: some candle `j` from the engulfed candle (`i − mid − 1`) to `i − 1` closed above the upper band (SELL) / below the lower band (BUY), strictly, and its width ratio is at least `InpWideX` (0 = any width). The oldest such candle is reported. |
| Close in its range | `ClosePct(r[i], dir)` at or beyond `InpCloseFib` (78.6). 0 = off. |
| Bollinger rule | with `InpBandRule` (on): invalid if candle `i` touches the middle band (`low ≤ SMA ≤ high`) and the upper or lower band (`high ≥ SMA + dev` or `low ≤ SMA − dev`). SES's `BandInvalid`, copied unchanged. |
| Stochastic | SES 1.33's `StochReached`: StochDivergence's Sto Main (5,3,3) at or above `InpStochHigh` (80) for a SELL / at or below `InpStochLow` (20) for a BUY on candle `i` or the candles before it (`max(InpStochBars, pattern length)`), and candle `i`'s own line above / below `InpStochMid` (50). |

- **Order:** SELL is tried first, so a candle that is both shows the SELL.
- **Which reading of a pattern:** `TriggerAt` returns the 2-candle engulfing when there is one, so a 3-candle reading of the same candle isn't tried if the 2-candle one has no close outside. This is SES's order, kept unchanged.

What each cell shows, the first match wins:

| State | Text | When |
|---|---|---|
| `CELL_SIGNAL` | `BUY` / `SELL`, `+` / `~` for a strong / weak trendline break, `n` from the second candle on | the newest signal among the last `InpShowBars` (5) closed candles |
| `CELL_BAND` | `▼ band` / `▲ band` | an engulfing on the forming candle would count. The engulfed candle `b` is the last closed one, or 1–2 back (opposite colour, with only indecision candles since). It or a later candle closed outside a wide band. The stochastic reached its level (window up to the forming candle) and the forming candle's line is past 50. The forming candle is used only for this display. |
| `CELL_NONE` | `·` | no setup |
| `CELL_LOADING` | `··` | no history yet |
| `CELL_NA` | `n/a` | pair not at this broker |

- **Grey:** cells the list rule wouldn't alert on are grey, and so is the pair's name when neither direction may alert.
- **Tooltips:** the band close (which candle, the band level, the width ratio), the stochastic, the close %, the trendline break, the bands and stochastic now, and what the lists say.

### Bars (`BarsNeeded`)

The oldest signal candle checked (shift `InpShowBars`) looks back `InpMaxMiddle + 1` candles for the close outside. Its width average needs `InpWideBars` widths before it, each over `InpMAPeriod` closes: `InpShowBars + InpMaxMiddle + 1 + InpWideBars + InpMAPeriod` = 128 with the defaults. The stochastic, indecision candles and trendline break need less. That is about 25,000 bars copied per scan for 28 pairs × 7 timeframes, from the terminal's own cache. SES copies 30 per cell.

## Lists (`UpdateLists`, `Allowed`, `ListState`, `ListsPaused`, `CheckPause`)

The lists are built exactly as in SES 1.36:
- **The code:** `Include/CurrencyStrengthCore.mqh` and `Include/IndexMomentumCore.mqh`, included unchanged, each in its own namespace (`BrsCsm`, `BrsFmm`).
- **The settings:** constants equal to CSM 2.93's and FMM_H1 1.11's defaults.
- **The list rules:** CSM's `ComputeScanner` and FMM's `SectionOf`, copied.

A math change in either include changes these lists with the indicators' and SES's.

| `InpListRule` | Allowed when |
|---|---|
| All pairs | always |
| **On neither list** (default) | CSM and FMM both have the pair at 0 |
| Not on both lists | at least one has it at 0 |
| Not on both lists the other way | not both against the trade: a SELL is out when both have the pair as a buy / uptrend, a BUY when both have it as a sell / downtrend |

- **Not built yet:** every rule but "All pairs" needs both lists built. Until then nothing is allowed. A signal waits while its candle is fresh and the 15-second limit allows.
- **Loading, off, paused:** a list that isn't built counts as `loading` for a minute (`LIST_GRACE`), then `off`, and the lists line says `PAUSED` with one popup (SES's rule, both lists needed).
- **Lists line (1.01, Galib's request):** `Eligible: 15/28 pairs, on neither list  |  CSM ready  |  FMM ready` (`ListsLine`, `EligibleCount`, `RuleShort`). 1.00 read `Alerts: pairs on neither list (built in)  |  ...`.
  - **The count:** pairs found at the broker that the rule lets alert now, at least one way, of the pairs listed. It is the same test that greys a pair's name.
  - **While a list loads:** `?/28`.
  - **Tooltip:** names them (`EligibleText`); with "Not on both lists the other way" it marks pairs allowed one way only (`EURUSD (BUY only)`). Under that rule nearly every pair counts, since a pair both lists call a trend may still alert with it.
  - **"All pairs":** the line keeps `Alerts: all pairs (CSM / FMM lists ignored)`.
  - **Width:** 66 characters (70 while both lists say `loading`).
  - **On the replay** (`research/brs_test/eligible_count.js`, every half hour of the window, 34 weekdays, 15 September – 30 October): on neither list 15.8 pairs on average (quartiles 13 / 16 / 18, lowest 8, highest 24), about the same at every hour; not on both lists 21.6.
- **The `C` / `F` columns** show `▲` / `▼` / `·` per list, `?` while it isn't built.

**Why "neither" (inference):** on the replay, 603 of the 2,406 candidates in the window were on both lists. 488 of those were against the trade: fading a move both lists call a trend. "Neither" also drops the 471 on one list.

## Alerts (`CheckNew`, `IsFresh`, `SendAlerts`, `SendPushes`)

SES's conditions, unchanged: the signal is on the last closed candle, the lists allow it (`Notifies`, after a list build newer than when the candle was first seen closed), the candle is fresh, it hasn't alerted before (`BRS_A_<symbol>_<tf>` holds the last candle alerted), not start-up silence, the candle closed inside an alert window, both ends included (`InpAlertWindow`, on; off in 1.03 only; `CloseInWindow` since 1.05; the late window since 1.06), and within `InpAlertWithin` (15) seconds of the close.

- **Popup:** `Band reversal: M15 EURUSD SELL | engulfing after a close above the upper band (1.8x wide), stoch 86 | trendline weak | on neither list`.
- **Push:** `EURUSD M15 SELL (band 1.8x, sto 86, TL weak, no lists)` behind `Band rev:`, queued as SES's (10 a minute, several per push).
  - **Sharing MT5's limit:** with SES on the same terminal, the two share that limit. Their windows don't overlap: the Asian one ends at 07:00 Frankfurt = 06:00 London, SES starts at 07:00 London and stops at 15:00 London, and the late one starts at 16:00 London. With the windows off (1.03's default), both alert during SES's 07:00–15:00 London, about 18 of this scanner's a day on the replay (below).
- **Experts log:** every BUY / SELL in the grid when the list changes, with `(lists: no alert)` where the rule says no.

### Alert windows (`WindowOn`, `NextWindow`, `InAlertWindow`, `WindowState`)

**On by default** (`InpAlertWindow`), as in 1.00–1.02. 1.03 had it off (renamed `InpSessionOnly`); 1.04 renamed it back, so a chart that saved 1.03's "off" loads "on". A chart set by hand goes to on too. Off, alerts go out at any hour, Mondays included unless `InpMondays` is off, and the info line says `alerts any hour` (1.03).

Two windows (`WindowOn`'s `w`): the Asian one (`w` 0, below) and, since 1.06, the late one (`w` 1, [Late window](#late-window-106-inplatewindow)). `NextWindow` returns, of the windows not yet over, the one opening first, so the info line and `CloseInWindow` work across both.

**The Asian window:** from `InpAsiaOpen` (09:00) Tokyo time to `InpFrankfurtOpen` (08:00) − `InpStopBefore` (60) Frankfurt time, Monday to Friday (`InpMondays` on).
- **Clocks:** Tokyo is GMT+9 all year. Frankfurt is GMT+1, or GMT+2 from the last Sunday of March to the last Sunday of October (IndexSessions' `ZoneOffsetSec(Z_EU)` / `EuDst`).
- **In GMT:** 00:00–06:00 in European winter, 00:00–05:00 in summer.
- **In UAE time:** 04:00–10:00 on weekdays from 26 October 2026 to 26 March 2027, 04:00–09:00 while Europe is on summer time.
- **The window's date:** a window belongs to its Tokyo date (`day` in `WindowOn`), which with 09:00 Tokyo is also its GMT date. Monday's window opens Monday 00:00 GMT.
- **Worked out from the PC's clock** (`TimeGMT`), so the broker's own DST switch doesn't move it.
- **Judged by the candle's close (1.05, Galib's request):** `CheckNew` asks `CloseInWindow` whether the candle closed in a window, both ends included. The close is converted from server time with `ServerToGmt`. So the candles closing at 09:00 Tokyo and at 07:00 Frankfurt both alert.
  - **Up to 1.04** it asked `InAlertWindow` about the clock at the check, a few seconds after the close. The 09:00 Tokyo close alerted, but the 07:00 Frankfurt close was checked just after the window shut and counted as quiet hours.
  - **The info line** still goes by the clock, so at 10:00:05 it can say `quiet till 04:00` while the 10:00 candle alerts.
- **Outside the windows:** the grid still shows everything, and a signal outside is recorded as alerted, so it doesn't fire when a window opens. The info line says `alerts till 10:00` or `quiet till 20:00` (`quiet till Mon 04:00` after Friday's late window), on the PC's clock. Its tooltip names the current or next window and the one after it (`now Tue 04:00-10:00, then Tue 20:00-01:00`).
- **Checked** with a JavaScript copy of `WindowOn` / `NextWindow` / `QuietTill` / `WindowState` (`research/brs_test/window_check.js`) at 17 times with the late window off, all as expected:
  - Tuesday 10 Nov 03:59 / 04:00 / 09:59 / 10:00 UAE;
  - Friday 13 Nov after the window (`quiet till Mon 04:00`, `Tue` with Mondays off), the weekend, Monday 16 Nov;
  - Friday 23 Oct (summer, to 09:00), Monday 26 Oct (winter, to 10:00);
  - Friday 26 Mar 2027, Monday 29 Mar 2027 (summer again, to 09:00), Tuesday 30 Mar 2027.
- **`CloseInWindow` checked** (1.05, the same script) at 16 candle closes, all as expected:
  - Tuesday 10 Nov 03:55 / 04:00 / 09:55 / 10:00 / 10:05 UAE, and Friday 13 Nov 10:00 / 10:05;
  - Monday 16 Nov 03:55 / 04:00, with Mondays on and off;
  - Friday 23 Oct 09:00 / 09:05 (summer), Monday 26 Oct 10:00, Monday 29 Mar 2027 09:00 / 09:30.

### Late window (1.06, `InpLateWindow`)

**On by default.** From `InpLondonClose` (16:00) London time to `InpRollover` (17:00) − `InpLateStopBefore` (60) New York time, Monday to Friday (Tuesday to Friday with `InpMondays` off). Only with `InpAlertWindow` on; off, alerts go out at any hour anyway.
- **Why it stops an hour before the rollover:** at 17:00 New York spreads widen and bid candles poke outside the bands. On the replay the rollover hour (closes 17:00–18:00 New York) had 1.0 alert a day on weekdays at 1.50, on neither list. The hour before it had 0.3.
- **Clocks:** London is GMT, or GMT+1 from the last Sunday of March to the last Sunday of October (`ZoneOffsetSec(Z_LON)`, the same dates as Frankfurt). New York is GMT−5, or GMT−4 from the second Sunday of March to the first Sunday of November (`Z_NY` / `UsDst`).
- **In GMT and UAE time:**

  | When | GMT | UAE |
  |---|---|---|
  | Winter (2 Nov 2026 – 12 Mar 2027) | 16:00–21:00 | 20:00–01:00 |
  | Summer (from 29 Mar 2027) | 15:00–20:00 | 19:00–00:00 |
  | New York on summer time, London not (26–30 Oct 2026, 15–26 Mar 2027) | 16:00–20:00 | 20:00–00:00 |

- **The window's date** is its GMT date, the same as its London and New York date. Friday's ends an hour before the weekly close.
- **Both ends count**, as in the Asian window: the candles closing at 16:00 London and at 16:00 New York alert (`CloseInWindow`).
- **The alert log** has no window column: an alert's time (`alert_utc`) tells which window it came from.
- **Checked** (`window_check.js`) at 21 more times and 18 more candle closes, all as expected:
  - Tuesday 10 Nov 19:59 / 20:00 / 00:59 / 01:00 UAE, Friday 13 Nov after each window, Saturday 01:00 (`quiet till Mon 04:00`, `Tue` with Mondays off), Monday 16 Nov 20:30 with Mondays off (no window);
  - Friday 23 Oct (summer, 19:00–00:00), Tuesday 27 Oct (20:00–00:00), 12 and 16 Mar 2027 (01:00, then 00:00), 30 Mar 2027 (19:00–00:00);
  - candle closes on each edge and 5 minutes past it, in winter, summer and the October week.
  - **Against the replay:** `CloseInWindow`'s copy and the replay's windows (`brs_replay.js`'s `inWindow` / `inLate`, written apart) agree at every 5-minute close from 1 September 2026 to 30 April 2027 (69,696).

### Alert log (`LogAlert`)

`Common\Files\BandReversalScanner\<trade server>_alerts.csv`, appended to, opened and closed per line (readable while MT5 runs).

| Column | What |
|---|---|
| `alert_id` | `PAIR-TF-yyyymmddhhmm`, the signal candle's open in UTC (SES's format) |
| `alert_utc`, `alert_pc`, `candle_open_utc` | as SES |
| `pair`, `symbol`, `tf`, `side`, `trigger` | as SES |
| `close`, `high`, `low`, `close_pct` | the engulfing candle |
| `band` | the band the candle before closed beyond (upper for a SELL) |
| `width_x` | the bands' width there over its 100-candle average |
| `stoch` | the stochastic's extreme in the window |
| `csm`, `fmm`, `list_mode` | each list for the pair (`+1`, `-1`, `0`, `?`), and the rule |

Ledger 1.17+ reads this file (`parseAlertsCsv` with `scanner: 'brs'` in Ledger's `shared/alerts.js`). It stores these ids with `BRS:` in front, so the same pair, timeframe and candle from SES and from here are two alerts, and it never puts the two scanners' alerts in one setup. Keep the columns' names: Ledger reads them by name, not position.

### Ledger link (`LinkTick`, `WriteStatus`, `ReadLedger`, 1.02)

SES 1.21's link, copied with `BRS_VERSION` and this scanner's name in the texts. The channel is files in `Common\Files\BandReversalScanner`, as an indicator can't use sockets or WebRequest. Ledger watches the folder, so an alert reaches it in about a second.

- **`<server>_scanner.json`** (here → Ledger): `{v, scanner, server, terminal, started, sent, last_scan, alerts_today, last_alert_id, last_alert_utc, alert_log}`, times UTC in ms. Written every `BEAT_SECONDS` (10) from `OnTimer` and right after each alert, to a `.tmp` file first, then moved over the old one. `terminal` is the data folder's name, which Ledger matches to the open MT5 windows.
- **`ledger.txt`** (Ledger → here): SES's format, with `scanner_installed` the newest BandReversalScanner `#property version` Ledger finds in the terminals' `MQL5\Indicators`. Read every 10 s.
- **Info line** (`LedgerText`, `LedgerTip`): `Ledger OK`; or in the band colour `LEDGER OFF` (no `ledger.txt` for over a minute: Ledger closed, older than 1.17, or this scanner turned off in its Settings → Scanner alerts), `LEDGER BEHIND` (the last alert is over 30 s old and Ledger's newest is older) or `RESTART MT5` (Ledger found a newer version installed than this chart runs). Input `InpLedgerLink` (on) turns the link off.
- **On Ledger's side** (1.17): the sidebar says `Band reversal · live · 2 today`. Ledger warns (at most once an hour) when the heartbeat stops while MT5 is open, or when the alert log is written without a heartbeat after 1.02 is installed (an old copy still loaded).

## Tested on the replay (`research/brs_test/brs_replay.js`, not in git)

Frequency only, never outcomes (Galib's forward-test rule).
- **The rules:** a JavaScript copy of `SignalAt` / `BandCloseAt` / `WideRatio`, on `research/ses_test/ses_variants.js` (bars, SMA, stochastic, CandleSetups' engulfing, 3- / 4-candle engulfing).
- **The lists:** `ses_lists.js`'s CSM and FMM at each candle's close.
- **The data:** Fusion's cache files, M5–M30, 28 pairs, 15 September – 30 October 2026, n = 34 weekdays.
- **The ranges:** 95% bootstrap ranges over the days.

| Wide bands (`InpWideX`) | Alerts a day, on neither list | 95% range | Median | Days with none | Window, lists ignored | All day, lists ignored |
|---|---|---|---|---|---|---|
| any width | 39.2 | 35.7–43.0 | 37 | 0 | 70.8 | 288 |
| 1.00 | 17.8 | 14.9–20.7 | 16 | 0 | 33.7 | 149 |
| 1.25 | 11.0 | 8.6–13.4 | 9 | 0 | 22.1 | 101 |
| **1.50** (default, Galib's choice) | **6.9** | 4.8–9.0 | 5 | 5 | 14.4 | 67 |
| 1.75 | 3.9 | 2.3–5.9 | 1.5 | 12 | 8.9 | 44 |
| 2.00 | 2.6 | 1.3–4.2 | 1 | 16 | 6.1 | 30 |

- **The Bollinger rule** is on in this table.
  - **At 1.25 and wider** it removes none of these alerts: with wide bands, one candle rarely spans from the middle band to an outer one.
  - **Where it bites:** with narrower bands. Without it, 41.4 a day at any width (95% 37.9–45.2) and 17.9 at 1.00 (`BRS_BANDRULE=0`, `out_replay_no_bandrule.txt`).
  - **On the whole grid** it removes about 6% of signals at any width.
- **Other list rules at 1.50:** "Not on both lists" 9.8 a day (6.9–12.9), "Not on both lists the other way" 10.2 (7.3–13.4).
- **Clustering:** busy days dominate. At 1.50 the busiest day had 28 alerts and the median day 5.
- **What "wide" means here:** at the candles that closed outside, the width ratio's quartiles were 0.66 / 0.97 / 1.37. A close outside usually comes with bands of about average width, and 1.50 keeps roughly the widest fifth.
- **By timeframe at 1.50,** alerts a day: M5 2.9, M6 1.7, M10 0.8, M12 0.6, M15 0.3, M20 0.3, M30 0.2.
- **By GMT hour of the close at 1.50,** whole period: 00h 45, 01h 76, 02h 43, 03h 46, 04h 21, 05h 2 (05h is winter only).
- **3- / 4-candle engulfings:** 20 of the 2,406 candidates in the window (any width).
- **The window's end candle (1.05):** the replay's window now includes a close at exactly 07:00 Frankfurt (`end_candle.js`, `out_end_candle.txt`).
  - **At 1.50 on neither list:** 1 alert in 34 weekdays (GBPUSD M30 BUY, 5 October). With the lists ignored, 7; at any width on neither list, 25.
  - **The 12 November rerun** (`out_replay.txt`; 1.04's is `out_replay_104.txt`) gives 7.0 a day at 1.50 (95% 4.9–9.1). The window's figures rose with the end candles (by 1.4 a day at any width with the lists ignored); the 24-hour grid's moved by up to 0.9 a day because Fusion's cache files had changed since 11 November. The table above is 1.00's run.
- **With the window off** (1.03's default) at 1.50 on neither list (`all_day.js`, `out_all_day.txt`; a Sunday-evening close counts for Monday):

  | When | Alerts a day | 95% range | Median | Fewest–most |
  |---|---|---|---|---|
  | Any hour (1.03) | 36.7 | 32.2–41.3 | 35 | 15–58 |
  | **The window** (1.00–1.02, 1.04) | **6.9** | 4.9–9.1 | 5 | 0–28 |
  | Outside the window | 29.8 | 25.4–34.3 | 29 | 8–57 |
  | During SES's 07:00–15:00 London | 17.8 | 14.9–20.9 | 16 | 3–39 |

  - **By GMT hour of the close,** whole period: 00h 45, 01h 76, 02h 43, 03h 49, 04h 21, 05h 18, 06h 91, 07h 92, 08h 117, 09h 52, 10h 27, 11h 55, 12h 78, 13h 77, 14h 119, 15h 56, 16h 30, 17h 21, 18h 25, 19h 36, 20h 6, 21h 96, 22h 11, 23h 7. 21h GMT is 00:00 server time, the daily rollover; 59 of its 96 are Sunday evenings, the week's open (`late_ny.js`).
  - **By timeframe,** a day: M5 11.9, M6 9.6, M10 5.4, M12 4.1, M15 2.6, M20 2.0, M30 1.0.
- **The late window (1.06)** at 1.50 on neither list (`late_ny.js`, `out_late_ny.txt`; `brs_replay.js` prints the same by window):

  | Window | Alerts a day | 95% range | Median | Fewest–most | Days with none |
  |---|---|---|---|---|---|
  | Asian | 7.0 | 4.9–9.1 | 5 | 0–28 | 5 |
  | Late | 4.7 | 2.7–7.0 | 2 | 0–28 | 11 |
  | **Both (1.06's default)** | **11.6** | 8.8–14.6 | 10.5 | 0–33 | 1 |

  - **Lists ignored,** the late window has 8.5 a day; at any width on neither list, 20.9.
  - **By New York hour of the close** (11h = 16:00 London in summer), whole period: 11h 46, 12h 30, 13h 21, 14h 25, 15h 36, 16h 1.
  - **By timeframe,** a day: M5 1.0, M6 0.9, M10 0.7, M12 0.7, M15 0.6, M20 0.5, M30 0.4 (Asian: M5 2.9 … M30 0.2). On M5 the 100-candle width average reaches back into London's busy hours, so late M5 bands rarely look wide.
  - **Clustering:** the 4 busiest days hold 79 of the 159 alerts. 44 came on 16 September and 28 October between 14:00 and 16:00 New York. Both were Wednesdays with a Fed decision at 14:00 New York (inference from the 2026 FOMC calendar, not checked against the data). On 28 October every one was a USD pair, and EURUSD M5 gave a BUY and then a SELL within the hour.
  - **Currencies** (share of alerts with each): late USD 36%, CHF 35%, JPY 28%, EUR 28%; Asian NZD 44%, JPY 30%, AUD 27%.

The replay prints the last 12 alerts at 1.50 (pair, timeframe, candle open in UTC, the band candle, the width) so they can be checked against the panel's tooltips on a chart.

## What is copied from where

Port changes by hand; nothing here is shared through an include except the two list cores and IndexSessions.

| Here | From | When it changes there |
|---|---|---|
| `PatternsAt`, `EngulfOf`, `IndecisionAt`, `TriggerAt`, `BodyPct`, `InBody`, `CloseTop`, `CloseBot`, `PatternText`, `TriggerText` and their inputs | SmaEngulfScanner 1.37 (itself a port of CandleSetups 3.10's `Detect`) | port the rule change |
| `StochReached`, the Sto Main calculation | SmaEngulfScanner 1.33 (StochDivergence's formula) | port it, and follow StochDivergence's %K / slowing |
| `ClosePct` | SmaEngulfScanner 1.06 | port it |
| `BandInvalid` (the Bollinger rule) | SmaEngulfScanner 1.07 | port it |
| `TlBreakAt` and the `Tl*` text | SmaEngulfScanner 1.24 (`research/tlb_test/tl_rules.js`) | port it |
| `BrsCsm` / `BrsFmm` constants, `BuildList`, `ListOf`, `InitLists`, `UpdateLists` | SmaEngulfScanner 1.36 (CSM 2.93's `ComputeScanner`, FMM's `SectionOf`) | port it; the includes themselves are shared |
| pair lookup, timer, push queue, panel drawing | SmaEngulfScanner | no need, unless a bug is fixed there |

## Code map

| Function | Does |
|---|---|
| `OnInit` / `OnDeinit` / `OnTimer` / `OnChartEvent` | as SES; a click opens the chart with `InpTemplate` |
| `LinkTick`, `CountToday`, `WriteStatus`, `TerminalId`, `ReadLedger`, `LedgerState`, `VersionNewer`, `LedgerText`, `LedgerTip` | Ledger link (1.02), SES 1.21's |
| `UpdateLists`, `Allowed`, `ListsUpdatedSince`, `ListsPaused`, `ModeText`, `ListsNote`, `ListsShort` | lists and the list rule |
| `WindowOn`, `WindowDay`, `MondayOff`, `NextWindow`, `InAlertWindow`, `CloseInWindow`, `ServerToGmt`, `WindowText`, `QuietTill`, `WindowState` | alert windows: `WindowOn(day, w, …)` gives the Asian (`w` 0) or late (`w` 1, 1.06) window; `NextWindow` picks the first not yet over; `CloseInWindow` judges a candle by its close, both ends included (1.05) |
| `Scan`, `BarsNeeded`, `EvalCell`, `ClearCell` | scanning |
| `SignalAt`, `BandCloseAt`, `BandLevel`, `WideRatio` | the band rules |
| `TriggerAt`, `PatternsAt`, `EngulfOf`, `IndecisionAt`, `StochReached`, `ClosePct`, `BandInvalid`, `TlBreakAt` | copied rules |
| `CheckNew`, `LogAlert`, `SendAlerts`, `SendPushes`, `PrintSignals` | alerts |
| `DrawPanel`, `CellText`, `CellColor`, `CellTip`, `ListsLine`, `ListsTip`, `ListsVerdict` | panel |
| `EligibleCount`, `EligibleText`, `RuleShort` | the lists line's eligible count and its tooltip (1.01) |

## Testing a change

1. `deploy.ps1`: 0 errors, 0 warnings in every terminal.
2. **A rule change:** change `research/brs_test/brs_replay.js` the same way, rerun it (`SES_STITCH=1 SES_FROM=2026-09-14T00:00:00Z SES_TO=2026-10-31T00:00:00Z node brs_replay.js`), and update the table above.
3. **A window change:** update and rerun `window_check.js` (and `inWindow` / `inLate` in `brs_replay.js`).
4. **On a chart (Galib):** the grid fills, the lists line says ready, a `▼ band` cell matches a close above the upper band on that chart, and alerts come only in the windows: 04:00–10:00 and 20:00–01:00 UAE in winter (with "Alerts only in the Asian session…" off: at any hour, and the info line says `alerts any hour`).
5. **Ledger link (1.02):** after closing and reopening MT5, with Ledger 1.17+ running, the info line ends with `Ledger OK` within 10 s and Ledger's sidebar shows `Band reversal · live`. An alert appears on Ledger's Rejected trades, labelled "Band reversal", within a second or two. Quit Ledger: `LEDGER OFF` within about a minute.
