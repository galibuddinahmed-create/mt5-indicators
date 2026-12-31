# SesChart: design and maintenance notes

Current version: **2.08**, object prefix `SCH_`. Entry point `SesChart.mq5` with modular headers under `Include/SesChart*.mqh`.

## Purpose

`SesChart` is the single unified main-window chart overlay used across `Templates/SES Chart (clean).tpl` and the 4 compatibility `(clean)` templates. Built on 2026-12-16 (`1.00`) to eliminate multi-indicator template bloat and CPU overhead, it replaces 6 standalone indicators on every opened trade chart:

- `DailyPivots` (Daily Pivots, Bias, Yesterday H/L/C, Round Numbers, Close chart button)
- `CandleCountdown` (header + next-to-bar candle countdown)
- `PairStrengthSpread` / `FxMomentumPanel` / `IndexMomentumPanel` (top-right auto CSM/IMM card)
- `AlertStopLine` (originally merged in `1.00`–`2.07`, removed in `2.08`)

Display-only: zero signal math, zero alerts, zero CSV log writes.

## Architecture & Module Map

`SesChart` uses **pure native MT5 chart objects** (`OBJ_RECTANGLE_LABEL`, `OBJ_LABEL`, `OBJ_BUTTON`, `OBJ_EDIT`, `OBJ_TREND`) created in strict back-to-front paint order, pooled and diff-checked to avoid redundant IPC writes and idle redraws, driven by a single throttled `EventSetTimer(1)`.

