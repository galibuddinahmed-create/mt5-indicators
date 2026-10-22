# FxMomentumMatrix: design and maintenance notes

Current version: **1.00** in both `FxMomentumMatrix_M30.mq5` and `FxMomentumMatrix_H1.mq5`. Object prefixes `FMM30_` and `FMMH1_`.

These notes cover what the indicator shows, the two versions, the panel, every input, the code map, how its thresholds will be set on FX data, and how to test a change. Read them before changing it.

## Purpose

[IndexMomentumMatrix](IndexMomentumMatrix.md) (IMM) for the 28 major FX pairs. Galib picks pairs on M30 / H1 momentum and takes entries on M15 to M5. The panel splits the pairs into the ones moving up and the ones moving down, and shows whether each move is fresh, running, pulling back or stretched.

It gives insight, not prediction. It has no signals, no alerts, and it never trades.

**What to expect, from IMM's test on indices** (Fusion M15, 2022–2026):
- It shows real trends: 88% of hindsight trend legs were found, after a median of 4.5 h, with about 43% of the move still ahead. 76% of label time was inside a real trend going the same way, against 39% for a random arrow.
- It holds back on noise: 63% of the time a row showed `—`.
- It doesn't predict: the 1–4 h after a label were a coin flip. The edge has to come from the setup on the entry chart.
- The FX test (below) will show whether the same holds for FX.

## Versions

| | FxMomentumMatrix_M30 | FxMomentumMatrix_H1 |
|---|---|---|
| VALUE | 65% M30 + 35% H2 | 65% H1 + 35% H4 |
| 14 bars | 7 h on M30, 28 h on H2 | 14 h on H1, 2.3 days on H4 |
| MOVE, ADX, STR | on M30 | on H1 |
| Panel corner | top-left | top-right |
| Prefix | `FMM30_` | `FMMH1_` |

The H1 version's timeframes are CurrencyStrengthMatrix's (H1 + H4). The M30 version keeps the same 1 : 4 ratio. Both can run on one chart.

## How it works

The math is IMM's, from `Include/IndexMomentumCore.mqh`, unchanged. IMM's docs cover it in full: [VALUE](IndexMomentumMatrix.md#momentum-value-imc_returnseries-imc_smoothseries-imc_calcmomentum) and [MOVE](IndexMomentumMatrix.md#move-state-move-adx-str-imc_calcmove).

- **VALUE:** the 14-bar log return ÷ ((ATR(14) / price) × √14), EMA(3) across bars, blended 0.65 primary + 0.35 confirmation. + is up, − is down.
- **No z-score:** each pair is measured on its own move. CurrencyStrengthMatrix (CSM) is the currency-strength view. Here a pair's VALUE is its own return in ATR units, the input CSM averages per currency before z-scoring.
- **MOVE:** first match wins:
  - `—` below |VALUE| 0.5;
  - `RANGE` at ADX < 23;
  - `EXT` above 6 ATR from EMA50;
  - `PULL` below −0.3 ATR, or when the DI lines point against the move;
  - `EARLY` when ADX is rising and the stretch is ≤ 3 ATR;
  - `RUN` otherwise.
- **Timer and loading:** IMM's. A 1-second timer runs `Recalc`. Nothing shows until every pair found has momentum on both timeframes, or 60 s have passed.

### Sections (`SectionOf`, `BuildSections`)

| Section | Rule | Order |
|---|---|---|
| UPTRENDS | VALUE ≥ +`InpMinValue` | strongest first |
| DOWNTRENDS | VALUE ≤ −`InpMinValue` | strongest down first |
| NO CLEAR MOVE (footer) | \|VALUE\| < `InpMinValue` | a count; the tooltip lists them, strongest up first |
| without data (footer, amber) | not found at this broker, or no data yet | a count; the tooltip names them |

- **Same gate as MOVE:** the section gate is IMM's `—` rule, so every row in a section has an arrow and a state. The exception is `WAIT`, while its ADX / EMA data loads.
- **RANGE rows** stay in their section by VALUE, dimmed: the pair is moving, but ADX says it isn't trending.

## Panel

```
FX MOMENTUM M30
M30+H2 · LR14 · ATR14 · GMT+3 09:40              28/28
UPTRENDS 4
 #  PAIR      VALUE                MOVE      ADX   STR
 1  GBPJPY    +1.62 ██████████     ↑ RUN      31  +2.4
 2  EURJPY    +1.21 ███████        ↑ EARLY    26  +1.1
 3  USDJPY    +0.88 █████          ↑ PULL     24  -0.6
 4  GBPCHF    +0.61 ███            ↑ RANGE    19  +0.9
DOWNTRENDS 3
 1  AUDUSD    -1.44 █████████      ↓ RUN      28  +2.0
 2  NZDUSD    -1.10 ██████         ↓ EARLY    25  +0.8
 3  AUDJPY    -0.72 ████           ↓ EXT      33  +6.4
NO CLEAR MOVE 21 pairs                hover for the list
```

- **Layout:** stacked, as Galib chose. The column headers appear once, under UPTRENDS. An empty section shows a dim `none` row, so both titles always show. Thin lines separate the sections.
- **Width:** a row is 50 characters (`W_CHARS`), inside the ~70 that fit at 150% display scaling.
- **Height:** follows the number of rows. Display rows that are no longer needed are deleted on each draw (`r<k>_` objects from row k up to `MAX_DISP`).
- **Bar:** grows from the left, since the section already gives the direction. Green / red ramp, full at `InpBarFull` (2.0).
- **Colours:** IMM's (CSM's move-state colours).
- **Click a pair** (any cell of its row): opens its chart on `InpOpenTF` (M5) with `InpOpenTemplate`, `regular currency pair ltf (clean)` by default, the template CSM's OPEN button uses. An already open chart is only brought to the front. Only Fusion has the template; elsewhere the chart opens with MT5's default template and the Experts tab logs the error.
- **Tooltips:**
  - VALUE: the blend of the two timeframes;
  - MOVE / ADX / STR: the reason for the state, with ADX, +DI, −DI and the stretch;
  - pair name: the broker symbol;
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
| | Blend a confirmation timeframe (`InpUseMTF`) | on | on | |
| | Confirmation timeframe (`InpConfirmTF`) | H2 | H4 | |
| | Weight on primary (`InpPrimaryWeight`) | 0.65 | 0.65 | |
| | ATR period / EMA smoothing | 14 / 3 | 14 / 3 | |
| Move state | Gate (`InpMinValue`) | 0.5 | 0.5 | **provisional** (IMM 2.03); sections, arrow and MOVE start here |
| | ADX period / trending at / slope bars | 14 / 23 / 3 | 14 / 23 / 3 | trending level **provisional** |
| | EMA period (`InpExtEMA`) | 50 | 50 | |
| | EARLY up to / EXT above (`InpStretchEarly` / `InpStretchMax`) | 3.0 / 6.0 | 3.0 / 6.0 | **provisional** (IMM 2.03) |
| Display | Corner | top-left | top-right | |
| | X, Y | 10, 22 | 10, 22 | |
| | Font size / Row height | 9 / 0 (from font) | same | |
| | Colours | Dark | Dark | Dark / Light |
| | Bar full at (`InpBarFull`) | 2.0 | 2.0 | |
| | Click: timeframe / template | M5 / `regular currency pair ltf (clean)` | same | `.tpl` optional; "" = MT5's default |
| | Refresh every N seconds | 5 | 5 | |
| Debug | Debug log (`InpDebugLog`) | off | off | one Experts line per pair per new primary bar, IMM's format with the version in front |

