# FX volatility by hour and weekday

Which hours and weekdays the FX market moves most, measured the way [FXVolIndex](FXVolIndex.md) measures. The data is four years of Fusion's M15 bars for the 28 major and minor pairs (2022-10-15 to 2026-10-21, 1031 weekdays), checked on FTMO's.

**1.0 = an average hour.** Each pair is scaled by its own last 20 days, so a calm year and a stormy year count the same, and the market value is the median of the 28 pairs.

**Clocks.** Fusion and FTMO run on New York close time: **MT5 time = New York + 7 hours**, all year, so US data at 8:30 New York is always 15:30 on the chart. **UAE time = MT5 + 2 hours** from the first Sunday of November to the second Sunday of March (now), and **MT5 + 1 hour** the rest of the year.

The same report as an interactive page, with a clock switch and figures on hover: [FxVolatilityByHour.html](FxVolatilityByHour.html). Download it and open it in a browser; GitHub shows only its source.

## The short answer

- **Busiest: 15:00–18:00 MT5, every weekday**, peaking in the hour from 17:00 (1.38x an average hour). In UAE time: 17:00–20:00 now, 16:00–19:00 in summer. That is 8:00 to 11:00 in New York: US data at 8:30, the New York open and the last hours of London, all at once.
- **Second: the London open, 10:00 MT5** (12:00 UAE now, 11:00 in summer), 1.10x. Frankfurt starts it an hour earlier, at 09:00 MT5 (0.97x).
- **Quietest: 22:00–00:00 and 06:00–08:00 MT5**, after New York and before London: 0.54–0.60x, roughly half an average hour. The busiest hour moves about 2.6 times as much as the quietest.
- **Days: Monday is the quietest**, about 9% below a usual day, and Tuesday a little below. **Wednesday, Thursday and Friday are the busiest**, too close to rank.
- **Hottest spots: Thursday 15:00–16:00 MT5** (1.50x) and **Friday 17:00–18:00 MT5** (1.50x). On the first Friday of the month, the NFP quarter-hour at 15:30 MT5 moves about 4 times an average quarter-hour.

## Every hour of the week

![FX volatility heatmap by hour and weekday](img/fx-vol-heatmap.svg)

Each square is one hour, the median of about 205 days. The session bars are approximate: Tokyo moves an hour against the MT5 clock with US daylight saving.

<details><summary>The figures</summary>

