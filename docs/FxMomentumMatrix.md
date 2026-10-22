# FxMomentumMatrix: design and maintenance notes

Current version: **1.05** in both `FxMomentumMatrix_M30.mq5` and `FxMomentumMatrix_H1.mq5`. Object prefixes `FMM30_` and `FMMH1_`. The one-pair companion [FxMomentumPanel](#fxmomentumpanel-companion-panel) is 1.00 (prefix `FMP_`).

These notes cover what the indicator shows, the two versions, the panel, every input, the code map, the test on Fusion's FX data that set the defaults, and how to test a change. Read them before changing it.

## Purpose

[IndexMomentumMatrix](IndexMomentumMatrix.md) (IMM) for the 28 major FX pairs. Galib picks pairs on M30 / H1 momentum and takes entries on M15 to M5. The panel:
- splits the pairs into the ones moving up and the ones moving down;
- shows whether each move is fresh, running, pulling back or stretched;
- shows how far it has gone today in daily Fib pivots, as CurrencyStrengthMatrix's PIVOT column does.

It gives insight, not prediction. It has no signals, no alerts, and it never trades.

**What the FX test showed** (Fusion, 28 pairs, Oct 2022 – Oct 2026, checked on FTMO; [details](#tested-on-fusions-fx-data-2022-2026)):
- **Not overfitted:** the settings behave the same on pairs, years, sessions, currencies and a second broker's data they weren't chosen on.
- **Describes the move:** it labels the pairs that have moved most in ATR terms, inside a hindsight trend leg going the same way 75–76% of the time.
- **Not evidence of real trends:** the same test on shuffled, trendless prices scores as well (77–78%). So "inside a trend leg" is what any random path would show; the test can't show the labels find structure beyond that.
- **Doesn't predict:** after a row turns EARLY / RUN, price moved slightly *against* the arrow over the next 1–2 h (47% the arrow's way). The edge has to come from the setup on the entry chart.

## Versions

| | FxMomentumMatrix_M30 | FxMomentumMatrix_H1 |
|---|---|---|
| VALUE | M30 only | 65% H1 + 35% H2 |
| 14 bars | 7 h on M30 | 14 h on H1, 28 h on H2 |
| MOVE, ADX, STR | on M30 | on H1 |
| Gate / ADX trending | 0.75 / 20 | 0.5 / 23 |
| EARLY up to / EXT above | 3.0 / 6.0 ATR | 3.0 / 5.5 ATR |
| Rows with a state, typically | about 1 in 5 pairs | about 1 in 3 pairs |
| Panel corner | top-left; under the H1 panel when both are on the chart | top-left |
| Prefix | `FMM30_` | `FMMH1_` |

Both can run on one chart. The defaults came from the test below; 1.00's (M30 + H2 / H1 + H4, gate 0.5, ADX 23, EARLY 3, EXT 6) were IMM's.

## How it works

The math is IMM's, from `Include/IndexMomentumCore.mqh`, unchanged. IMM's docs cover it in full: [VALUE](IndexMomentumMatrix.md#momentum-value-imc_returnseries-imc_smoothseries-imc_calcmomentum) and [MOVE](IndexMomentumMatrix.md#move-state-move-adx-str-imc_calcmove).

- **VALUE:** the 14-bar log return ÷ ((ATR(14) / price) × √14), EMA(3) across bars, blended 0.65 primary + 0.35 confirmation when a confirmation timeframe is on. + is up, − is down.
- **No z-score:** each pair is measured on its own move. CurrencyStrengthMatrix (CSM) is the currency-strength view. Here a pair's VALUE is its own return in ATR units, the input CSM averages per currency before z-scoring.
- **MOVE:** first match wins:
  - `—` below the gate;
  - `RANGE` below the ADX trending level;
  - `EXT` beyond the EXT stretch;
  - `PULL` below −0.3 ATR from EMA50, or when the DI lines point against the move;
  - `EARLY` when ADX is rising and the stretch is within EARLY;
  - `RUN` otherwise.
- **Timer and loading:** IMM's. A 1-second timer runs `Recalc`. Nothing shows until every pair found has momentum on every timeframe in use, or 60 s have passed.

### Sections (`SectionOf`, `BuildSections`)

| Section | Rule | Order |
|---|---|---|
| UPTRENDS | VALUE ≥ +`InpMinValue` | strongest first |
| DOWNTRENDS | VALUE ≤ −`InpMinValue` | strongest down first |
| NO CLEAR MOVE (footer) | \|VALUE\| < `InpMinValue` | a count; the tooltip lists them, strongest up first |
| without data (footer, amber) | not found at this broker, or no data yet | a count; the tooltip names them |

- **Same gate as MOVE:** the section gate is IMM's `—` rule, so every row in a section has an arrow and a state. The exception is `WAIT`, while its ADX / EMA data loads.
- **RANGE rows** stay in their section by VALUE, dimmed: the pair is moving, but ADX says it isn't trending.

### PIVOT (`PivotHit`, 1.02)

This is CurrencyStrengthMatrix's `PairPivotHit`, unchanged, with DailyPivots' levels:
- **Levels:** PP = (H + L + C) / 3 of the previous D1 bar; R / S = PP ± 0.382 / 0.618 / 1.000 × its range.
- **Today:** the newest D1 bar, as in DailyPivots.
- **Rounding:** levels are rounded to the symbol's digits, like DailyPivots' labels, so a high that touches the shown level counts.

The column shows the furthest level today's extreme has reached in the row's direction:

| Row | Shows | From |
|---|---|---|
| UPTRENDS | R1 / R2 / R3 | today's high |
| DOWNTRENDS | S1 / S2 / S3 | today's low |
| not even R1 / S1 yet | `—` | |
| D1 data still loading | `--` | |

- **Colours:** CSM's: level 1 green, 2 gold, 3 amber.
- **Tooltip:** today's high or low, PP and the three levels in price.
- **Direction:** from the sign of VALUE, so a pair that moves between sections switches between R and S levels.
- **D1 data:** `CreateHandles` touches each pair's D1 series so the terminal starts loading it.

## Panel

```
FX MOMENTUM H1
H1+H2 · LR14 · ATR14 · GMT+3 09:40               28/28
 #  PAIR      VALUE                MOVE      ADX   STR  PIVOT
UPTRENDS 4
 1  GBPJPY    +1.62 ██████████     ↑ RUN      31  +2.4  R2
 2  EURJPY    +1.21 ███████        ↑ EARLY    26  +1.1  R1
 3  USDJPY    +0.88 █████          ↑ PULL     24  -0.6  —
 4  GBPCHF    +0.61 ███            ↑ RANGE    19  +0.9  R1
DOWNTRENDS 3
 1  AUDUSD    -1.44 █████████      ↓ RUN      28  +2.0  S2
 2  NZDUSD    -1.10 ██████         ↓ EARLY    25  +0.8  S1
 3  AUDJPY    -0.72 ████           ↓ EXT      33  +5.9  S3
NO CLEAR MOVE 21 pairs                      hover for the list
```

- **Layout:** stacked, as Galib chose. The column headers appear once, under UPTRENDS. An empty section shows a dim `none` row, so both titles always show. Thin lines separate the sections.
- **Width:** a row is 56 characters (`W_CHARS`; 50 before PIVOT), inside the ~70 that fit at 150% display scaling.
- **Placement (1.03):** both versions default to the top-left corner (1.02: top-right).
  - The M30 version defines `FMM_BELOW` as `"FMMH1_"`. When its panel would overlap the H1 panel, it moves below it, or above it in a lower corner.
  - On each draw it reads the H1 panel's box from `FMMH1_bg`. Every second it checks whether that box changed (`OtherKey`) and redraws if so, so it follows the H1 panel as rows come and go.
  - The H1 panel never moves for the M30 one. With only one version on the chart, it sits in its corner.
- **Height:** follows the number of rows, up to the chart's bottom edge (1.05).
  - **The list:** under the column headers, built by `BuildItems`: the UPTRENDS title, its rows, the DOWNTRENDS title, its rows. The column headers sit above it (1.00–1.04: under the UPTRENDS title), so they stay put while it scrolls.
  - **When it doesn't fit:** the panel stops `InpY` above the chart's bottom edge. The list then shows the items that fit (at least `MIN_VISIBLE`, 4), and a scrollbar appears on its right:
    - the mouse wheel over the panel scrolls 3 items, the arrows 1, a click on the track a page;
    - while the mouse is over a scrolling panel, the chart's own wheel and keyboard scrolling pause (TrendPatternScanner's way);
    - the footer's right side shows `▲n ▼n · scroll` (pairs above / below), and its tooltip names the hidden pairs.
  - **Why:** on Fusion's 2022–2026 data the H1 panel had 10 rows at the median, 17 at the 90th percentile and 25 at most. At 150% scaling a row is about 26 px, so the busiest hours ran past a 1080p chart (`research/fmm_test/fmm_rows.js`).
  - **Slots:** items are drawn into display slots (`r<slot>_` objects, reused while scrolling). Unused slots are deleted on each draw, up to `MAX_DISP`.
- **Bar:** grows from the left, since the section already gives the direction. Green / red ramp, full at `InpBarFull` (2.0).
- **Colours:** IMM's (CSM's move-state colours).
- **Click a pair** (any cell of its row): opens its chart on `InpOpenTF` (M5) with `InpOpenTemplate`.
  - **The default** (since 1.04) is `regular currency pair ltf fx (clean)`: CSM's template with [FxMomentumPanel](#fxmomentumpanel-companion-panel) in place of PairStrengthSpread. 1.00–1.03 used CSM's `regular currency pair ltf (clean)`.
  - An already open chart is only brought to the front.
  - Only Fusion has the template; elsewhere the chart opens with MT5's default template and the Experts tab logs the error.
- **Tooltips:**
  - title: what the test showed;
  - VALUE: the blend of the timeframes;
  - MOVE / ADX / STR: the reason for the state, with ADX, +DI, −DI and the stretch;
  - pair name: the broker symbol;
  - PIVOT: today's high or low, PP and the levels;
  - section titles: their rule;
  - footer: the flat pairs with their values.
- **Template safety:** IMM's pattern.
  - `OnInit` deletes leftover objects with the version's prefix.
  - `CHART_EVENT_OBJECT_DELETE` is on, and deleting `<prefix>bg` triggers a redraw.
  - `DrawPanel` rebuilds everything when `bg` is missing.
  - `MakeLabel` / `MakeRect` set every property on every call.
- **Corners:** objects are always placed from the top-left. For the right corners, the position comes from the chart's width, redrawn on `CHARTEVENT_CHART_CHANGE`.

## Inputs

The input names are IMM's, because the core reads them. Only the defaults differ between the versions.

| Group | Input | M30 | H1 | |
|---|---|---|---|---|
| Pairs | Pairs (`InpSymbols`) | the 28 majors | same | comma-separated; `NAME=BROKERSYMBOL` forces a broker name; up to 40 (`MAX_ROWS`) |
| | Broker suffix (`InpSymbolSuffix`) | "" | "" | tried first; common suffixes are found anyway (IMM's `SuffixOk` rule) |
| Momentum | Return lookback (`InpROCPeriod`) | 14 | 14 | |
| | Primary timeframe (`InpTimeframe`) | M30 | H1 | also the move state's |
| | Blend a confirmation timeframe (`InpUseMTF`) | **off** | on | |
| | Confirmation timeframe (`InpConfirmTF`) | H2 (unused while off) | **H2** | |
| | Weight on primary (`InpPrimaryWeight`) | 0.65 | 0.65 | |
| | ATR period / EMA smoothing | 14 / 3 | 14 / 3 | |
| Move state | Gate (`InpMinValue`) | **0.75** | 0.5 | sections, arrow and MOVE start here |
| | ADX period / trending at / slope bars | 14 / **20** / 3 | 14 / 23 / 3 | |
| | EMA period (`InpExtEMA`) | 50 | 50 | |
| | EARLY up to / EXT above (`InpStretchEarly` / `InpStretchMax`) | 3.0 / 6.0 | 3.0 / **5.5** | ATRs from EMA50 |
| Display | Corner | top-left (under H1) | top-left | 1.00–1.01: M30 top-left, H1 top-right; 1.02: both top-right |
| | X, Y | 10, 22 | 10, 22 | |
| | Font size / Row height | 9 / 0 (from font) | same | |
| | Colours | Dark | Dark | Dark / Light |
| | Bar full at (`InpBarFull`) | 2.0 | 2.0 | |
| | Click: timeframe / template | M5 / `regular currency pair ltf fx (clean)` | same | `.tpl` optional; "" = MT5's default; 1.00–1.03: `regular currency pair ltf (clean)` |
| | Refresh every N seconds | 5 | 5 | |
| Debug | Debug log (`InpDebugLog`) | off | off | one Experts line per pair per new primary bar, IMM's format with the version in front |

- **Bold:** changed in 1.01 by the FX test.
- `InpTFMode` isn't an input: it's a global fixed at `IMM_TF_FIXED`, because each version is defined by its timeframes.
- **Old charts:** charts that already have 1.00 keep its saved values until the inputs are reset or the indicator is added again.

## Tested on Fusion's FX data (2022-2026)

Run on 22 Oct 2026, outside MT5. Scripts and output are in `research/fmm_test/` (not in git).

### Protocol and data

- **Protocol:** `PROTOCOL.md`, written before any result was computed, with one amendment logged before validate and hold-out were touched.
- **Data:** `Scripts/FxHistoryExport.mq5` in the Fusion terminal (`Common\Files\FMM_export\FusionMarkets-Demo`).
  - 28 pairs, M15, capped at 100,000 bars, so from mid-October 2022.
  - 2.7 million readings after warm-up.
  - GBPUSD has no data from January 2022 to June 2023, and GBPCHF none from August 2024 to January 2025. The replay restarts after each hole.
  - No broken bars.
- **Second broker:** FTMO's export (28 pairs, from mid-October 2022, no broken bars) was run once, after the settings were frozen; see [Second broker: FTMO](#second-broker-ftmo). Ultima's demo server has only the 6 USD majors.
- **Replay:** IMM's harness, unchanged.
  - M30 / H1 / H2 / H4 are built from M15, with the forming bar at each M15 close.
  - ATR = SMA of TR; ADX / DI as in MT5's ADX.mq5; EMA50.
- **Splits:**

  | Split | Pairs | Dates |
  |---|---|---|
  | train | 14 pairs (set A), each currency in 3–4 | to the end of 2024 |
  | pair hold-out | the other 14 pairs | to the end of 2024 |
  | validate | all 28 | 2025 |
  | hold-out | all 28 | 2026, run once |

- **Tuned on train only:**
  - confirmation timeframe: none / 2× / 4× the primary;
  - gate: 0.25 / 0.5 / 0.75 / 1.0;
  - ADX trending level: 20 / 23 / 25.

  Everything else is frozen at IMM's values.
- **Selection rule:** wrong-way ≤ 5% and label right ≥ 70%, then the most legs found; within 1 point, the higher label right; not a spike on the grid.
- **EARLY / EXT:** set from the stretch distribution over label time on train (median and 95th percentile), never from outcomes.
- **Trend legs** (hindsight zigzag on M15 closes):
  - M30 version: reverses on 2 H1 ATR; legs of ≥ 3 H1 ATR and ≥ 2 h (IMM's definition);
  - H1 version: reverses on 2 H4 ATR; legs of ≥ 3 H4 ATR and ≥ 8 h.
- **Amendment 1:** the first selection run's plateau test ("every grid neighbour within 3 points") couldn't be met. One gate step moves "found" by 10–25 points by design. It was replaced by a spike test before any check data was touched (`PROTOCOL.md`).

### Grid on train (excerpt)

| Setting | Found | Wait | Left | Wrong-way | Label right | Rows labelled |
|---|---|---|---|---|---|---|
| M30, no confirmation, gate 0.5, ADX 23 | 82% | 6.3 h | 40% | 6.0% | 71.0% | 34% |
| M30 + H2, gate 0.5, ADX 23 (1.00) | 71% | 7.0 h | 34% | 5.1% | 72.8% | 28% |
| **M30, no confirmation, gate 0.75, ADX 20 (1.01)** | **68%** | **7.0 h** | **33%** | **2.9%** | **75.9%** | **18%** |
| M30 + H2, gate 0.5, ADX 25 | 69% | 7.0 h | 33% | 4.9% | 73.0% | 27% |
| H1, no confirmation, gate 0.5, ADX 25 | 97% | 13.8 h | 56% | 4.9% | 72.6% | 32% |
| **H1 + H2, gate 0.5, ADX 23 (1.01)** | **96%** | **18.0 h** | **49%** | **4.7%** | **75.3%** | **32%** |
| H1 + H4, gate 0.5, ADX 23 (1.00) | 94% | 20.0 h | 44% | 4.2% | 76.8% | 29% |

- **Smooth trade-offs:** every setting moves the metrics smoothly. A higher gate, a higher ADX level or a slower confirmation timeframe finds fewer legs, later, with fewer wrong-way labels. No setting stands out as a lucky spike.
- **M30:** the 5% wrong-way limit ruled out gate 0.5 without confirmation (6.0%). Gate 0.75 without confirmation and M30 + H2 at gate 0.5 / ADX 25 found about the same share of legs; the rule took the one with the higher label right.

### Checks on data the settings never saw

| | Found | Wait | Left | Wrong-way | Label right (random arrow) | Legs |
|---|---|---|---|---|---|---|
| **M30** train | 68% | 7.0 h | 33% | 2.9% | 75.9% (39%) | 9,245 |
| pair hold-out | 70% | 7.0 h | 33% | 3.0% | 76.0% (39%) | 9,024 |
| validate 2025 | 70% | 7.3 h | 33% | 2.9% | 76.1% (39%) | 8,305 |
| hold-out 2026 | 71% | 7.0 h | 34% | 3.0% | 75.5% (39%) | 6,794 |
| **H1** train | 96% | 18.0 h | 49% | 4.7% | 75.3% (39%) | 2,384 |
| pair hold-out | 97% | 17.8 h | 49% | 4.9% | 75.4% (40%) | 2,418 |
| validate 2025 | 97% | 17.8 h | 49% | 4.6% | 74.9% (39%) | 2,176 |
| hold-out 2026 | 95% | 17.3 h | 49% | 4.7% | 73.3% (38%) | 1,837 |

- **Pass:** every check is within 2 points of train (the pass mark was 5).
- **Label mix:** the same in every split.
  - M30: `—` 81%, RUN 11%, EARLY 6%, PULL 1%, EXT ≤ 1%, RANGE 0%.
  - H1: `—` 64%, RUN 18–19%, EARLY 10%, RANGE 3–4%, PULL 2%, EXT 1%.
- **By year (2022–2026):**
  - M30: found 68–71%, label right 74.5–76.4%.
  - H1: found 95–98%, label right 71.0–75.7%; 2022 is the low one, with only its last 2½ months in the data.
- **By session (GMT):**
  - M30: legs starting in London (07–12) are found least (59%) and those starting in New York (16–22) most (82%). Label right is 75–77% everywhere.
  - H1: 95–97% in every session.
- **By currency:**
  - M30: found 67–73%, label right 74–79% (NZD, AUD and JPY highest).
  - H1: found 96–97%, label right 74–76%.
- **Rollover:** label starts per reading at server hour 00 are no higher than at other hours (M30 2.0 per 100, range 1.4–3.0; H1 1.5, range 1.1–2.3). Rollover bars don't distort the labels.

### Second broker: FTMO

The settings frozen in 1.01 were run once on FTMO's export (`out_check_ftmo.txt`), unchanged. FTMO's data played no part in choosing them.

| All data | Found | Wait | Left | Wrong-way | Label right (random arrow) | Legs |
|---|---|---|---|---|---|---|
| M30 Fusion | 70% | 7.0 h | 33% | 2.9% | 75.9% (39%) | 33,415 |
| M30 FTMO | 69% | 7.0 h | 33% | 2.9% | 75.9% (39%) | 34,252 |
| H1 Fusion | 96% | 17.8 h | 49% | 4.7% | 74.9% (39%) | 8,858 |
| H1 FTMO | 97% | 17.8 h | 49% | 4.7% | 74.8% (39%) | 9,046 |

- **The rest matches too:** every split, year, session and currency on FTMO is within about 1 point of Fusion, and so is the label mix.
- **Repeats on FTMO:** the null test (shuffled prices score as well) and the slight reversal after a new EARLY / RUN (M30: −0.028 H1 ATR after 1 h, 47%).
- **What it shows:** the settings don't depend on one broker's price feed. It isn't an independent market: both brokers quote the same pairs.

### What the labels add: the null test

The same settings were run on shuffled prices. Each pair's M15 bars, relative to the previous close, were shuffled within the same hour-of-week. That keeps the volatility and its daily pattern but removes any trend.

| | Found | Wait | Left | Wrong-way | Label right (random arrow) |
|---|---|---|---|---|---|
| M30 real | 70% | 7.0 h | 33% | 2.9% | 75.9% (39%) |
| M30 shuffled | 77% | 7.0 h | 36% | 3.5% | 77.7% (41%) |
| H1 real | 96% | 17.8 h | 49% | 4.7% | 74.9% (39%) |
| H1 shuffled | 98% | 16.3 h | 51% | 4.9% | 77.2% (41%) |

On shuffled prices the labels "find" as many legs and are as often "right". These measures are mechanical:
- a row is labelled after its price has moved a long way in ATR terms;
- a leg marked with hindsight on the same prices contains that move.

So label right well above a random arrow (39%) is not evidence of real, persistent trends. The real data scores slightly *below* shuffled, which fits FX being slightly mean-reverting at these horizons. IMM's index test used the same measures and had no null test, so its "76% vs 39%" carries the same caveat.

### Follow-through (reported, never tuned on)

The move in the arrow's direction after a row turns EARLY or RUN. 95% ranges come from resampling whole weeks, all pairs together.

| | n | 1 h | 2 h | 4 h |
|---|---|---|---|---|
| M30, in H1 ATRs | 57,888 | −0.023 [−0.036, −0.011], 47% | −0.027 [−0.047, −0.007], 47% | −0.023 [−0.052, +0.008], 48% |
| H1, in H4 ATRs | 52,052 | −0.012 [−0.017, −0.007], 47% | −0.014 [−0.021, −0.005], 48% | −0.016 [−0.029, −0.003], 48% |

- **After a new label:** price moved slightly *against* the arrow for the next 1–2 h. The effect is small (about 2% of an H1 ATR), but the 95% ranges stay below zero.
- **Over all label time:** within ±0.01 ATR, 48–49%.
- **EXT:** no different.
- **For trading:** chasing a fresh EARLY / RUN on its own has no edge here. The panel is a filter for where to look; the entry has to come from the chart setup.
- **Limits:** these are fixed-time returns, not trades with stops and targets.

## FxMomentumPanel (companion panel)

`FxMomentumPanel.mq5` (1.00) is a compact top-right panel for the chart's own pair. It is PairStrengthSpread's design, as IndexMomentumPanel is for IMM, with FxMomentumMatrix_H1's numbers. The matrix shows every pair; the panel shows the one you're looking at.

```
EURUSD          pivot R2
H1    +1.40   H2    +0.85
↑ RUN               +1.21
```

- **Title strip:** the chart's symbol, and on the right the furthest daily Fibonacci pivot hit today in VALUE's direction.
  - `pivot R1`–`R3` when VALUE is up, `S1`–`S3` when down, `—` for none, `--` while D1 data loads.
  - The same rule and colours as the matrix's PIVOT column (`PivotHit` from `Include/DailyPivotHit.mqh`).
  - Its tooltip gives today's high or low, PP and the levels.
  - Long broker names drop the word "pivot".
- **Timeframes row** (PairStrengthSpread's base / quote row): momentum on H1 and H2. With blending off, ADX replaces the H2 value.
- **Status chip:**
  - left: the move state (`↑ EARLY` / `RUN` / `PULL` / `EXT`, `RANGE`, or `NO CLEAR MOVE` below the gate);
  - right: the blended VALUE;
  - its tooltip gives the reason, ADX, +DI / −DI, the stretch and the blend.
- **Same numbers as FxMomentumMatrix_H1:**
  - it uses `Include/IndexMomentumCore.mqh`;
  - its momentum and move-state inputs have FxMomentumMatrix_H1's names and defaults (H1 + H2, gate 0.5, ADX 23, EARLY 3.0, EXT 5.5);
  - timeframes are fixed, as in the matrix.

  Keep the inputs equal to see the same numbers.
- **Loading:** waits for both timeframes, or 60 s, as the matrix does.
- **Refresh:** every "Recalc throttle" seconds (5).
- **Template-safe:** IndexMomentumPanel's pattern.
- **Prefix:** `FMP_`.
- **Placement:** `InpMarginX` / `InpMarginY` 10 / 20 from the top-right, PairStrengthSpread's spot.

### Template `regular currency pair ltf fx (clean)`

`Templates/regular currency pair ltf fx (clean).tpl` (1.04):
- **Source:** CSM's `regular currency pair ltf (clean)`, the same file as in Fusion's `MQL5\Profiles\Templates`.
- **The only change:** the PairStrengthSpread `<indicator>` block is now an FxMomentumPanel block with its default inputs.
- **Unchanged:** Bollinger Bands, MA200, CandleCountdown, DailyPivots, StochDivergence and every setting. Decoding both files and comparing them shows only that block.
- **Format:** UTF-16 LE with BOM, CRLF, no saved objects.
- **Installed:** in Fusion's `MQL5\Profiles\Templates` only. Copy it to another terminal to use it there.
- **Remaking it:** after a change to the original template, copy it again and replace the PairStrengthSpread block the same way.

## Names it uses in the terminal

| Name | What |
|---|---|
| `FMM30_*` / `FMMH1_*` chart objects | the panel: `<prefix>r<slot>_<cell>` per display slot, `c_*` column headers, `su*` / `sd*` section titles, `sb_*` scrollbar, `f_*` footer, `h_*` header, `bg` background |
| Chart properties | mouse-move and wheel events are switched on (restored on removal); chart scrolling pauses while the mouse is over a scrolling panel |
| Market Watch | the resolved pairs are selected; nothing else is added |

## Code map

| Area | Where |
|---|---|
| Inputs, version name (`FMM_VERSION`), prefix (`PREFIX`), enums | `FxMomentumMatrix_M30.mq5`, `FxMomentumMatrix_H1.mq5` |
| Lifecycle | `OnInit`, `OnDeinit`, `OnCalculate` (nothing to draw), `OnTimer`, `OnChartEvent` (bg deleted, corner, row click via `g_disp`), `Recalc` |
| Symbols | `LoadBrokerSymbols`, `TrySymbol`, `ScanSymbol`, `ResolveRow`, `InitRow`, `ParseSymbols`, `CreateHandles`, `LogSetup` |
| Sections | `SectionOf`, `SortByValue`, `BuildSections` |
| Pivots | `Include/DailyPivotHit.mqh`: `PivotHit` (CSM's `PairPivotHit`, shared with FxMomentumPanel since 1.04); in the body: `PivotText`, `PivotColor`, `PivotTip` |
| Output | `DebugLine`, `OpenChart`, `OpenTemplatePath`, `OpenTFName` |
| Panel | `SetTheme`, `BuildTips`, `MeasureFont`, `CX`, `Mix`, `ScaleColor`, `MoveColor`, `MakeLabel`, `MakeRect`, `DelPrefix`, `DelCells`, `SymTip`, `ValueTip`, `FlatTip`, `NoneTip`, `DrawPanel`, `SectionTitle`, `DrawNone`, `DrawRow`, `Cell`; `OtherKey` with `FMM_BELOW` (M30 only) |
| List and scrolling (1.05) | `AddItem`, `BuildItems`, `ScrollBy`, `InPanel`, `HiddenRows`, `ScrollText`, `ScrollTip`, `MakeButton`; mouse events in `OnChartEvent` |
| Math (shared with IMM) | `Include/IndexMomentumCore.mqh`: `IMC_Setup`, `IMC_CalcMomentum`, `IMC_CalcMove`, `IMC_MoveTip` … |
| Helpers (shared with IMM) | `Include/IndexSessions.mqh`: `Trim`, `Upper`, `SuffixOk`, `UpdateServerOffset`, `GmtText` |
| Test | `research/fmm_test/` (not in git): `PROTOCOL.md`, `check_data.js`, `replay.js`, `fmm_tune.js` (train → `chosen.json`), `fmm_check.js` (checks, breakdowns, follow-through, null test; run on Fusion and on FTMO), `out_*.txt` |

Each `.mq5` names all three includes directly. `deploy.ps1` only recompiles a source whose own text names a changed include.

## Known behaviour and pitfalls

- **Forming bar:** as IMM, VALUE and MOVE include the forming bar, so they move with price inside the bar.
- **Correlated rows:** five JPY crosses in UPTRENDS are usually one JPY move. CurrencyStrengthMatrix shows which currency drives it.
- **Weekend gap:** on Monday morning the 14-bar window spans the weekend gap.
- **Moving rows:** rows move between sections as VALUE crosses the gate.
- **Short history:** the test covers only October 2022 onwards, because of the 100,000-bar cap. A re-export with "Max bars in chart" set to Unlimited would add 2020–2022 as data the settings never saw.
- **Other terminals:** FundingPips and FundedNext terminals aren't on this PC, so copy the `.ex5` files there by hand.

## Design decisions

| Decision | Why |
|---|---|
| IMM's math through the shared core, not a port | One engine, so the FX and index matrices read the same way, and a fix lands in all of them. |
| Each pair's own move, no z-score | The panel answers "which pairs trend up / down"; CSM already ranks the currencies. |
| Two Navigator entries sharing one body | Galib wanted an M30 and an H1 version. Each is its own indicator with its own prefix and defaults, so both run on one chart; the shared include keeps them identical otherwise. |
| Stacked sections, flat pairs as a count | Galib's choice. It keeps every column at about 50 characters; side by side would have pushed ADX and STR into tooltips. |
| Defaults from a pre-registered test (1.01) | Galib asked to avoid overfitting: three settings on a coarse grid, train on half the pairs to 2024, checks on the other pairs, 2025, a 2026 hold-out and shuffled prices. Tuned on Fusion; FTMO's export arrived later and was used once as the second-broker check (1.02). |
| PIVOT column (1.02) | Galib asked for CSM's daily-pivot view on the trending pairs. CSM's function is copied as it is, so both panels show the same level for the same pair and day. |
| Both panels top-left, M30 under H1 (1.03; 1.02 put them top-right) | Galib wants the panel on the left side of the chart. Stacking keeps both there without either one hiding the other. Only M30 moves, so the two never chase each other. |
| M30 without a confirmation timeframe, gate 0.75 (1.01) | On train, at the same share of legs found (68–69%), M30 alone at gate 0.75 had fewer wrong-way labels (2.9% against 4.9%) and a higher label right (75.9% against 73.0%) than M30 + H2 at gate 0.5. |
| Keep the panel although the null test shows no trend structure | It still answers "which pairs have moved most, which way, and how stretched" at a glance, which is what Galib uses it for. The docs and the title tooltip say plainly that it doesn't predict. |

## Testing a change

MT5 can't run from the repo. Compile with `deploy.ps1` (`0 errors, 0 warnings` in every terminal), then check on a chart:

- [ ] The Experts log at start has one settings line per version, any pair whose broker name differs, and "28 of 28 pairs found".
- [ ] The UPTRENDS + DOWNTRENDS + NO CLEAR MOVE (+ without data) counts add up to 28.
- [ ] Typical share of pairs in the sections: about 1 in 5 for M30 and 1 in 3 for H1. If it is far off, the thresholds no longer match the test.
- [ ] A pair with a clear move over its last 14 primary bars sits in its section; a choppy one is in the footer's list.
- [ ] RANGE rows are dimmed, and their MOVE tooltip shows ADX below the trending level.
- [ ] Clicking a pair opens its M5 chart with `regular currency pair ltf fx (clean)` (FxMomentumPanel top-right, no PairStrengthSpread), or brings an open one to the front.
- [ ] Make the chart short (or the font big) so the list doesn't fit:
  - the panel stops above the chart's bottom edge and a scrollbar appears;
  - the wheel over the panel scrolls the list and not the chart, and the chart scrolls again once the mouse leaves;
  - the arrows and a click on the track scroll;
  - the footer shows `▲n ▼n · scroll` and its tooltip names the hidden pairs;
  - clicking a row still opens the pair shown in it;
  - making the chart tall again removes the scrollbar.
- [ ] Both versions on one chart: both top-left, the M30 panel just under the H1 panel. It follows within a second when the H1 panel gains or loses rows, and moves back up when the H1 version is removed.
- [ ] PIVOT matches DailyPivots on the pair's chart: an UPTRENDS row's R level is the highest R line today's high has touched; a DOWNTRENDS row's S level the lowest S line today's low has touched. It matches CurrencyStrengthMatrix's PIVOT for the same pair and direction.
- [ ] A timeframe change, a template load, a recompile and a terminal restart each leave one panel per version (the Ctrl+B count of `FMM30_` / `FMMH1_` objects stays the same).
- [ ] With "Debug log" on, check one line by hand: raw = ln return ÷ (ATR% × √14).
- [ ] After a change to the math or the defaults, rerun `node fmm_tune.js` and `node fmm_check.js` on the export folder and compare with the tables above.