`InpTFMode` isn't an input: it's a global fixed at `IMM_TF_FIXED`, because each version is defined by its timeframes.

## Setting the thresholds on FX data (to do)

The provisional thresholds come from indices. FX pairs have less drift and more intraday mean reversion, so the gate, the ADX level and the stretch thresholds may need to differ. The test follows IMM's (`research/imm_test/`), with guards against overfitting.

1. **Data:** `Scripts/FxHistoryExport.mq5`, M15 from 2020, run in Fusion (to tune) and FTMO (only to check). Max bars in chart must be Unlimited.
2. **Protocol**, written to `research/fmm_test/PROTOCOL.md` before any result is seen:
   - **Splits:**
     - **train:** 2020–2023, on 14 pairs, every currency in 3–4 of them;
     - **validate:** 2024;
     - **hold-out:** 2025 to now, run once after the defaults are frozen;
     - **FTMO:** all years.
   - **Frozen:** ROC 14, ATR 14, EMA(3), weight 0.65, EMA50, ADX 14, slope 3, the DI rule.
   - **Tuned on a coarse grid:**
     - confirmation timeframe: none / 2× / 4× the primary;
     - gate: 0.25 / 0.5 / 0.75 / 1.0;
     - ADX trending level: 20 / 23 / 25.
   - **EARLY / EXT:** set afterwards, only to keep EXT at about 5% of label time or less. They don't change detection.
   - **Trend legs**, marked with hindsight by a zigzag on M15 closes:
     - for M30: reverses on 2 H1 ATR, legs of at least 3 H1 ATR and 2 h (IMM's definition);
     - for H1: reverses on 2 H4 ATR, legs of at least 3 H4 ATR and 8 h.
   - **Metrics:** IMM's: legs found, median wait, move left at the first label, wrong-way time, label right against a random arrow, label mix.
   - **Selection:** among settings with wrong-way ≤ 5% and label right ≥ 70%, the most legs found, taken from a plateau: every grid neighbour within 3 points.
   - **Pass:** validate, hold-out and FTMO each within about 5 points of train. A failure is reported, not re-tuned on the hold-out.
3. **Guards:**
   - week-block bootstrap for the 95% ranges (one USD move shows in 7 pairs, so pairs aren't independent);
   - a null test: shuffled returns and random walks should drop label right to the random baseline;
   - follow-through reported but never tuned on;
   - results by session, by currency and by year;
   - a rollover-bar check.
4. **Result:** the defaults go into both `.mq5` files (1.01), and the tables into this section.

## Names it uses in the terminal

| Name | What |
|---|---|
| `FMM30_*` / `FMMH1_*` chart objects | the panel: `<prefix>r<row>_<cell>` per display row, `c_*` column headers, `su*` / `sd*` section titles, `f_*` footer, `h_*` header, `bg` background |
| Market Watch | the resolved pairs are selected; nothing else is added |

## Code map

| Area | Where |
|---|---|
| Inputs, version name (`FMM_VERSION`), prefix (`PREFIX`), enums | `FxMomentumMatrix_M30.mq5`, `FxMomentumMatrix_H1.mq5` |
| Lifecycle | `OnInit`, `OnDeinit`, `OnCalculate` (nothing to draw), `OnTimer`, `OnChartEvent` (bg deleted, corner, row click via `g_disp`), `Recalc` |
| Symbols | `LoadBrokerSymbols`, `TrySymbol`, `ScanSymbol`, `ResolveRow`, `InitRow`, `ParseSymbols`, `CreateHandles`, `LogSetup` |
| Sections | `SectionOf`, `SortByValue`, `BuildSections` |
| Output | `DebugLine`, `OpenChart`, `OpenTemplatePath`, `OpenTFName` |
| Panel | `SetTheme`, `BuildTips`, `MeasureFont`, `CX`, `Mix`, `ScaleColor`, `MoveColor`, `MakeLabel`, `MakeRect`, `DelPrefix`, `DelCells`, `SymTip`, `ValueTip`, `FlatTip`, `NoneTip`, `DrawPanel`, `SectionTitle`, `DrawSection`, `DrawNone`, `DrawRow`, `Cell` |
| Math (shared with IMM) | `Include/IndexMomentumCore.mqh`: `IMC_Setup`, `IMC_CalcMomentum`, `IMC_CalcMove`, `IMC_MoveTip` … |
| Helpers (shared with IMM) | `Include/IndexSessions.mqh`: `Trim`, `Upper`, `SuffixOk`, `UpdateServerOffset`, `GmtText` |

Each `.mq5` names all three includes directly. `deploy.ps1` only recompiles a source whose own text names a changed include.

## Known behaviour and pitfalls

- **Forming bar:** as IMM, VALUE and MOVE include the forming bar, so they move with price inside the bar.
- **Correlated rows:** five JPY crosses in UPTRENDS are usually one JPY move. CurrencyStrengthMatrix shows which currency drives it.
- **Rollover:** spreads widen around server midnight, and those bars can have long wicks that raise ATR. The FX test checks whether this matters.
- **Weekend gap:** on Monday morning the 14-bar window spans the weekend gap.
- **Moving rows:** rows move between sections as VALUE crosses ±0.5.
- **Thresholds:** provisional until the FX test (above).
- **Other terminals:** FundingPips and FundedNext terminals aren't on this PC, so copy the `.ex5` files there by hand.

## Design decisions

| Decision | Why |
|---|---|
| IMM's math through the shared core, not a port | One engine, so the FX and index matrices read the same way, and a fix lands in all of them. |
| Each pair's own move, no z-score | The panel answers "which pairs trend up / down"; CSM already ranks the currencies. |
| Two Navigator entries sharing one body | Galib wanted an M30 and an H1 version. Each is its own indicator with its own prefix and defaults, so both run on one chart; the shared include keeps them identical otherwise. |
| M30 + H2 and H1 + H4 | The 1 : 4 ratio of CSM (H1 + H4) and IMM (M15 + H1). The FX test also tries no confirmation and 1 : 2. |
| Stacked sections, flat pairs as a count | Galib's choice. It keeps every column at about 50 characters; side by side would have pushed ADX and STR into tooltips. |
| Thresholds from a pre-registered test on Fusion, checked on FTMO | Galib asked to avoid overfitting: few tuned settings, a coarse grid, time and pair hold-outs, a second broker, and a null test. |

## Testing a change

MT5 can't run from the repo. Compile with `deploy.ps1` (`0 errors, 0 warnings` in every terminal), then check on a chart:

- [ ] The Experts log at start has one settings line per version, any pair whose broker name differs, and "28 of 28 pairs found".
- [ ] The UPTRENDS + DOWNTRENDS + NO CLEAR MOVE (+ without data) counts add up to 28.
- [ ] A pair with a clear rise over its last 14 primary bars sits in UPTRENDS; a choppy one is in the footer's list.
- [ ] RANGE rows are dimmed, and their MOVE tooltip shows ADX below 23.
- [ ] Clicking a pair opens its M5 chart with `regular currency pair ltf (clean)`, or brings an open one to the front.
- [ ] Both versions on one chart: M30 top-left, H1 top-right, no overlap at the usual chart width.
- [ ] A timeframe change, a template load, a recompile and a terminal restart each leave one panel per version (the Ctrl+B count of `FMM30_` / `FMMH1_` objects stays the same).
- [ ] With "Debug log" on, check one line by hand: raw = ln return ÷ (ATR% × √14), and it matches the FX test's replay at the same bar.