| File | Lines | Role |
|---|---|---|
| `SesChart.mq5` | 278 | Inputs, lifecycle (`OnInit`/`OnDeinit`/`OnTimer`/`OnCalculate`/`OnChartEvent`), `SchFixCandleColors()` (repairs MT5's crossed-candle-colour template bug in-place), `SchApplyScaleFix()` (auto-enables `CHART_SCALEFIX` for free vertical dragging), `SchSyncQlAnchor()` |
| `Include/SesChartCore.mqh` | 400 | Shared dark-slate palette (matched to `QuickLot Panel 2.00`), cached DPI scaling `SchS()`, cached `SchMeasureFont()`, diffed pooled object helpers (`SchSetRect`, `SchSetLabel`, `SchSetButton`, `SchSetTrend`, `SchHideObj`, `SchDeleteAll`) |
| `Include/SesChartCountdown.mqh` | 192 | Candle close countdown string for header + optional `SCH_CD_LBL` next to live bar; smart idle throttle outside `InpCdWarnSec` (5 s Y-poll freeze, 0 idle spin on weekends) |
| `Include/SesChartPivots.mqh` | 1,117 | Pooled Daily Pivots (Fibonacci / Classic / Camarilla), `00`/`50` Round Numbers via cached `RN_Step()` (`Include/RoundNumberStep.mqh`), per-symbol step persistence in `DailyPivots_RoundLines.csv`, 2-point Y-interpolated collision-free right-edge labels (`SCH_PV_RL_*`), compact top-left Bias / Prev Close / RN / `×` Close / `QuickLot` card |
| `Include/SesChartPanel.mqh` | 952 | Unified top-right dark-slate card: Symbol/TF + live countdown header, collapse toggle, `PANEL_AUTO` switching (0-ms CSM reads from `CSM_SC_*` globals on FX; `IndexMomentumCore` + `IndexCashTrend` on indices/oil), furthest daily pivot hit (`Include/DailyPivotHit.mqh`), **2h COIL alert row** (`2.05`), **red-news warning row** (`2.06`), responsive vertical stacking on narrow charts |
| `Include/SesChartQuickLot.mqh` | 525 | Instant Standby Mode toggle for `QuickLot Panel 2.00` via custom chart event `7701` (`< 5 ms`, zero reload/flicker) synced via `SCH_QL_STATE_<ChartID>` and `7702` ack; falls back to safe O(N) UTF-16LE temp-template `<expert>` injection on legacy charts without pre-attached QuickLot |
| `Include/SesChartStopLine.mqh` | 224 | *(Retired in `2.08`, kept in `Include/` for reference)* Pooled alert-candle stop line (`SCH_SL_LINE`) reading `SES_LT_*` / `SES_LD_*` |

## Cross-Indicator Integrations

| Source | Terminal Globals Read | Behavior in `SesChart` |
|---|---|---|
| `SmaEngulfScanner 1.73+` | `CSM_SC_<CCY>`, `CSM_SC_TIME` | Instant 0-ms FX base/quote strength & spread display without computing 28 pairs per open chart |
| `SmaEngulfScanner 2.13+` | `SES_CLG_<CCY>_<P\|N>`, `SES_CLN_<CCY>_<P\|N>`, `SES_CLM_<SYM>` (fallback `SES_CL_*`) | Displays a COIL row on the top-right card for up to `InpCoilMins` (120 min) after a currency cluster fires |
| `SesCompanion 1.24+` | `SCP_RN_T_<CCY>`, `SCP_RN_E_<CCY>`, `SCP_RN_N_<CCY>`, `SCP_RN_HB` | Displays a red-news warning row on the top-right card from `InpNewsBeforeMin` (60 min) before to `InpNewsAfterMin` (10 min) after high-impact news for the chart's currencies |
| `QuickLot Panel 1.30+ / 2.00` | `SCH_QL_STATE_<ChartID>` + chart events `7701` / `7702` | Instant zero-flicker show/hide toggle from the top-left `QuickLot` button |
| `DailyPivots` / `RoundNumberStep.mqh` | `RN2_STEP_<sym>` + `Common\Files\DailyPivots_RoundLines.csv` | Shared per-symbol round-number step persistence |

## Inputs

| Group | Input | Default | Notes |
|---|---|---|---|
| **Panel & Countdown** | `InpPanelMode` | `SCH_PANEL_AUTO` | `Auto` = CSM on FX, IMM on indices/oil (clickable mode override persisted per chart) |
| | `InpMinSpread` | `1.0` | CSM minimum spread highlight threshold |
| | `InpPanelX`, `InpPanelY`, `InpPanelFont` | `10`, `18`, `9` | top-right margins (px) and font size |
| | `InpCdNextToBar`, `InpCdOffset`, `InpCdWarnSec` | `true`, `25`, `30` | floating next-to-bar countdown, gap (px), and warning color threshold (s) |
| | `InpCoilMins` | `120` | show active COIL row within N minutes (`0` = off) |
| | `InpNewsBeforeMin`, `InpNewsAfterMin` | `60`, `10` | red-news warning window around high-impact events (`0` before = off) |
| **Daily Pivots & Round Numbers** | `InpPivotMode`, `InpPivotView`, `InpPivotDays` | `Fibonacci`, `Today`, `5` | pivot formula & day span |
| | `InpShowLevel3`, `InpShowLabels`, `InpShowPrices` | `true`, `true`, `true` | R3/S3 visibility and right-edge labels |
| | `InpShowBias`, `InpShowYesterday` | `true`, `true` | top-left daily bias and yesterday H/L/C |
| | `InpShowRound`, `InpShowHalf`, `InpRoundDist`, `InpShowRoundBox` | `true`, `true`, `0.0`, `true` | `00`/`50` round lines, override step (`0` = saved/auto), inline edit box |
| | `InpShowCloseBtn`, `InpShowQuickLotBtn` | `true`, `true` | 1-click `×` close chart button and QuickLot toggle button |
| | `InpScaleFix` | `true` | auto-enables `CHART_SCALEFIX` once MT5 frames visible candles so you can drag vertically |

## Version Evolution (`1.00` → `2.08`)

- **`1.00`–`1.05` (2026-12-16):** Unified chart overlay replacing 6 template indicators; DPI-safe dark slate cards (`1.01`), audit fixes (`1.02`), 2-candle alert stop line on all TFs (`1.03`), `DailyPivots_RoundLines.csv` sync (`1.04`), near-0 idle CPU & Alert SL row (`1.05`).
- **`1.06`–`1.32` (2026-12-21 – 2026-12-23):** Added PDH/PDL lines (`1.06`), module bug fixes (`1.07`), one-click QuickLot loader (`1.08`–`1.11`), collision-free right-edge priority labels & immediate `OnInit` paint (`1.20`), zero-flicker QuickLot Instant Standby Mode (`1.30`), auto Scale Fix (`1.31`), and UX hardening (`1.32`).
- **`1.40`–`1.46` (2026-12-23):** Experimented with `CCanvas` anti-aliased cards and right-edge bitmap strip, then retired `CCanvas` in favor of native objects.
- **`2.00`–`2.02` (2026-12-23):** Clean native rebuild on `1.32` (zero `CCanvas`, zero burst timer, zero Zen hotkey traps) with compact QuickLot-matched cards, 2-point Y interpolation, and instant `7702` QuickLot sync.
- **`2.03`–`2.08` (2026-12-24 – 2026-12-30):** Switched Alert Stop Line to 1-bar trigger wick (`2.03`), removed PDH/PDL lines (`2.04`, matching `SES 2.12`), added 2h COIL alert row (`2.05`, with `SES 2.13`), added red-news chart warning (`2.06`, with `SesCompanion 1.24`), added in-place MT5 crossed-candle-colour repair & reliable deferred Scale Fix (`2.07`), and removed the alert-candle wick stop line and SL card row (`2.08`).

## Testing a change

1. `powershell -ExecutionPolicy Bypass -File .\deploy.ps1 -Name SesChart` must finish with `0 errors, 0 warnings`.
2. Open a chart from `SmaEngulfScanner` (`SES Chart (clean).tpl`): verify candles paint immediately with correct turquoise/red colours, vertical dragging works (Scale Fix enabled), and both cards render cleanly without overlap.
3. Click `QuickLot`: verify instant `< 5 ms` wake/sleep toggle without reloading or flickering the chart.
4. Edit the `RN:` step box: verify lines update and persist in `DailyPivots_RoundLines.csv`; verify clicking `×` closes the chart cleanly.
5. Remove `SesChart`: verify zero `SCH_*` objects remain.
