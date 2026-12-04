# FXVolIndex: design and maintenance notes

Current version: **1.12**, object prefix `FXV_`. One file, `FXVolIndex.mq5`; it includes `Include/IndexSessions.mqh` for its string and date helpers, and since 1.07 for the index and oil aliases.

1.12 fixes Day gauges that stayed empty for up to 20 minutes after MT5 restarted: MT5 was still building some symbols' M15 bars when asked, and the next try came 10 minutes later ([Group sections](#group-sections-108-and-group-boxes)).

1.10 adds a Pivots row to every section (Galib's request): how wide today's S3 to R3 of DailyPivots is against its usual, and whether the pivots are expanding or contracting ([Pivots](#pivots-110)).

1.08 gives each of the four other groups FX 28's Day / Week / Month gauge section (Galib's request, on seeing 1.07's FX 28 gauges), in place of 1.07's grid of words. Each group's Day gauge ranks its today among its own last 250 completed days.

1.07 adds:
- SmaEngulfScanner's other 23 symbols, in four groups beside FX 28, each read against its own past ([All markets](#all-markets-107));
- Day / Week / Month gauges for FX 28 that show where each sits in its own year ([Gauges](#fx-28-where-is-it-day--week--month-gauges-107)).

FX 28's readings, what it publishes and Ledger's file are unchanged.

1.06 writes the daily figures, day by day, to a file for Ledger ([Daily history file](#daily-history-file-for-ledger-106)). 1.05 is 1.03 again. 1.04 (6 November) published each currency's figure (`FXV_C_<CCY>`) and recalculated 1 s into each bar for SmaEngulfScanner 1.31's volatility filter, which SmaEngulfScanner 1.32 undid. 1.04's code is at commit `de0203e`.

These notes cover what the panel shows and how every word is chosen, the engine, every input, the replay on Fusion's data that set the defaults, where it departs from Galib's spec, the code map and how to test a change. Read them before changing it.

## Purpose

Galib's spec (*FX Volatility Index — MQL5 Indicator Spec*, 5 Nov 2026) asks for one VIX-style volatility reading for the whole FX market, built from the 28 major and minor pairs. He then asked for it **as a dashboard with insight in words, not numbers**. His choices:
- **Dashboard only:** no line in a sub-window. A strip of 12 hourly bars shows the history instead.
- **Its own chart:** a full panel, top-right by default. It doesn't follow the chart's symbol or timeframe.
- **All three extras:** name the currency behind a narrow move, the 12-hour strip, and exact figures only in tooltips.
- **1.03, more on show (Galib's request: "more details and click for more info", instead of hovering):**
  - each row's key figure, small and grey, at its right;
  - a **Usually** row: what this hour is normally like and when the day's usual peak comes;
  - a click on any row opens a **detail box** under the panel, with times in MT5 and local PC time.

  The tooltips now only say "Click for details".
- **1.07, all SES symbols (Galib's request: "implement all the symbols of SES into FXVolIndex, rethink and research how to measure volatility for all those symbols, and improve the design to tell me better where the monthly, weekly and daily volatility is").** His choices:
  - **Headline:** FX 28 stays as it is.
  - **Groups:** five, beside it.
  - **Day / week / month:** gauges for FX 28 plus an All markets grid.

The pairs are inputs only: the panel names currencies, never pairs (the spec's rule). It shows **realized** volatility from MT5's bid bars, not implied volatility from options: what the market is doing now, not what it expects. Insight only: no alerts, signals or trades of its own. Since 1.01 it publishes Today for SmaEngulfScanner's busy days ([below](#published-for-smaengulfscanner-101)).

## The panel

```
▌FX VOLATILITY                              (amber "27 of 28")  ›
┌──────────────────────────────────────────────────────────────┐
│↑ BUSY · heating up                                    1.62x ›│  chip, in the state's colour
└──────────────────────────────────────────────────────────────┘
 Narrow: mostly JPY pairs.                       22/28 busy ›     insight line
 Last 12h   ▁▁▂▂▃▂▂▃▅▆▇█                                    ›     12 bars, one per trading hour
 Usually    Busy hour · peak 19:00 local, in 2h10      1.38x ›    level colour (1.03)
 FX 28: WHERE IS IT?               low    normal    high          (1.07)
 Day        Lively day            ▕▁▁▁▁▁▁▁▁▁▁▁●▁▁▁▏    81st ›    gauges: where each sits in its year
 Week       Lively week           ▕▁▁▁▁▁▁▁▁▁▁●▁▁▁▁▏    78th ›
 Month      Average month         ▕▁▁▁▁▁▁●▁▁▁▁▁▁▁▁▏    52nd ›
 Pivots     Normal · contracting    ▃▂▃▅▅▄▄▆▂▄          0.99x ›    (1.10: in every section)
 SGD · MXN                         low    normal    high          (1.08: the same section per group)
 Day        Average day           ▕▁▁▁▁▁▁▁●▁▁▁▁▁▁▁▏    48th ›
 Week       Lively week           ▕▁▁▁▁▁▁▁▁▁▁▁●▁▁▁▏    80th ›
 Month      Lively month          ▕▁▁▁▁▁▁▁▁▁▁▁▁●▁▁▏    85th ›
 Pivots     Wide · expanding        ▃▃▄▄▅▄▅▆▆▇          1.41x ›
 METALS                            low    normal    high
 Day        Very lively day       ▕▁▁▁▁▁▁▁▁▁▁▁▁▁▁●▏    94th ›
 Week       Average week          ▕▁▁▁▁▁▁●▁▁▁▁▁▁▁▁▏    37th ›
 Month      Calm month            ▕▁▁●▁▁▁▁▁▁▁▁▁▁▁▁▏    13th ›
 INDICES                           low    normal    high
 Day ... Week ... Month
 OIL                               low    normal    high
 Day        Closed                ▕▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▏         ›
 Week ... Month
```

- **Until 1.06:** the last three rows were Today (`A busy day so far`), This week (`Busier than the month · easing`) and This year (`Calmer than most of the year`).
- **1.07:** the FX 28 gauges replaced them, plus a grid of words per group (`FX 28   high   high   normal`).
- **1.08:** gave every group FX 28's gauges instead of the grid.

The same figures and more are in their boxes. With all four groups the panel has 20 rows more than 1.06's 3, so a detail box that fits neither under nor above opens beside it.

- **Width (1.03):** 62 characters (`CONTENT_CHARS`; 46 until 1.02). The values end by about character 53. The figures are right-aligned at character 60 (`FIG_RIGHT`) in the small font, and the click mark sits at character 61 (`MARK_AT`). The longest value is the Usually row's `Very busy hour · peak 19:00 local, in 2h10`.
- **Click mark:** a dim `›`, or an accent `‹` while that row's box is open.
- **Figures:**

  | Row | Figure |
  |---|---|
  | chip | the smoothed hourly ratio |
  | insight | busy pairs of the pairs read |
  | Usually | this hour's usual level |
  | Day (1.07) | the percentile, or the Today ratio until the M15 yardstick is in |
  | Week (1.07) | the 5-day vol's percentile |
  | Month (1.07) | the 20-day vol's percentile |
  | Pivots (1.10) | today's S3 to R3 width ÷ its usual |
  | Today / This week / This year (until 1.06) | the Today ratio, 5-day ÷ 20-day, the percentile |

  A row without a reading has no figure.

### Chip: the last hour

The **level word** comes from the smoothed hourly ratio: the last hour's activity against normal for this time of day, where 1.0 = normal.

| Ratio | Word | Input |
|---|---|---|
| < 0.5 | VERY QUIET | `InpVeryQuietBelow` |
| < 0.75 | QUIET | `InpQuietBelow` |
| 0.75 – 1.25 | NORMAL | |
| ≥ 1.25 | BUSY | `InpBusyFrom` (= the breadth threshold) |
| ≥ 1.75 | VERY BUSY | `InpVeryBusyFrom` |
| ≥ 2.5 | EXTREME | `InpExtremeFrom` |

0.75 / 1.25 are CurrencyStrengthMatrix's MARKET line bounds (QUIET < 75%, ACTIVE > 125%). A word changes only once the ratio is `InpWordHysteresis` (0.05) past its boundary, so BUSY needs 1.30 to start and ends below 1.20.

The **phrase and colour** are the spec's four states. Above or below 1.0 changes with the same 0.05 hysteresis. Rising or falling compares the reading with `InpIntradaySlopeBars` (3) bars ago, and the direction is kept while the change is under `InpSlopeDeadband` (0.05).

| State | Phrase | Arrow | Colour (input) |
|---|---|---|---|
| above 1.0, rising | heating up | ↑ | red `InpColorExpAccel` |
| above 1.0, falling | cooling | ↓ | amber `InpColorExpFade` |
| below 1.0, falling | settling | ↓ | blue `InpColorContract` |
| below 1.0, rising | waking up | ↑ | teal `InpColorBuild` |

Other chips (grey):
- `LOADING` while history loads.
- `MARKET OPENING` for the first half hour after a weekend, while under half of the hour's bars exist.
- `MARKET CLOSED` when no bar has closed in the last hour.
- `NO PAIRS` when none of the 28 pairs is found.

### Insight line

The first rule that matches:
1. **Market closed:** `Market closed. Showing the last session.`
2. **Broad:** at least `InpBroadShare` (60%) of the pairs with a reading are busy: `Broad: most pairs are moving.`
3. **Leaders:** one or two currencies have at least `InpLeadPairs` (5) of their pairs busy, capped at the pairs they have. They are ranked by busy count, then by their pairs' median ratio, and the wording depends on the chip's level:
   - BUSY or above: `Narrow: mostly JPY pairs.` (or `JPY and USD`)
   - QUIET or below: `Quiet, but JPY pairs are busy.`
   - NORMAL: `JPY pairs busy, the rest normal.`
4. **Mixed:** BUSY or above with no leader: `Mixed: some pairs busy, others calm.` This is rare: busy hours are nearly always broad or led by a currency.
5. **Quiet:** QUIET or below: `Most pairs are quieter than usual.`
6. **Otherwise:** `Most pairs normal for this hour.`

A pair is **busy** when its own ratio, smoothed with the same EMA, is at least `InpBreadthThreshold` (1.25), with the same 0.05 hysteresis. The WHO'S MOVING box lists the busy count and each currency.

### Last 12h

Each bar is the smoothed ratio at the last bar of one clock hour, for the 12 most recent trading hours (weekends are skipped, so Monday's strip continues from Friday). The newest bar is the hour in progress. Height is capped at `InpExtremeFrom`; the faint line is 1.0. Colours: blue quiet, grey normal, amber busy, red very busy and extreme. Clicking a bar opens LAST 12 HOURS with that hour marked, and the bar gets a white outline.

### Usually (1.03)

What this clock hour is normally like, from the same 20 baseline weekdays as the chip (`UsualProfile`):
- **Per pair:** each server clock hour's RS on those days, combined by their median (or mean, `InpBaselineMethod`), against an average hour of those days (their median day total ÷ 24), square-rooted.
- **Market:** the median across pairs. 1.0 = an average hour.

The row reads `<word> hour · peak HH:MM local, in 2h10` (or `peak now`, or `peak was HH:MM local`), with the chip's level words. The peak is the hour with the highest usual level. When closed or loading it reads `Usually busiest HH:MM local`.

**The rollover hour is left out** of the peaks and the quietest hour, and reads `Rollover hour`. That is the server hour from 17:00 New York (`RolloverHour`), 00:00 on New York close servers like Fusion and FTMO. Spreads widen then, so bid bars overstate it: on Fusion's M5 bars it reads 1.06–1.18x, while the four-year report's close-to-close check says 0.66x. Left in, it would have been the day's "second peak" on some dates, ahead of the London open. The chip isn't affected, because it compares the rollover with the rollover.

**Checked** with `research/fxvol_test/usual_check.js` (the JS copy `usualProfile`) on Fusion's caches for 15 Sep, 6 Oct, 27 Oct and 30 Oct 2026, against the four-year [by-hour report](FxVolatilityByHour.md):
- the hours rank in the same order (rank agreement 0.93–0.96);
- the busiest hour is 17:00 MT5 every time;
- the second is the London open (10:00, once 11:00);
- the quietest is 02:00 or 23:00.

### FX 28, where is it: Day / Week / Month gauges (1.07)

Three rows answer "where does today's, this week's and this month's volatility sit?" for FX 28. Each is a percentile in its own past year, drawn as a bar with three tinted zones and a white marker:
- **Zones:** low below the 35th percentile, normal from the 35th to the 65th, high above.
- **Words:** `Very calm` (< 10th), `Calm` (< 35th), `Average` (< 65th), `Lively` (< 90th), `Very lively`, plus `day` / `week` / `month`.
- **Colour:** the This year colours (blue, plain, amber, red).

| Gauge | Reading | Ranked against |
|---|---|---|
| Day | today so far vs normal by this time: the old Today ratio (`g_today`, M5 sums) | the last 250 completed days (`CalcDayDist`, `DayPct`). For each pair, a day's RS summed over its M15 bars against the median of the 20 days before; the market's day is the median of the pairs. |
| Week | the 5-day FX vol (the old This week's "5 days") | its own last 250 values (`g_dPct5`, the Month rule) |
| Month | the 20-day FX vol | its last 250 values (`g_dPct`, the old This year) |

**Why the Day gauge uses M15 sums** (research R4, `research/fxvol_test/multi_replay.js` on Fusion's M15 export, the last 120 weekdays to 16 Oct 2026, at 4 / 8 / 12 / 16 / 20 / 24 hours into the day):

| Completed days built from | Median rank | Middle half | Above the 90th |
|---|---|---|---|
| one D1 bar each | 47–51 | 30–72 to 38–68 | 1–4% |
| H1 sums | 50–53 | 26–76 to 32–72 | 3–8% |
| **M15 sums (used)** | 48–51 | 23–78 to 31–74 | 6–10% |

A fair yardstick puts today at a median near 50, a middle half near 25–75 and about 10% of days above the 90th:
- **One D1 bar:** too noisy as an estimate, so today bunched in the middle and almost never read very lively.
- **M15 sums:** the same family as today's M5 sums, so they rank today fairly.

The gauge costs one M15 load a day: about 26,000 bars per pair for a year. Until 60 days are in, the Day row shows the ratio's word (`Busy day`) and figure instead.

Until 1.06 the panel had these rows instead (their words live on in the boxes and in Ledger's file):

- **Today:** today's RS from server midnight to now, against the same span on the baseline days, then the median across pairs: `A <level> day so far`, with the chip's words but no hysteresis. It reads `Too early to tell` in the first 2 hours of the server day (`TODAY_MIN_HRS`) and `Closed` while the market is closed. Without this comparison a partial day always looks quiet.
- **This week:** the 5-day FX vol divided by the 20-day, compared with 3 days ago (`InpDailySlopeDays`), with the same deadband:
  - `Busier than the month · rising`
  - `Busier than the month · easing`
  - `Quieter than the month · easing`
  - `Quieter than the month · picking up`

  The colour is the state's.
- **This year:** where the 20-day FX vol ranks among its last 250 daily values:
  - below the 10th percentile: `Calmest stretch of the year`
  - below the 35th: `Calmer than most of the year`
  - below the 65th: `About average for the year`
  - below the 90th: `Livelier than most of the year`
  - otherwise: `Liveliest stretch of the year`

  With fewer than 20 values: `Not enough history yet`.

## All markets (1.07)

SmaEngulfScanner's other 23 symbols, in four groups beside FX 28:

| Group | Symbols (`FXV_EXTRA`, `FXV_INDICES`, `FXV_OIL` = SES's `SES_EXTRA`, `SES_INDICES`, `SES_OIL`) |
|---|---|
| SGD · MXN | AUDSGD, CHFSGD, EURSGD, GBPSGD, NZDSGD, SGDJPY, USDSGD, USDMXN, EURMXN |
| Metals | XAUUSD, XAUEUR, XAUAUD (gold, counted once), XAGUSD |
| Indices | US500, NAS100, US30, US2000, GER40, UK100 (1.11; JP225 and AUS200 until 1.10) |
| Oil | XTIUSD, XBRUSD |

- **Inputs:** `InpExtraPairs` / `InpIndices` / `InpOil` (on) turn the groups on.
- **Lookup:** extras use the pairs' lookup. Indices and oil use IndexSessions' names and aliases (`ResolveIndexSym`, a copy of SesCompanion's `ResolveIndex`, itself SES's `ResolveIndexRow`), so FTMO's `US500.cash` and `USOIL.cash` are found.
- **Not at this broker:** the symbol is skipped and named in the group's box and in ABOUT.

### Why each symbol is measured on its own terms

A read-only pilot on Fusion's M15 exports (Oct 2024 – Oct 2026, about 517 weekdays) showed what differs:

| | FX 28 | SGD | MXN | Gold | Indices | Oil |
|---|---|---|---|---|---|---|
| Hours traded (server) | 24 | 23–24 | 24 | 23 | 23 (US, JP), 22 (AUS), 20 (GER40, UK100) | 23 (WTI), 21 (Brent) |
| Share of movement across breaks and gaps (M15) | 3–6% | 3–7% | 4–7% | 2–3% | 5–7% US / JP, 10–12% GER / UK / AUS | 13% WTI, 22% Brent |
| Annualized vol | 5–9% | 5–8% | 10.5% | 22–23% | 13–23% | 40–45% |
| Daily co-movement within the group | 0.57 | 0.66 (0.63 with FX) | 0.92 | 0.98 | 0.81 | 0.98 |

So:
1. **Each symbol is read only against its own past:** its hour against the same hour on its last 20 trading days, and its week and month against its own year. Then the group is the median of its symbols. Levels from 5% to 45% a year can't be averaged into one figure.
2. **Its own hours:** each group has its own open slots (`g_openG`; half its loaded symbols have a bar). `RvOpen` counts only those for its symbols, as FX 28's `g_open` does for the pairs. A symbol that is shut while its group trades (GER40 at 01:00) has no reading then, because its baseline at those slots is 0.
3. **Its own breaks** (`HourStates`, from its own last 20 weekdays):
   - **closed:** a bar on under half the days;
   - **reopen:** the first open hour after a closed one;
   - **spread spike:** RS ÷ close-to-close above 1.4× its median.

   They are left out of its usual day (`SymUsual`, against an average open hour), as the FX rollover is from FX 28's.
4. **The groups follow how they move.** Gold's three crosses co-move at 0.98, so `GroupMedian` folds them into one value and gold and silver count the same.

### Research on Fusion's exports (`research/fxvol_test/`, not in git)

**R1. The hourly ratio per symbol** (`multi_replay.js`, M15 standing in for M5, the last 120 weekdays to 16 Oct 2026, each symbol with its group's open slots):
- **Weekdays:** every symbol's median is 0.96–1.02.
- **By server hour:** medians mostly 0.93–1.06, so the opens show no spikes (indices 0.93–1.05, oil 0.93–0.99, gold 0.94–1.01).
- **NFP stands out** (first Fridays, the 15:30 bar):

  | Symbol | NFP | Other Fridays |
  |---|---|---|
  | EURUSD | 1.59 | 1.07 |
  | USDMXN | 1.50 | 1.12 |
  | XAUUSD | 1.58 | 0.94 |
  | US500 | 1.46 | 0.91 |
  | NAS100 | 1.23 | 0.95 |
  | GER40 | 1.12 | 1.04 |
- **EIA hardly does:** oil on Wednesdays at 17:30 reads 0.97–0.98, against 0.92–0.96 on other days.

**R2. Breaks found from the data:**

| Symbols | Shut (MT5) | Reopen | Spread at reopen |
|---|---|---|---|
| Gold, US500 / NAS100 / US30 / US2000, JP225, WTI, CHFSGD / EURSGD / GBPSGD | 00:00 | 01:00 | 1.4–2.5× |
| GER40, UK100 | 23:00–02:00 | 03:00 | 1.8–2.1× |
| AUS200 | 00:00–01:00 | 02:00 | 1.4× |
| Brent | 00:00–02:00 | 03:00 | 1.6× |

- **The FX pairs:** their spikes sit at 00:00, the rollover.
- **Usual day per group** with those hours left out:
  - FX 28 and SGD · MXN peak at 17:00;
  - Metals at 15:00–17:00;
  - Indices at 16:00–17:00 (the US cash open);
  - Oil at 15:00.

  All are quietest around 23:00 and 02:00, or 07:00 for indices and oil.

**R3. Daily estimator** (`multi_daily.js`, 500 dates of D1):
- **The comparison:** RS alone against RS + (ln open ÷ previous close)².
- **What the gaps carry:** 2–12% of D1 variance for most symbols; Brent 19.7%, GBPCHF 24.4%.
- **The ranks barely change:** 5-day and 20-day percentiles agree at 0.95–1.00 for every symbol, except GBPCHF at 0.93 (an FX 28 pair, which keeps RS anyway). Oil scores 0.98–0.99, the EU indices 0.97–0.99 and JP225 0.95.
- **Decision:** every symbol uses RS alone. FX 28 stays as it was, and Ledger's file is unchanged.

**R5. Groups** (month percentiles, rank agreement with FX 28 over 500 dates):
- SGD · MXN 0.92, Indices 0.71, Metals 0.46, Oil 0.42, so each group carries its own information.
- FX 28's grid row uses FX 28's own gauge ranks: the percentile of the pairs' mean vol. That agrees with the median of the pairs' percentiles at 0.96.

### Group sections (1.08) and group boxes

Each group gets FX 28's section (`GroupSection`, `GaugeRowN`): a header with the zones' names, then three gauges with the same words, colours and zones.
- **Day:**
  - **Reading:** the group's today so far, the median of its symbols' `PairToday` at the group's newest open slot.
  - **Rank:** among its own last 250 completed days (`GroupDayPct`). On each date the median of its symbols' day ratios, each an M15 Rogers-Satchell sum against that symbol's 20 days before, with gold folded and at least half the group present (`CalcDayDist`, `GroupDayDist`).
  - **Other states:** `Closed` when the group has had no open slot for an hour, and `Too early to tell` in the first 2 hours of the server day. Until 60 days are in, it shows the ratio's word and figure (`Busy day`, `1.31x`).
  - **Loading (1.12):** a symbol with no M15 bars, or whose first bar comes more than 7 days after the first one asked for (or after `SERIES_TERMINAL_FIRSTDATE`), marks its group as still loading. Loading or short groups are retried 30 s apart (Recalc runs 5 s and 60 s into each M5 bar), only their own symbols, for `DD_QUICK` (20) tries, then every 10 minutes. A retry keeps the group's yardstick unless it gets at least as many days. Until 1.11 a short group was retried every 10 minutes (FX 28 every minute). On 4 Dec, after a restart, MT5 built the SGD, MXN and metal M15 bars at the second try (their `M15.hc` files were rewritten that second), so their Day rows stayed empty for 20 minutes, Indices and Oil for 10. The log says when every group is in (`DayDistLog`).
  - **Checked:** research R4 checked this yardstick on FX 28. The groups use the same method, not checked separately.
- **Week / Month:** the median of its symbols' 5-day / 20-day percentiles in their own year (`SymDaily`, `GroupMedian`).
- **Clicks:** the header or any of its rows opens the group's box. FX 28's header opens its currencies; its rows keep the DAY / WEEK / MONTH boxes.
- **Hidden:** a group with its input off has no section.

1.07 showed the same figures as a grid of words, `v.low` … `v.high` (`CellToday`, `CellPct`, still used in the group boxes' first line).
- **A group's box:**
  - each symbol's hour now (`shut` while the group trades and it doesn't), today, week and month rank and 20-day vol % a year;
  - the group's usual busiest hour (MT5 · local), the hours most of it is shut, the reopen hours;
  - the symbols not at this broker.
- **FX 28's box:** its 8 currencies, each the median of its 7 pairs; pairs are never shown.
- **Silver (XAGUSD)** has no export, so it is untested, as in SES.

## Pivots (1.10)

Galib's question (1 Dec 2026): is the S3 to R3 range of DailyPivots' Fibonacci pivots expanding or contracting? He chose to have it in FXVolIndex, per group, rather than in DailyPivots for the chart's own symbol.

**The width.** DailyPivots takes the previous server day's D1 bar: PP = (H + L + C) / 3, R3 = PP + 1.000 × (H − L), S3 = PP − 1.000 × (H − L) ([its docs](DailyPivots.md#2-pivot-formulas)). PP drops out, so S3 to R3 = 2 × (H − L); on DailyPivots' Standard setting it is 4 × (H − L), so every ratio below is the same either way. `LoadPairD1` keeps each completed D1 bar's width as % of its PP (`dW`), next to its RS: the bars FXVolIndex already loads for Week and Month, so no extra history.

**Per symbol (`CalcPivots`), once a server day:**
- **Today's width:** from its newest completed D1 bar, the bar DailyPivots uses today. After a holiday that is the last day the symbol traded, as on the chart.
- **Usual:** the median of the `InpPivUsualDays` (20) pivots before today's.
- **The last `PIV_DAYS` (10)** widths against that usual (`pRel[0]` = today's).
- **Left out:** a symbol with fewer than 21 bars, or whose newest bar is over a week old.

**Per section:** on each of those 10 days the median of its symbols (`GroupMedian`: FX 28 the 28 pairs, gold's crosses folded into one value). The days are the first symbol's (`g_pvDay`): the pivot from bar t is for the day of bar t + 1.

**The row:** `Pivots   <level> · <trend>   <10 bars>   <today ÷ usual>`.
- **Level:** today's width ÷ usual: `Narrow` below `InpPivNarrowBelow` (0.80), `Wide` from `InpPivWideFrom` (1.25), `Normal` between. 0.80 = 1 ÷ 1.25, so the two bounds are equally far from 1.0 in log terms. No hysteresis: the reading changes once a day.
- **Trend:** `expanding` when the mean of the last `PIV_TREND` (3) pivots is above the mean of the 3 before (`PivTrend`), `contracting` when below.
- **Colour:** the chip's states (`PivColor`): wide and expanding red, wide and contracting amber, narrow and contracting blue, narrow and expanding teal, normal plain text.
- **Bars (`PivotRow`):** the last 10 pivots against today's usual, oldest on the left. The faint line is 1.0 and heights are capped at 2.0 (`PIV_CAP`); blue below 0.80, grey, amber from 1.25. They run from character 33 to the gauges' end (51), so the longest words (`Narrow · contracting`, 20 characters) clear them.
- **Figure:** today's width ÷ usual.

**The box (`DetPivot`, PIVOTS (FX 28) / (METALS) …):**
- today's width against its usual, and the bar it comes from;
- the trend, both means;
- the last 10 pivots, newest first, each with its day, a bar, its value and word;
- one line per currency (FX 28: the median of its 7 pairs, never the pairs) or per symbol (`PivLine`): its width as % of price, against its own usual, and its own trend.

**Why 3 against 3** (`research/fxvol_test/pivot_dir.js` on Fusion's D1 caches, 500 bar dates to 27 Nov 2026, the group median of each day's width against its own 20 before; output in `out_pivot_dir.txt`):

| Rule | FX 28 runs: median / 90th / longest | Other groups' medians |
|---|---|---|
| A: today against yesterday | 1 / 3 / 5 days | 1 |
| **B: the last 3 against the 3 before (used)** | **3 / 6 / 11** | **3** |
| C: 5-day mean against 3 days ago, 0.05 deadband (the old This week's rule) | 5 / 10 / 18 | 5–6 |
| D: today against the 5 before | 2 / 5 / 9 | 1–2 |
| E: the 3-day mean against yesterday's | 2 / 4 / 9 | 1–2 |

Every rule reads expanding on 44–52% of days. Today's width is above yesterday's on 48–51% of days, a coin flip, so rule A would change the word almost daily. B holds for 3 days at the median and can be checked by eye with DailyPivots' "Last N days" view. C lags more and is close to what the Week gauge already shows. Chosen on how long a reading lasts, not on what price did next.

**How the level reads** (`pivot_width.js`, the same 500 dates, the JavaScript copy in `fxv_rules.js`: `pivotWidths`, `pivotNow`, `pivotTrend`, `pivotLevel`):

| Section | 10th / 25th / 50th / 75th / 90th | Narrow | Wide |
|---|---|---|---|
| FX 28 | 0.75 / 0.83 / 0.99 / 1.17 / 1.40 | 18% | 17% |
| SGD · MXN | 0.73 / 0.83 / 0.98 / 1.20 / 1.41 | 19% | 20% |
| Metals | 0.64 / 0.83 / 1.02 / 1.33 / 1.68 | 23% | 30% |
| Indices | 0.63 / 0.82 / 1.00 / 1.28 / 1.63 | 23% | 27% |
| Oil | 0.63 / 0.77 / 1.01 / 1.32 / 1.76 | 30% | 29% |

Sections with fewer symbols swing more, because their median smooths less.

**Monday 30 Nov 2026** (from the bars to Fri 27 Nov), what the panel shows that day by the JavaScript copy:

| Section | Row | Last 3 / the 3 before |
|---|---|---|
| FX 28 | Normal · contracting 0.99x | 1.04x / 1.17x |
| SGD · MXN | Normal · contracting 1.04x | 0.95x / 1.10x |
| Metals | Wide · contracting 1.38x | 1.23x / 1.44x |
| Indices | Narrow · contracting 0.71x | 0.82x / 1.45x |
| Oil | Normal · contracting 1.03x | 0.93x / 0.98x |

Thursday 26 Nov (Thanksgiving) was narrow everywhere (indices 0.47x), which pulls the last 3 down.

**Limits:**
- **Sunday bars:** with `InpSkipSundayBars` on, a broker's short Sunday D1 bar is skipped, so Monday's width comes from Friday. DailyPivots takes whatever the previous bar is, so on a broker with Sunday bars the two differ on Mondays. Fusion and FTMO have none.
- **Holidays:** an older pivot's day in the box is the first symbol's; a symbol that was shut that day counts its own previous bar.
- **A width, not a level:** it says how far apart the lines are, not where price is between them. The chart's own pivots are DailyPivots'.

## How it works

**Symbols (`ResolvePairs`, `ResolvePair`).** The 28 pairs in the spec's order. A pair listed in `InpSymbolMap` (`NAME=BROKER`) uses that name only; if it doesn't exist, the pair is missing. Otherwise the names are tried in this order:
1. prefix + name + suffix
2. prefix + name
3. name + suffix
4. name
5. a scan of the broker's symbols for the name plus any suffix (FxMomentumMatrix's `ScanSymbol`: spot before futures, then the shortest suffix)

Only the name found is added to Market Watch. Missing pairs are left out, and the title shows `27 of 28`; clicking the title (ABOUT) names them.

**Rogers-Satchell (`BarRS`).** RS = ln(H/C)·ln(H/O) + ln(L/C)·ln(L/O) per bar, in natural logs:
- A bar with any price ≤ 0 is skipped.
- A negative value counts as 0 and is logged once.
- Variance adds across bars; vol = √variance only at the end.

**Grid (`Recalc`, `LoadPairM5`).** Every recalculation copies each pair's `InpBaseTF` bars from 36 days back (`GRID_DAYS`) by time.
- **Alignment:** they go into an array with one slot per bar time, slot k = (time − T0) / bar seconds. Pairs therefore line up by timestamp, never by index, and a missing bar counts as 0.
- **Closed bars:** only bars that opened before the forming bar's slot count (by time, so a cross that ticks late doesn't shift). `InpIncludeFormingBar` adds the forming bar, which then repaints.
- **Market open:** a slot is open when at least half the pairs with data have a bar in it (`BuildOpen`).

**Baseline (`BaselineDays`, `PairRatio`).** For a pair at slot k:
- **Days:** the previous `InpSeasonalDays` (20) weekdays, minus days with no bars or a day total below `InpHolidayCutoff` (0.3) × the median day total of those 20. This drops Christmas and bank holidays.
- **The ratio:** √(RS of the last `InpIntradayWindowBars` (12) bars ÷ the baseline), capped at `InpRatioCap` (5). The baseline is the **median** (`InpBaselineMethod`; the spec's mean is an option) of the same window on those days.
- **Open slots only:** both sums count only the slots open now (`RvOpen`). Just after a weekend, the first bars of the week are compared with the same bars of the baseline days, not with a full hour.
- **Too few days:** with fewer than `InpMinBaselineDays` (10) valid days, or a zero baseline, the pair has no reading at that slot.

**Market reading (`MarketAt`, `BuildHistory`).**
- **Raw reading:** the median of the pairs' ratios, so one pair blowing up (a JPY intervention) can't move it.
- **History:** walking back from the newest bar, it keeps the last 14 hours of open slots with a reading (`HIST_HOURS`, at most `WALK_DAYS` 5 days back). It then applies the EMA (`InpSmoothIntraday` 3; EMA, never SMA, so old spikes don't drop out with a jump), the direction with its deadband, the level words and the 1.0 split with their hysteresis, and each pair's smoothed ratio and busy flag.
- **Reloads:** every walk starts at the oldest slot kept, so a reload shows the same words.
- **Opening:** a slot whose window has fewer than half its slots open has no reading. That covers the first half hour of the week.

**Daily (`CalcDaily`).**
- **Data:** each pair's completed D1 bars (before today's server date), with weekend bars left out (`InpSkipSundayBars`).
- **Per pair:** σ = √(260 × mean RS) × 100 over the last 20 bars (`InpDailyLongDays`) and the last 5 (`InpDailyShortDays`).
- **Across pairs:** mean, RMS or median of the pairs (`InpDailyAggMethod`).
- **Dates:** the series is computed on the last 290 dates of the first pair with D1 data (EURUSD normally). Each pair's window is found by date with a binary search, never by index.
- **Percentile:** the share of the other values in the last 250 below today's.

**When it calculates (`OnTimer`).** A 1-second timer:
- **Each new bar:** a full recalculation 5 s after the bar starts (`FIRST_GRACE`), and again 60 s in (`LATE_RECHECK`) for crosses that tick late.
- **While loading,** with the forming bar, or without D1 data yet: every `InpTimerSeconds` (5).
- **Daily part:** recalculated when the server date changes.

A full recalculation reads about 28 × 7,500 bars. The first one logs its time (`FXV: first full calculation took … ms`), for the spec's "loads within 30 seconds" test.

**Loading.** The panel shows `LOADING` until every pair found has M5 history reaching the grid's start, or for at most 60 s (`LOAD_TIMEOUT`); after that it runs on the pairs that loaded. If every pair loaded but none has 10 weekdays of baseline yet, the line reads `Needs 10 weekdays of history first.`

## Inputs

| Group | Input | Default | |
|---|---|---|---|
| Symbols | `InpSymbolPrefix` | "" | added to every pair |
| | `InpSymbolSuffix` | "" | e.g. `.r`; common suffixes are found anyway |
| | `InpSymbolMap` | "" | `NAME=BROKER,...` for names it can't find (any symbol since 1.07); a wrong one leaves it missing |
| | `InpExtraPairs` | true | 1.07: the SGD and MXN pairs, gold and silver (SES's names) |
| | `InpIndices` | true | 1.07: SES's indices, 6 since 1.11 (8 before) |
| | `InpOil` | true | 1.07: XTIUSD, XBRUSD |
| Display | `InpCorner` | right upper | |
| | `InpX`, `InpY` | 10, 20 | px from the corner |
| | `InpFontSize` | 9 | |
| | `InpBgColor`, `InpAccentColor` | | FxMomentumPanel's |
| Intraday | `InpBaseTF` | M5 | H1 or shorter, dividing an hour; anything else falls back to M5 |
| | `InpIntradayWindowBars` | 12 | 1 hour of M5 |
| | `InpSeasonalDays` | 20 | weekdays in the baseline |
| | `InpMinBaselineDays` | 10 | |
| | `InpHolidayCutoff` | 0.3 | |
| | `InpBaselineMethod` | Median | Mean = the spec's; see [the replay](#tested-on-fusions-data-aug--oct-2026) |
| | `InpRatioCap` | 5.0 | |
| | `InpSmoothIntraday` | 3 | EMA; 1 = off |
| Daily | `InpDailyLongDays` | 20 | |
| | `InpDailyShortDays` | 5 | |
| | `InpDailyAggMethod` | Mean | Mean, RMS, Median |
| | `InpPercentileDays` | 250 | |
| | `InpSkipSundayBars` | true | |
| | `InpHistoryFile` | true | the [daily history file](#daily-history-file-for-ledger-106) for Ledger (1.06) |
| State | `InpIntradaySlopeBars` | 3 | |
| | `InpDailySlopeDays` | 3 | |
| | `InpSlopeDeadband` | 0.05 | the spec's 0.02 flickers; see the replay |
| | `InpBreadthThreshold` | 1.25 | |
| Words | `InpVeryQuietBelow` … `InpExtremeFrom` | 0.5, 0.75, 1.25, 1.75, 2.5 | |
| | `InpWordHysteresis` | 0.05 | also the 1.0 split and busy pairs; 0 = off |
| | `InpBroadShare` | 0.6 | |
| | `InpLeadPairs` | 5 | of a currency's 7 pairs |
| Engine | `InpIncludeFormingBar` | false | true repaints |
| | `InpTimerSeconds` | 5 | |
| | `InpDebugLog` | false | one Experts-log line per bar, in the replay's `dump=` format |
| Colors | the four state colours | red, amber, blue, teal | house tones; the spec's `clrTeal` is too dark on the panel |
| Pivots (1.10) | `InpPivots` | true | a Pivots row in each section; off: the panel is a row shorter per section |
| | `InpPivUsualDays` | 20 | the usual width: the median of this many pivots before today's |
| | `InpPivNarrowBelow`, `InpPivWideFrom` | 0.8, 1.25 | the level words' bounds, × the usual width |

## Tested on Fusion's data (Aug – Oct 2026)

`research/fxvol_test/fxv_replay.js` (not in git) replays the rules (`fxv_rules.js`, a JavaScript copy) at every M5 bar. It reads Fusion demo's cache files: M5 built from each pair's `M1.hc`, then `M5.hc`, and `Daily.hc`, all read-only.
- **Span:** 13 Aug – 30 Oct 2026, after a 30-day warm-up.
- **Size:** 57 weekdays, 16,355 open M5 bars, 27–28 pairs (NZDCHF's history starts 10 Sep).

It checks the spec's acceptance tests, then shows how often each word would appear.

| Check (spec) | Median baseline (default) | Mean baseline (spec) |
|---|---|---|
| Median hourly ratio per weekday ≈ 1.0 | median 1.02 (0.71–1.36); 54 of 57 days within 0.8–1.25 | median 0.90 (0.62–1.20); 41 of 57 |
| No spike or dip at the opens (median by server hour) | every hour 0.96–1.05 | 15:30–15:55 at 0.70, 16:00–16:25 at 0.66, 21:00 at 0.81 |
| NFP above 1.5 on the release bar (15:30 server) | 4 Sep 3.21 (26 of 27 pairs busy); 2 Oct 2.91 (28 of 28) | 2.31; 1.85 |
| No negative RS | 0 | 0 |
| Daily vol about 4–15% | 4.8–8.4% (median 6.4%) over 290 dates | the same |

**Why the median:** with the mean, the days with US data at 15:30 server (8:30 New York) and FOMC at 21:00 lift "normal" for those hours. Ordinary days then read quiet exactly when the news usually comes, and the whole index centres on 0.90. The median of the 20 days isn't lifted by the few news days, so the index centres on 1.0, as the spec's test expects.

**Word mix** (default settings, share of open time):
- **Chip:** VERY QUIET 0.2%, QUIET 3.4%, NORMAL 77.7%, BUSY 15.6%, VERY BUSY 2.5%, EXTREME 0.5%.
- **States:** heating up 25%, cooling 29%, settling 28%, waking up 18%.
- **Insight line:**
  - normal 55%
  - one currency busy, the rest normal 23%
  - broad 14%
  - narrow 4%
  - quiet 3.5%
  - quiet but one currency busy 0.1%
  - mixed 0.0%
- **Named currencies:** JPY 9% of the time, CHF 2%, NZD 2%, AUD 1.5%; when BUSY or above, a median 74% of pairs are busy.
- **Today:** quiet 2%, normal 85%, busy 13%, very busy 0.2%; the word changes about once a day.
- **The latest daily rows (30 Oct):** 20-day 6.1%, 5-day 6.6%, 37th percentile: `Busier than the month · rising`, `About average for the year`. The calmest stretch of the year was 28 Aug – 2 Sep (percentile 0–1).

**Flicker** (changes per weekday, 288 bars; all with the median baseline). The spec's 0.02 deadband with no hysteresis changed the chip text 46 times a day. Most of that was the reading crossing 1.0, now that it centres there.

| Deadband | Hysteresis | Busy on smoothed ratio | State | Level word | Chip text | Insight line |
|---|---|---|---|---|---|---|
| 0.02 | 0 | no (spec) | 36.7 | 10.6 | 45.9 | 41.4 |
| 0.05 | 0.05 | yes (**default**) | 21.4 | 6.1 | 27.3 | 23.0 |
| 0.05 | 0.10 | yes | 19.6 | 4.6 | 24.0 | 19.2 |
| 0.08 | 0.10 | yes | 13.4 | 4.6 | 17.7 | 19.2 |

The default is the middle row. The chip changes about every 50 minutes on average, and the strip and the figures still show every move. The thresholds were set from the share of time and the change counts above, never from what price did next. The spec calls them starting values to tune after watching it live, which `InpSlopeDeadband` and `InpWordHysteresis` allow.

**Monday's first half hour:** with plain 1-hour windows, the first 15–30 minutes of the week read 0.0–0.6. The window reached back into the weekend while the baseline days had full hours. Counting only open slots fixed that (`RvOpen`). The first 1–2 bars are then single-bar noise (0.0 to 5.0), hence `MARKET OPENING` until half the window is open.

## Where it departs from the spec

| Spec | 1.00 | Why |
|---|---|---|
| A line in a sub-window (`DisplayMode`, `LevelLines`, `ShowShortLine`), 5-line label | a chart panel in words, a 12-hour strip, figures in tooltips (1.03: beside the words, and in boxes on click) | Galib's request |
| Baseline = mean of the 20 days | median by default, mean as an option | news days lift the mean; see the replay |
| Deadband 0.02, plain 1.0 split, breadth on raw ratios | deadband 0.05, 0.05 hysteresis on words, the 1.0 split and busy pairs, busy judged on the smoothed ratio | flicker; see the replay |
| 1-hour window on every bar | only open slots count, no reading in the first half hour after a weekend | Monday's first bars read near 0 |
| Breadth count | the same count, plus the leading currencies | Galib's extra; currencies, never pairs |
| `MaxHistoryDays`, incremental updates | dropped: a full recalculation once per bar | nothing is drawn per chart bar, so 28 × 7,500 bars per bar is cheap |
| Inputs without a prefix (`SymbolSuffix`) | house `Inp` prefix, plus `InpSymbolMap` | house style; the map lets you drop a pair on purpose to test 27/28 |
| Sunday D1 bars skipped | weekend (Sat and Sun) D1 bars skipped | Saturday bars are just as short |

## Published for SmaEngulfScanner (1.01)

`Publish` runs every second from `OnTimer` and writes these temporary terminal global variables (F3 lists them; they go when the terminal closes). `FXV_TIME` is written last.

| Name | Value |
|---|---|
| `FXV_TODAY` | the Today reading (`g_today`, 1.0 = a normal day so far), or −1 while loading, in the first 2 hours of the server day, at the weekend or with no reading |
| `FXV_TIME` | the local time it was written: the heartbeat, as CurrencyStrengthMatrix's `CSM_L_TIME` |
| `FXV_UPTO` (1.02) | the GMT end of the last bar the readings include (the server's offset from `TimeTradeServer` − `TimeGMT`, whole quarter hours), 0 when not live |
| `FXV_HN` (1.02) | how many finished hours follow: the strip's bars whose hour has ended, at most 12 |
| `FXV_H<i>`, `FXV_HT<i>` (1.02) | finished hour i, newest first: its strip bar (the smoothed ratio at the hour's newest bar) and the hour's start in GMT |

SmaEngulfScanner 1.28+ reads them: while `FXV_TODAY` is above 1.0, its alerts carry on after 15:00 London until 15:00 New York. Since 1.29 they stop for the day after the first finished hour from 15:00 London at 1.0 or below, and a candle closing on the hour waits until `FXV_UPTO` has reached that hour. A heartbeat older than 30 s counts as no FXVolIndex, so removing the panel ends that within 30 s. Keep the names and the value; the scanner's `GV_FXV` and `VolBusy` depend on them. Several FXVolIndex panels in one terminal write the same value.

## Daily history file for Ledger (1.06)

**Unchanged in 1.07:** FX 28 only, the same columns and values. The other groups are not in it.

Galib's request (13 November 2026): Ledger should tag each trade with the weekly and monthly figures as they stood when it opened. Those figures (THIS WEEK's 5-day and 20-day vol, its words, THIS YEAR's rank) are worked out once per server day from completed D1 bars, so they are fixed all day: the figure for a trade is the row for its day. `WriteHistory` writes that history, so Ledger tags past and imported trades too, for accounts in any terminal.

- **File:** `Common\Files\FXVolIndex\<server>_daily.csv` (`FileServer`: the trade server's name with `\/:*?"<>|` as `_`). ANSI, CRLF. Written at the end of `CalcDaily` (start-up and each new server day) to a `.tmp` file and moved over the old one, so Ledger never reads half of it. If the move fails (Ledger reading it just then), each recalculation tries again (`g_fhPending`).
- **One row per date**, oldest first, the last `FILE_DATES` (500, about 2 years of weekdays):

| Column | What |
|---|---|
| `date` | the server date (yyyy-mm-dd) of the newest completed D1 bar the figures include. The panel shows this row all the next server day. |
| `vol_5d`, `vol_20d` | 5-day and 20-day FX vol, % a year (THIS WEEK's "5 days" / "20 days"), 2 decimals |
| `ratio` | `vol_5d / vol_20d`, 3 decimals |
| `week` | the THIS WEEK words for that date (`WeekText(StateOf(ratio >= 1, WeekDirAt))`), e.g. `Busier than the month · rising` |
| `year_pct`, `year` | the 20-day vol's rank among the 250 dates ending at it (`YearPctAt`, as THIS YEAR) and its words; empty without a full 250 |
| `pairs` | pairs in the 20-day figure |

- **Same rules as the panel:** `YearPctAt` and `WeekDirAt` are the code `CalcDaily` used inline until 1.05, moved out so the panel's newest values and every row use one copy. The newest row equals the panel's THIS WEEK and THIS YEAR.
- **Longer history:** with the file on, `CalcDaily` loads `FILE_DATES` more dates of D1 (about 1,160 bars per pair), so the oldest row still has a full year before it. Each date's figures use only bars on or before it, so the panel's are the same. Fusion's D1 goes back to 2012; FTMO's starts in January 2025, so its oldest rows have no year rank.
- **Checked against the JS copy:** `dailySeries` / `percentile` / `directions` in `research/fxvol_test/fxv_rules.js` on Fusion's `Daily.hc` rebuild the same file (Ledger's tests use its format).
- **Ledger 1.18** reads it (`electron/vol-watch.js`, `shared/fxvol.js`): a trade opened on server day X gets the latest row before X. Keep the folder, file name and column names; Ledger reads columns by name.

## Details on click (1.03)

Clicking a row opens its box under the panel at the same width. When it doesn't fit below (a bottom corner or a short chart), it opens above.
- **One box at a time:** clicking another row switches it; clicking the same row (or the same strip bar) or the box's `×` closes it.
- **Live:** the box is rebuilt with each recalculation, so it updates. Chart scrolling and zooming redraw the panel, but the box is redrawn only when its content or place changed (`g_detKey`), so it doesn't flicker.
- **Times:** shown as `17:00 MT5 · 19:00 local`, where local is the PC's clock (`LocalOff`: `TimeLocal` − `TimeTradeServer`, whole quarter hours).

| Click on | Box | What it shows |
|---|---|---|
| Title | ABOUT | pairs found and read, missing pairs and those without a reading; status; the measure; the last bar read; the clock offset; what is published for SmaEngulfScanner (`FXV_TODAY`, finished hours) |
| Chip | THE LAST HOUR | now, raw, 3 bars ago and an hour ago; direction and for how long (`g_dirSince`); pairs read and busy; what normal means; the word and state rules |
| Insight line | WHO'S MOVING | busy count and the broad rule; the 8 currencies, busiest first, each with a bar, its pairs' median smoothed ratio, busy x/n and word |
| Last 12h (label or a bar) | LAST 12 HOURS | each hour, newest first: MT5 and local time, word, ratio, busy pairs then, and `broad` or the leading currency (from `g_hPE`, each pair's smoothed ratio per slot). The clicked hour is marked `›` |
| Usually | USUALLY | this hour's usual level; the usual busiest, second (at least 3 h away) and quietest hours; a 24-bar chart of the usual day with this hour outlined and the rollover hour grey, labelled in MT5 and local hours |
| Day gauge (1.07; Today until 1.06) | DAY (FX 28) | the ratio, or when it starts; its rank among the completed days, and their dates; since server midnight, bars so far and pairs read; today's busiest and quietest hours in the last 12; the `FXV_TODAY` note |
| Week gauge (This week) | WEEK (FX 28) | the 5-day vol's rank; 5-day and 20-day vol; the ratio now and 3 days ago, and its words; the last 5 completed days, each against its own last 20 (`DayRatio`); the formula |
| Month gauge (This year) | MONTH (FX 28) | 20-day vol and its percentile; a month ago (21 dates) and 3 months ago (63); the year's low and high with dates; the percentile words |
| A group's section (1.08; a grid row in 1.07), or FX 28's section header | FX 28 / SGD · MXN / METALS / INDICES / OIL | the group's Today / week / month and its Day rank; one line per symbol (FX 28: per currency) with now, today, week and month rank and 20-day vol; the usual busiest hour, shut and reopen hours; missing symbols |
| A section's Pivots row (1.10) | PIVOTS (FX 28) / (SGD · MXN) … | today's width against its usual and its bar's date; the trend and both means; the last 10 pivots with day, bar, value and word; each currency (FX 28) or symbol with its width as % of price, against its usual and its trend; how it is worked out |

**Clicks:**
- **Event:** `OnChartEvent` passes `CHARTEVENT_OBJECT_CLICK` on `FXV_*` objects to `OnPanelClick`, and `DetailOf` maps the name to a box: `hd_` ABOUT, `ch_` THE LAST HOUR, `in` WHO'S MOVING, `sl` / `sn` / `sb<i>` / `st_` LAST 12 HOURS, `r0`–`r3` the rows, `gh<g>` / `gr<g>` a group's section, `pv<g>` a section's Pivots row (1.10, `DET_PIVOT` + g).
- **Hit areas:** each row has a background-coloured hit rectangle behind its labels (`in_hit`, `st_hit`, `r<i>_hit`).
- **Z-order:** `OBJPROP_ZORDER` is panel 0, hit areas 1, labels and bars 2, the box 3–5, so the click goes to the row.
- **The box's objects** are `FXV_d_*`.

## Code map

| Function | |
|---|---|
| `CheckSettings` | validates the base timeframe, clamps the counts |
| `LoadBrokerSymbols`, `TrySymbol`, `ScanSymbol` | a copy of FxMomentumMatrix's lookup (`Include/FxMomentumMatrix.mqh`), which sits in FMM's body include and can't be included alone |
| `ResolvePair`, `ResolvePairs` | names, prefix, suffix, `InpSymbolMap` |
| `BarRS`, `MedianOf`, `BaseOf` | Rogers-Satchell, median, the baseline's median or mean |
| `LoadPairM5`, `BuildOpen` | bars onto the grid, open slots |
| `BaselineDays`, `RvOpen`, `PairRatio`, `PairToday` | the seasonal baseline, one pair's ratio and today |
| `MarketAt` | one slot: per-pair ratios and their median, opening |
| `BuildHistory` | the last 14 hours, EMA, direction, words, states, busy pairs, strip, today, mode |
| `Leaders`, `InsightText` | leading currencies and the insight line |
| `LoadPairD1`, `D1AtOrBefore`, `PairVol`, `DayRatio`, `Aggregate`, `CalcDaily` | daily vol, percentile, the week's state; since 1.03 also the 20-day series (`g_dVal`) and the last 5 days' day ratios |
| `UsualProfile`, `RolloverHour`, `UsualPeak`, `UsualLow`, `UsualText`, `HourNow` | the Usually row (1.03) |
| `LevelOf`, `LevelLow`, `StateOf`, `*Text`, `*Color` | words and colours |
| `DrawPanel`, `Row`, `Fig`, `Mark`, `MakeLabel`, `MakeRect`, `TextOrDelete` | the panel (FxMomentumPanel's helpers); figures and click marks since 1.03 |
| `ResolveIndexSym`, `AddCand`, `ExtraGroup` | 1.07: the other groups' symbols (index and oil lookup from SesCompanion) |
| `BuildMarkets`, `HourStates`, `SymUsual`, `GroupMedian` | 1.07: the groups' open slots, each symbol's hours, now, today and usual day, the group medians |
| `CalcMarketsDaily`, `SymDaily` | 1.07: each symbol's 5-day and 20-day vol and ranks, the groups' week and month |
| `CalcDayDist`, `GroupDayDist`, `GroupDayPct`, `DayPct`, `DayDistShort`, `DayDistLog` | the Day gauges' yardsticks (M15 sums) and today's rank: FX 28 (1.07), every group (1.08); retries while a group's M15 bars are loading, and the log line (1.12) |
| `GaugeRow`, `GaugeRowN`, `GroupSection`, `GroupListed`, `CellToday`, `CellPct`, `GaugeWord`, `DayWord`, `CellLevel`, `CellBucket`, `DetGroup` | gauges (1.07), the groups' sections (1.08), group boxes |
| `OnPanelClick`, `DetailOf` | clicks (1.03) |
| `DrawDetail`, `DrawUsualChart`, `BuildDetail`, `DL`, `KV`, `DLWrap`, `Det*` | the detail box and its contents (1.03) |
| `LocalOff`, `LocalHM`, `Both`, `DateText`, `ClockText` | MT5 and local times (1.03) |
| `DebugLine` | `InpDebugLog` |
| `Publish`, `SetGv` | `FXV_TODAY` / `FXV_TIME` for SmaEngulfScanner (1.01); `FXV_UPTO`, `FXV_HN`, `FXV_H<i>`, `FXV_HT<i>` (1.02) |
| `YearPctAt`, `WeekDirAt`, `WriteHistory`, `FileServer` | the year's rank and the week's direction for any date (shared by the panel and the file), and the daily history file for Ledger (1.06) |
| `CalcPivots`, `PivTrend` | 1.10: each symbol's pivot widths against its usual, the sections' medians and trends (end of `CalcMarketsDaily`); the widths come from `LoadPairD1` (`dW`) |
| `PivotRow`, `PivLevel`, `PivWord`, `PivDirWord`, `PivColor`, `PivBarColor`, `DetPivot`, `PivLine` | 1.10: the Pivots rows and their box |

## Volatility by hour and weekday

The chip compares each hour with the same hour on past days, so it never says which hours are busy in general. [FxVolatilityByHour.md](FxVolatilityByHour.md) answers that with the same measure (Rogers-Satchell, the median of the 28 pairs, each pair's last 20 days), over four years of Fusion's M15 bars checked on FTMO:
- **Busiest:** 15:00–18:00 MT5, peaking at 17:00.
- **Second:** the London open at 10:00.
- **Quietest:** 22:00–00:00 and 06:00–08:00.
- **Days:** Monday is the quietest day, Wednesday to Friday the busiest.

## Known behaviour and limitations

- **Realized, not implied (certain).** It confirms what volatility is doing now; it says nothing about what options markets expect next.
- **Level skew (certain).** High-vol pairs like GBPJPY lift the daily level, so read `This year` (its own percentile), not the %.
- **Daylight saving (inference).** The baseline uses server time.
  - **When:** for 2–3 weeks around a US / EU clock change, the London open sits an hour off against some baseline days. The worst window is the gap between the EU change (late October) and the US change (early November), and the same in March.
  - **Effect:** readings around the opens may be off.
  - **Mitigation:** New York close servers (Fusion, FTMO) follow US DST, which limits this.
- **Broker data (certain).** Bars are built from each broker's bid quotes, so values differ a little between Fusion, FTMO and others.
- **History needed (certain).** It needs about 4 weeks of M5 history on every pair. A new terminal shows `LOADING`, then the pairs that loaded, then `Needs 10 weekdays of history first.` if the broker keeps less.
- **Monday 00:00 – 00:30** shows `MARKET OPENING`.
- **The first two hours of the server day** show `Too early to tell` for Today.
- **Late crosses:** a cross that ticks late into a bar is caught by the 60-s second pass. Bars that arrive later still (history repairs) change a closed reading.

## Testing a change

1. **JS copy:** change `research/fxvol_test/fxv_rules.js` the same way as the `.mq5`.
2. **Replay:** rerun `node fxv_replay.js "<Fusion history dir>"`. Compare with the tables above: the acceptance checks, the word mix and the change counts. `name=value` arguments override any setting, e.g. `baseline=mean deadband=0.02 levelHyst=0`.
3. **Deploy:** `deploy.ps1` must end with 0 errors, 0 warnings in every terminal.
4. **On a chart (Galib):**
   - Fusion shows no amber pair count (28 of 28).
   - `InpSymbolMap` `NZDCHF=XXX` gives `27 of 28`, with NZDCHF named in the ABOUT box (click the title).
   - The Experts log shows the first-calculation time.
   - F3 shows `FXV_TODAY` equal to the Today row's figure (−1 for the first 2 hours of the server day) and `FXV_TIME` updating every second (1.01). `FXV_HN` finished hours, each `FXV_H<i>` equal to that hour's ratio in the LAST 12 HOURS box, `FXV_HT<i>` its start in GMT (server time minus 2 or 3 hours on Fusion and FTMO), and `FXV_UPTO` the end of the last closed M5 bar in GMT (1.02).
   - With `InpDebugLog` on for an hour, the log lines should match `node fxv_replay.js "<dir>" dump=<YYYY-MM-DD>` for the same bars. Run the dump once the terminal has written the new bars to its `M5.hc`, which happens when MT5 closes.
   - Clicking each row opens its box under the panel, another row switches it, and the same row or `×` closes it. In a bottom corner it opens above. The figures match the boxes (1.03).
   - `Common\Files\FXVolIndex\<server>_daily.csv` exists after a restart, and its last row matches the THIS WEEK box (5 days, 20 days, the ratio and the words) and the THIS YEAR rank (1.06). Ledger's Settings → MT5 connection counts its days.
   - The gauges show markers once the history is in, and the Day gauge shows its rank from 2 hours into the server day. The groups' sections fill one by one (1.08), all within a few minutes of loading, and the Experts log says `FXV: Day gauges' M15 history in after N tries` with each group at 250 days (1.12); indices and oil read `Closed` in their breaks (00:00–01:00 MT5). FTMO names the symbols it hasn't got in their group's box (1.07). A detail box that fits neither under nor above the panel opens beside it (1.08).
   - Ledger's file is unchanged by 1.07: after a reload, its rows for past dates equal `research/fxvol_test/baseline_1.06/` (saved on 21 Nov 2026 from 1.06).
5. **Pivots (1.10):** after a change to the Pivots rules (or to DailyPivots' formula or day), change `pivotWidths` / `pivotNow` / `pivotTrend` / `pivotLevel` in `fxv_rules.js` too, rerun `node pivot_width.js "<Fusion history dir>" [day=YYYY-MM-DD]` and `node pivot_dir.js "<dir>"`, and compare with [Pivots](#pivots-110). On a chart: each section's Pivots row reads the same as `pivot_width.js` for that day, once the terminal has written the day before's bar to `Daily.hc` (when MT5 closes). On a pair's chart with DailyPivots in "Last N days" view, its S3 to R3 gaps day by day match that pair's widths in the box (FX 28's box shows currencies, so check a group symbol such as XAUUSD or US500).
6. **Groups (1.07):** after a change to the groups' measure, rerun `node multi_replay.js` and `node multi_daily.js` (their arguments: `Common\Files\FMM_export\<server>` and `IMM_export\<server>`) and compare with [All markets](#all-markets-107). Keep `FXV_EXTRA` / `FXV_INDICES` / `FXV_OIL` equal to SES's lists.
7. **Docs:** update these notes, the README row and section, and CHANGELOG.
