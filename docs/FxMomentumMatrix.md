# FxMomentumMatrix: design and maintenance notes

Current version: **1.17**, two versions with one body and one version number:
- `FxMomentumMatrix_H1.mq5` (since 1.17 running **M15 + H1** with panel title `FX MOMENTUM M15`, keeping filename and object prefix `FMMH1_` so charts and SmaEngulfScanner stay linked);
- `FxMomentumMatrix_HTF.mq5` (since 1.08), the same matrix on H12 candles, prefix `FMMHTF_`. 1.08 blended in D1; since 1.09 that's an option.

The one-pair companion [FxMomentumPanel](#fxmomentumpanel-companion-panel) is **1.01** (prefix `FMP_`), with `M15 + H1` matching `FxMomentumMatrix_H1` 1.17.

1.00–1.05 also had an M30 version (`FxMomentumMatrix_M30.mq5`, prefix `FMM30_`). It was removed in 1.06 because Galib uses only H1. Its test results stay below for the record.

These notes cover what the indicator shows, its settings, the panel, every input, the code map, the test on Fusion's FX data that set the defaults, and how to test a change. Read them before changing it.

## Purpose

[IndexMomentumMatrix](IndexMomentumMatrix.md) (IMM) for the 28 major FX pairs, since 1.12 the SGD pairs and gold ([tested](#tested-the-sgd-pairs-and-gold-112)), since 1.15 XAGUSD (not tested), and since 1.16 USDMXN and EURMXN again. 1.13 had all four ZAR and MXN pairs ([tested](#tested-the-zar-and-mxn-pairs-113)); 1.14 removed them (Galib's request). Galib picks pairs on H1 momentum and takes entries on M15 to M5. The HTF version (1.08, Galib's request) shows the same view on H12 candles (D1 blend optional), for the higher-timeframe picture. The panel:
- splits the pairs into the ones moving up and the ones moving down;
- shows whether each move is fresh, running, pulling back or stretched;
- shows how far it has gone today in daily Fib pivots, as CurrencyStrengthMatrix's PIVOT column does (H1 version only since 1.10).

It gives insight, not prediction. It has no signals, no alerts, and it never trades. Since 1.07 it publishes its UPTRENDS / DOWNTRENDS lists for [SmaEngulfScanner](SmaEngulfScanner.md), which can alert only on pairs listed in the alert's direction ([Published list](#published-list-publishlist-107)).

**What the FX test showed** (Fusion, 28 pairs, Oct 2022 – Oct 2026, checked on FTMO; [details](#tested-on-fusions-fx-data-2022-2026)):
- **Not overfitted:** the settings behave the same on pairs, years, sessions, currencies and a second broker's data they weren't chosen on.
- **Describes the move:** it labels the pairs that have moved most in ATR terms, inside a hindsight trend leg going the same way 75–76% of the time.
- **Not evidence of real trends:** the same test on shuffled, trendless prices scores as well (77–78%). So "inside a trend leg" is what any random path would show; the test can't show the labels find structure beyond that.
- **Doesn't predict:** after a row turns EARLY / RUN, price moved slightly *against* the arrow over the next 1–2 h (47% the arrow's way). The edge has to come from the setup on the entry chart.

**The HTF version's test** (Fusion, Feb 2023 – Oct 2026, checked on FTMO; [details](#tested-the-htf-version-2023-2026)):
- **Fewer, later labels:** about 4 of the 28 pairs are in a section at a time. A trend leg gets its first label a median 11 days after it starts, with 45% of it still ahead. (1.08's H12 + D1: about 3 pairs, 15 days, 37%.)
- **Less steady:** at this scale there are only 150–200 legs a year. 2025 and 2026 came out 8–11 points lower than 2023–2024 on legs found or label right, for every setting tried.
- **Held on unseen history:** on 2020 – October 2022 (H12 export, [details](#unseen-history-2020--october-2022-h12-export)) both H12 alone and H12 + D1 pass, within 5 points of train. 2020 alone was about as low as 2025–2026, so years swing by about 5 points on their own.
- **Same caveats as H1:** shuffled prices score as well. In the 1–2 days after a new EARLY / RUN, price didn't follow through: slightly against the arrow in 2023–2026 (47–48% the arrow's way, every range including 0), flat in 2020–2022.

## Settings

| | FxMomentumMatrix_H1 (1.17: M15+H1) | FxMomentumMatrix_HTF (1.09) |
|---|---|---|
| VALUE | **65% M15 + 35% H1** (1.00–1.16: 65% H1 + 35% H2) | H12 alone (blend off; on = 65% H12 + 35% D1, 1.08's default) |
| 14 bars | 3.5 h on M15, 14 h on H1 | 7 trading days on H12 |
| MOVE, ADX, STR | on M15 (1.00–1.16: H1) | on H12 |
| Gate / ADX trending | 0.5 / 23 | 0.75 / 23 (1.08: 0.75 / 20) |
| EARLY up to / EXT above | 3.0 / 5.5 ATR | 3.0 / 5.0 ATR (1.08: 3.0 / 5.5) |
| Rows with a state, typically | about 1 in 3 pairs | about 4 of 28 pairs |
| Panel corner | top-left | top-left |
| Prefix | `FMMH1_` | `FMMHTF_` |

The defaults came from the tests below. 1.00's (H1 + H4, gate 0.5, ADX 23, EARLY 3, EXT 6) were IMM's. Both panels sit top-left by default: to run both on one chart, set one's corner to top-right.

The removed M30 version (1.00–1.05) used M30 alone, gate 0.75, ADX 20, EARLY 3, EXT 6.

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

### Published list (`PublishList`, 1.07)

After every `Recalc`, the sections are written to temporary terminal global variables. Other indicators can read them; SmaEngulfScanner's list mode does.

| Global variable | Value |
|---|---|
| `FMMH1_L_<PAIR>`, e.g. `FMMH1_L_EURUSD` | +1 under UPTRENDS, −1 under DOWNTRENDS (RANGE rows included), 0 otherwise. `<PAIR>` is the name in the pair list, not the broker symbol. |
| `FMMH1_L_TIME` | heartbeat: the PC's local time of the last update |

- **While loading,** nothing is written, so the heartbeat goes stale. Readers treat a heartbeat older than 30 s as "no list".
- **When it updates (1.11):** every `InpRefreshSec` (5) seconds, and every second in the first 5 seconds of each minute, server time (`CloseSeconds`, `CLOSE_SECONDS`).
  - Candles close then, so SmaEngulfScanner (1.14) gets the list of the new candle within a second or two; it waits for an update newer than the close.
  - Before 1.11 a signal closing on the hour could be judged with the list of the hour before.
  - CurrencyStrengthMatrix 2.93 does the same.
- **Removing the indicator** deletes the variables (`OnDeinit`). They are temporary, so a terminal restart clears them too.
- **Run one of each version per terminal.** A second copy of the same version writes the same names.
- **Keep the names and values as they are.** SmaEngulfScanner reads them.
- **The HTF version** writes `FMMHTF_L_<PAIR>` and `FMMHTF_L_TIME` the same way (it's the same code). Nothing reads them yet; SmaEngulfScanner's list mode reads the H1 list only.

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
- **HTF version:** no PIVOT column since 1.10 (Galib's choice; 1.08–1.09 showed the same daily pivots). Today's daily pivot says little about an H12 move. `FMM_PIVOT` is `false` in its `.mq5`, so the body skips `PivotHit`, the D1 download for it, the column header and the cell.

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

- **HTF version:** the same panel, titled `FX MOMENTUM HTF`, with `H12` in the subtitle (`H12+D1` with the blend on).
- **Layout:** stacked, as Galib chose. The column headers appear once, under UPTRENDS. An empty section shows a dim `none` row, so both titles always show. Thin lines separate the sections.
- **Width:** a row is 56 characters (`W_CHARS`; 50 before PIVOT), inside the ~70 that fit at 150% display scaling. The HTF version's rows are 50 (no PIVOT, 1.10).
- **Placement:** top-left (since 1.03; 1.02: top-right).
  - 1.02–1.05 stacked the M30 panel under the H1 one (`FMM_BELOW`, `OtherKey`). That code went with the M30 version in 1.06.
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

The input names are IMM's, because the core reads them. The defaults are FMM's own.

| Group | Input | Default | |
|---|---|---|---|
| Pairs | Pairs (`InpSymbols`) | the 28 majors | comma-separated; `NAME=BROKERSYMBOL` forces a broker name; up to 48 rows in all (`MAX_ROWS`; 40 until 1.12) |
| | Add the SGD pairs, gold, XAGUSD, USDMXN and EURMXN (`InpExtraPairs`, 1.12; XAGUSD 1.15; MXN 1.16; also ZAR in 1.13) | on | AUDSGD, CHFSGD, EURSGD, GBPSGD, NZDSGD, SGDJPY, USDSGD, XAUUSD, XAUEUR, XAUAUD, XAGUSD, USDMXN, EURMXN (`FMM_EXTRA`, = CurrencyStrengthExtra's `g_pairsX` and SmaEngulfScanner's `SES_EXTRA`) after the list, those the broker has; the others are left out, not shown as without data |
| | Broker suffix (`InpSymbolSuffix`) | "" | tried first; common suffixes are found anyway (IMM's `SuffixOk` rule) |
| Momentum | Return lookback (`InpROCPeriod`) | 14 | |
| | Primary timeframe (`InpPrimTF`, 1.17; `InpTimeframe` in HTF / <=1.16) | **M15** | also the move state's (1.00–1.16: H1; renamed in 1.17 so existing charts switch) |
| | Blend a confirmation timeframe (`InpUseMTF`) | on | |
| | Confirmation timeframe (`InpConfTF`, 1.17; `InpConfirmTF` in HTF / <=1.16) | **H1** | 1.00: H4, 1.01–1.16: H2 |
| | Weight on primary (`InpPrimaryWeight`) | 0.65 | |
| | ATR period / EMA smoothing | 14 / 3 | |
| Move state | Gate (`InpMinValue`) | 0.5 | sections, arrow and MOVE start here |
| | ADX period / trending at / slope bars | 14 / 23 / 3 | |
| | EMA period (`InpExtEMA`) | 50 | |
| | EARLY up to / EXT above (`InpStretchEarly` / `InpStretchMax`) | 3.0 / **5.5** | ATRs from EMA50; 1.00: 6.0 |
| Display | Corner | top-left | since 1.03; 1.00–1.02: top-right |
| | X, Y | 10, 22 | |
| | Font size / Row height | 9 / 0 (from font) | |
| | Colours | Dark | Dark / Light |
| | Bar full at (`InpBarFull`) | 2.0 | |
| | Click: timeframe / template | M5 / `regular currency pair ltf fx (clean)` | `.tpl` optional; "" = MT5's default; 1.00–1.03: `regular currency pair ltf (clean)` |
| | Refresh every N seconds | 5 | |
| Debug | Debug log (`InpDebugLog`) | off | one Experts line per pair per new primary bar, IMM's format with the version in front |

- **Bold:** changed in 1.01 by the FX test.
- **HTF version:** the same inputs. Its defaults differ in primary timeframe **H12**, blend **off** (confirmation **D1** when on), gate **0.75** and EXT above **5.0** (set by [its test](#tested-the-htf-version-2023-2026)), and in the move-state group's title. ADX trending is 23, as in the H1 version.
  - **1.08's defaults** were blend on, ADX 20 and EXT 5.5. Charts that already have 1.08 keep those until the inputs are reset or the indicator is added again.
  - **For 1.08's numbers,** turn the blend on, set ADX trending to 20 and EXT to 5.5.
- `InpTFMode` isn't an input: it's a global fixed at `IMM_TF_FIXED`, because the indicator is defined by its timeframes.
- **Old charts:** charts that already have 1.00 keep its saved values until the inputs are reset or the indicator is added again.

## Tested on Fusion's FX data (2022-2026)

Run on 22 Oct 2026, outside MT5. Scripts and output are in `research/fmm_test/` (not in git).

The test covered both versions. The M30 version was removed in 1.06, but its rows are kept below for the record. They were chosen and checked separately, so the H1 results don't depend on them.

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

## Tested: the HTF version (2023-2026)

Run on 24 Oct 2026 with `research/fmm_test/fmm_htf.js` (not in git), on the same Fusion and FTMO exports. `PROTOCOL.md` Amendments 3–5 and 7 were each written before the run they cover. Output: `out_htf.txt`, `out_htf_grid.txt`, `out_htf_d1.txt`, `out_htf_d1_ftmo.txt`, `out_htf_h12_ftmo.txt`.

### What was planned, and what happened

- **Plan (Amendment 3):** carry the H1 version's gate 0.5 / ADX 23 over unchanged and check them. VALUE and the stretch are in ATR units, and at this scale there are about 12× fewer legs, too few for a 36-setting grid. The grid runs only if the carried settings fail the selection rule's limits on train.
- **They failed by a hair:** wrong-way 5.1% against the 5% limit (train, 195 legs). So the fallback grid ran (Amendment 4): confirmation none / D1 / W1 × gate 0.25–1.0 × ADX 20 / 23 / 25, on the train readings where W1 is ready (from April 2023, 171 legs).
- **The grid's pick** was H12 alone, gate 0.75, ADX 23.
- **1.08 kept D1** because Galib asked for H12 + D1. The same rule over the grid's D1 settings picked gate 0.75 / ADX 20 (Amendment 5).
- **1.09 uses the grid's pick** (Galib's choice, Amendment 7), after both settings passed on [unseen 2020–2022 data](#unseen-history-2020--october-2022-h12-export). The D1 blend is one input away.
- **Seen early:** the first run printed the checks along with step 1, so the carried settings' 2025 and 2026 results were seen before the grid ran. The selection after that is mechanical and uses train only, but the 2026 hold-out isn't untouched for this version.
- **EARLY / EXT:** the protocol's rule on train, for each setting. H12 alone: median stretch 2.86, 95th percentile 4.96 ATR, so 3.0 / 5.0. H12 + D1: 3.22 / 5.08, so 3.0 / 5.5.

### Replay and legs

- **Bars:** H12, D1 (and W1 for the grid) built from M15 on server time, as MT5 builds them. The TF class, indicators, VALUE and MOVE are the H1 test's.
- **Warm-up:** 15 weeks, so readings start on 31 January 2023 (W1: April 2023).
- **Legs:** the H1 version's definition × 12: zigzag 2 × D2 ATR, legs ≥ 3 × D2 ATR and ≥ 4 trading days. D2 is 4 consecutive H12 bars in trading time (MT5 has no D2, and calendar 2-day bars would split weekends). 759 legs on Fusion in all; the H1 version had 8,858.

### Grid on train (excerpt; W1-ready readings, 171 legs)

| Setting | Found | Wait | Left | Wrong-way | Label right | Rows labelled |
|---|---|---|---|---|---|---|
| H12 + D1, gate 0.5, ADX 23 (H1's, carried over) | 96% | 10.3 d | 50% | 5.4% | 77.3% | 36% |
| H12 + D1, gate 0.5, ADX 25 | 95% | 10.5 d | 50% | 5.3% | 77.3% | 35% |
| H12 + D1, gate 0.75, ADX 20 (1.08) | 88% | 13.8 d | 41% | 2.4% | 81.9% | 18% |
| H12 + D1, gate 1.0, ADX 20 | 60% | 16.9 d | 29% | 0.8% | 84.1% | 6% |
| H12 alone, gate 0.5, ADX 23 | 98% | 8.2 d | 59% | 5.6% | 75.7% | 38% |
| **H12 alone, gate 0.75, ADX 23 (the grid's pick; 1.09)** | **95%** | **10.3 d** | **48%** | **2.5%** | **79.7%** | **21%** |
| H12 + W1, gate 0.5, ADX 23 | 90% | 10.1 d | 49% | 4.0% | 76.9% | 27% |

- **Gate 0.5 breaks the wrong-way limit** with or without D1 (5.3–5.6%). At gate 0.75 ADX hardly matters: with D1 all three levels find 88.3%.
- **D1 against H12 alone,** both at gate 0.75: the blend labels about 3.5 days later and finds 88% of the legs against 95%, with a label right 2 points higher.

### Checks

**H12 alone, gate 0.75, ADX 23 (default since 1.09)**

| | Found | Wait | Left | Wrong-way | Label right (random arrow) | Legs |
|---|---|---|---|---|---|---|
| train | 95% | 10.1 d | 48% | 2.3% | 78.4% (39%) | 195 |
| pair hold-out | 93% | 10.8 d | 45% | 2.6% | 78.0% (38%) | 208 |
| validate 2025 | 91% | 10.2 d | 38% | 2.4% | 73.8% (34%) | 170 |
| hold-out 2026 | 91% | 10.8 d | 44% | 3.4% | 67.6% (36%) | 144 |
| all data, Fusion | 93% | 10.6 d | 45% | 2.5% | 75.1% (37%) | 759 |
| all data, FTMO | 92% | 10.6 d | 45% | 2.5% | 75.1% (37%) | 769 |

**H12 + D1, gate 0.75, ADX 20 (1.08's default)**

| | Found | Wait | Left | Wrong-way | Label right (random arrow) | Legs |
|---|---|---|---|---|---|---|
| train | 88% | 13.8 d | 41% | 2.2% | 80.6% (39%) | 195 |
| pair hold-out | 88% | 15.1 d | 39% | 2.7% | 76.0% (38%) | 208 |
| validate 2025 | 78% | 15.8 d | 28% | 1.8% | 77.1% (34%) | 170 |
| hold-out 2026 | 87% | 16.0 d | 33% | 3.1% | 69.9% (36%) | 144 |
| all data, Fusion | 85% | 15.1 d | 37% | 2.3% | 76.4% (37%) | 759 |
| all data, FTMO | 84% | 15.0 d | 37% | 2.3% | 76.5% (37%) | 769 |

- **Pair hold-out passes** for both. Validate and hold-out fail the 5-point mark:
  - H12 alone: 2025 left −10.5 points, 2026 label right −10.8;
  - H12 + D1: 2025 found −10.6 and left −12.9, 2026 label right −10.7 and left −7.9;
  - the carried H12 + D1 at gate 0.5 too: label right −6.9 / −9.6.
- **Why every setting fails there:**
  - 2025 had fewer trend legs at this scale: the random arrow fell from 39% to 34%.
  - With 150–200 legs a year, one year's market moves these numbers by 10 points. The H1 version's splits have about 2,000 legs each and stayed within 2.
  - On unseen 2020–2022 data both passed, and 2020 alone was about as low as 2025–2026. Read the HTF numbers as rough.
- **By year (2023–2026):** H12 alone found 91–95% with label right 68–80%; H12 + D1 found 78–91%, 70–80%.
- **By currency:** H12 alone found 90–96% with label right 72–78%; H12 + D1 found 80–91%, 73–79%.
- **Label mix:** H12 alone: `—` 82%, RUN 10%, EARLY 7%, RANGE and EXT 1% each, PULL under 1%. H12 + D1: `—` 85%, RUN 10%, EARLY 4%, the rest under 1% each.
- **Panel** (an empty section's `none` row counts): H12 alone has a median 5 display rows, 11 at the 90th percentile and 22 at most, with 15% of the pairs in a section. H12 + D1: 3, 10 and 24, with 11%.
- **FTMO** (each setting run once, frozen): within 1 point of Fusion for H12 alone and within 3 for H12 + D1. The same checks fail.

### Null test and follow-through

| | Found | Label right (random arrow) | Rows labelled |
|---|---|---|---|
| H12 alone, Fusion real | 93% | 75.1% (37%) | 18% |
| H12 alone, Fusion shuffled | 97% | 76.2% (38%) | 21% |
| H12 alone, FTMO real | 92% | 75.1% (37%) | 17% |
| H12 alone, FTMO shuffled | 98% | 74.4% (37%) | 21% |
| H12 + D1, Fusion real | 85% | 76.4% (37%) | 14% |
| H12 + D1, Fusion shuffled | 92% | 78.0% (38%) | 18% |
| H12 + D1, FTMO real | 84% | 76.5% (37%) | 14% |
| H12 + D1, FTMO shuffled | 92% | 77.5% (37%) | 18% |

Move in the arrow's direction after a row turns EARLY or RUN, in D2 ATRs, 95% ranges from resampling whole weeks:

| | n | 12 h | 24 h | 48 h |
|---|---|---|---|---|
| H12 alone, Fusion | 8,743 | −0.012 [−0.029, +0.003], 48% | −0.018 [−0.044, +0.005], 47% | −0.034 [−0.086, +0.013], 47% |
| H12 alone, FTMO | 8,817 | −0.014 [−0.030, +0.002], 48% | −0.023 [−0.048, +0.001], 48% | −0.040 [−0.087, +0.006], 47% |
| H12 + D1, Fusion | 6,947 | −0.009 [−0.026, +0.008], 48% | −0.020 [−0.045, +0.006], 47% | −0.045 [−0.089, −0.003], 46% |
| H12 + D1, FTMO | 7,034 | −0.015 [−0.032, +0.002], 48% | −0.028 [−0.054, −0.003], 47% | −0.054 [−0.099, −0.007], 46% |

- **Same reading as the H1 version:** the labels describe a move that has already happened, and shuffled prices score as well.
- **After a fresh label** price drifted slightly against the arrow. For H12 alone every range includes 0; for H12 + D1 the 48 h ranges don't.
- **Over all label time:** within ±0.02 D2 ATR, 47–49%; every range includes 0.
- **EXT readings** drifted further against (H12 + D1: −0.22 D2 ATR after 48 h, 40%), but the range includes 0.

### Unseen history: 2020 – October 2022 (H12 export)

Run on 24 Oct 2026 with `research/fmm_test/fmm_htf_long.js` on FxHistoryExport 1.10's H12 export, after `PROTOCOL.md` Amendment 6 was written. Output: `out_htf_long_calib.txt`, `out_htf_long_unseen.txt`, and `out_htf_long_unseen_ext5.txt` (H12 alone with its own EXT 5.0, Amendment 7; only its label mix and follow-through can differ).

- **Data:** before mid-October 2019, Fusion's history has one bar a day (the "H12" bars are whole days), and 2008–2012 has Sunday bars (`check_htf.js`). So only H12 from 21 October 2019 is used, with D1 and D2 built from it. After warm-up, readings start on 5 February 2020.
- **Unseen:** up to 14 October 2022, the day before the M15 export starts. No HTF setting was chosen on any of it. Both settings ran frozen; nothing was tuned.
- **Replay:** one reading per H12 close; legs from the zigzag on H12 closes. Run first on the M15 test's period, the H12 replay matched that test within 1 point on found, left and the label mix, with label right about 2 points higher, and first labels 1–3 days later (600 legs against 759). The unseen data is compared with this replay's own train numbers.

| | Found | Wait | Left | Wrong-way | Label right (random arrow) | Rows labelled | Legs |
|---|---|---|---|---|---|---|---|
| **H12 + D1 (1.08)**, train 2023–2024 | 87% | 15.5 d | 38% | 2.1% | 82.8% (41%) | 17% | 166 |
| unseen 2020 – Oct 2022 | 85% | 19.5 d | 38% | 1.8% | 79.2% (39%) | 15% | 451 |
| 2020 | 79% | 20.0 d | 39% | 2.1% | 75.7% (36%) | 14% | 121 |
| 2021 | 84% | 19.0 d | 38% | 1.9% | 81.2% (40%) | 14% | 160 |
| 2022 (to 14 Oct) | 89% | 19.0 d | 38% | 1.9% | 80.5% (40%) | 16% | 123 |
| **H12 alone (default since 1.09)**, train 2023–2024 | 97% | 11.5 d | 45% | 2.2% | 80.9% (41%) | 20% | 166 |
| unseen 2020 – Oct 2022 | 94% | 13.0 d | 44% | 2.1% | 76.2% (39%) | 17% | 451 |

- **Both pass** the 5-point mark on unseen data. The largest gaps are label right: −4.7 points (H12 alone) and −3.6 (H12 + D1).
- **Years vary by about 5 points** on their own: 2020 scored about as low as 2025 and 2026 did in the M15 test. The 2025–2026 failures above look like a normal spread at this scale, not a breakdown.
- **The same trade-off as on train:** H12 alone finds more legs (94% against 85%) about 6 days earlier, with label right 3 points lower.
- **Panel, unseen:** H12 alone has a median 5 display rows (90th percentile 11), with 15% of the pairs in a section; H12 + D1 has 4 (9) and 11%.
- **Null test:** shuffled prices score as well again (H12 alone: found 97%, label right 78.0%; H12 + D1: 93%, 80.9%).
- **Follow-through after a new EARLY / RUN:** none either way.
  - H12 alone (EXT 5.0): +0.001 / −0.001 / +0.011 D2 ATR after 12 / 24 / 48 h, 50–52% the arrow's way (n = 1,286).
  - H12 + D1: 0.000 / −0.010 / +0.002, 48–49% (n = 1,002).
  - Every range includes 0. The slight drift against the arrow in 2023–2026 doesn't show here.

## Tested: the SGD pairs and gold (1.12)

Run on 14 Nov 2026 with `research/fmm_test/fmm_extra.js` (H1 version; output `out_extra_export.txt`) and `fmm_htf_long.js` step `extra` (HTF version), not in git. The question: with each version's settings unchanged, do the new pairs score as the 28 do? Nothing was tuned.

- **Data:** FxHistoryExport 1.20's "SGD pairs and gold" export from Fusion. M15 runs from about October 2022, 100,000 bars per pair, the same span as the 28's M15 export; it has no broken bars and no gaps over 4 days. H12 goes back to 2005–2014, but has one bar a day before mid-October 2019, as the 28's does.
- **Same replay, legs and measures** as the main tests (`replay.js`, `chosen.json`; the HTF replay of the unseen-history check). Both groups run on the same months, to the end of the 28's export (22–24 October 2026), on real and on shuffled prices (the null test's shuffle).

### H1 version, November 2022 – October 2026

| | Found | Wait | Left | Wrong-way | Label right (random arrow) | Rows labelled | Legs |
|---|---|---|---|---|---|---|---|
| the 28 | 96% | 17.8 h | 49% | 4.7% | 74.9% (39%) | 32% | 8,758 |
| the 28, shuffled | 98% | 16.3 h | 51% | 4.9% | 77.4% (41%) | 36% | 8,889 |
| SGD pairs (7) | 96% | 19.0 h | 49% | 4.1% | 74.9% (39%) | 29% | 2,048 |
| SGD pairs, shuffled | 99% | 16.0 h | 52% | 4.7% | 78.0% (41%) | 36% | 2,178 |
| gold (3) | 96% | 19.8 h | 50% | 5.3% | 74.6% (39%) | 35% | 942 |
| gold, shuffled | 97% | 15.8 h | 50% | 5.2% | 77.5% (41%) | 38% | 978 |

The 28's rows are on the SGD window (from 23 November 2022). Gold's starts two weeks earlier, and on it the 28 score the same within 0.1 point.

- **SGD pairs score as the 28 do.** Found and label right are identical, and wrong-way is a little lower (4.1% against 4.7%). They are a little quieter: 29% of readings labelled against 32%, with more `—` in the label mix (68% against 64%). Label right by year: 2023 73.3% (the 28: 75.6%), 2024 75.5% (75.7%), 2025 76.7% (74.9%), 2026 74.7% (73.4%).
- **Gold scores as the 28 do too.** It labels a little more often (35%), with slightly more wrong-way readings (5.3%, just above the 5% the main test's selection rule allowed, and inside the 28's pair-by-pair range). Label right by year: 2023 73.7%, 2024 75.5%, 2025 79.3%, 2026 71.5%.
- **Pair by pair,** the 28 range from found 93–98%, label right 70–78%, wrong-way 3.4–5.5% and labelled 27–36%. Every new pair falls inside, except EURSGD: it found 90% of its legs and labels 25% of its readings. That fits a quieter pair; its label right (70.9%) is at the 28's low end.
- **The null result holds for them too:** shuffled, trendless prices score higher (SGD 78.0%, gold 77.5%, the 28 77.4%). As for the 28, the labels describe moves that have already happened. They don't separate trends from noise, on any of the pairs.

### HTF version, February 2020 – October 2026 (`fmm_htf_long.js` step `extra`)

One reading per H12 close, on FxHistoryExport 1.20's H12 export, from 21 October 2019 as in the [unseen-history check](#unseen-history-2020--october-2022-h12-export) (before that, Fusion's history has one bar a day for these pairs too). Output `out_htf_extra.txt`.

| H12 alone, gate 0.75, ADX 23 (default) | Found | Wait | Left | Wrong-way | Label right (random arrow) | Rows labelled | Legs |
|---|---|---|---|---|---|---|---|
| the 28 | 93% | 12.5 d | 45% | 2.0% | 76.9% (39%) | 17% | 1,107 |
| the 28, shuffled | 96% | 11.0 d | 50% | 2.2% | 78.6% (40%) | 21% | 1,044 |
| SGD pairs (7) | 92% | 13.0 d | 46% | 1.8% | 75.8% (39%) | 16% | 253 |
| SGD pairs, shuffled | 96% | 12.5 d | 50% | 2.1% | 79.2% (41%) | 21% | 255 |
| gold (3) | 92% | 14.0 d | 46% | 2.0% | 80.1% (41%) | 21% | 126 |
| gold, shuffled | 97% | 11.5 d | 46% | 2.3% | 80.0% (42%) | 24% | 126 |

- **The same reading as the H1 version:** SGD within about 1 point of the 28 and a little quieter; gold labelled more often (21% against 17%), with label right a few points higher. Shuffled prices score as well for each group.
- **Gold by period:** 73.0% label right in 2020–2022 against 84.2% in 2023–2026 (60 and 63 legs). Gold's long rise since 2023 is the kind of one-way market these labels score well on. With about 20 legs a year, years swing by 5–10 points, as they did for the 28.
- **With the D1 blend (1.08's setting):** the same picture. The 28 found 85% with label right 79.4%, SGD 83% / 78.1%, gold 85% / 82.4%. Shuffled: 82.2%, 82.4% and 83.4%.
- **Pair by pair,** every new pair falls inside the 28's range (found 87–98%, label right 62–90%, labelled 12–22%).

### First look on the terminal's cache (before the export)

The same H1 test on Fusion's M15 cache files, which hold only 2026 for these pairs, came out the same: January – October, SGD found 94% (the 28: 95%) with label right 72.9% (72.9%). July – October, gold found 100% (93%) with label right 70.0% (68.6%), on 57 legs. `fmm_extra.js` still falls back on the cache when the export files are missing (output `out_extra.txt`).

## Tested: the ZAR and MXN pairs (1.13)

The pairs were removed again in 1.14 (Galib's request); this is the record of the 1.13 test. USDMXN and EURMXN are back since 1.16.

Run on 14 Nov 2026, the same way as the SGD / gold test, on FxHistoryExport 1.30's "ZAR and MXN pairs" export from Fusion. USDZAR, EURZAR, USDMXN and EURMXN have 100,000 M15 bars each from early November 2022, the same span as the 28's. Their H12 goes back to 2010–2017, with real H12 bars only from mid-October 2019, as for the other pairs. Output: `out_extra_export_zar_mxn.txt` (H1), `out_htf_extra_zar_mxn.txt` (HTF). Settings unchanged, nothing tuned.

### H1 version, November 2022 – October 2026

| | Found | Wait | Left | Wrong-way | Label right (random arrow) | Rows labelled | Legs |
|---|---|---|---|---|---|---|---|
| the 28 | 96% | 17.8 h | 49% | 4.7% | 75.0% (39%) | 32% | 8,699 |
| the 28, shuffled | 98% | 16.3 h | 51% | 4.9% | 77.4% (41%) | 36% | 8,855 |
| ZAR pairs (2) | 96% | 20.3 h | 48% | 4.1% | 76.5% (40%) | 28% | 623 |
| ZAR pairs, shuffled | 98% | 16.5 h | 51% | 4.9% | 76.0% (40%) | 35% | 663 |
| MXN pairs (2) | 95% | 19.8 h | 49% | 4.8% | 75.1% (40%) | 30% | 663 |
| MXN pairs, shuffled | 98% | 16.5 h | 54% | 4.8% | 77.0% (40%) | 37% | 642 |

- **Both score as the 28 do,** within about 1.5 points on every measure, and a little quieter (28–30% of readings labelled against 32%).
- **Year by year** (the 4 pairs together, label right): 2023 76.6% (the 28: 75.6%), 2024 77.3% (75.7%), 2025 74.9% (74.9%), 2026 74.4% (73.4%).
- **Pair by pair** every one falls inside the 28's range (found 93–98%, label right 70–78%, wrong-way 3.4–5.5%): USDZAR 98% / 76.5%, EURZAR 94% / 76.3%, USDMXN 93% / 74.8%, EURMXN 96% / 75.6%. EURZAR labels 26% of its readings, just under the 28's lowest (27%).
- **The null result:** shuffled prices score about as well (ZAR 76.0%, MXN 77.0%). ZAR's real data scored half a point above its shuffled copy, the only group to do so; that is within the noise.

### HTF version (H12 alone), February 2020 – October 2026

| | Found | Wait | Left | Wrong-way | Label right (random arrow) | Rows labelled | Legs |
|---|---|---|---|---|---|---|---|
| the 28 | 93% | 12.5 d | 45% | 2.0% | 76.9% (39%) | 17% | 1,107 |
| ZAR pairs (2) | 93% | 11.0 d | 45% | 1.3% | 76.2% (38%) | 14% | 71 |
| MXN pairs (2) | 95% | 11.0 d | 43% | 1.8% | 72.5% (38%) | 17% | 75 |
| ZAR + MXN, shuffled | 96% | 10.5 d | 51% | 2.0% | 78.4% (40%) | 20% | 143 |

- **About the same as the 28,** on very few legs (35 or so per pair). MXN's label right is 4 points lower, inside the 28's pair-by-pair range (62–90%), and every pair is inside that range.
- **Shuffled prices score as well or higher,** as for every group.

## FxMomentumPanel (companion panel)

`FxMomentumPanel.mq5` (**1.01**) is a compact top-right panel for the chart's own pair. It is PairStrengthSpread's design, as IndexMomentumPanel is for IMM, with `FxMomentumMatrix_H1`'s `M15 + H1` numbers (since 1.01 / 1.17). The matrix shows every pair; the panel shows the one you're looking at.

```
EURUSD          pivot R2
M15   +1.40   H1    +0.85
↑ RUN               +1.21
```

- **Title strip:** the chart's symbol, and on the right the furthest daily Fibonacci pivot hit today in VALUE's direction.
  - `pivot R1`–`R3` when VALUE is up, `S1`–`S3` when down, `—` for none, `--` while D1 data loads.
  - The same rule and colours as the matrix's PIVOT column (`PivotHit` from `Include/DailyPivotHit.mqh`).
  - Its tooltip gives today's high or low, PP and the levels.
  - Long broker names drop the word "pivot".
- **Timeframes row** (PairStrengthSpread's base / quote row): momentum on M15 and H1 (since 1.01; 1.00: H1 and H2). With blending off, ADX replaces the H1 value.
- **Status chip:**
  - left: the move state (`↑ EARLY` / `RUN` / `PULL` / `EXT`, `RANGE`, or `NO CLEAR MOVE` below the gate);
  - right: the blended VALUE;
  - its tooltip gives the reason, ADX, +DI / −DI, the stretch and the blend.
- **Same numbers as FxMomentumMatrix_H1:**
  - it uses `Include/IndexMomentumCore.mqh`;
  - its momentum and move-state inputs have FxMomentumMatrix_H1's names and defaults (`InpPrimTF` / `InpConfTF` M15 + H1 since 1.01, gate 0.5, ADX 23, EARLY 3.0, EXT 5.5; Fusion 2026 M15+H1 stretch median `2.94` / p95 `5.36` ATR);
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
- **Added 2026-10-31, to both templates:** CandleFib, after the panel block, with the settings saved in Fusion's `regular currency pair`. ZScoreReversion went on with it and came off all templates on 2026-11-01 (Galib's choice).
- **Format:** UTF-16 LE with BOM, CRLF, no saved objects.
- **Installed:** in Fusion's `MQL5\Profiles\Templates` only. Copy it to another terminal to use it there.
- **Remaking it:** after a change to the original template, copy it again and replace the PairStrengthSpread block the same way.

## Names it uses in the terminal

| Name | What |
|---|---|
| `FMMH1_*` chart objects (HTF: `FMMHTF_*`) | the panel: `<prefix>r<slot>_<cell>` per display slot, `c_*` column headers, `su*` / `sd*` section titles, `sb_*` scrollbar, `f_*` footer, `h_*` header, `bg` background |
| `FMMH1_L_<PAIR>`, `FMMH1_L_TIME` global variables (1.07; HTF: `FMMHTF_L_*`) | the published sections, temporary; deleted when the indicator is removed ([Published list](#published-list-publishlist-107)) |
| Chart properties | mouse-move and wheel events are switched on (restored on removal); chart scrolling pauses while the mouse is over a scrolling panel |
| Market Watch | the resolved pairs are selected; nothing else is added |

## Code map

| Area | Where |
|---|---|
| Inputs, version name (`FMM_VERSION`), prefix (`PREFIX`), the title tooltip's test note (`FMM_TEST_NOTE`, 1.08), enums | `FxMomentumMatrix_H1.mq5`, `FxMomentumMatrix_HTF.mq5` |
| Lifecycle | `OnInit`, `OnDeinit`, `OnCalculate` (nothing to draw), `OnTimer`, `CloseSeconds` (1.11), `OnChartEvent` (bg deleted, corner, row click via `g_disp`), `Recalc` |
| Symbols | `LoadBrokerSymbols`, `TrySymbol`, `ScanSymbol`, `ResolveRow`, `InitRow`, `ParseSymbols` (with `FMM_EXTRA`, 1.12; 14 pairs in 1.13, 10 in 1.14, 11 in 1.15, 13 since 1.16), `CreateHandles`, `LogSetup` |
| Sections | `SectionOf`, `SortByValue`, `BuildSections`, `PublishList` (1.07) |
| Pivots | `Include/DailyPivotHit.mqh`: `PivotHit` (CSM's `PairPivotHit`, shared with FxMomentumPanel since 1.04); in the body: `PivotText`, `PivotColor`, `PivotTip`; all of it only with `FMM_PIVOT` (1.10: true in H1, false in HTF) |
| Output | `DebugLine`, `OpenChart`, `OpenTemplatePath`, `OpenTFName` |
| Panel | `SetTheme`, `BuildTips`, `MeasureFont`, `CX`, `Mix`, `ScaleColor`, `MoveColor`, `MakeLabel`, `MakeRect`, `DelPrefix`, `DelCells`, `SymTip`, `ValueTip`, `FlatTip`, `NoneTip`, `DrawPanel`, `SectionTitle`, `DrawNone`, `DrawRow`, `Cell` |
| List and scrolling (1.05) | `AddItem`, `BuildItems`, `ScrollBy`, `InPanel`, `HiddenRows`, `ScrollText`, `ScrollTip`, `MakeButton`; mouse events in `OnChartEvent` |
| Math (shared with IMM) | `Include/IndexMomentumCore.mqh`: `IMC_Setup`, `IMC_CalcMomentum`, `IMC_CalcMove`, `IMC_MoveTip` … |
| Helpers (shared with IMM) | `Include/IndexSessions.mqh`: `Trim`, `Upper`, `SuffixOk`, `UpdateServerOffset`, `GmtText` |
| Test | `research/fmm_test/` (not in git): `PROTOCOL.md`, `check_data.js`, `replay.js`, `fmm_tune.js` (train → `chosen.json`), `fmm_check.js` (checks, breakdowns, follow-through, null test; run on Fusion and on FTMO), `fmm_htf.js` (the HTF version: replay, fallback grid, checks; 1.08), `check_htf.js` / `fmm_htf_long.js` (the HTF version on the H12 export: data check, calibration, unseen 2020–2022), `fmm_extra.js` and `fmm_htf_long.js <folder> extra` (the SGD pairs and gold against the 28, H1 and HTF, 1.12), `out_*.txt` |

Each `.mq5` names all three includes directly. `deploy.ps1` only recompiles a source whose own text names a changed include.

## Known behaviour and pitfalls

- **Forming bar:** as IMM, VALUE and MOVE include the forming bar, so they move with price inside the bar.
- **Correlated rows:** five JPY crosses in UPTRENDS are usually one JPY move. CurrencyStrengthMatrix shows which currency drives it.
- **Weekend gap:** on Monday morning the 14-bar window spans the weekend gap.
- **Moving rows:** rows move between sections as VALUE crosses the gate.
- **Short history:** the M15 test covers only October 2022 onwards, because of the 100,000-bar cap. A re-export with "Max bars in chart" set to Unlimited would add 2020–2022 as data the H1 settings never saw. The HTF version got its unseen 2020–2022 check from the H12 export instead.
- **Fusion's old history:** before mid-October 2019 it has one bar a day, so H12 (and anything below D1) can't be tested further back there. D1 goes back to 2000 for most pairs, with Sunday bars in 2008–2012.
- **HTF bars:** H12 bars run 00–12 and 12–24 server time (Fusion: GMT+2 / +3), and D1 bars start at server midnight. VALUE includes the forming H12 and D1 bars, so it moves through the day, and it can step when a new bar starts and the 14-bar window shifts.
- **HTF on Mondays:** the 14 H12 bars (7 trading days) span the weekend gap.
- **Other terminals:** FundingPips and FundedNext terminals aren't on this PC, so copy the `.ex5` files there by hand.

## Design decisions

| Decision | Why |
|---|---|
| IMM's math through the shared core, not a port | One engine, so the FX and index matrices read the same way, and a fix lands in all of them. |
| Each pair's own move, no z-score | The panel answers "which pairs trend up / down"; CSM already ranks the currencies. |
| Inputs in the `.mq5`, everything else in an include (1.00) | Built for an M30 and an H1 version sharing one body. Only H1 is left since 1.06 (Galib uses only it). The include stays, so a second version could come back without copying code. |
| Stacked sections, flat pairs as a count | Galib's choice. It keeps every column at about 50 characters; side by side would have pushed ADX and STR into tooltips. |
| Defaults from a pre-registered test (1.01) | Galib asked to avoid overfitting: three settings on a coarse grid, train on half the pairs to 2024, checks on the other pairs, 2025, a 2026 hold-out and shuffled prices. Tuned on Fusion; FTMO's export arrived later and was used once as the second-broker check (1.02). |
| PIVOT column (1.02) | Galib asked for CSM's daily-pivot view on the trending pairs. CSM's function is copied as it is, so both panels show the same level for the same pair and day. |
| Panel top-left (1.03; 1.02 put it top-right) | Galib wants the panel on the left side of the chart. |
| M30 version removed (1.06) | Galib uses only H1. Its files and its stacking code (`FMM_BELOW`) went with it. |
| Publish the sections as global variables (1.07) | Galib wants SmaEngulfScanner to alert only on pairs that FMM (or CSM) lists. FMM itself still doesn't alert. Global variables need no chart lookup or panel-text parsing, and the heartbeat tells the reader when FMM isn't running. |
| M30 without a confirmation timeframe, gate 0.75 (1.01; removed in 1.06) | On train, at the same share of legs found (68–69%), M30 alone at gate 0.75 had fewer wrong-way labels (2.9% against 4.9%) and a higher label right (75.9% against 73.0%) than M30 + H2 at gate 0.5. |
| HTF version on H12 + D1 (1.08) | Galib asked for a higher-timeframe version on H12 and D1 candles. H12 + D1 is the H1 version's 2× blend one step up, with MOVE on the primary (H12). It is a second `.mq5` on the same include, so the panel, PIVOT, scrolling and the published list work alike. |
| HTF gate 0.75, not H1's 0.5 (1.08) | The plan was to carry H1's settings over unchanged (ATR units, and too few legs to tune on). They failed the 5% wrong-way limit by 0.1 point on train, so the pre-registered fallback grid set them. |
| HTF kept the D1 blend although the grid picked H12 alone (1.08 only) | Galib asked for H12 + D1. With D1 the same rule picked ADX 20. |
| HTF default H12 alone, gate 0.75, ADX 23, EXT 5.0 (1.09) | Galib's choice once both settings had passed on unseen 2020–2022 data. It is the grid's own pick, so nothing was re-tuned. Against the D1 blend it labels about 3.5–6 days earlier and finds more legs (93% against 85%), with label right 1–3 points lower. The D1 blend stays an input. |
| HTF kept the daily PIVOT (1.08–1.09) | Galib's tools all use daily Fib pivots (DailyPivots, CSM, SmaEngulfScanner's R3 / S3 stop), and his entries are intraday. Weekly pivots would fit H12 + D1 better, but would need a new function. |
| HTF without PIVOT (1.10) | Galib's choice. Today's daily pivot says little about an H12 move, and the panel gets 6 characters narrower. The H1 version keeps it (Galib asked for it in 1.02). A per-version switch (`FMM_PIVOT`) keeps one body for both. |
| Test note per version (`FMM_TEST_NOTE`, 1.08) | The title tooltip quotes what each version's test showed, so it lives in the `.mq5`, not in the shared include. |
| SGD pairs and gold through a new input, not added to the pair list (1.12) | A new input reaches charts that already have FMM, while a changed default for `InpSymbols` wouldn't (MT5 keeps the saved list). A pair the broker lacks is dropped instead of sitting under "without data" on every broker without SGD pairs. Each pair is its own measure, so the 28's values and SmaEngulfScanner's FMM list don't change. |
| Keep the panel although the null test shows no trend structure | It still answers "which pairs have moved most, which way, and how stretched" at a glance, which is what Galib uses it for. The docs and the title tooltip say plainly that it doesn't predict. |
| ZAR and MXN removed (1.14, Galib's request) | His choice, in CurrencyStrengthMatrix 3.11 and SmaEngulfScanner 1.46 too, so `FMM_EXTRA`, `g_pairsX` and `SES_EXTRA` stay one list. They had tested the same as the 28, so this isn't a test result. Each pair is its own measure: no other row changes. `MAX_ROWS` stays 48. |
| XAGUSD added (1.15, Galib's request) | With CurrencyStrengthMatrix 3.20 and SmaEngulfScanner 1.47, so `FMM_EXTRA`, `g_pairsX` and `SES_EXTRA` stay one list. Only XAGUSD, as asked (Fusion also has XAGEUR). Each pair is its own measure: no other row changes. Not tested on exports as the SGD / gold pairs were. |
| M15+H1 switch (`FxMomentumMatrix_H1` 1.17 & `FxMomentumPanel` 1.01, Galib's request) | Switched `FxMomentumMatrix_H1` and `FxMomentumPanel` from `H1 + H2` to `M15 + H1` (matching IMM's timeframes while CSM stays on `H1 + H4`), cutting CSM/FMM agreement redundancy from `67.9%` to `43.6%` on Fusion's 2026 data (`9.7/28` avg London/NY list size; M15 stretch median `2.94`, p95 `5.36` ATR). Renamed `InpTimeframe` / `InpConfirmTF` to `InpPrimTF` / `InpConfTF` (with `#define` mapping into `IndexMomentumCore.mqh`) so existing charts and templates switch automatically, while keeping filename, `FMMH1_` prefix, and `FMMH1_L_*` globals intact. |
| USDMXN and EURMXN again (1.16, Galib's request) | With CurrencyStrengthMatrix 3.30 and SmaEngulfScanner 1.53, so `FMM_EXTRA`, `g_pairsX` and `SES_EXTRA` stay one list. Only the MXN pairs; the ZAR pairs stay out. They tested the same as the 28 in 1.13 ([Tested: the ZAR and MXN pairs](#tested-the-zar-and-mxn-pairs-113)). Each pair is its own measure: no other row changes. |

## Testing a change

MT5 can't run from the repo. Compile with `deploy.ps1` (`0 errors, 0 warnings` in every terminal), then check on a chart:

- [ ] The Experts log at start has one settings line per version, any pair whose broker name differs, the extra pairs left out (none on Fusion) and "41 of 41 pairs found" on Fusion (FTMO 34: USDSGD, the 3 gold pairs, XAGUSD and USDMXN).
- [ ] The UPTRENDS + DOWNTRENDS + NO CLEAR MOVE (+ without data) counts add up to the pairs found.
- [ ] Typical share of pairs in the sections: about 1 in 3. If it is far off, the thresholds no longer match the test.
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
- [ ] PIVOT matches DailyPivots on the pair's chart: an UPTRENDS row's R level is the highest R line today's high has touched; a DOWNTRENDS row's S level the lowest S line today's low has touched. It matches CurrencyStrengthMatrix's PIVOT for the same pair and direction.
- [ ] A timeframe change, a template load, a recompile and a terminal restart each leave one panel (the Ctrl+B count of `FMMH1_` objects stays the same).
- [ ] F3 (Global Variables) lists `FMMH1_L_<PAIR>` for every pair: +1 for UPTRENDS rows, −1 for DOWNTRENDS rows, 0 for the rest. `FMMH1_L_TIME` updates every few seconds. Removing the indicator removes them.
- [ ] With "Debug log" on, check one line by hand: raw = ln return ÷ (ATR% × √14).
- [ ] HTF version: the title reads `FX MOMENTUM HTF` and the subtitle `H12` (`H12+D1` with the blend on); there is no PIVOT column and the panel ends right after STR; usually only a few pairs are in a section; F3 lists `FMMHTF_L_*`. With the H1 version on the same chart (one corner moved), removing one leaves the other's panel and globals alone.
- [ ] After a change to the math or the defaults, rerun `node fmm_tune.js` and `node fmm_check.js` on the export folder and compare with the tables above. For the HTF version, run `node fmm_htf.js <folder> none,0.75,23` and `node fmm_htf_long.js <folder> unseen`.
