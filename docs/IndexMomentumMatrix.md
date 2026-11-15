# IndexMomentumMatrix: design and maintenance notes

Current version: **2.08** (`#property version` in `IndexMomentumMatrix.mq5`). Object prefix `IMM_`.

The VALUE and MOVE math lives in `Include/IndexMomentumCore.mqh` (since 2.04). The index names, aliases, cash sessions and DST rules live in `Include/IndexSessions.mqh` (since 2.05). The cash-hours noise area (NOISE) lives in `Include/IndexNoiseArea.mqh` (since 2.08). All three are shared with the one-index chart panel [IndexMomentumPanel](#indexmomentumpanel-companion-panel), so both always show the same numbers. The FX version, FxMomentumMatrix (M30 and H1), uses the same core with its own defaults ([docs/FxMomentumMatrix.md](FxMomentumMatrix.md)), so a change to the core changes it too.

These notes cover what the indicator shows, how each number is calculated, every input, the code map, known behaviour and how to test a change. Read them before changing it.

## Purpose

CurrencyStrengthMatrix (CSM) for equity indices. Galib trades lower-timeframe trends: on FX, CSM shows him where the intraday momentum is, and then he opens that chart and looks for his pattern setup. IMM does the same for indices. One glance shows:

- which indices are moving;
- which way;
- whether each move is fresh, running, pulling back or stretched;
- in cash hours, whether today's move from the open is unusual for the time of day (NOISE, since 2.08: Galib wants insight into solid trends during cash hours, 15 Nov 2026).

It gives insight, not prediction. It has no signals, no alerts, and it never trades.

Versions 1.00–1.02 were built on papers that predict the end of the cash session (session score, fade and continuation states). Galib dropped that approach for 2.00, for two reasons:

- He wants the CSM view, not forecasts.
- 1.02 showed nothing outside cash hours, and 9 of his 11 index trades on 12–15 Oct 2026 opened outside cash hours.

Galib's spec for 2.00: `research/IndexMomentumMatrix_v2_Prompt.md` (not in git).

## How it works

### Timer

`OnCalculate` only fills the buffer. It fires on the chart symbol's ticks, which say nothing about the other indices. Everything else runs from a 1-second timer (`OnTimer` → `Recalc`): every second while loading, then every `InpRefreshSec` seconds. In Fixed mode the values don't depend on the host chart's symbol or timeframe.

`Recalc` runs these steps in order:

1. server time and offset;
2. per index: `UpdateSession` (CASH), `IMC_CalcMomentum` (VALUE), `IMC_CalcMove` (MOVE, ADX, STR);
3. loading check;
4. debug lines;
5. `UpdateChartValue` (buffer);
6. `BuildOrder`;
7. `DrawPanel`.

**Loading**, as in CSM: nothing is shown until every index that was found has momentum on every timeframe in use, or until 60 s have passed (`LOAD_TIMEOUT`). After that, rows still without data show `--` / `WAIT`.

### Symbols (`ParseSymbols`, `ResolveRow`)

Brokers name the same index differently: Fusion uses `EUSTX50` and `JPN225`; others use `US100.cash`, `DE40`, `SPX500`. A suffix input alone can't cover that, so for each name in `InpSymbols`:

1. Candidates: the forced name (`NAS100=USTEC`), else the typed name plus the built-in aliases (`g_kAlias`, 16 indices).
2. For each candidate: name + `InpSymbolSuffix`, then the bare name, as exact matches (`SymbolExist`).
3. Otherwise `ScanSymbol`: any broker symbol that is the candidate plus a suffix, ignoring case.
   - The suffix must start with `.` `-` `_` `#`, or be `CASH`, `M`, `C`, `I`, `R`, `PRO` or `ECN`, so `US30` never matches `US3000`.
   - Preference goes to no suffix, then a `cash` suffix, then the shortest. Symbols in a path containing "FUT" rank last.
4. Only the name that is found goes through `SymbolSelect`. Existence checks never add symbols to Market Watch (the RoundNumberAudit script once filled Fusion's Market Watch with ~35 extra symbols).

A name that isn't found shows `N/A`, and the Experts log lists the names tried. The cap is 20 rows (`MAX_ROWS`).

### Momentum: VALUE (`IMC_ReturnSeries`, `IMC_SmoothSeries`, `IMC_CalcMomentum`)

This is a port of `Include/CurrencyStrengthCore.mqh`, per index instead of per currency. It lives in `Include/IndexMomentumCore.mqh`:

| Step | CSM function | IMM |
|---|---|---|
| r = ln(close / close N bars back) ÷ ((ATR(14) / close) × √N), N = 14, at bar shifts 0 … m−1 (0 = the forming bar) | `PairReturnSeries` | `IMC_ReturnSeries`, always ATR-normalized |
| EMA(3) from the oldest of those bars to the current one, m = 3 × 4 = 12 bars | `StrengthOnTF` | `IMC_SmoothSeries` |
| value = 0.65 × primary + 0.35 × confirmation, or the primary alone if the confirmation has no data | `CalculateStrength` | `IMC_CalcMomentum` |
| z-score across the basket | `ZScoreSubset` | **not used** |

r is the move in "expected moves". ATR is about 1.6 times a bar's standard deviation, so on pure noise VALUE has a spread of about ±0.6 and stays within ±1 about 89% of the time. A steady trend reads about 1.2–2.5. On Fusion's real data (M15 + H1) the spread is ±0.55: VALUE is beyond ±1 7% of the time, beyond ±1.5 1%, and almost never beyond ±2. The EMA runs across bars, not across timer ticks, so a reload (MT5 reloads on every timeframe change) gives the same value.

**Why no z-score.** In FX every pair is one currency against another, so strength has to be relative. An index isn't priced against the other indices. On a day when everything rallies, a z-score would paint half of them "weak". So VALUE is each index's own move: + is up, − is down. Sorting strongest up to strongest down reads the same as CSM's strong-to-weak list. Because the scale is fixed rather than relative, a quiet day shows short bars everywhere, which is itself information.

**Timeframes** (`InpTFMode`, as CSM's "Strength timeframe"):

| Mode | Timeframes |
|---|---|
| Fixed (default) | `InpTimeframe` M15 + `InpConfirmTF` H1, blended 0.65 / 0.35. 14 bars is 3.5 hours on M15 and 14 hours on H1. The move state is measured on M15 too. |
| Chart timeframe | the chart's own timeframe, no blend. MT5 reloads the indicator on a timeframe change, so it follows the chart. |

**Why M15 + H1** (2.02; CSM, 2.00 and 2.01 use H1 + H4). H1 + H4 looks back 14 hours and 2.3 days, which describes yesterday-to-today, not this session. A simulation of the formulas tested this: one index starts a steady trend while 11 others are pure noise, and the question is how often it ranks in the top 2 of 12 (chance alone is 17%).

| Trend | Settings | 2 h | 4 h | 6 h | 8 h |
|---|---|---|---|---|---|
| Strong (~2% over 8 h) | H1 + H4 | 27% | 36% | 57% | 74% |
| | M15 + H1 | 48% | 78% | 81% | 86% |
| Normal (~1% over 8 h) | H1 + H4 | 20% | 23% | 33% | 39% |
| | M15 + H1 | 30% | 43% | 47% | 45% |

- The cost is a little more noise: noise rows beyond ±1 rise from 8% to 10%.
- M15 alone was no better than M15 + H1 and fell behind after about 6 hours. M5 alone did clearly worse: 14 bars that short carry too little signal against the noise.

For the H1-trend view CSM gives on FX, set H1 + H4.

### Move state: MOVE, ADX, STR (`IMC_CalcMove`)

A port of CSM's `PairMoveState`, measured on the primary timeframe (M15 by default), with IMM-only rules and thresholds (2.01, 2.03). The direction comes from the sign of VALUE.

- ADX(14), its value `InpADXSlope` (3) bars back, and its +DI / −DI lines.
- stretch = (close − EMA50) ÷ ATR(14), flipped for a down move, so + always means "beyond the EMA in the move's direction".

First match wins:

| MOVE | Rule (defaults) | Meaning |
|---|---|---|
| `—` | \|VALUE\| < 0.5 (`InpMinValue`) | no clear move: no arrow, state or stretch (IMM only) |
| `RANGE` | ADX < 23 | no trend |
| `EXT` | stretch > 6.0 (CSM: 3.0) | stretched, revert risk |
| `PULL` | stretch < −0.3 | trending, price pulled back across the EMA against the move |
| `PULL` | −DI above +DI on an up move (+DI above −DI on a down move) | trending, but the last bars push against the move (IMM only) |
| `EARLY` | ADX rising and stretch ≤ 3.0 (CSM: 1.5) | trend starting, room to run |
| `RUN` | anything else | mid-trend |
| `WAIT` | ADX / EMA / ATR data not loaded yet | |

The colours are CSM's: EARLY green, RUN pale green, PULL cyan, EXT amber, RANGE grey. The arrow is green ↑ or red ↓ from VALUE, grey on RANGE, and absent on `—`. The MOVE tooltip shows ADX, +DI, −DI and the stretch, and says which PULL rule applied.

**Why IMM's rules differ from CSM's:**

- **The `—` gate is CSM's own filter.** CSM's `PairMoveState` only runs on pairs whose strength gap is at least 1.0 (`InpMinSpread`). 2.00 labelled every row, so a flat row got a direction and a state from noise. In the synthetic test, 2.00 said EARLY or RUN 39% of the time on pure noise.
- **The DI check (2.01).** In the same test, 21% of those noise trend labels had the DI lines pointing the other way.
- **The gate is 0.5, not CSM's 1.0 (2.03).** CSM's 1.0 is on a z-score that spreads the currencies out. IMM's value is absolute: on real data it is beyond ±1 only 7% of the time (11% on pure noise). At 1.0, IMM found only 44% of real trends, and it took a median 12 hours.
- **EARLY ≤ 3 ATR and EXT > 6 ATR, not CSM's 1.5 / 3 (2.03).** A row that passes IMM's gate has already moved a lot in ATR terms: |VALUE| 0.5 means roughly 2 ATR in 14 bars. On real data the median stretch was 2.4 ATR at |VALUE| 0.5–0.75 and 4.5 ATR at 1–1.5.
  - With CSM's thresholds, 2.01 and 2.02 showed `—` 93% of the time and `EXT` almost all the rest. EARLY, RUN and PULL each rounded to 0%.
  - The [real-data test](#tested-on-real-data-fusion-m15-2022-2026) has the numbers.

### PIVOT (`PivotHit`, since 2.07)

The furthest daily Fibonacci pivot that today's price has reached in the row's direction. This is the PIVOT feature of CurrencyStrengthMatrix (POTENTIAL TRADES) and FxMomentumMatrix_H1, with the same function: `PivotHit` in `Include/DailyPivotHit.mqh`, shared with FMM, FxMomentumPanel and IndexMomentumPanel.

- **Levels:** DailyPivots' formula. Yesterday's D1 bar gives PP = (H + L + C) / 3, and R / S = PP ± 0.382, 0.618 and 1.000 × its range. "Today" is the newest D1 bar, as in DailyPivots, so the levels match the DailyPivots lines on the chart. Each level is rounded to the symbol's digits like DailyPivots' price labels, so a high that touches the shown level counts.
- **Direction:** from VALUE's sign:
  - up rows show R1 / R2 / R3 when today's high has reached them;
  - down rows show S1 / S2 / S3 when today's low has;
  - `—` means not even R1 / S1 yet, and `--` means daily data is still loading.
- **Colours:** R1 / S1 green, R2 / S2 yellow (CSM's level-2 colour), R3 / S3 amber. A level that has been hit is bold.
- **No clear move:** rows with `—` in MOVE show `--`. Their direction is noise, the same reason they get no arrow. FxMomentumMatrix doesn't list those pairs at all.
- **Tooltip:** today's high or low, PP and the three levels.
- **Use:** how far today's move has already travelled. R3 / S3 is the stretched end of a day; SmaEngulfScanner stops signalling there (1.09).

### NOISE (`Include/IndexNoiseArea.mqh`, since 2.08)

In cash hours only: how far price has moved from the cash open, in usual moves for this time of day. It is the Noise Area of Zarattini, Aziz & Barbon, "Beat the Market: An Effective Intraday Momentum Strategy for S&P500 ETF (SPY)" (Swiss Finance Institute 24-97, 2024; Concretum Bands on TradingView), shown as a reading, not a signal. Galib asked for it as insight into solid cash-hours trends, not to trade on alone.

- **Usual move (sigma):** for every 5-minute step of the cash session, the average of |close at the end of that step ÷ the session's open − 1| over the last `InpNoiseDays` (14) sessions. The open is the open of the session's first M5 bar. Sigma grows through the day: a move that is unusual at 10:00 is ordinary by 15:30.
- **Bands:** upper = max(open, last cash close) × (1 + `InpNoiseMult` × sigma), lower = min(open, last cash close) × (1 − `InpNoiseMult` × sigma). The last cash close widens the side a gap moved away from, so a gap alone doesn't count (the paper's gap rule).
- **Reading:** the distance beyond max / min(open, last cash close), in sigmas. `↑1.8×` = 1.8 usual moves above.
  - bold green / red at `InpNoiseMult` (1.0) or more: outside the noise area, an unusual move for this hour;
  - muted below it (inside), with the arrow showing which way it leans;
  - `0.0×` between the open and the last cash close;
  - `·` while the cash session is closed, `wait` while M5 history loads, `--` for an index without a known session.
- **Tooltip:** the bands' prices, where price is, since when it has closed outside at every 5-minute close (each close against its own step's band), the open, the last cash close and the gap, and the usual move by the close.
- **Sessions used:** the previous sessions on the exchange calendar with an M5 bar within 15 minutes of the open; a day without one is a holiday and is skipped. An early close counts only the steps it traded; a step that most of the 14 sessions lack keeps the sigma of the step before. The profile is built once per session (`INA_BuildProfile`), the reading on every refresh (`INA_Update`).
- **M5 steps,** not the paper's 1-minute bars. The paper only acts at :00 and :30, so 5 minutes is finer than its checks.
- **Not ported:** the paper's VWAP stop (index CFDs only have tick volume), its entries, sizing and exits.
- **The paper's numbers** (their in-sample backtest on SPY, May 2007 – early 2024, for context only): lookbacks of 5–90 days gave a Sharpe of 1.23–1.50, and a band at 1.5 gave the best risk-adjusted result. Only 37% of its trades won; its returns came from a few strong trend days. On 12 index futures (their FAQ) the Sharpe ranged 0.16–1.32: S&P 500 1.32, Nasdaq 1.23, S&P 400 0.80, Russell 0.45.

**How often** (Fusion's M15 export, 2022 – 16 Oct 2026, 755–1,211 sessions per index, 13,070 in all; `research/imm_test/noise_freq.js`, frequency only, never outcomes):

| Band at | Cash time outside | Sessions with a break | Outside for 1 h+ | Outside for 2 h+ | Closing outside | First break (median) | Spell outside (median) |
|---|---|---|---|---|---|---|---|
| **1.0 (default)** | 29% (26–31% by index) | 70% (62–75%) | 46% (39–51%) | 32% (25–37%) | 30% | 30–45 min after the open | 30–45 min |
| 1.5 | 16% (15–18%) | 49% (41–53%) | 28% (23–31%) | 18% (15–21%) | 17% | 45–75 min | 30–45 min |

- At 1.0, an index is outside its noise area on 7 sessions in 10, but most spells outside last under an hour. A spell of 2 hours or more comes on about a third of sessions. That is why the tooltip and the panel give the time held outside, not just the break.
- The European indices break a little more often than the Asian ones (GER40 74% of sessions, AUS200 64%).
- Measured on M15 steps (the export's), where IMM uses M5, so IMM sees slightly more, shorter spells. HK50's export lacks most of 2024 and early 2025 (795 sessions).

### CASH (`UpdateSession`, sessions and DST)

CASH is a dot (●) while the index's cash session is open, otherwise a dim `·`. The tooltip gives the session in server time and the time to the close, or to the next open. **It is information only**: VALUE and MOVE are calculated the same way at every hour. NOISE (2.08) runs only while it is open.

Each index has a cash session in **exchange local time**: built in (`g_kSess`), overridden by `InpSessions` entries of the form `NAME=ZONE HH:MM-HH:MM`. The tables, the DST rules and the session functions are in `Include/IndexSessions.mqh`, shared with IndexMomentumPanel's close countdown and NOISE.

| Zone | Rule |
|---|---|
| `NY` | UTC−5, UTC−4 from the 2nd Sunday of March to the 1st Sunday of November |
| `LON` | UTC+0, UTC+1 from the last Sunday of March to the last Sunday of October |
| `EU` | UTC+1, UTC+2 on the same dates as LON |
| `TKY` | UTC+9, no DST |
| `HKG` | UTC+8, no DST |
| `SYD` | UTC+10, UTC+11 from the 1st Sunday of October to the 1st Sunday of April |
| `SRV` or no zone | server time as typed, no DST handling |

The server offset is `TimeTradeServer() − TimeGMT()`, rounded to 30 minutes. A session is open when server time is inside the window on an exchange weekday and the symbol has quoted in the last 15 minutes (`QUOTE_STALE`).

On a New York close server (Fusion, 2026):

| Index | Server window | When |
|---|---|---|
| US500, NAS100, US30, US2000 | 16:30–23:00 | all year |
| GER40, EU50, FRA40, E35, UK100 | 10:00–18:30 | most of the year |
| | 11:00–19:30 | 9–27 March and 26–30 October (U.S. and EU DST don't line up) |
| JP225 | 02:00–08:30 | U.S. winter (2 Nov – 6 Mar) |
| | 03:00–09:30 | U.S. summer |
| HK50 | 03:30–10:00 | U.S. winter |
| | 04:30–11:00 | U.S. summer |
| AUS200 | 01:00–07:00 | 2 Nov – 6 Mar |
| | 02:00–08:00 | 9 Mar – 3 Apr and 5–30 Oct |
| | 03:00–09:00 | 6 Apr – 2 Oct |

## Panel

```
INDEX MOMENTUM
M15+H1 · LR14 · ATR14 · GMT+2 17:40                                 12/12
 # INDEX     VALUE DOWN               UP MOVE    ADX   STR PIVOT NOISE CASH
 1 NAS100    +2.31        |████████    ↑ RUN     27  +2.1 R2    ↑1.8×   ●
 2 GER40     +1.48        |█████       ↑ PULL    25  +0.9 R1    ↑0.7×   ●
 3 EU50      +0.35        |█             —       18    -- --    0.0×    ●
 ...
11 JP225     -1.40   █████|            ↓ RUN     24  +1.8 —       ·      ·
12 HK50      -2.05 ███████|            ↓ EXT     31  +6.4 S3      ·      ·
```

- **Row order:** strongest up first, strongest down last (`InpSortMode`), or the order of the symbol list. Rows without data go after the others, and `N/A` rows go last.
- **VALUE:**
  - Text and bar are on a green / red ramp, full at ±`InpBarFull` (2.0 since 2.01; it was 3.0). A strong trend reads about 1.2–2.5, and pure noise stays within ±1 about 89% of the time, so at 3.0 the bars rarely filled.
  - The bar grows from the centre axis: right for up, left for down.
  - The tooltip shows the M15 and H1 parts of the blend.
- **Click an index** to open its chart on `InpOpenTF` (M5), as CSM does (`OpenChart`, `OpenTemplatePath`):
  - a new chart gets `InpOpenTemplate`, by default `regular index template (clean)` (since 2.06);
  - an already open chart is only brought to the front, so nothing drawn on it is wiped.
  - **The clean template:** Galib's `regular index template` (Bollinger Bands, moving average, CandleCountdown, DailyPivots, StochDivergence, IndexMomentumPanel, and since 2026-10-31 CandleFib) with its saved drawings removed. The original carried 449 objects from the FRA40 chart it was saved on, which would be pasted onto every chart opened.
  - **Remaking it:** after changing the original template, remake the clean copy (remove every `<object>` block from the `.tpl`; it is UTF-16) and put it in `Templates/` and the terminal's `MQL5\Profiles\Templates`.
  - **Other terminals:** only Fusion has the template. Elsewhere the chart opens with MT5's default template and the Experts tab logs the error.
- **Width:** a row is 70 characters (`W_CHARS`; 64 until 2.07), the most that fits at 150% display scaling, as TrendPatternScanner. NOISE added 6 in 2.08; the bar track was narrowed by 6 characters in 2.07 to make room for PIVOT. Another column needs something else made narrower. Font metrics are measured on each draw (`MeasureFont`, from CSM).
- **Template safety** uses the CSM 2.41 pattern:
  - `OnInit` deletes leftover `IMM_` objects (templates save chart objects).
  - `CHART_EVENT_OBJECT_DELETE` is on, and deleting `IMM_bg` (an outgoing instance's `OnDeinit`) triggers a redraw.
  - `DrawPanel` rebuilds everything when `bg` is missing, because objects draw in creation order.
  - `MakeLabel` / `MakeRect` set every property on every call.
- **Corners:** objects are always placed from the top-left. For other corners, the position comes from the chart's pixel size, redrawn on `CHARTEVENT_CHART_CHANGE`.

## Inputs

| Group | Input | Default | |
|---|---|---|---|
| Indices | Indices (`InpSymbols`) | US500, NAS100, US30, US2000, GER40, UK100, EU50, FRA40, E35, JP225, HK50, AUS200 | comma-separated; canonical names or aliases; `NAME=BROKERSYMBOL` forces a name |
| | Broker suffix (`InpSymbolSuffix`) | "" | tried first; common suffixes are found anyway |
| Momentum | Momentum timeframe (`InpTFMode`) | Fixed | Fixed / Chart timeframe |
| | Return lookback (`InpROCPeriod`) | 14 | minimum 2 |
| | Primary / confirmation timeframe | M15 / H1 | Fixed mode; 2.00–2.01 and CSM: H1 / H4 |
| | Blend a confirmation timeframe (`InpUseMTF`) | on | Fixed mode |
| | Weight on primary (`InpPrimaryWeight`) | 0.65 | 0..1 |
| | ATR period (`InpATRPeriod`) | 14 | |
| | EMA smoothing (`InpSmoothPeriod`) | 3 | bars; 1 = none |
| Move state | MOVE and arrow from \|VALUE\| (`InpMinValue`) | 0.5 | below it: `—`. 2.01–2.02: 1.0. Lower = earlier, noisier labels (see the real-data test) |
| | ADX period / trending at / slope bars | 14 / 23 / 3 | |
| | EMA period (`InpExtEMA`) | 50 | |
| | EARLY up to / EXT above (`InpStretchEarly` / `InpStretchMax`) | 3.0 / 6.0 | ATRs from the EMA; CSM and 2.00–2.02: 1.5 / 3.0 |
| Cash sessions | `InpSessions` | the 12 defaults, in exchange time | `NAME=ZONE HH:MM-HH:MM;...`; unlisted indices use the built-in table, unknown ones the whole server day (and no NOISE) |
| Noise area | Sessions averaged (`InpNoiseDays`) | 14 | the paper's; 2–60 |
| | Band at (`InpNoiseMult`) | 1.0 | usual moves; the paper's 1.0 (1.5 was its best risk-adjusted) |
| Display | Corner, X, Y | top-left, 10, 22 | |
| | Font size / Row height | 9 / 0 (from font) | |
| | Colours | Dark | Dark / Light |
| | Row order | strongest up first | / list order |
| | Bar full at (`InpBarFull`) | 2.0 | 2.00: 3.0 |
| | Click: timeframe / template | M5 / `regular index template (clean)` | `.tpl` optional; "" = MT5's default template |
| | Refresh every N seconds | 5 | |
| Debug | Debug log (`InpDebugLog`) | off | one Experts line per index per new primary bar |

The momentum and move-state inputs have CSM's names. The defaults are CSM's too, except the stretch thresholds. `InpMinValue` plays the role of CSM's `InpMinSpread`.

## Debug log

With `InpDebugLog` on, each index writes one line when a new primary bar opens:

```
IMM dbg NAS100 (NAS100) M15: close 21034.5, 14 bars ago 20941.0, ln return +0.446%, ATR(14) 18.4 = 0.087% of price -> raw +1.36 | smoothed M15 +1.22, H1 +0.85 -> VALUE +1.09 | ADX 27.1 rising, +DI 29.4, -DI 14.2, EMA50 20990.6, stretch +2.39 ATR -> EARLY
```

**Check by hand:** raw = ln return ÷ (ATR% × √14). In the line above: 0.446 ÷ (0.087 × 3.742) = 1.36. Raw is the forming bar, unsmoothed. VALUE is the EMA-smoothed blend.

## Tested on real data (Fusion M15, 2022-2026)

Run on 17 Oct 2026, outside MT5, without changing anything in it. The 2.03 thresholds were first chosen on a smaller set: the terminal's M15 cache files, 487,000 readings, where six indices covered only June–October 2026. The tables below are the full export, and the [out-of-sample check](#out-of-sample-check) uses only the part that wasn't in the smaller set.

- **Data:** `Scripts/IndexHistoryExport.mq5` run in the Fusion terminal (`Common\Files\IMM_export\FusionMarkets-Demo`): all 12 indices, M15 from 2022. That gave 1,027,000 readings after warm-up.
  - US2000 starts in October 2023, as far back as the server goes.
  - Five indices hit the 100,000-bar cap and start between February and July 2022.
- **Checks:**
  - No broken bars.
  - Every bar that also sits in the terminal's cache files is identical.
  - H1 bars built from M15 matched MT5's own H1 cache: 37,022 of 37,022.
- **Replay:** IMM's math in Node: ATR = SMA of TR, ADX / DI as in MT5's ADX.mq5, EMA50, and the forming H1 bar at each M15 close.
  - Readings are taken at M15 closes, so flicker inside a bar isn't measured.
- **Scripts:** in `research/imm_test/` (not in git).
  - Run `node imm_fix.js "<folder>"` (the tables below), `node imm_robust.js "<folder>"` (splits by year, region and trend definition) and `node imm_oos.js "<folder>"` (out-of-sample check).
  - `<folder>` is either a terminal's `bases\<server>\history` (its M15 cache files) or an export folder from `Scripts/IndexHistoryExport.mq5` (`Common\Files\IMM_export\<server>`). The export gives every index the full history the broker serves, up to "Max bars in chart", and works for any broker.
  - The two sources give identical results on the same bars.

**Label mix** (share of time, all indices):

| Setting | `—` | RANGE | PULL | EXT | EARLY | RUN |
|---|---|---|---|---|---|---|
| 2.02 (gate 1.0, EARLY ≤ 1.5, EXT > 3) | 93% | 0% | 0% | 6% | 0% | 0% |
| **2.03 (gate 0.5, EARLY ≤ 3, EXT > 6)** | **63%** | **4%** | **2%** | **2%** | **8%** | **21%** |
| 2.00 rules on M15 + H1 (no gate, no DI) | 0% | 29% | 5% | 21% | 10% | 34% |

**Finding real trends.** Trend legs were marked with hindsight:

- a zigzag on M15 closes, reversing on a move of 2 H1 ATRs;
- only legs of at least 3 H1 ATRs and 2 hours were kept.

That gave 14,335 legs, median 12.3 hours long, covering 79% of the time.

| Setting | Legs found | Median wait | Move left at first label | Wrong-way | Label right |
|---|---|---|---|---|---|
| 2.02 (gate 1.0) | 45% | 13.0 h | 25% | 1% | 86% |
| M15 + H1, gate 0.75 | 71% | 7.8 h | 33% | 2% | 82% |
| **2.03 (gate 0.5)** | **88%** | **4.5 h** | **43%** | **5%** | **76%** |
| M15 + H1, no gate / DI | 97% | 2.5 h | 62% | 16% | 62% |
| 2.00 (H1 + H4, no gate / DI) | 80% | 5.0 h | 53% | 23% | 55% |

In the smaller first test, 2.01 (H1 + H4, gate 1.0) found only 19% of the legs, after a median 18 h.

- **Found:** an arrow and state in the leg's direction appeared before the leg ended.
- **Move left:** the median share of the leg still ahead at the first label.
- **Wrong-way:** time inside legs with the arrow the other way.
- **Label right:** the share of all label time that fell inside a qualifying leg going the same way. A random arrow would score 39%.
- The EARLY / EXT thresholds don't change these numbers, because any state counts as a label. They only change which state is shown.

**Follow-through.** After a row turns EARLY or RUN, its move in the arrow's direction over the next 1, 2 and 4 hours:

- With 2.03 it averaged 0.00 H1 ATR (95% range −0.02 to +0.02), and the price moved the arrow's way 49–50% of the time.
- Every other setting stayed within ±0.02 ATR. H1 + H4 without a gate leaned slightly the wrong way (−0.02).
- Simply being long every bar did better (+0.01 to +0.02 ATR, 51–52%): the indices' upward drift is larger than any momentum effect here.
- Per index, only NAS100 was marginally positive (+0.035 ATR, 95% range +0.001 to +0.070, 52%). With 12 indices tested, one at the edge of the 95% range is what chance alone would produce.
- In and out of cash hours: the same.

**Stability** (`imm_robust.js`):

| 2.03 | 2022 | 2023 | 2024 | 2025 | 2026 |
|---|---|---|---|---|---|
| Legs found | 90% | 87% | 88% | 88% | 89% |
| Move left | 42% | 44% | 44% | 43% | 44% |
| Label right | 77% | 76% | 75% | 76% | 75% |
| Wrong-way | 5% | 5% | 5% | 5% | 5% |

- **Settings:** every setting ranks the same in every year.
- **Label mix:** about RUN 20–21%, EARLY 8–9% and EXT 2% in every year.
- **Distance from EMA50 behind the gate:** a median 2.4–2.5 ATR at |VALUE| 0.5–0.75 and 4.5–4.6 ATR at 1–1.5, every year.
- **By region:** legs found US 83%, Europe 91%, Asia 91%; label right 73–77%.
- **By trend definition:** looser or stricter definitions move the absolute numbers (found 71% / 88% / 97%), but not the ranking of the settings.

### Out-of-sample check

`imm_oos.js` keeps only data that wasn't in the set the 2.03 thresholds were chosen on: US500, US2000, EU50, FRA40, E35 and JP225 before 1 June 2026. That's 444,000 readings and 6,154 legs.

| 2.03 | Tuned-on data | Never-seen data |
|---|---|---|
| Legs found | 88% | 89% |
| Median wait | 4.5 h | 4.5 h |
| Move left at first label | 43% | 44% |
| Wrong-way | 5% | 5% |
| Label right (random arrow) | 76% (39%) | 76% (40%) |
| RUN / EARLY share of time | 21% / 8% | 21% / 8% |
| 2 h after EARLY / RUN | 0.00 ATR, 50% | +0.01 ATR, 50% |

The thresholds carry over unchanged to data they never saw, so they aren't fitted to noise.

**What it means.** The panel describes momentum that is really there:

- 76% of label time is inside a real same-direction trend;
- about 40% of the move is usually still ahead at the first label.

But a lit row doesn't make the next hours more likely to continue the move. The edge has to come from the setup taken on the chart. These are fixed-time-window returns, not trades with stops and targets.

## IndexMomentumPanel (companion panel)

`IndexMomentumPanel.mq5` (1.30) is a compact top-right panel for the chart's own index, built on PairStrengthSpread's design. IMM shows every index at once; the panel shows the one you're looking at.

```
NAS100        closes in 2h10
M15   +1.40   H1    +0.85
↑ RUN    pivot R2   +1.21
noise ↑1.8×      held 1h20
```

- **Title strip:** the chart's symbol, and on the right the time to the index's cash close (since 1.10):
  - `closes in 2h10` while the cash session is open, in amber and bold in the last 30 minutes (`InpCloseWindowMin`);
  - `opens in 3h20` when it is shut, or `opens Mon 16:30` when that is more than a day away;
  - its tooltip gives the session in exchange and server time;
  - long broker names (`US100.cash`) get the short form (`close 2h10`).
  - **Which index it is:** the chart symbol is matched to IMM's built-in list, by name or alias, with or without a broker suffix (`US100.cash` is NAS100). The session and DST rules are IMM's (`Include/IndexSessions.mqh`).
  - **Override:** "Cash session override" (`InpSession`, e.g. `NY 09:30-16:00`) sets the session for a symbol the list doesn't know, or replaces the built-in one.
  - **No known session:** the strip shows the timeframes instead (`M15+H1 momentum`).
- **Timeframes row** (PairStrengthSpread's base / quote row): momentum on the primary and confirmation timeframe. Without a confirmation timeframe (Chart mode, or blending off) the right side shows ADX instead.
- **Status chip:**
  - left: the move state (`↑ EARLY` / `↑ RUN` / `↑ PULL` / `↑ EXT`, `RANGE`, or `NO CLEAR MOVE` below the gate), with IMM's colours;
  - middle (since 1.20): `pivot R2`, today's pivot level in the move's direction, IMM's PIVOT with the same colours and tooltip. Not shown for NO CLEAR MOVE. FxMomentumPanel has it in the title strip, where this panel shows the close countdown;
  - right: the blended VALUE;
  - its tooltip gives the reason, ADX, +DI / −DI, the stretch and the blend.
- **Noise row** (since 1.30): IMM's NOISE for this index, the same reading and colours (`Include/IndexNoiseArea.mqh`), and on the right how long it has stayed outside the noise area at every 5-minute close (`held 1h20`, `just out`, `inside`). `cash closed` outside cash hours, `loading` while M5 history loads. Only for a symbol with a known cash session. The tooltip gives the bands and the legend.
- **Same math as IMM:** it uses `Include/IndexMomentumCore.mqh` and `Include/IndexNoiseArea.mqh`, and its inputs have IMM's names and defaults. Keep them equal to IMM's to see the same numbers. Like IMM, "open" means inside the cash window and quoting in the last 15 minutes.
- **Works on any symbol:** the thresholds were tested on equity indices only.
- **Loading:** it waits for both timeframes, or 60 s, as IMM does.
- **Refresh:** every "Recalc throttle" seconds (5).
- **Template-safe:** the PairStrengthSpread pattern.
- **Object prefix:** `IMP_`.
- **Placement:** PairStrengthSpread sits in the same top-right spot. On a chart with both, set one panel's "Gap from chart's top edge".

## Names it uses in the terminal

| Name | What |
|---|---|
| `IMM_*` chart objects | the panel: `IMM_r<row>_<cell>` per row, `IMM_c_*` column headers, `IMM_h_*` header, `IMM_bg` background, `IMM_axis` |
| Buffer 0 `IMM momentum` | VALUE of the chart's own index (`DRAW_NONE`), for a future bridge EA via `iCustom`. Empty before it loaded; older bars keep the value they had while current. |
| Market Watch | the resolved index symbols are selected; nothing else is added |

## Code map

| Area | Functions |
|---|---|
| Lifecycle | `OnInit`, `OnDeinit`, `OnCalculate` (buffer only), `OnTimer`, `OnChartEvent` (bg deleted, corner, row click), `Recalc` |
| Symbols | `LoadBrokerSymbols`, `TrySymbol`, `ScanSymbol`, `ResolveRow`, `ParseSymbols`, `FindRow`, `CreateHandles`; in `Include/IndexSessions.mqh`: `g_kName` / `g_kAlias` / `g_kSess`, `KnownIndex`, `KeyOf`, `SuffixOk`, `IXS_IndexOfSymbol` |
| Sessions | `ParseSessions`, `LogSetup`; in `Include/IndexSessions.mqh`: `IXS_Session`, `IXS_ResetSession`, `ParseSessSpec`, `SessText`, `UsDst` / `EuDst` / `AuDst`, `UpdateServerOffset`, `ServerOffsetAt`, `ZoneOffsetSec`, `SessionOn`, `LastSession`, `NextSession`, `UpdateSession`, and the string / time helpers (`Trim`, `Upper`, `HHMM`, `MinsText`, `DayTime`, `GmtText`) |
| Momentum (port of CSM), in `Include/IndexMomentumCore.mqh` | `IMC_Setup`, `IMC_SeriesReady`, `IMC_SmoothBars`, `IMC_ReturnSeries`, `IMC_SmoothSeries`, `IMC_CalcMomentum`; per-symbol state `IMC_State` with `IMC_Reset`, `IMC_CreateHandles`, `IMC_Release` |
| Move state (port of CSM + IMM-only rules), in the include | `IMC_CalcMove`, `IMC_MoveName`, `IMC_StateLegend`, `IMC_MoveTip` |
| Pivots | `PivotHit` (in `Include/DailyPivotHit.mqh`), called in `Recalc`; `PivotText`, `PivotColor`, `PivotTip` |
| Noise area, in `Include/IndexNoiseArea.mqh` | `INA_State`, `INA_Reset`, `INA_Days`, `INA_Mult`, `INA_FirstAtOrAfter`, `INA_BuildProfile` (sigma per step, previous close), `INA_Update` (reading and time held outside), `INA_Text`, `INA_HeldText`, `INA_Legend`, `INA_Tip`; in IMM `NoiseCell`, `NoiseTip` |
| Output | `DebugLine`, `UpdateChartValue`, `SortsBefore`, `BuildOrder`, `OpenChart` |
| Panel | `SetTheme`, `BuildTips`, `MeasureFont`, `CX`, `Mix`, `ScaleColor`, `MoveColor`, `MakeLabel`, `MakeRect`, `ValueTip`, `MoveTip`, `CashTip`, `SymTip`, `DrawPanel`, `DrawRow` |

## Known behaviour and pitfalls

- **Forming bar.** Like CSM, VALUE and MOVE include the forming bar, so they move with price inside the hour. That is the "where is it moving now" view CSM gives.
- **Overnight hours.** Index CFDs keep quoting outside the cash session, usually on thinner volume. The panel calculates the same way at all hours; the CASH dot says which regime a row is in.
- **Weekends and gaps.** The 14-bar window spans the weekend gap on Monday morning, and ATR includes gap bars.
- **Holidays.** With no holiday calendar, a cash holiday whose CFD still quotes shows the CASH dot, and NOISE reads that day as a session. It also enters the next 14 sessions' usual move, slightly lowering it, because holiday trading is thin.
- **NOISE at the open.** In the first steps the usual move is small, so a quick opening move can read high and fall back. The time held outside separates a spike from a held move.
- **Lunch breaks** (Tokyo 11:30–12:30, Hong Kong 12:00–13:00) aren't modelled.
- **Moving rows.** Rows move as values change. Use list order to keep them fixed.
- **First load.** Rows show `loading…` until every index has M15 and H1 data (up to 60 s).
- **M15 and the cash open.** On M15 the 3.5-hour window soon includes the cash open, the busiest part of an index's day. In the H1 simulation, uneven volatility through the day (quiet night, busy open) roughly doubled how often noise rows read beyond ±1. That hasn't been checked on M15 or on real data.
- **Other terminals.** FundingPips and FundedNext terminals aren't on this PC, so `deploy.ps1` doesn't reach them. Copy the `.ex5` into their `MQL5\Indicators` by hand.

## Design decisions

| Decision | Why |
|---|---|
| CSM's math and labels, ported, not refactored into a shared include (2.00) | Both panels read the same way. Porting leaves `CurrencyStrengthCore.mqh` and CSM untouched, the same way TrendPatternScanner ports TSMomentum. Any change to CSM's math has to be ported here (`CLAUDE.md`). |
| No z-score (2.00) | Indices aren't priced against each other. When everything rallies, a z-score would call half of them weak. |
| M15 + H1 by default, not CSM's H1 + H4 (2.02) | An intraday view. In the simulation, a strong new trend reached the top 2 within 4 hours 78% of the time, against 36%, and the MOVE label came after about 3 hours instead of 12 (see [Timeframes](#momentum-value-returnseries-smoothseries-calcmomentum)). |
| A MOVE gate; EARLY / RUN need the DI lines on their side (2.01, IMM only) | Restores CSM's strength-gap filter, which the 2.00 port had lost, and removes trend labels that the DI lines contradict. CSM itself is unchanged. |
| Gate 0.5, EARLY ≤ 3 ATR, EXT > 6 ATR (2.03, IMM only; 2.01–2.02: 1.0, 1.5, 3.0) | Tested on Fusion's real data. The 1.0 gate together with CSM's 3-ATR EXT made almost every label EXT (`—` 93%, EXT 6%), and it found only 44% of real trends. With 2.03, 88% of trends are found, after a median 4.5 h, with 43% of the move still ahead and 76% of label time inside a real same-direction trend. The same holds in every year and on data the thresholds were never tuned on. See [Tested on real data](#tested-on-real-data-fusion-m15-2022-2026). |
| Values and states around the clock; sessions only for the CASH dot (2.00) | Most of Galib's index trades are outside cash hours, where 1.02 showed nothing. |
| NOISE as a reading in cash hours only, beside the around-the-clock columns (2.08) | Galib wants insight into solid cash-hours trends and won't trade on it alone. A reading of how unusual today's move is fits the insight-only rule; the paper's entries, stops and sizing don't, so they aren't ported. The other columns don't change. |
| NOISE with the paper's 14 sessions and 1.0, its gap rule, on M5 (2.08) | No tuning: the paper's own defaults. M5 is finer than its :00 / :30 checks and cheap to load for 12 indices. VWAP is left out because index CFDs have only tick volume. |
| No alerts, CSV or prediction states (2.00; 1.00–1.02 had them) | Galib wants insight, not prediction, and CSM has neither. |
| Built-in aliases and a suffix scan | Fusion is `EUSTX50` / `JPN225`; FTMO uses `.cash` names. The symbol list stays the only thing to edit, and usually nothing needs editing. |
| Existence check before `SymbolSelect` | Trying aliases must not fill Market Watch. |
| Sessions in exchange time with DST rules | Server-time defaults were wrong for JP225 about 8 months a year and AUS200 about 10. |
| CSM template pattern | Already proven in this repo. It doesn't depend on the order in which MT5 runs the old `OnDeinit` and the new `OnInit`. |

## Testing a change

MT5 can't run from the repo. Compile with `deploy.ps1` (`0 errors, 0 warnings` in every terminal), then check on a chart:

- [ ] The Experts log at start lists the timeframes and each index with its broker symbol and today's server window.
- [ ] At any hour, including the European morning before the cash open, every row shows a value and a move state.
- [ ] The panel agrees with the chart: a clear rise over the last 14 bars (3.5 hours) on the M15 chart reads +, and a flat, choppy stretch reads near 0 with `—` and no arrow.
- [ ] A row with |VALUE| ≥ 0.5 whose recent bars push against the move shows `PULL`, and its MOVE tooltip says −DI is above +DI (or the reverse).
- [ ] Over a normal day, roughly a third of the rows carry a state at any time, mostly RUN and EARLY, with EXT rare. If EXT dominates again, the stretch thresholds no longer fit.
- [ ] After a change to the math, rerun `research/imm_test/imm_real.js` and compare with [Tested on real data](#tested-on-real-data-fusion-m15-2022-2026).
- [ ] With "Debug log" on, check one line by hand: raw = ln return ÷ (ATR% × √14).
- [ ] In Fixed mode, the values are the same on two host charts with different symbols and timeframes.
- [ ] A missing index shows `N/A` (the tooltip lists the names tried) and the other rows still work.
- [ ] PIVOT matches the DailyPivots lines on the index's chart: an up row shows the highest R level today's high has touched (S and the low for a down row), `—` before R1 / S1, and `--` on `—` rows.
- [ ] The CASH dot is on for indices whose cash session is open, and its tooltip gives the close time.
- [ ] NOISE shows a reading only for indices with the CASH dot, and `·` for the others. On a clear trend day the row turns bold soon after the open and its tooltip's "since" time matches the M5 chart. Check one reading by hand: (price ÷ max(open, last cash close) − 1) ÷ the tooltip's usual move.
- [ ] IndexMomentumPanel's noise row shows the same reading as IMM's NOISE for that index.
- [ ] After a change to `IndexNoiseArea.mqh`, update and rerun `research/imm_test/noise_freq.js` and compare with [NOISE](#noise-includeindexnoiseareamqh-since-208)'s table.
- [ ] A timeframe change, a template load, a recompile and a terminal restart each leave one panel (the Ctrl+B count of `IMM_` objects stays the same).
- [ ] Click an index: its M5 chart opens with `regular index template (clean)` and no saved drawings, or comes to the front if it's already open.