| MT5 | UAE now | UAE summer | All days | 95% range | Mon | Tue | Wed | Thu | Fri |
|---|---|---|---|---|---|---|---|---|---|
| 00:00 | 02:00 | 01:00 | **0.84** a bit quiet | 0.82–0.88 | 0.95 | 0.80 | 0.82 | 0.84 | 0.83 |
| 01:00 | 03:00 | 02:00 | **0.66** quiet | 0.64–0.68 | 0.95 | 0.59 | 0.61 | 0.63 | 0.61 |
| 02:00 | 04:00 | 03:00 | **0.61** quiet | 0.59–0.64 | 0.69 | 0.56 | 0.59 | 0.63 | 0.60 |
| 03:00 | 05:00 | 04:00 | **0.84** a bit quiet | 0.83–0.85 | 0.88 | 0.83 | 0.83 | 0.84 | 0.83 |
| 04:00 | 06:00 | 05:00 | **0.84** a bit quiet | 0.82–0.86 | 0.85 | 0.83 | 0.85 | 0.87 | 0.81 |
| 05:00 | 07:00 | 06:00 | **0.70** quiet | 0.68–0.71 | 0.68 | 0.70 | 0.71 | 0.71 | 0.69 |
| 06:00 | 08:00 | 07:00 | **0.60** very quiet | 0.59–0.61 | 0.59 | 0.61 | 0.59 | 0.61 | 0.59 |
| 07:00 | 09:00 | 08:00 | **0.59** very quiet | 0.58–0.60 | 0.57 | 0.60 | 0.57 | 0.60 | 0.59 |
| 08:00 | 10:00 | 09:00 | **0.69** quiet | 0.68–0.71 | 0.68 | 0.72 | 0.70 | 0.70 | 0.69 |
| 09:00 | 11:00 | 10:00 | **0.97** average | 0.95–0.98 | 0.94 | 0.98 | 0.98 | 0.98 | 0.97 |
| 10:00 | 12:00 | 11:00 | **1.10** a bit busy | 1.08–1.11 | 1.10 | 1.14 | 1.08 | 1.11 | 1.07 |
| 11:00 | 13:00 | 12:00 | **1.00** average | 0.98–1.02 | 0.98 | 1.02 | 0.99 | 1.01 | 1.00 |
| 12:00 | 14:00 | 13:00 | **0.89** a bit quiet | 0.87–0.90 | 0.86 | 0.90 | 0.88 | 0.88 | 0.89 |
| 13:00 | 15:00 | 14:00 | **0.81** a bit quiet | 0.80–0.83 | 0.80 | 0.81 | 0.82 | 0.84 | 0.79 |
| 14:00 | 16:00 | 15:00 | **0.87** a bit quiet | 0.85–0.89 | 0.85 | 0.86 | 0.85 | 0.90 | 0.87 |
| 15:00 | 17:00 | 16:00 | **1.17** a bit busy | 1.14–1.21 | 1.00 | 1.11 | 1.16 | 1.50 | 1.29 |
| 16:00 | 18:00 | 17:00 | **1.26** busy | 1.24–1.29 | 1.13 | 1.25 | 1.25 | 1.38 | 1.33 |
| 17:00 | 19:00 | 18:00 | **1.38** busy | 1.35–1.41 | 1.23 | 1.39 | 1.40 | 1.41 | 1.50 |
| 18:00 | 20:00 | 19:00 | **1.03** average | 1.01–1.05 | 0.92 | 1.04 | 1.03 | 1.09 | 1.08 |
| 19:00 | 21:00 | 20:00 | **0.80** a bit quiet | 0.79–0.82 | 0.72 | 0.80 | 0.79 | 0.85 | 0.84 |
| 20:00 | 22:00 | 21:00 | **0.70** quiet | 0.69–0.72 | 0.63 | 0.69 | 0.76 | 0.75 | 0.71 |
| 21:00 | 23:00 | 22:00 | **0.64** quiet | 0.63–0.64 | 0.59 | 0.62 | 0.72 | 0.67 | 0.62 |
| 22:00 | 00:00 | 23:00 | **0.57** very quiet | 0.57–0.58 | 0.53 | 0.56 | 0.63 | 0.61 | 0.58 |
| 23:00 | 01:00 | 00:00 | **0.54** very quiet | 0.52–0.55 | 0.46 | 0.50 | 0.54 | 0.51 | 0.72 |

The same figures are in [data/fx-vol-by-hour-2022-2026.csv](data/fx-vol-by-hour-2022-2026.csv).

</details>

## The day in words

| MT5 | UAE now | UAE summer | Usually | What happens |
|---|---|---|---|---|
| 22:00–02:00 | 00:00–04:00 | 23:00–03:00 | Quiet (0.61) | Late New York and the rollover: the quietest part of the day. The midnight hour only looks busier on bid bars because spreads widen at rollover. |
| 03:00–05:00 | 05:00–07:00 | 04:00–06:00 | A bit quiet (0.84) | Tokyo open: a small rise, still below an average hour. |
| 06:00–09:00 | 08:00–11:00 | 07:00–10:00 | Quiet (0.63) | Asia lunch until Frankfurt: a lull before Europe. |
| 09:00–12:00 | 11:00–14:00 | 10:00–13:00 | Average (1.03) | Frankfurt and the London open, peaking at 10:00 MT5. |
| 12:00–15:00 | 14:00–17:00 | 13:00–16:00 | A bit quiet (0.86) | London midday: a dip while Europe waits for New York. |
| 15:00–18:00 | 17:00–20:00 | 16:00–19:00 | Busy (1.27) | US data, the New York open and the London close overlap: the busiest stretch of the day. |
| 18:00–22:00 | 20:00–00:00 | 19:00–23:00 | A bit quiet (0.79) | New York afternoon after London closes: activity fades hour by hour. |

## Which weekday

A day's volatility against a usual day of its last 20.

| Day | 2022–2026 (M15) | 95% range | 2000–2026 (daily bars) | |
|---|---|---|---|---|
| Monday | 0.91 (-9%) | 0.88–0.92 | 0.93 | Quietest day |
| Tuesday | 0.96 (-4%) | 0.94–0.98 | 0.99 | A little below a usual day |
| Wednesday | 1.01 (+1%) | 1.00–1.03 | 1.02 | Busiest |
| Thursday | 1.02 (+2%) | 1.00–1.04 | 1.03 | Busiest |
| Friday | 1.00 (+0%) | 0.98–1.03 | 1.01 | Busiest |

## The exact quarter-hours

The times are measured; what usually happens at each one is a reading of the calendar, not a test.

| MT5 | UAE now | Level | Usually there |
|---|---|---|---|
| 17:00 | 19:00 | 1.40x | 10:00 New York: US data at 10:00 and the New York option expiry |
| 17:45 | 19:45 | 1.31x | the run-up to the 16:00 London fix |
| 16:45 | 18:45 | 1.30x | 15 minutes after the New York stock open |
| 16:30 | 18:30 | 1.26x | the New York stock open, 9:30 New York |
| 15:30 | 17:30 | 1.21x | US data at 8:30 New York: NFP, CPI, retail sales, jobless claims |
| 17:30 | 19:30 | 1.21x | half an hour before the London fix |
| 17:15 | 19:15 | 1.18x | after the 10:00 New York data |
| 10:00 | 12:00 | 1.13x | the London open, 8:00 London |

**NFP:** the 15:30 MT5 quarter-hour reads 4.34x on the first Friday of the month (48 Fridays) against 1.29x on other Fridays.

## For the trading day

- **An hour before the London open** is 09:00 MT5: 11:00 UAE now, 10:00 UAE in summer. It is the first hour back to about average (0.97x); the hour before it is still the Asian lull (0.69x). SmaEngulfScanner 1.27 starts its alerts at this hour (07:00 London).
- **The busiest stretch comes 5–8 hours later**, 17:00–20:00 UAE now and 16:00–19:00 in summer. SmaEngulfScanner's alerts end at 15:00 London, 19:00 UAE now, just as the busiest hour starts.
- **11:00–21:00 UAE now** (10:00–20:00 in summer) holds every hour that is above average.
- **Busier is not better.** Bigger candles mean more opportunity and wider stops and slippage, above all on US data at 15:30 MT5. This shows when the market moves, not when a setup works; the Ledger trades are the guide to that.

## How sure this is

- **Every year.** In each of 2023, 2024, 2025, 2026 the three busiest hours were 17:00, 16:00 and 15:00 MT5, and Monday was the quietest day. The quietest hours were always among 22:00, 23:00, 01:00, 02:00, 06:00 and 07:00 MT5.
- **A second broker.** FTMO's data ranks the 120 hour-and-day squares in nearly the same order (rank agreement 0.99), 0.01 apart on average. FTMO's weekdays: Mon 0.91, Tue 0.96, Wed 1.02, Thu 1.02, Fri 0.99.
- **26 years of daily bars.** Monday 0.93, Tuesday 0.99, Wednesday 1.02, Thursday 1.03, Friday 1.01. Monday is the lowest and Tuesday next in each decade since 2000.
- **Ranges are tight.** Each square holds about 205 days; its 95% range is usually within ±0.03 of the value (±0.10 at most). The weekday ranges for Wednesday, Thursday and Friday overlap, so their order isn't settled.
- **Midnight on the MT5 clock.** Bars at rollover widen their bid range with the spread, so 00:00 MT5 reads 0.84x on high-low but only 0.66x close to close. Treat it as quiet.
- **Holidays are included.** US Thanksgiving Thursdays read 0.75–0.84x a usual day and the days around Christmas 0.6–0.95x; medians keep them from moving a weekday.
- **What it isn't.** Past realized volatility from bid bars, not implied volatility and not a forecast for any one day. A data release or a shock can make any hour busy.

## Method and data

- **Measure:** Rogers-Satchell variance of each M15 bid bar, summed per hour, as in FXVolIndex. Each pair's hour is divided by an average hour of its own last 20 weekdays (the median day ÷ 24), then square-rooted. The market value is the median of the 28 pairs. A day is the same with the day's total.
- **Ranges:** 95% bootstrap ranges of the median, resampling whole weeks.
- **Data:** FxHistoryExport of Fusion Markets demo (main) and FTMO demo (check), 2022-10-15 to 2026-10-21; Fusion daily bars 2000–2026 (the short Sunday bars of 2008–2012 left out). Read-only, from `Common\Files\FMM_export`.
- **Script:** `research/fxvol_test/vol_map.js` (not in git): `node vol_map.js <FMM_export\<server>> out.json`. This page is written from its output by `make_report.js`.

*Made 2026-11-05.*
