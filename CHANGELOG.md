# Changelog

Versions match `#property version` in each `.mq5`.

## Single-Chart 3x2 SES Command Center Dashboard

### 2026-12-29
- **Dashboard resize debounce & CPU reduction (`Include/DashGrid.mqh`, all 6 docked tiles, `Templates/SES Dashboard (clean).tpl`):**
  - Added `DashEffectiveSize()` with a **1.2 s shrink debounce** wired into all 6 tiles so transient window-restore frames when opening/closing popup charts never squash the bottom row onto the top row (growing/maximizing remains 0 ms immediate).
  - Throttled docked startup loading retries in `CSM`, `FMM`, and `IMM` from 1 s to 3 s, and tuned docked steady-state refresh intervals in `SES Dashboard (clean).tpl` (`CSM` 15 s, `FMM` 15 s, `IMM` 10 s; `SmaEngulfScanner` kept at 5 s).

### 2026-12-28
- **New shared dock layout (`Include/DashGrid.mqh`) & template (`Templates/SES Dashboard (clean).tpl`):**
  - Combines all 6 scanner/context indicators onto one clean dark-canvas MT5 chart in an asymmetric **3x2 grid** (`31% / 31% / 38%` width, `50% / 50%` height, `6 px` padding and gutters) with automatic DPI-aware font fitting (`DashFitFont`), per-tile mouse-wheel routing (`DashHitTile` / `DashWheelXY`), and shared-chart event discipline (`DashInitChart`, zero `CHART_MOUSE_SCROLL` hover fighting).
  - Adds backwards-compatible `input ENUM_DASH_SLOT InpDashSlot = DASH_OFF` to all 6 indicators (plus `FxMomentumMatrix_HTF`): standalone charts remain unchanged when `DASH_OFF`.
  - **`SmaEngulfScanner` 2.14 (Slot 1, Top-Left):** docked tile bounds, auto-fit font & compact columns, bounded recent/COIL/grid rows strictly inside tile height, click opens new chart with `SES Chart (clean)`.
  - **`SesCompanion` 1.25 (Slot 2, Top-Middle):** docked tile bounds, auto-fit font, mouse-wheel news scrolling, compact session/news truncation, chart-clamped high-zorder detail popups.
  - **`CurrencyStrengthMatrix` 3.51 (Slot 3, Top-Right):** docked tile bounds, compact 1-line header on short charts, drops redundant `OPEN` pill (click-anywhere row opens `SES Chart (clean)`), independent mouse-wheel scrolling for both the 12-currency strength list and `POTENTIAL TRADES`.
  - **`FXVolIndex` 1.14 (Slot 4, Bottom-Left):** docked tile bounds, compact hero + `Last 12h` strip + scrollable market-group gauge cards (`FX 28`, `SGD · MXN`, `METALS`, `INDICES`, `OIL`) with mouse wheel and `▲/▼` buttons, chart-clamped high-zorder detail popups.
  - **`FxMomentumMatrix_H1` 1.18 / `FxMomentumMatrix_HTF` 1.17 (`Include/FxMomentumMatrix.mqh`, Slot 5, Bottom-Middle):** docked tile bounds, compact header with `▲ UP` / `▼ DN` count pills, auto-fit columns, bounded scrollable pair list.
  - **`IndexMomentumMatrix` 2.13 (Slot 6, Bottom-Right):** docked tile bounds, auto-fit columns (`INDEX | VALUE + BAR | MOVE | ADX | STR | PIVOT | TODAY | CASH`), responsive row height and resize redraw, optional wheel scroll if >8 symbols.
  - **Shared-chart stability & anti-flicker fixes:** monotonic initial-load latches + last-valid-value retention on transient `BarsCalculated(-1)` and history-sync `CopyRates` misses (`CurrencyStrengthCore`, `CurrencyStrengthExtra`, `IndexMomentumCore`, `FxMomentumMatrix`, `IndexMomentumMatrix`, `SmaEngulfScanner` `Scan()` D1/EMA retention); shared `DashChartSize`/`DashNeedsResize` 1 s resize watchdogs with `< 400x200` minimize/close guards and immediate scale-hide redraw flush; docked `CloseSeconds()` CPU-storm removal (`CSM`/`FMM` staggered 5 s, `SES` 2 s throttle during close seconds); staggered timer phases, diff-checked `OBJPROP_*` updates (including `FMM` scrollbar buttons), stable row zebra rects in SES, and complete `g_lastDrawSig` short-circuits across all 6 indicators (zero idle object writes / `ChartRedraw()`).

## SesChart

### 2.08 (2026-12-30)
- **Removed alert-candle wick stop line (`SesChart.mq5`, `Include/SesChartPanel.mqh`):** drops the `SCH_SL_LINE` alert-candle wick stop line, its `InpSl*` input group, and the `SL B` / `SL S` row from the top-right SesChart card.

### 2.07 (2026-12-29)
- **Automatic MT5 crossed-candle-colour repair & reliable Scale Fix (`SesChart.mq5`):** detects MT5's `ChartApplyTemplate()` candle-colour swap bug (turquoise bodies with red outlines on every candle when `Bar up` and `Bear candle` get crossed) on init and the first 5 timer ticks and repairs the 4 chart candle colours in-place without reloading the template. Also defers `SchApplyScaleFix()` to `OnTimer()` (after `ChartApplyTemplate()` finishes applying `scale_fix=0`), sets `CHART_SCALEFIX` before `CHART_FIXED_MIN`/`MAX`, and confirms `CHART_SCALEFIX != 0` on a subsequent tick before marking done so newly opened charts never get stuck without vertical dragging.

### 2.06 (2026-12-27)
- **Red news chart warning (`SesChart.mq5`, `Include/SesChartPanel.mqh`):** reads `SCP_RN_*` terminal globals published by `SesCompanion 1.24+` and shows a high-impact news warning row on the top-right card for the chart's currencies from `InpNewsBeforeMin` (60 min) before through `InpNewsAfterMin` (10 min) after release.

### 2.05 (2026-12-26)
- **2-hour COIL alert row on chart (`SesChart.mq5`, `Include/SesChartPanel.mqh`):** reads `SES_CLG_*` / `SES_CLN_*` / `SES_CLM_*` globals published by `SmaEngulfScanner 2.13+` and displays an active COIL row on the top-right card for up to `InpCoilMins` (120 min, `0` = off) after a currency cluster fires.

### 2.04 (2026-12-24)
- **Removed PDH/PDL lines and labels (`SesChart.mq5`, `Include/SesChartPivots.mqh`):** removed yesterday's high (`PDH`) and low (`PDL`) rays, right-edge labels, and `InpShowPdhPdl` / `InpPdhPdlColor` inputs to match `SmaEngulfScanner 2.12`.

### 2.03 (2026-12-24)
- **1-bar trigger-candle wick stop line (`SesChart.mq5`, `Include/SesChartStopLine.mqh`):** switched the Alert Stop Line from the 2-candle extreme to the trigger candle's own wick (high on SELL, low on BUY) on the latest SES alert candle (later removed in `2.08`).

### 2.02 (2026-12-23)
- **Button reliability & QuickLot sync fixes (`SesChartCore`, `SesChartPivots`, `SesChartPanel`, `SesChart.mq5`):**
  - **Instant QuickLot button sync & dead-click fix:** handles `7702` wake/sleep notifications from QuickLot immediately (0 ms lag) and stops overriding live `SCH_QL_STATE_` GV with stale `g_pvQlState` when no toggle is in flight.
  - **Stable top-left card width & clean button Z-order:** reserves constant width for `QuickLot ●` so `×` and `QuickLot` never shift sideways on toggle; sets `OBJPROP_ZORDER = 0` on `back=true` labels (`SCH_PV_RL_*`, `SCH_CD_LBL`) so they never steal clicks from QuickLot buttons; syncs button `ZORDER`/`BACK` and clears sticky `OBJPROP_STATE` on `CHARTEVENT_CLICK`; fixes collapsed header border overlap (`hdH - 2`).

### 2.01 (2026-12-23)
- **Audit fixes & simplifications (`#121`, `#122`):**
  - **Countdown idle throttle (`SesChartCountdown.mqh`):** keeps `00:00` warning color at `rem == 0` while gating the 1 Hz Y-poll bypass and `moved` check on `pollFast = (g_cdWarnSec > 0 && rem > 0 && rem <= g_cdWarnSec)` so weekends/stale feeds don't spin at 1 Hz.
  - **Pivots, layout & dead GV cleanup (`SesChartPivots.mqh`, `SesChart.mq5`):** removes unused `SCH_QL_POS_X/Y_<ChartID>` GVs (in-memory only, single writer via `SchSyncQlAnchor()`), removes `SchPvDeinit()`, triggers immediate layout-only `SchPnLayout()` when `SchPvRight()`/`SchPvBottom()` changes, caches `g_pvLastRlPMin`/`PMax` inside `SchPvDrawRightLabels()`, anchors RN trendlines with `tRight = tLeft + PeriodSeconds(_Period)` (stops per-bar 40-object churn), formats saved round steps with `MathMax(6, _Digits)`, deduplicates CSV reads via `SchPvReadUserDistCsv()`, extracts `SchPvSyncQlState()`, and updates countdown + QuickLot anchor on new bar in `OnCalculate()`.
  - **Panel & exotic FX pips (`SesChartPanel.mqh`):** uses `RN_IsForex(_Symbol)` for `SL` pip formatting on exotic FX pairs, includes `g_pnVTip[i]` in `SchPnDraw()`'s `sig`, diffs `OBJPROP_TIMEFRAMES`/`OBJPROP_COLOR` in the countdown fast path, and exposes `SchPnLayout()`.
  - **QuickLot attach safety (`SesChartQuickLot.mqh`):** adds 2 s failure cooldown (`GetTickCount64()`) on `ChartSaveTemplate()`/`FileOpen()` errors and suppresses modal `Alert()` on `error 4101` (`PrintFormat` only); normalizes injected `<expert>` block EOL to template EOL; matches `NAME=SCH_` case-insensitively; strips `0x200B`/`0xFEFF` in `SchQlAttachedName()`.
  - **Stop-line, Core & TemplateCheck (`SesChartStopLine.mqh`, `SesChartCore.mqh`, `ChartTemplateCheck.mqh`):** retries transient `iBarShift == -1` up to 5 times while history syncs (unless older than bar 12); sets `OBJPROP_TOOLTIP = "\n"` in `SchSetRect()` and deletes dead `SchShowObj()`/`SchSetText()`; adds header guard and chart-ID dedup to `ChartTemplateCheck.mqh`.

### 2.00 (2026-12-23)
- **Clean native rebuild on `1.32` (zero `CCanvas`, zero burst timer, zero `7702`/`7703` card restack, zero Zen/hotkey traps):**
  - **Simple, rock-solid native MT5 UI (`SesChartCore`, `SesChartPivots`, `SesChartPanel`):** pure `OBJ_RECTANGLE_LABEL` / `OBJ_LABEL` / `OBJ_BUTTON` / `OBJ_EDIT` created in strict back-to-front order with single `EventSetTimer(1)`, exact `QuickLot Panel 2.00` dark-slate palette parity, `SchS()` cached DPI scaling, and compact cards (`~180×60 px` top-left, `~170×70 px` top-right @ 100% DPI).
  - **Top-left card & QuickLot `2.00` integration (`SesChartPivots`, `SesChartQuickLot`):** compact labels (`BULL · PP`, `C <px>`, `RN:` with recessed `SCH_CLR_EDIT_BG` edit box), reliable 1-click muted `×` close button far from `QuickLot ●`, decoupled faint RN grid lines (`DASH`/`DOT`) vs readable right-edge labels, 2-point linear Y interpolation (2 `ChartTimePriceToXY` calls total), high-water slot tracking, lone `"."` validation guard, sticky button-state reset, `SCH_QL_POS_X/Y_<ChartID>` temp GVs (aware of narrow-chart stacking), and `StartHidden=false` + `StandbyMode=true` injected by `SchQlAttach()`.
  - **Top-right card & polish (`SesChartPanel`, `SesChartCountdown`, `SesChartStopLine`, `SesChart.mq5`):** compact keys (`Spr`, `Scr`, `Piv`, `SL`, `Day`, `cls`, `flat`, `clear`, `no SES`), `SL` unit fix (FX pips vs index/metal `pts`), `ICT_ForText()` + `ICT_Tip()` tooltip on `Day`, persisted collapse & mode override (cleared on `REASON_PARAMETERS` or FX↔Index switch), `SCH_SL_LINE` `back=true`, countdown updated before panel on init/timer (no `"--:--"` flash), and 5 s idle Y-poll freeze outside warning window.

### 1.46 (2026-12-23)
- **Deep bug-hunt & polish pass (verified P0/P1/P2 across SesChart + QuickLot 1.38):**
  - **3-layer paint order (`QL lines < SesChart cards < QL dialog`):** `BringToFront()` returns `bool`, fires reply event `7703` for QuickLot dialog re-stack (zero loop), skips `ChartRedraw(0)` when Zen/OFF, and preserves unsaved `SCH_PV_RN_ED` typed text.
  - **Dead-feed timer & countdown sync:** `SchCdNeedsFastTimer()` requires `TERMINAL_CONNECTED` and auto-expires after 10 s of frozen server time; floating countdown tracks `pMin`/`pMax`/`firstVis` so it never freezes detached on scroll/zoom/scale drag; updates immediately on `Z` toggle.
  - **Zen, edit focus & scale/panel fixes:** clears Zen when `!InpEnableHotkeys` (prevents trap), zeroes `SchPvRight()`/`SchPvBottom()` in Zen, rejects lone `"."` in `SCH_PV_RN_ED`, clears `g_pvEditingRn` on `Esc` (even when hotkeys off) and unfocused tab switches, fixes `SL` unit calculation (`dist / _Point` / FX pips), clears stale `SCH_PN_MODE_` on `REASON_PARAMETERS` or FX↔Index switch, caches right-edge label IPC + half-pixel drag threshold, stops `SchPnMeasureStr()` ring thrash, draws inset 2 px accent on `SCH_PN_CANVAS`, sizes `×` glyph cleanly (`fs + 1`), adds `EnsureExists()` canvas self-heal, matches `33 ms` burst timer to animation cap, and updates `OnCalculate` bar-open `g_last1sMs`.

### 1.45 (2026-12-23)
- **QuickLot 1.37 draggable lines & zero pre-warm flash:**
  - Publishes `SCH_QL_POS_X_<ChartID>` / `SCH_QL_POS_Y_<ChartID>` temp GVs from `SchPvSetQlAnchor()` (cleaned up on remove/close/program) so QuickLot pre-warms at the exact wake anchor (or off-screen) instead of flashing above the Close panel.
  - Handles custom event `7702` (`SchPvBringToFront()` + `SchPnBringToFront()`) so both opaque cards immediately re-stack on top of QuickLot's draggable `OBJPROP_BACK=false` lines after wake.

### 1.44 (2026-12-23)
- **Flicker & lag elimination (`SesChartCore`, `SesChartPivots`, `SesChartPanel`, `QuickLot Panel 1.36`):**
  - **20× faster `CSchCanvas::DrawRoundedCard()` & zero-IPC `Init()` (`SesChartCore.mqh`):** runs SDF anti-aliasing *only* in the 4 `r×r` corner slices and shadow rim, filling straight interior/border/header/divider/accent bands with direct integer `uint` loops; short-circuits `Init()` against cached geometry/visibility/zorder/back/corner.
  - **Replaced full-height `SCH_PV_RL_CANVAS` (`SesChartPivots.mqh`):** switched back to lightweight pooled native `OBJ_LABEL`s (`SCH_PV_RL_0..51`) keeping 2-point Y interpolation, high-water slot tracking, and horizontal-pan skip — eliminates 520–844 KB `back=true` bitmap uploads and per-drag SDF recomposites.
  - **Panel string-measure cache & smoother collapse (`SesChartPanel.mqh`):** caches `SchPnMeasureStr()` (stops ~20 uncached GDI `TextGetSize()` calls per frame), removes collapse-end bitmap blink, and avoids unnecessary countdown redraws on `CHARTEVENT_CHART_CHANGE`.

### 1.43 (2026-12-23)
- **Final polish pass:** keeps `OBJPROP_BACK` diffed on existing `SchSetTrend()` updates (`SesChartCore.mqh`), clears the 2 px bias accent bar on long in-card toasts, and adds extra breathing room inside `SCH_PV_RN_ED` for 7-digit round-step values (`SesChartPivots.mqh`).

### 1.42 (2026-12-23)
- **Zero bleed-through behind cards:** bumped steady-state `CCanvas` card fill & header alpha to opaque `255` (`SesChartPivots.mqh`, `SesChartPanel.mqh`; rounded corners & soft shadow stay transparent) and switched `SCH_SL_LINE` (`SesChartStopLine.mqh`) to `back = true` so neither bright candles nor lines ghost through either card or button.

### 1.41 (2026-12-23)
- **Compact cards, Close fix & StochDivergence height (-20%):**
  - **Top-left Close/QuickLot card (~54% smaller):** switched broken 2-click `×` (which MT5's `CHARTEVENT_CLICK` immediately disarmed) back to reliable instant 1-click muted `×` (`zorder=12`), shrunk typography/padding/buttons (`~170×60 px` @ 100% DPI), compacted labels, and switched `SCH_PV_RL_CANVAS` to `back=true` so right-edge drags never stall.
  - **Top-right CSM/FMM/IMM card compacted:** tighter fonts/padding/keys/micro spread bar with alpha-safe `BlendRect()` during collapse/expand slides.
  - **QuickLot Panel 1.33:** fixes pre-warmed panel appearing above the Close/QuickLot button on first wake (`QL_PositionedByWake` + `QL_MoveToWakePos()`), plus clean positioning clamping.
  - **All 5 clean templates:** reduced StochDivergence subwindow height by exact **-20%** (`46.524064 → 37.219251`, share `25.41% → 20.33%`).
- **Multi-agent bug-hunt fixes (`SesChartCore`, `SesChartCountdown`, `SesChartPivots`, `SesChartPanel`, `SesChart.mq5`):**
  - Tracks signed `g_cdRawRem` so the `200 ms` close-snap timer never stays stuck ON during weekends/closed markets; refreshes countdown before `SchPnUpdate()` so header never shows `--:--` on frame 1 and catches `200 ms` close-snap; improves stacked/short-chart avoid-rect fallback.
  - Guards hotkeys against `Ctrl`/`Alt`/`Shift` modifiers (`Ctrl+Z`/`Ctrl+M`/`Alt+R`), gates `Q` on `InpShowQuickLotBtn && !SchQlIsReloading()`, clears `g_pvEditingRn` on non-edit clicks and Zen, syncs layout immediately when slide animation finishes, checks `EventSet*Timer` return values, clears `CHART_SCALEFIX_11` on `R`, commits `CSchCanvas` dimensions only after `ResourceCreate()` succeeds, adds opaque toast pill, redraws right-edge pills immediately on Zen exit, aligns `SchPnDeinit()` GV cleanup with `SchPvDeinit()`, and clears stale `g_qlShowedLoading` in Zen mode.

### 1.40 (2026-12-23)
- **CCanvas Hybrid A overhaul (`SesChartCore.mqh`, `SesChartPivots.mqh`, `SesChartPanel.mqh`):**
  - Renders both top-left and top-right cards as single anti-aliased `CSchCanvas` (`COLOR_FORMAT_ARGB_NORMALIZE`, SDF 5 px rounded corners, soft drop shadow, shaded header strip, 1 px divider, dynamic left accent bar) matching QuickLot `CompactView.mqh` dark-slate palette (`C'19,22,30'`, `C'24,28,39'`, `C'46,52,68'`, `C'122,132,152'` dim >=4.5:1).
  - Hybrid typography (`Segoe UI` / `Segoe UI Semibold` for headers/labels, `Consolas` for numeric values/countdown), micro CSM spread bar with `InpMinSpread` tick, native `OBJ_EDIT` / `OBJ_BUTTON` controls (`zorder=11` so QuickLot `20+` always stays on top), and `ResourceFree` cleanup in `OnDeinit`.
- **CCanvas right-edge price-pill strip & 2-point Y interpolation (`SesChartPivots.mqh`):**
  - Replaces up to 52 `OBJ_LABEL` objects with a single `SCH_PV_RL_CANVAS` strip using rounded dark pills on key levels, decoupled RN grid line vs label tints (`RN50` dotted, `RN00`/`PDH`/`PDL` dashed), only 2 `ChartTimePriceToXY` calls per redraw, and horizontal-pan skip.
- **QuickLot 1.32 synergy & safety (`SesChartQuickLot.mqh`, `SesChartPivots.mqh`):**
  - Injects `StandbyMode=true` / `StartHidden=false` in `SchQlAttach()` so one-click loaded QuickLot boots awake with instant `×`-to-sleep afterwards; gates `"Loading..."` restore via `SchQlShowedLoading()`; moves `×` close button to top-right header with 2-click `"Sure?"` (3 s) confirmation; adds round-step save/auto/locked/invalid micro-toasts.
- **Motion, hotkeys, DPI & performance (`SesChart.mq5`, `SesChartCountdown.mqh`, `SesChartPanel.mqh`):**
  - Single shared burst ms timer (`16 ms` for 180 ms panel collapse/expand slide, `200 ms` close-snap in final 5 s of candle, `1 s` idle), 5 s countdown Y-polling freeze outside `warnSec`, card avoid-rect clamping, `ICT_ForText()`/`ICT_Tip()` wiring, per-`ChartID()` temp GV persistence (collapse, mode override, Zen), full `SchS()` DPI scaling + face-cached font metrics, opt-in `InpEnableHotkeys` (`Q`/`M`/`Z`/`R`, guarded against round-step editing), and stacked narrow-chart QuickLot anchoring.

### 1.32 (2026-12-23)
- **UX polish & edge-case refinement pass (3-agent audit):**
  - **Eliminated first-wake panel jump (`QuickLot Panel 1.31`):** passes target `(x, y)` directly into `QL_FinishInit()`, suppresses intermediate `ChartRedraw()` calls inside `Initialization()` and `QL_FinishInit()`, skips full-view dark-mode repaint in Compact mode, refreshes theme/positions/bounds before revealing on wake, and resets interactive edit/drag flags on sleep (hiding before disk I/O for instant dismissal).
  - **Explicit toggle target & orphaned GV protection (`SesChartQuickLot.mqh`, `SesChartPivots.mqh`):** passes `"1"`/`"0"` in event `7701` with a 1.5 s pending ack window so double-clicks can't invert state and stale GV reads never double-flip the button; verifies `SchQlIsAttached()` every 5 s and on click so orphaned GVs never trap clicks.
  - **`ChartTemplateCheck.mqh` hardened:** switches to `GetTickCount64()` (`1200 ms`), repairs all 4 candle color properties in-place (fixing the `bull == bear` blind spot), verifies asynchronously, and never calls `ChartApplyTemplate()` on charts with QuickLot attached.
  - **Visual & performance polish:** blue active toggle style for awake `QuickLot ✓`, stable card widths (reserves `17` chars for bias and `8` chars for countdown), read-only dimmed `SCH_PV_RN_ED` when `InpRoundDist` overrides, `10 px` gap when `Prev C` row is hidden, D1-loaded round-step sync, sticky `OBJPROP_STATE` reset on `CHARTEVENT_CHART_CHANGE`, `back=true` + 2 px vertical hysteresis on `SCH_CD_LBL`, single `ChartRedraw(0)` in `OnInit()`, stricter `SchApplyScaleFix()`, and diffed `SchPvDrawRightLabels()` to stop `CHARTEVENT_CHART_CHANGE` redraw storms.

### 1.31 (2026-12-23)
- **Sync all 4 compatibility `(clean).tpl` files (`regular currency pair`, `ltf`, `ltf fx`, `regular index template`):** previously only `SES Chart (clean).tpl` had `QuickLot Panel` pre-attached (`StartHidden=true`), `ticker=0`, `InpShowPdhPdl`, `InpShowQuickLotBtn`, and `InpSlBarsSpan=2`. Existing scanner profiles (`my setup`) still pointed at those older template names, so clicking QuickLot fell back to `ChartApplyTemplate()` (reload flicker) and clicking `×` called `ExpertRemove()`. All 5 clean templates now use Instant Standby Mode with zero reload.
- **Restore Scale Fix for free vertical chart dragging (`InpScaleFix = true`):**
  - Automatically sets `CHART_FIXED_MIN`, `CHART_FIXED_MAX`, and `CHART_SCALEFIX = true` once MT5 has framed the symbol's real visible candles (verified against the middle visible bar so stale template bounds can never lock the axis).
  - Runs once per `OnInit()` so manually turning Scale Fix off via Chart Properties is respected; works across all 5 templates without needing hardcoded symbol bounds in `.tpl`.

### 1.30 (2026-12-23)
- **Zero-flicker QuickLot toggle (Instant Standby Mode):**
  - Pre-attaches `QuickLot Panel 1.30` in `Templates/SES Chart (clean).tpl` with `StartHidden=true` (0 objects, 0 timer, ~0 CPU until requested).
  - Clicking **QuickLot** sends custom chart event `7701` (`SCH_QL_EVENT_ID`) to wake/sleep QuickLot in **< 5 ms** with zero template reload and zero flicker, synced via `GlobalVariableTemp` (`SCH_QL_STATE_<ChartID>`).
  - Keeps the `1.21` template-rewrite fallback (`eol` before `<expert>`, indented `</object>`) for legacy charts without the standby global variable.
  - Updates the `QuickLot` button tooltip for instant show/hide vs legacy attach.

### 1.20 (2026-12-23)
- **Full design, placement, loading & performance overhaul (all 3 audit phases):**
  - **Compact top-left card (`~357 px` matching QuickLot width):** shows `Prev C` when `PDH`/`PDL` lines are drawn (eliminates duplicated H/L text and ~170 px inverted-L overhang), aligns `y0` with `InpPanelY` (`18 px`), fixes `yBias + 3` baseline, moves `QuickLot` to **row 3 right** opposite `Round:` (prevents `Close chart` misclicks), raises `QuickLot ✓` contrast to `SCH_CLR_MUTED`, and uses themed `SCH_CLR_CLOSE_*` / `SCH_CLR_QL_*` tokens.
  - **Collision-free right-edge level labels (`SCH_PV_RL_*`):** replaces bar-offset `OBJ_TEXT` with priority-resolved right-edge pixel labels (`PP > PDH/PDL > R1/S1 > R2/S2 > R3/S3 > RN00 > RN50`, `>= lh + 1 px` spacing, `OBJPROP_BACK=true`) so `PDH`/`PDL`, pivots, and round levels never overlap at any zoom.
  - **Top-right card & visual polish:** adds shaded `SCH_CLR_HEADER` strip, uses `−` (`\x2212`) on `MIN`, unifies `SL` row and stop-line defaults to `SCH_CLR_BEAR` / `SCH_CLR_ACCENT`, sets `InpSlBarsSpan = 2` for clearer stop lines, mutes `RN00`/`RN50` to slate-blue, and stacks `SCH_PN_BG` cleanly below `SCH_PV_BG` on narrow charts (`xLeft < pvRight + 8`).
  - **Immediate `OnInit()` paint:** draws lightweight UI immediately (no 1 s blank wait on chart open), reserves D1 row height, and seeds `g_pnLastW` to avoid a redundant first resize rebuild.
  - **Major CPU / redraw reductions:** caches `SchMeasureFont()` (0 GDI calls after init), caches `RN_Step()` per `(sym, D1)` and skips ADR on wide indices (`RoundNumberStep.mqh`), caches `g_pvQlOn` (5 s poll), diffs all `SchSet*` writes and `SCH_PN_*` card state, early-returns in `SchPvDrawRoundNumbers()` when band unchanged, throttles countdown outside `InpCdWarnSec` (5 s steps, 0 forced redraws when `!InpCdNextToBar`), skips unused `iADX`/`iMA` handles (`needMoveState=false` in `IndexMomentumCore.mqh`), makes `ICT_Update()` incremental (`IndexCashTrend.mqh`, 1–2 M1 bars instead of 390–690), decouples `SchPn` resize from data recalc, and rewrites `SchQlStripSchObjects()` to O(N) with native bulk UTF-16LE I/O and reverse `</chart>` scan.
  - **Template & helper updates:** `Templates/SES Chart (clean).tpl` sets `ticker=0` and adds `InpShowPdhPdl`, `InpPdhPdlColor`, `InpShowQuickLotBtn`, `InpSlBarsSpan=2`. `ChartTemplateCheck.mqh` checks candle colors on a fast 1 s first pass (3 s retry fallback).

### 1.11 (2026-12-23)
- **Full paint-order, QuickLot reload, and multi-agent audit fixes:**
  - **Fixed blank top-left card after QuickLot reload (`SesChartQuickLot.mqh`, `SesChart.mq5`):** strips all `<object>` blocks with `name=SCH_*` from the temp template (updating each `<window>`'s `objects=` count), always calls `SchDeleteAll()` in `OnInit()` / `OnDeinit()`, and rebuilds strictly back-to-front (`stop line -> pivots/PDH/PDL -> round numbers -> top-left card -> countdown -> top-right card`) with an immediate single `ChartRedraw(0)`. Eliminates `SCH_PV_BG` / `SCH_PN_BG` painting over labels and accent stripes.
  - **Fixed stuck `"Loading..."` & re-entrancy (`SesChartQuickLot.mqh`, `SesChartPivots.mqh`):** sets `"Loading..."` only *after* `ChartSaveTemplate()` succeeds, guards double-clicks (`g_qlReloading` with 10 s expiry), checks `FileDelete()` return value, matches `<expert>` only at line start, collapses consecutive spaces in `CHART_EXPERT_NAME`, and computes `g_pvQlY` from full configured card height so launching before D1 loads never overlaps.
  - **Fixed top-left card & round-number bugs (`SesChartPivots.mqh`):** always renders top-left UI and round numbers even while D1 history loads; draws round numbers before top-left card so `OBJ_TEXT` never covers `SCH_PV_BG`; validates `SCH_PV_RN_ED` input (rejects blank/non-numeric/`< _Point` instead of wiping saved spacing); logs `FileMove` errors; shares `RN2_STEP_<sym>` (`persist=true`); moves `SCH_PV_RNT_*` anchors on new bars; sets `OBJPROP_BACK=false` on `SCH_PV_RN_ED`; uses `SCH_CLR_ACCENT` when bias is off.
  - **Fixed panel, countdown & stop-line bugs (`SesChartPanel.mqh`, `SesChartCountdown.mqh`, `SesChartStopLine.mqh`, `SesChartCore.mqh`):** branches `Today` on `g_pnIct.state` (`closed` / `wait` / `—` instead of stale `UP`/`DOWN`); retries `IMC_CreateHandles()` on failure; moves `SchMeasureFont()` below the countdown fast path; moves `g_pnLastW` to module scope; uses `TimeTradeServer()` and DPI-safe bottom clamp in countdown; caches stop-line bar state only after lookups succeed; sets `OBJPROP_BACK=false` in `SchSetButton`.

### 1.10 (2026-12-23)
- **Smoother QuickLot loading (no panel flicker):** keeps existing `SCH_*` objects on screen during the self-template reload (`g_qlReloading` in `OnDeinit`), shows instant `Loading...` button feedback before applying the template, and redraws immediately inside `OnInit()` when reloading from a QuickLot attach instead of waiting 1 s for `OnTimer()`.

### 1.09 (2026-12-23)
- **Fix `QuickLot` button false "already has an EA attached ()" alert (`SesChartQuickLot.mqh`):** sanitizes `CHART_EXPERT_NAME` (strips `NUL`/control/whitespace chars and checks `StringLen(curEa) > 0`), so MT5 returning `NULL` or a control/NUL string when no EA is attached no longer blocks loading QuickLot Panel.

### 1.08 (2026-12-23)
- **One-click `QuickLot` button below `Close chart` (`SesChartQuickLot.mqh`, `InpShowQuickLotBtn = true`):**
  - Attaches `QuickLot Panel` (`Experts\QuickLot Panel\QuickLot Panel.ex5`, `expertmode=1`) to the current chart via a temporary template in `MQL5\Files\`, preserving all manual drawings, indicators, and saved settings.
  - Positions QuickLot cleanly below `SesChart`'s top-left card (`DefaultPanelPositionX/Y`, `CORNER_LEFT_UPPER`) and keeps QuickLot's remembered risk/TP/commission defaults.
  - Switches to a muted `QuickLot ✓` state when already attached (no-op on click), refuses to overwrite a different EA, and cleans up the temp `.tpl` automatically on reload.

### 1.07 (2026-12-23)
- **Bug-fix pass across all `SesChart` modules:**
  - **Index/oil `Today` row fixed (`SesChartPanel.mqh`):** calls `UpdateServerOffset()` and `UpdateSession(g_pnSess, _Symbol)` before `ICT_Update(...)` so `Today` shows live opening-range + VWAP status instead of always `—`.
  - **Flat pivot status fixed (`SesChartPanel.mqh`):** when score/spread is `FLAT` (`dir == 0`), the Pivot row displays `neutral (flat)` instead of falsely reporting `R1–R3`.
  - **Countdown label visibility & width fixes (`SesChartCountdown.mqh`, `SesChartPanel.mqh`):** resets cached `(x, y)` and forces redraw when hiding `SCH_CD_OBJ` so it always reappears; clamps to measured text width so `HH:MM:SS` never clips off the right edge; skips the panel countdown fast path when text length changes so header width resizes immediately.
  - **Pivot & round-number safety (`SesChartPivots.mqh`):** writes `DailyPivots_RoundLines.csv` atomically via temp file + `FileMove`; guards `curBar <= 0` / `iBars <= 0` on initial load; warns instead of silently ignoring edits when `InpRoundDist > 0`; avoids overwriting `SCH_PV_RN_ED` mid-edit on PP cross.
  - **Stop-line cache cleanup & IMM constants (`SesChartStopLine.mqh`, `SesChartPanel.mqh`, `SesChart.mq5`):** `SchSlClear()` resets all cached stop-line state when cleared; aligned unused IMM move-state constants (`23.0 / 50 / 3.0 / 5.5`) and stale comments noting `InpSlAllTf = true` default.

### 1.06 (2026-12-21)
- **Yesterday's High (`PDH`) & Low (`PDL`) chart lines:** `SesChart` now draws yesterday's daily high and low as lavender dash-dot horizontal rays across today's session with right-side `PDH <price>` and `PDL <price>` labels (`InpShowPdhPdl = true`, `InpPdhPdlColor = C'215,150,255'`). Uses the D1 bar already loaded for Daily Pivots (zero extra overhead) and appears automatically on all charts opened from SES.

### 1.05 (2026-12-16)
- **Near-zero idle CPU & Alert SL card row (`SesChart.mq5`, `Include/SesChartPanel.mqh`, `Include/SesChartPivots.mqh`, `Include/SesChartStopLine.mqh`):** added an `SL` row to the top-right card showing distance to the active alert stop line, and eliminated redundant idle redraws.

### 1.04 (2026-12-16)
- **Per-symbol round-number CSV sync (`Include/SesChartPivots.mqh`):** reads and saves custom round-number distances using `DailyPivots_RoundLines.csv` so spacings stay identical to `DailyPivots`.

### 1.03 (2026-12-16)
- **2-candle Alert Stop Line on all timeframes (`SesChart.mq5`, `Include/SesChartStopLine.mqh`):** enabled the 2-candle alert stop line across all timeframes by default (`InpSlAllTf = true`).

### 1.02 (2026-12-16)
- **Audit fixes (`Include/SesChartPivots.mqh`, `Include/SesChartStopLine.mqh`):** resolved audit findings M-A, M-B, M-F, and M-G/M-H alongside `StochDivergence 2.12` and `SmaEngulfScanner 1.76`.

### 1.01 (2026-12-16)
- **DPI-safe dark slate cards (`Include/SesChartCore.mqh`, `Include/SesChartPanel.mqh`, `Include/SesChartPivots.mqh`):** upgraded the top-left Bias/Round/Close and top-right Info panels to DPI-scaled dark slate cards.

### 1.00 (2026-12-16)
- **SmaEngulfScanner 1.75 (2026-12-16):** M20 scanning off by default (`InpUseM20 = false`, leaving `M5, M6, M10, M12`); tightened the dashboard legend and spread the active timeframe columns proportionally across the full panel width so there is no empty dead space on the right.
- **Performance pass (2026-12-16):**
  - **StochDivergence 2.11:** handles 1-bar roll-off at MT5's `Max bars in chart` cap without triggering full 2,000-bar rebuilds, and uses `ArrayFill` on the active window instead of `ArrayInitialize` over the whole chart buffer.
  - **ChartTemplateCheck:** repairs crossed candle outline colours in-place without re-applying the full template 3 seconds after chart open.
  - **SesCompanion 1.19:** defers initial calendar fetch/export off `OnInit` to the first timer tick and skips `DrawPanel()` when nothing changed (~60 redraws/min → ~1–2/min).
  - **SmaEngulfScanner 1.74:** short-circuits disabled filters (`SwingRoom`, `OuterBand`, `EmaClear`) before computing them; **DailyPivotHit** caches today's pivot levels per `(symbol, D1 bar)`.
  - **Templates:** cleaned `scale_fix=0`, `LogRebuilds=false`, and `objects=0` across `SES Chart (clean).tpl` and compatibility templates.
- **New** (Galib's request): unified, lightweight main-window chart indicator replacing `CandleCountdown`, `DailyPivots`, `PairStrengthSpread`, `FxMomentumPanel`, `IndexMomentumPanel`, and `AlertStopLine` across all SES templates, with `CandleFib` removed altogether.
- **Performance architecture:** single `EventSetTimer(1)`, deferred first heavy draw (candles paint immediately on open), single dirty-flag `ChartRedraw(0)` budget (max 1/sec), pooled chart objects (`SCH_` prefix, hidden instead of deleted), and instant 0-ms CSM reads from `SmaEngulfScanner` globals (eliminating 28-pair recalculation per open chart).
- **Unified UI:** top-right dark slate card with `PANEL_AUTO` (auto CSM on FX, IMM on Indices/Oil, clickable mode switch + collapse `[−]`), live candle countdown in header and next to bar, Fibonacci Daily Pivots + Bias + Round Numbers + Close chart button, and 2-candle `AlertStopLine` on M5/M6/M10 alert candles only.
- **Templates:** collapsed 4 templates into one universal `Templates/SES Chart (clean).tpl` (Bollinger Bands, Moving Average, `SesChart`, `StochDivergence`). Old templates archived under `Templates/legacy/` for instant rollback.
- **SmaEngulfScanner 1.73:** publishes the live CSM currency strength scores (`CSM_SC_<CCY>`, `CSM_SC_TIME`) so `SesChart` reads strength instantly, and defaults click-to-open templates to `SES Chart (clean)`.

## AlertStopLine

### 1.00 (2026-12-16)
- **New** (Galib's request): lightweight chart indicator added to all four `(clean)` SES templates. Draws a small horizontal stop-loss line on the latest SES alert candle only: the exact 2-candle high on SELL alerts (`clrOrangeRed`) and exact 2-candle low on BUY alerts (`clrDodgerBlue`).
- **Timeframes:** active on **M5, M6, and M10** by default (where multi-year testing showed 2-candle stops help); inactive on M12+ unless toggled on in inputs.
- **SmaEngulfScanner 1.72** publishes the latest alert candle open time (`SES_LT_<sym>_<tf>`) and direction (`SES_LD_<sym>_<tf>`) via MT5 Global Variables whenever an alert fires.

## SessionSpreads (script)

### 1.00 (2026-11-14)
- **New** (Galib's request): measures the spreads Fusion quotes on the SGD pairs (AUDSGD, CHFSGD, EURSGD, GBPSGD, NZDSGD, SGDJPY, USDSGD), gold (XAUUSD, XAUEUR, XAUAUD) and the MXN, ZAR and NOK pairs, with EURUSD and GBPJPY as references. Any list works (`InpSymbols`, `InpCompare`).
- **From every quote**, not SpreadAudit's one spread per M1 bar (which reads low for variable spreads), over the last 10 completed weekdays. Each quote counts for as long as it stood, at most 10 minutes.
- **By session** (Asia, London, London + New York, New York afternoon, rollover hour, each by its own city's clock with DST; IndexSessions.mqh's time-zone code, copied) **and by London hour.**
- **Output:** a table in the Experts tab, cheapest first by spread (+ commission if entered) as a % of the 20-day daily ATR; `Common\Files\SessionSpreads\<server>_summary.csv` and `_hourly.csv`. Read-only; symbols it adds to Market Watch are removed again.

## RolloverClose (EA)

### 1.00 (2026-11-12)
- **New** (Galib's request): an EA that closes every open trade on the account 10 minutes before the New York rollover (16:50 New York), Monday to Friday. In UAE time that is 01:50 in winter and 00:50 in U.S. summer time; on Fusion's server, 23:50.
- **New York time comes from the PC's clock** and the U.S. daylight-saving rule (IndexSessions.mqh's `UsDst`, copied), so the broker's server time zone doesn't matter.
- **Until the rollover** it keeps closing whatever is open, every symbol, including trades opened in those 10 minutes. A close that fails (market closed, requote) is retried every 3 seconds.
- **Alerts and push:** once everything is closed; once at the first failure; and at the rollover if something is still open.
- **Chart comment:** the close time in New York, server and PC time, a countdown, and the last result. It warns if Algo Trading is off.
- **Inputs:** minutes before (10), rollover time (17:00 New York), also delete pending orders (off), max slippage (30 points), pop-up (on), push (on).
- **`deploy.ps1`** now deploys `Experts\*.mq5` to `MQL5\Experts` as well.

## SesCompanion

### 1.25 (2026-12-29)
- **Single-chart 3×2 SES Command Center docking (`Include/DashGrid.mqh`, `InpDashSlot`):** adds Slot 2 (Top-Middle) docked layout with auto-fit font, mouse-wheel news scrolling, compact session/news truncation, chart-clamped high-zorder detail popups, and resize shrink debounce. Standalone behaviour is unchanged when `InpDashSlot = DASH_OFF`.

### 1.24 (2026-12-27)
- **Red news chart warning globals (`PublishRedNews`):** publishes each currency's nearest high-impact economic event to terminal globals (`SCP_RN_T_<CCY>` UTC time, `SCP_RN_E_<CCY>` event ID, `SCP_RN_N_<CCY>` simultaneous count, and `SCP_RN_HB` GMT heartbeat) so `SesChart 2.06+` can display imminent red-news warnings directly on open charts.

### 1.23 (2026-12-23)
- **Bug & glitch fixes:**
  - Fixed `"OPEN"` / `"STALE"` pill text hiding behind its own rectangle when a closed row transitions to open (`MakePill()` recreates the label above a newly created background rect).
  - Kept the one-time `InpLedgerBackfillDays` calendar export on disk for 1 hour (`g_ledgerSeededAt`) instead of overwriting it back to `InpLedgerBack` 120 s later, and fast-retried failed startup calendar exports after 15 s instead of 120 s.
  - Stopped full `DrawPanel()` redraws on chart pan/zoom (`CHARTEVENT_CHART_CHANGE` checks `DrawSig()`), suppressed duplicate `OBJECT_DELETE` redraws during collapse, and updated `g_lastDrawSig` at the end of `DrawPanel()`.
  - Aligned index alert-hours with `SmaEngulfScanner` (`InpIndexCashOnly = false` follows pairs' window when `InpAlertWindow` is on; `InpMondays = false` applies to indices too), ignored collapsed header clicks (no latched `ABOUT` popup on expand), and locked the `HIGH` pill when `InpMinImportance == SCP_NEWS_HIGH`.

### 1.22 (2026-12-23)
- **Ledger calendar export (`InpLedgerExport`, `Common\Files\SesCompanion\calendar-ledger.json`):** exports MT5 economic calendar events for all 10 SES currencies (`InpLedgerCurrencies`, default `35` days back / `14` days ahead, plus optional one-time `InpLedgerBackfillDays` seed) so Ledger can tag trades with nearby news.

### 1.21 (2026-12-17)
- **Visual & UX polish:**
  - **Compact session grouping (default):** groups the 4 identical NY-session US indices into `US IDX` and the 2 identical oil rows into `OIL` (5 clean rows instead of 9, freeing 4 full rows for today's news). Click the pill to cycle **Compact → Open → Full**.
  - **Real pill buttons & badges:** replaced bracketed text with bordered slate pill buttons (`Compact/Open/Full`, `H+M/HIGH`, `▲/▼`, `−/+`) and green `OPEN` pill badges matching `SmaEngulfScanner` 1.77 and `SesChart` 1.05.
  - **NOW divider line** in the news list separating already-released events from upcoming events, plus airier row padding (`+4 px` per row).

### 1.20 (2026-12-17)
- **Design & usability upgrade:**
  - Added an **imminent HIGH-impact news banner** right under the header whenever a high-impact event is within 2 hours (amber within 2h, red-tinted within 15m; clickable to open full details; takes 0 px when none is near).
  - Added 1-click **`[−]` / `[+]` collapse toggle** in the header (collapses to a sleek 1-line bar showing `PAIRS OPEN/closed` + time).
  - Added 1-click **`[All | Open]`** session filter on `WHEN SES ALERTS` (frees vertical space for more news rows) and 1-click **`[H+M | HIGH]`** impact filter on `NEWS today`.
  - Added section dividers, alternating zebra shading, subtle live-open green row tint, imminent high-impact news tint, and selected-row highlight matching `SmaEngulfScanner` 1.77 and `SesChart` 1.05.

### 1.19 (2026-12-16)
- **Performance pass:** deferred initial calendar fetch and export off `OnInit` to the first timer tick and skipped `DrawPanel()` when nothing changed (~60 redraws/min down to ~1–2/min).

### 1.18 (2026-12-01)
- **JP225 and AUS200 gone**, with SmaEngulfScanner 1.56: `SES_INDICES` is US500, NAS100, US30, US2000, GER40 and UK100.

### 1.17 (2026-11-19)
- **Fits the chart:** the panel ran off the bottom of a short chart (11 hour rows with the oil rows, plus 14 news rows). It now shows only the news rows that fit, `InpY` from the chart's top and bottom (at most "News rows shown", 14, at least 1); ▲ / ▼ scroll the rest. The hour rows don't change. Resizing the chart redraws it.
- **Detail box:** when it fits neither under nor above the panel, it opens beside it (to the left of a right-side panel).

### 1.16 (2026-11-19)
- **The MXN pairs' start:** SmaEngulfScanner 1.54 starts USDMXN / EURMXN at the London open. New input `InpMxnStartMinutes` (0, a copy of SES's); the pairs' detail box and the About box say when they start. The PAIRS row still shows the other pairs' window.

### 1.15 (2026-11-19)
- **MXN news again**, with SmaEngulfScanner 1.53's USDMXN and EURMXN: USD, EUR, GBP, JPY, AUD, NZD, CAD, CHF, SGD and MXN (`g_ccy`, `CCY_N` 10).

### 1.14 (2026-11-16)
- **Oil rows:** SmaEngulfScanner 1.50's XTIUSD and XBRUSD, each with its session, 03:00–14:30 New York (08:00 London to the NYMEX settlement), `OPEN` / `closed` as the indices. Input "SES's oil rows" (`InpOil`, on); `SES_OIL` copies SES's. Their detail box says "SESSION", not "CASH SESSION".

### 1.13 (2026-11-16)
- **News for 9 currencies:** ZAR and MXN are gone with SmaEngulfScanner 1.46 (USD, EUR, GBP, JPY, AUD, NZD, CAD, CHF, SGD). The phone file still saves NOK, SEK, SGD, MXN and ZAR (`InpPhoneCurrencies`) for the Market Hours app.

### 1.12 (2026-11-16)
- **Index rows follow SmaEngulfScanner 1.45:** EU50, FRA40, E35 and HK50 are gone; US500, NAS100, US30, US2000, GER40, UK100, JP225 and AUS200 remain. The news and the phone file are unchanged.

### 1.11 (2026-11-15)
- **Phone sync fix:** the first save after MT5 started could carry server time instead of UTC (the server's clock offset wasn't known yet), putting the phone's times 2–3 hours late until the next save. It now waits for MT5's connection and takes the offset fresh before each save.

### 1.10 (2026-11-15)
- **Phone sync** (Galib's request): saves MT5's calendar for the Market Hours phone app to `Common\Files\SesCompanion\calendar.json` – NOK, SEK, SGD, MXN and ZAR (`InpPhoneCurrencies`, the ones ForexFactory lacks), yesterday to 10 days ahead, every importance but none, with actual / forecast / previous / revised as the calendar shows them and times in UTC.
- Every 2 minutes; the file is only rewritten when the events change, or hourly so the app can tell the figures are fresh. A Windows task in the market-hours repo (`pc-sync/`) uploads it. Switch off with `InpPhoneExport`.
- The panel is unchanged.

### 1.00 (2026-11-15)
- **New, Galib's request:** a companion panel for SmaEngulfScanner, top right by default.
- **When SES alerts:** the pairs' alert window (SES's inputs copied: 07:00–15:00 London, Monday to Friday) and each SES index's cash session (SES 1.42's list, found with its lookup), `OPEN` / `closed` with the time left to close or until it opens. Sessions and daylight saving come from `IndexSessions.mqh`.
- **News:** today's high and medium-impact events from MT5's economic calendar for SES's 11 currencies, actual against forecast once out, a countdown before. Read every 60 s, every 10 s just after an event until its actual is in.
- **Click a row** for a detail box (FXVolIndex 1.03's style). Display only: no alerts, files or global variables. Prefix `SCP_`.

## BandReversalScanner

### 1.06 (2026-11-12)
- **A second alert window, on by default** (Galib's request): from the London close (16:00 London) to an hour before the New York rollover (16:00 New York), Monday to Friday. In UAE time: 20:00–01:00 in winter, 19:00–00:00 in summer, 20:00–00:00 in the weeks when only New York is on summer time. Both edges count, as in 1.05. Inputs `InpLateWindow` (on), `InpLondonClose` (16:00), `InpRollover` (17:00), `InpLateStopBefore` (60).
- **The Asian window is unchanged.** The info line runs across both windows (`alerts till 01:00`, `quiet till 20:00`); its tooltip names the next two.
- **How often** (replay, 15 September – 30 October, 1.5x, on neither list; `research/brs_test/late_ny.js`): the late window adds 4.7 a day (95% 2.7–7.0, median 2, none on 11 of 34 days), so 11.6 a day with both. Mostly USD and CHF pairs, and M10–M30 more than M5.
- **Watch out (inference):** in quiet hours, wide bands come mostly with news. 44 of the late window's 159 replay alerts came on two Fed afternoons (16 September and 28 October, 14:00–16:00 New York).
- **Nothing else changed:** the signal, list and Ledger rules and the alert log's columns are 1.05's.

### 1.05 (2026-11-12)
- **Both edges of the window count** (Galib's request): a signal alerts when its candle closed in the window, the candles closing exactly at 09:00 Tokyo and at 07:00 Frankfurt included (04:00 and 10:00 UAE in winter).
- **The fix:** 1.04 judged the window by the clock a few seconds after the close. The candle closing at 07:00 Frankfurt was checked just after the window shut, so it showed in the grid but didn't alert. Now `CheckNew` judges by the candle's close (`CloseInWindow`).
- **How often** (replay, 15 September – 30 October, `research/brs_test/end_candle.js`): at the defaults (1.5x, on neither list) it adds 1 alert in 34 weekdays; with the lists ignored, 7.
- **Nothing else changed:** the signal, list and Ledger rules and the window's times are 1.04's.

### 1.04 (2026-11-11)
- **The Asian-session window is back on by default** (Galib's choice): alerts from 09:00 Tokyo to 07:00 Frankfurt, Monday to Friday (04:00–10:00 UAE in winter), as in 1.00–1.02.
  - **Why (inference, no outcomes):** fading a close outside the band suits the quiet Asian hours. At the Frankfurt and London opens and around US data, such a close more often starts a move. On the replay, 24% of the any-hour alerts closed at 06:00–09:00 GMT and 22% at 12:00–15:00 GMT, against 19% in the window (6.9 of 36.7 a day).
- **Charts pick it up on reload:** the input is `InpAlertWindow` again (1.03: `InpSessionOnly`), so a chart that saved 1.03's "off" loads "on".
- **Kept from 1.03:** with "Alerts only in the Asian session" off, the info line says `alerts any hour` and the tooltip says so.
- **Nothing else changed:** the signal, list and Ledger rules are 1.02's.

### 1.03 (2026-11-11)
- **Alerts at any hour by default** (Galib's choice, after an EURUSD M5 BUY closed at 10:15 UAE, 15 minutes after the window, and didn't alert). The info line says `alerts any hour`, and the tooltip says the hours are off.
- **The window is still an input:** "Alerts only in the Asian session" (`InpSessionOnly`, off) brings back 1.00–1.02's 09:00 Tokyo to 07:00 Frankfurt, Monday to Friday.
- **Charts pick it up on reload:** the input was renamed (was `InpAlertWindow`, on), so a chart that saved "on" loads "off". A chart set by hand goes to off too.
- **How many** (replay, 15 September – 30 October, 1.5x, on neither list, `research/brs_test/all_day.js`): about 37 alerts a day (95% range 32.2–41.3) against 6.9 in the window. About 18 a day fall in SmaEngulfScanner's 07:00–15:00 London, so the two share MT5's 10-pushes-a-minute limit there.
- **Nothing else changed:** the signal, list and Ledger rules are 1.02's.

### 1.02 (2026-11-11)
- **Ledger link** (Galib's request: Ledger should pick up its alerts as it does SmaEngulfScanner's): SmaEngulfScanner 1.21's link, copied. Every 10 s, and right after each alert, it writes a heartbeat `<server>_scanner.json` beside its alert log, and it reads Ledger's `ledger.txt` back from the same folder.
- **Info line:** ends with `Ledger OK`, or in the warning colour `LEDGER OFF` / `LEDGER BEHIND` / `RESTART MT5`; the tooltip says what each means. New input "Ledger link" (on).
- **Ledger 1.17** reads `BandReversalScanner\<server>_alerts.csv` beside SmaEngulfScanner's log and keeps the two scanners' alerts apart. Each scanner can be turned off in Ledger's Settings → Scanner alerts.
- **Nothing else changed:** the signal, list, window and alert rules are 1.01's.

### 1.01 (2026-11-11)
- **The panel counts the eligible pairs** (Galib's request): the lists line reads `Eligible: 15/28 pairs, on neither list  |  CSM ready  |  FMM ready` (1.00: `Alerts: pairs on neither list (built in)  |  ...`).
  - **The count:** pairs found at the broker that the list rule lets alert now, at least one way; `?` while a list loads.
  - **Tooltip:** names them, marking any allowed one way only.
- **On the replay** (`research/brs_test/eligible_count.js`, every half hour of the window, 15 September – 30 October): 15.8 of 28 pairs on neither list on average (quartiles 13 / 16 / 18, lowest 8, highest 24).
- **Nothing else changed:** display only; the signal, list and alert rules are 1.00's.

### 1.00 (2026-11-11)
- **New** (Galib's request): SmaEngulfScanner turned around for reversals in the Asian session. Design notes: [docs/BandReversalScanner.md](docs/BandReversalScanner.md).
- **The setup, for a SELL:** the engulfed candle (or a pin bar / hanging man after it, in a 3- / 4-candle engulfing) closes above the upper Bollinger Band (20, 2) while the bands are wide. Then comes a bearish engulfing closing at or beyond 78.6% of its range, with StochDivergence's blue line at or above 80 in the window and above 50 on the engulfing candle. A BUY is the mirror.
- **Bollinger rule** (Galib's choice): an engulfing touching the middle band and an outer band is invalid, as in SmaEngulfScanner (`InpBandRule`). He trades mean-reverting pairs back to the middle band, so an engulfing that has already reached it has no move left.
- **Wide bands:** the width at the candle that closed outside is at least `InpWideX` (1.5) times its average over the 100 candles before (`InpWideBars`).
- **Lists:** by default only pairs on neither CSM's nor FMM's list (`InpListRule`). The lists are built in as in SmaEngulfScanner 1.36.
- **Alert window:** 09:00 Tokyo to 07:00 Frankfurt time (an hour before its open), Monday to Friday: 04:00–10:00 UAE in winter, 04:00–09:00 in European summer time.
- **Copied from SmaEngulfScanner 1.37:** the engulfing, indecision, close-in-range, Bollinger-rule, stochastic and trendline-break code, the built-in lists, pair lookup, alerts, push and panel.
- **Left out of the copy:** the direction rule, SMA touch, close side, R3 / S3 stop, M30 EMA, busy days and the Ledger link.
- **Alert log:** `Common\Files\BandReversalScanner\<server>_alerts.csv`.
- **Replay** (`research/brs_test/`, Fusion's caches, M5–M30, 15 September – 30 October, n=34 weekdays): 6.9 alerts a day at 1.5x on neither list (95% range 4.8–9.0); 11.0 at 1.25x, 2.6 at 2.0x. The Bollinger rule removes none of them at 1.25x or wider, and about 5% at any width (41.4 → 39.2).

## FXVolIndex

### 1.13 (2026-12-10)
- **Redesigned dashboard & detail-box look:**
  - **Header band:** shaded header with left accent stripe, version label (`v1.13`), live/status pill (`● LIVE`, `CLOSED`, `OPENING`, `LOADING`, `NO PAIRS`), and an amber `n/28` pill when pairs are missing.
  - **Unified hero card:** combines the state chip (`↑ BUSY · heating up`, right-aligned ratio pill) with the insight line (`22/28 busy` pill) inside a single state-tinted card.
  - **Recessed chart wells:** `Last 12h` and the `USUALLY` 24-hour chart sit inside recessed dark chart wells with a crisp `1.0x` reference line, and `Usually` sits in its own bordered card with a ratio pill.
  - **Bordered market cards:** `low / normal / high` sits inside the `FX 28 · 8 ccy` header above bordered cards for `FX 28` and each group (`SGD · MXN`, `METALS`, `INDICES`, `OIL`) with live heat accent pips, header status/now pills, zebra row shading, recessed 3-zone gauge tracks with zone ticks and bright markers, and color-coded percentile pills.
  - **Compact auto-fit:** tightened vertical rhythm and automatic height fitting (switches to compact spacing and steps font size down when needed so the panel never spills out of the chart at the bottom).
  - **Detail boxes:** matching header divider, pill close button, and dark recessed tracks with `1.0x` markers on `WHO'S MOVING` bars.
- **Removed Pivot Points (1.10):** removed the `Pivots` row from every section, the `Pivots` input group (`InpPivots`, `InpPivUsualDays`, `InpPivNarrowBelow`, `InpPivWideFrom`), pivot width calculations, and the `PIVOTS` detail box.
- **Unchanged:** all volatility math, published terminal global variables (`FXV_TODAY`, `FXV_TIME`, `FXV_UPTO`, `FXV_HN`, `FXV_H<i>`, `FXV_HT<i>`), and Ledger's daily CSV (`<server>_daily.csv`).

### 1.12 (2026-12-04)
- **Fix: empty Day gauges after a restart.** After MT5 restarted on 4 Dec, the Day rows of the four groups had no marker or rank (`Normal day 0.99x`): Indices and Oil for 10 minutes, SGD · MXN and Metals for 20. MT5 was still building those symbols' M15 bars when the panel asked for its 250-day yardstick, and a group that came up short was asked again only every 10 minutes (the SGD, MXN and metal `M15.hc` files were rebuilt at the second try, 16:40:05, and read at the third).
- **Now:** a symbol with no M15 bars, or whose first bar comes more than 7 days after the first one asked for (or after the terminal's first date for it), marks its group as still loading. Loading or short groups are retried 30 s apart (in practice 5 s and 60 s into each M5 bar), each try loading only their own symbols, for 20 tries, then every 10 minutes as before. A retry never swaps a group's yardstick for a shorter one.
- **Log:** one line once every group's history is in (`FXV: Day gauges' M15 history in after N tries ...`, with each group's day count), or one line after 20 tries naming the groups still loading.
- **Unchanged:** the readings and words, what SmaEngulfScanner reads, and Ledger's daily file.

### 1.11 (2026-12-01)
- **JP225 and AUS200 left the Indices group**, with SmaEngulfScanner 1.56 (`FXV_INDICES` = `SES_INDICES`): US500, NAS100, US30, US2000, GER40 and UK100. The FX 28 and the other groups don't change.

### 1.10 (2026-12-01)
- **A Pivots row in every section** (Galib's request: is the S3 to R3 range of DailyPivots' Fibonacci pivots expanding or contracting?). It sits under Month, for FX 28 and each group: `Pivots   Normal · contracting   ▃▂▃▅▅▄▄▆▂▄   0.99x`.
  - **The width:** DailyPivots' S3 to R3 is 2 × the previous server day's high − low (4 × on Standard, so the same ratios), taken as % of its pivot point from the D1 bars FXVolIndex already loads.
  - **Narrow / Normal / Wide:** today's width against its usual, the median of the 20 pivots before it. Narrow below 0.80x, wide from 1.25x. Each symbol is read against its own usual; the section shows their median (gold counted once).
  - **Expanding / contracting:** the last 3 pivots wider, or narrower, on average than the 3 before. On Fusion's last 500 days the width was wider than the day before on 48–51% of days, and a run lasted 1 day (median), so a single day says little. The 3-against-3 reading lasts 3 days (median).
  - **Bars:** the last 10 pivots, today's on the right, against today's usual width (the faint line).
  - **Colours:** the chip's: wide and expanding red, wide and contracting amber, narrow and contracting blue, narrow and expanding teal, normal plain.
  - **Box (click the row):** today's width and trend, the last 10 pivots by day, then FX 28's currencies (each the median of its 7 pairs) or the group's symbols, each with its width as % of price, against its usual, and its own trend.
  - **Inputs:** "Show a Pivots row in each section" (on), the usual width's days (20), narrow below (0.8), wide from (1.25).
- **Checked** on Fusion's D1 caches with the JavaScript copy (`research/fxvol_test/pivot_width.js`, `pivot_dir.js`). Over 500 days, FX 28 read narrow on 18% and wide on 17% of days. On Monday 30 Nov it read Normal · contracting (0.99x), Metals Wide · contracting, Indices Narrow · contracting: Thanksgiving's quiet Thursday sat in the last 3.
- **Unchanged:** every other reading, what SmaEngulfScanner reads and Ledger's file. With all groups on, the panel is 5 rows taller.

### 1.09 (2026-11-23)
- **LAST 12 HOURS box:** the note at its foot (how the hours are read and SmaEngulfScanner's busy-day rule) is gone (Galib's request). Nothing else changed.

### 1.08 (2026-11-21)
- **Every group gets FX 28's gauges** (Galib's request, on seeing 1.07's): each of SGD · MXN, Metals, Indices and Oil has its own section with Day / Week / Month bars (low / normal / high zones, a marker, the percentile and the words). They replace 1.07's grid of words.
- **Each group's Day gauge** ranks its today so far among its own last 250 completed days: on each date the median of its symbols' M15 sums against their own last 20 days, with gold counted once. That's FX 28's method from 1.07, now built for every symbol once a day. Until 60 days are in, it shows the ratio's word.
- **Clicks:** a group's header or any of its rows opens its box, which also gives its Day rank. FX 28's section header now opens its currencies.
- **The detail box** opens beside the panel when it fits neither under nor above it (the panel is taller now).
- **Unchanged:** the measures, FX 28's readings, what SmaEngulfScanner reads and Ledger's file.

### 1.07 (2026-11-21)
- **All of SmaEngulfScanner's symbols** (Galib's request), in four groups beside FX 28:
  - **SGD · MXN:** the 7 SGD pairs, USDMXN, EURMXN.
  - **Metals:** gold's 3 crosses, counted once, and XAGUSD.
  - **Indices:** SES's 8.
  - **Oil:** XTIUSD, XBRUSD.

  New inputs `InpExtraPairs` / `InpIndices` / `InpOil` (on). Indices and oil are found through IndexSessions' aliases (FTMO's `US500.cash`, `USOIL.cash`).
- **How they're measured** (rethought and researched on Fusion's four-year exports):
  - **Each symbol against its own past only:** its hour against the same hour on its last 20 trading days, and its week and month ranked in its own year. Then the group's median. Their volatility runs from 5% a year (FX) to 45% (oil), so it can't be averaged.
  - **Its own hours:** each group has its own open slots, so a symbol is read only while its market trades.
  - **Its own breaks:** each symbol's shut, reopen and spread-spike hours are found from its own bars (gold, US indices, JP225 and WTI shut at 00:00 MT5; GER40 and UK100 23:00–02:00; Brent 00:00–02:00). They're left out of its usual day, as FX's rollover is.
- **Research results:**
  - **Normal level:** every symbol's hourly reading centres on 0.96–1.02, with no spikes at session opens.
  - **NFP stands out:** gold 1.58, US500 1.46, USDMXN 1.50, against about 0.9–1.1 on other Fridays.
  - **Gaps:** counting them in the daily variance changes no symbol's week or month ranks much (rank agreement 0.95–1.00), so every symbol keeps Rogers-Satchell alone, as FX 28 does.
  - **Groups:** each carries its own information. Their month ranks agree with FX 28 at 0.92 (SGD · MXN), 0.71 (indices), 0.46 (metals) and 0.42 (oil).
- **FX 28, where is it:** three gauges replace Today, This week and This year. Each is a bar with low / normal / high zones (35th / 65th percentile), a marker and the percentile:
  - **Day:** today so far, ranked among the last 250 completed days (built from M15 sums, which rank it fairly; single D1 bars bunched it in the middle).
  - **Week:** the 5-day volatility's rank in its year.
  - **Month:** the 20-day volatility's rank in its year (the old This year).

  Words: `Very calm` … `Very lively` day / week / month.
- **All markets grid:** each group's Today (its today ratio, `closed` in its breaks), Week and Month, as `v.low` … `v.high`. Click a group for each symbol (FX 28: each currency) with now, today, week and month rank and 20-day vol, its usual busiest hour and its breaks.
- **Boxes:** DAY / WEEK / MONTH (from TODAY / THIS WEEK / THIS YEAR) add their rank. ABOUT lists the groups.
- **Unchanged:** FX 28's chip, insight line, strip, Usually row and figures; what SmaEngulfScanner reads (`FXV_TODAY`, `FXV_HN`, `FXV_H<i>`, `FXV_HT<i>`, `FXV_UPTO`, `FXV_TIME`); and Ledger's daily file. A chart must reload FXVolIndex to get 1.07.

### 1.06 (2026-11-13)
- **Daily history file for Ledger** (Galib's request: each trade tagged with the weekly and monthly figures as they stood when it opened). Once a day, and at start-up, it writes `Common\Files\FXVolIndex\<server>_daily.csv`: one row per day for about the last 2 years, with the 5-day and 20-day volatility (% a year), their ratio and the THIS WEEK words, and the 20-day figure's rank in the year with the THIS YEAR words. Ledger 1.18 matches each trade to its day, past trades included.
- **The panel is unchanged:** the year's rank and the week's direction moved into `YearPctAt` / `WeekDirAt`, shared by the panel and the file. With the file on it loads about 2 more years of D1 bars, which doesn't change any figure.
- New input "Daily figures to ... (Ledger)" (on).

### 1.05 (2026-11-06)
- **The same as 1.03:** 1.04's per-currency figures (`FXV_C_<CCY>`) and 1 s recalculation went with SmaEngulfScanner 1.31's filter. It recalculates 5 s into each bar again.

### 1.04 (2026-11-06)
- **Publishes each currency's figure** for SmaEngulfScanner 1.31: `FXV_C_USD` … `FXV_C_CHF`.
  - **The figure:** the WHO'S MOVING box's median of the currency's pairs' smoothed ratios, or −1 without one.
  - **Write order:** the figures go before `FXV_UPTO`, so a fresh `FXV_UPTO` comes with fresh figures.
- **Recalculates 1 s into each M5 bar** instead of 5 s (`FIRST_GRACE`), so the scanner judges a signal on the bar its candle closed on without waiting. A recalculation takes 25–50 ms.
- **Boxes:** WHO'S MOVING notes what the scanner does with the figures, and ABOUT lists them under Published. The busy-day notes in TODAY and LAST 12 HOURS are gone.
- **Kept for older scanners:** `FXV_TODAY`, `FXV_HN`, `FXV_H<i>` and `FXV_HT<i>` are still published.

### 1.03 (2026-11-06)
- **More on the panel, details on click** (Galib's request: more details, and click for more info instead of hovering).
- **Figures beside the words:** each row's key figure sits at its right in small grey type: the hour's ratio (`1.62x`), busy pairs (`22/28 busy`), this hour's usual level, Today, 5-day ÷ 20-day vol and the percentile (`37th pct`). The panel is 62 characters wide instead of 46.
- **New Usually row:** what this clock hour is normally like and when the day's usual peak comes, in the PC's time: `Busy hour · peak 19:00 local, in 2h10`.
  - **How:** from the same 20 weekdays as the chip, each hour's median RS against an average hour of those days.
  - **Rollover left out:** the rollover hour (17:00 New York, 00:00 MT5 on Fusion and FTMO) reads `Rollover hour` and never counts as a peak. Spreads widen then, so bid bars overstate it: 1.06–1.18x on Fusion's M5 bars, against 0.66x close to close in the four-year report.
  - **Checked** on Fusion's caches for four dates (15 Sep – 30 Oct): busiest 17:00 MT5 every time and second the London open, matching the four-year by-hour report (rank agreement 0.93–0.96).
- **Click for details:** a click on any row (marked `›`) opens a box under the panel, or above it in a bottom corner.
  - **Boxes:**
    - ABOUT (the title)
    - THE LAST HOUR (chip)
    - WHO'S MOVING (all 8 currencies with bars)
    - LAST 12 HOURS (each hour with its busy pairs and leading currency)
    - USUALLY (busiest, second and quietest hours, and a 24-hour chart of the usual day)
    - TODAY
    - THIS WEEK (with the last 5 days one by one)
    - THIS YEAR (with the year's low and high)
  - **Times:** shown as `17:00 MT5 · 19:00 local`.
  - **Using it:** click another row to switch, or the same row or `×` to close. The box updates with each bar and doesn't flicker when the chart scrolls.
- **Tooltips** now just say "Click for details".
- **Unchanged:** the engine, every word and the values published for SmaEngulfScanner (`FXV_TODAY`, `FXV_TIME`, `FXV_UPTO`, `FXV_HN`, `FXV_H<i>`, `FXV_HT<i>`).

### 1.02 (2026-11-05)
- **Publishes its finished hours for SmaEngulfScanner** (1.29's quiet-hour stop): `FXV_HN` and, newest first, `FXV_H<i>` (each finished Last 12h bar) and `FXV_HT<i>` (its hour's start in GMT), plus `FXV_UPTO` (the GMT end of the last bar read). Written every second with Today; the heartbeat `FXV_TIME` last.
- The Last 12h tooltip says the scanner stops after a quiet hour. The panel, its words and the engine are unchanged.

### 1.01 (2026-11-05)
- **Publishes Today for SmaEngulfScanner** (Galib's request): every second, the Today reading goes to the terminal global variables `FXV_TODAY` (1.0 = a normal day so far; −1 while loading, in the first 2 hours of the server day or with no reading) and `FXV_TIME` (local time, the heartbeat). SmaEngulfScanner 1.28 keeps alerting after 15:00 London while it is above 1.0.
- The Today tooltip says the scanner reads it. The panel, its words and the engine are unchanged.

### 1.00 (2026-11-05)
- **New** (Galib's spec of 5 Nov, built as a dashboard at his request): one volatility reading for the whole FX market from the 28 major and minor pairs, in words. It is a chart panel, top-right by default, with no line.
  - **Chip:** the last hour against normal for this time of day (VERY QUIET … EXTREME), and heating up / cooling / settling / waking up in the spec's four colours.
  - **Insight line:** broad, narrow (naming the currency when at least 5 of its pairs are busy), mixed, quiet or normal.
  - **Last 12h:** one small bar per trading hour.
  - **Today / This week / This year:** today so far against normal by this time; the 5-day against the 20-day vol and its direction; the 20-day vol's percentile over 250 days.
  - **Figures:** in each row's tooltip.
- **Engine as the spec:**
  - Rogers-Satchell variance per bar, on M5 bars aligned by timestamp.
  - Each pair's last hour against the same hour on the last 20 weekdays, holidays left out, capped at 5. Then the median across pairs and an EMA(3).
  - Daily vol: √(260 × mean RS) × 100 over 20 and 5 completed D1 bars, mean of the pairs.
- **Changed from the spec after the replay** (each one is an input; the spec's value is still available):
  - **Baseline:** the median of the 20 days, not the mean. With the mean, the US data and FOMC hours read quiet on ordinary days (0.66–0.81), and the index centred on 0.90.
  - **Flicker:** deadband 0.05 (spec 0.02) and a 0.05 hysteresis on the words, the 1.0 split and busy pairs, with busy judged on each pair's smoothed ratio. The chip changed 46 times a day before, 27 now.
  - **After a weekend:** only open slots count in the hour, and there is no reading for the first half hour (`MARKET OPENING`). Monday's first bars had read near 0.
- **Replay** (`research/fxvol_test/`, not in git; Fusion demo, 13 Aug – 30 Oct 2026, 57 weekdays):
  - **Normal days:** median 1.02, 54 of 57 days within 0.8–1.25, every server hour 0.96–1.05.
  - **NFP:** 3.21 (4 Sep) and 2.91 (2 Oct) on the release bar.
  - **Daily vol:** 4.8–8.4%.
  - **Bad data:** no negative RS.
- Object prefix `FXV_`. Needs `Include/IndexSessions.mqh`.

## SmaEngulfScanner

### 2.14 (2026-12-29)
- **Single-chart 3×2 SES Command Center docking (`Include/DashGrid.mqh`, `InpDashSlot`):** adds Slot 1 (Top-Left) docked layout with auto-fit font and compact columns, bounded recent/COIL/grid rows strictly inside tile height, shared-chart D1/EMA value retention on transient history misses, 2 s docked close-seconds throttling, stable zebra rects, and 1.2 s shrink debounce. Standalone layout is unchanged when `InpDashSlot = DASH_OFF`.

### 2.13 (2026-12-26)
- **Publish 2-hour COIL alert globals for `SesChart 2.05+`:** publishes `SES_CLG_<CCY>_<P|N>` (UTC timestamp), `SES_CLN_<CCY>_<P|N>` (pair count), and `SES_CLM_<SYM>` (per-member timestamp) whenever a COIL 3+ cluster fires so open charts display recent COIL warnings on their top-right card.

### 2.12 (2026-12-24)
- **Removed Yesterday High/Low room blocking filter:** removed `InpPdhMode` / `InpPdhMinRoomR` signal blocking (added in `2.02`–`2.05`) while retaining `pdh_room_r` as a passive telemetry column in `<server>_alerts.csv`.

### 2.11 (2026-12-24)
- **Removed trendline break detection:** removed `TlBreakAt` (`+` / `~` markers, popup/push labels, and `InpTlOnly`, originally added in `1.24`) to simplify the signal panel and code.

### 2.10 (2026-12-23)
- **Global COIL push throttle & SES audit fixes (plus shared include hardening):**
  - **COIL 4+ escalation fix:** decoupled global 45-min push throttle & 4+ escalation override from the 30-min per-currency cooldown so escalating clusters (e.g. 3 → 4+) actually fire and log immediately.
  - **Suffixed broker support:** synced `SesCsm::InpSuffix` from `InpSymbolSuffix` in `InitLists()`.
  - **Reliability & UI polish:** guarded `OnDeinit()` chart flag restoration with `g_origSaved` so failed `OnInit()` never wipes chart mouse/keyboard settings; included `:15` in `CloseSeconds()` (`<= CLOSE_SECONDS`) so deferred `:13`–`:14` signals don't expire; included Recent Alerts width in `textW` (no overlap with `OPEN ›`); suppressed raw object-name tooltips on `CreateRect()` / `CreateButton()`; ignored zebra row-background clicks (`part == "z"`); persisted `g_scroll = 0` on Eligible/All view toggle.
  - **Shared SES includes:** guarded `DailyPivotHit` against `extreme <= 0.0`, added `EMPTY_VALUE` & handle-leak guards in `IndexMomentumCore`, added mid-open M1 history backfill detection in `IndexCashTrend`, and hardened `ChartTemplateCheck` colour repair against monochrome or inverted candle glitches.

### 2.09 (2026-12-23)
- **`pdh_room_r` CSV column:** appends the computed room to yesterday's high/low (in R multiples) as column 21 of `<server>_alerts.csv` for Ledger analysis.

### 2.08 (2026-12-23)
- **Bug-fix pass across COIL alerts, Ledger CSV recovery, eligibility, and UI:**
  - **COIL 3+ reliability (`UpdateCoils`, `LogCoil`, `FlushCoilLog`):** persists the 30-min COIL cooldown in terminal global variables (`SES_CL_<CCY>_<P|N>`) so timeframe switches/recompiles don't re-alert or duplicate CSV rows; retries locked `<server>_coils.csv` writes every timer tick instead of silently dropping events; excludes `USDMXN` / `EURMXN` before MXN alert hours.
  - **Alert CSV deadlock guard (`CommitRow`):** if an orphaned partial trailing line belongs to no queued receipt and persists for 60 s, appends `\r\n` with a log warning so subsequent alerts are never permanently blocked.
  - **Stricter `EligibleDir`:** when `InpEmaFilter` is on, requires `emaOk` and `emaNow > 0.0` before counting a symbol as eligible.
  - **UI & cleanup:** updated remaining `F` references for the `IMM` column to `I` (section separator, legend tooltip, `TodayTip`); saves and restores `CHART_EVENT_OBJECT_DELETE` in `OnInit` / `OnDeinit`.

### 2.07 (2026-12-23)
- **COIL 3+ CSV logging for Ledger (`LogCoil`, `FlushCoilLog`):** writes every COIL 3+ event to `Common\Files\SmaEngulfScanner\<server>_coils.csv` (`coil_utc,ccy,side,count,pairs`).

### 2.06 (2026-12-23)
- **COIL 3+ early-warning detector (`UpdateCoils`):** detects when 3 or more distinct non-index pairs sharing the same currency and direction bias are simultaneously in `touch` at the 20 SMA, displays a `COIL` strip in the dashboard, and sends a popup + phone push (with a 30-min per-currency cooldown and a 45-min global push throttle that escalates immediately on 4+ clusters).

### 2.05 (2026-12-23)
- **Renamed `InpPdhFilter` → `InpPdhMode`:** forces existing saved charts to switch from `Only beyond yesterday's high / low` (`2.02`) to `Skip if < 1.5R room` (`2.04`).

### 2.04 (2026-12-21)
- **Editable minimum room to yesterday's high / low (`InpPdhMinRoomR`, default `1.5` R):**
  - Replaced the fixed `1.0R` threshold with a configurable input defaulting to `1.5R`, giving a `0.5R` breathing-room cushion for slightly late manual entries while keeping full-year performance intact (~3 fewer alerts/month).

### 2.03 (2026-12-21)
- **Yesterday high / low filter default switched to `Skip if < 1R room to yesterday's high / low` (`PDH_BLOCK_1R`):**
  - Full-year 2025 blind test across all 28 FX pairs showed that running straight into yesterday's high/low with `< 1R` room underperformed across every quarter, whereas inside-range setups with `>= 1R` of clean room outperformed breakouts in quiet/range-bound stretches (such as Q4 2025). `Only beyond yesterday's high / low` and `Off` remain available in the dropdown.

### 2.02 (2026-12-21)
- **Yesterday high / low filter (`InpPdhFilter`, default: `Only beyond yesterday's high / low`):**
  - Default requires BUY signals to close above yesterday's daily high and SELL signals to close below yesterday's daily low (dropdown also offers `Skip if < 1R room to yesterday's high / low` and `Off`).
  - Uses the D1 bars already in memory inside `EvalCell()` — zero extra data downloads or lag. Also applied to live `touch` display.

### 2.01 (2026-12-17)
- **Trimmed MT5 Inputs dialog from ~140 down to 30 clean inputs (zero signal change):** converted rarely edited constants (setup math, CandleSetups pattern thresholds, colours, and fixed alert-window constants) from `input` to `const`, keeping the daily-use pair, timeframe, quality-filter, alert, and panel settings in the MT5 dialog.

### 2.00 (2026-12-17)
- **Clean architecture & bloat removal (−703 lines, 100% signal-identical to 1.77):**
  - Removed `InpListCheck` external CSM/FMM cross-checker (~320 lines).
  - Removed `FXVolIndex` / Busy Days extension (~200 lines, off since 1.35).
  - Removed FX `SesFmm` list engine and ~80 unused FX FMM `iATR` handles (~220 lines; CSM-only for FX, IMM + Today kept intact for Indices & Oil).
  - Removed disabled quality filters A (SwingRoom), C (OuterBand), and D (EmaClear) (~135 lines).
  - Collapsed 4 template inputs into a single `InpTemplate = "SES Chart (clean)"` and trimmed the legacy header changelog.
- **Explicitly kept intact:** byte-for-byte identical core signal engine (`M5, M6, M10, M12`, `R² >= 0.30`, `B <= 1.50 ATR`, Stoch 20/80 + 50-side, M30 EMA200 incremental, R3/S3 stop), **trendline break (`+` / `~`) detector**, `CSM_SC_*` & `SES_LT_*`/`SES_LD_*` globals for `SesChart`, and the exact 20-column Ledger CSV / heartbeat / push link.

### 1.77 (2026-12-16)
- **Incremental M30 EMA, label diffing & clean `F/I` column:** switched `UpdateEma()` to incremental updates, diffed chart label property writes to cut idle CPU to near zero, and cleaned up the `F/I` column header.

### 1.76 (2026-12-16)
- **Audit fixes:** resolved SES audit items alongside `SesChart 1.02` and `StochDivergence 2.12`.

### 1.75 (2026-12-16)
- **M20 scanning off by default (`InpUseM20 = false`) & dashboard layout cleanup:** active default timeframes trimmed to **`M5, M6, M10, M12`**; tightened the dashboard legend and spread active timeframe columns proportionally across the panel to remove right-side dead space.

### 1.74 (2026-12-16)
- **Performance pass:** short-circuited disabled quality filters (`SwingRoom`, `OuterBand`, `EmaClear`) before computing them.

### 1.73 (2026-12-16)
- **Published live CSM score globals & unified template:** publishes `CSM_SC_<CCY>` and `CSM_SC_TIME` so `SesChart 1.00+` reads currency strength in 0 ms without recalculating 28 pairs, and defaulted click-to-open templates to `SES Chart (clean)`.

### 1.72 (2026-12-16)
- **Published latest alert candle globals:** publishes `SES_LT_<sym>_<tf>` (alert candle open time) and `SES_LD_<sym>_<tf>` (direction) via MT5 Global Variables whenever an alert fires, consumed by `AlertStopLine 1.00` and `SesChart 1.00–2.07`.

### 1.71 (2026-12-16)
- **Filters A, C, and D turned off by default (Galib's request):**
  - Renamed `InpSwingRoomFilter` → `InpFilterSwingRoom` (A: open room to recent swing), `InpOuterBandFilter` → `InpFilterOuterBand` (C: prior outer Bollinger Band push), and `InpEmaClearFilter` → `InpFilterEmaClear` (D: extra M30 EMA clearance) and changed all three defaults to `false`, so existing saved MT5 charts switch them off automatically.
  - Kept `InpTrendR2Filter` (`R² >= 0.30`), Filter B (`InpMaxTriggerFilter`, `<= 1.50 ATR`), core M30 200 EMA side (`InpEmaFilter`), daily R3/S3 (`InpPivotStop`), `SRC_CSM`, and `M5, M6, M10, M12, M20` on by default.

### 1.70 (2026-12-15)
- Persist pending Ledger rows locally and replay them after restart. Match completed rows by alert ID and finish matching partial rows without appending duplicates.

### 1.69 (2026-12-15)
- Evaluate USDMXN and EURMXN candles closing at the London cutoff against their own trading window, including the existing alert grace period.

### 1.68 (2026-12-14)
- Retry short writes to the Ledger alert CSV by byte offset and report which write step failed.

### 1.67 (2026-12-12)
- Enforce the MXN opening time and drop expired popups and queued phone alerts silently. The default deadline remains 15 seconds after candle close.
- Clear stale cells and defer signals when required price or pivot history is unavailable.
- Retry alert CSV writes in memory while SES runs. New alert IDs include the server to distinguish brokers. Existing log rows are unchanged.

### 1.66 (2026-12-10)
- **M20 scanning restored by default (`InpM20 = true`, Galib's request):**
  - Renamed `InpScanM20` back to `InpM20` defaulting to `true`, so any charts saved on v1.65 switch M20 back on automatically.
  - Default scanned timeframes are now **`M5, M6, M10, M12, M20`** (`M15` and `M30` remain off by default; M20 was `50.5%` WR across full 2026 `n = 93` blind, the strongest of all timeframes year-round).

### 1.65 (2026-12-10)
- **M15 and M20 scanning off by default (`InpScanM15 = false`, `InpScanM20 = false`, Galib's request):**
  - Renamed `InpM15` → `InpScanM15` and `InpM20` → `InpScanM20`, defaulting both to `false` so existing/saved charts switch off M15 and M20 automatically.
  - Default scanned timeframes are now **`M5, M6, M10, M12`** (`M5–M12` accounted for `+26.21R` of the `+26.23R` kept forward-test profit since 13 Nov at `76.0%` WR / `3.18` PF, and `69.6%` blind over `24 Nov–8 Dec`). The M30 200 EMA filter remains unchanged.

### 1.64 (2026-12-10)
- **M30 scanning off by default (`InpScanM30 = false`, Galib's request):**
  - Renamed `InpM30` to `InpScanM30` defaulting to `false`, so open/saved charts switch off M30 automatically (scanning `M5, M6, M10, M12, M15, M20`).
  - **Why:** Across full 2026 Fusion history on the new SES rules (`v1.63`), blind 1R M30 alerts hit only `35.1%` (`20W / 37L`, `-0.30R`, `n = 57`) and lost in every quarter, and Galib had `0` M30 trend-continuation trades since 13 Nov (`3` total since 16 Oct). The M30 200 EMA filter (`InpEmaFilter`, `InpEmaClearFilter`) still uses M30 unchanged.

### 1.63 (2026-12-10)
- **Exclude R3/S3-hit and wrong-side M30 EMA symbols from Eligible (Galib's request):**
  - Symbols that have already reached today's Fibonacci **R3 or S3** (`InpPivotStop`) or whose current price is on the **wrong side of the M30 200 EMA** (`InpEmaFilter`) for their allowed direction are excluded from `EligibleDir()` — so they drop out of the `[Eligible n]` count, tooltip list, and Eligible-only view, move under `INELIGIBLE (list / R3-S3 / EMA)` in `[All]`, and appear greyed out (with the reason in the pair tooltip).
- Zero signal rule, alert timing, CSV (`LogAlert`), or Ledger heartbeat changes.

### 1.62 (2026-12-09)
- **Redesigned dashboard (Galib's request):**
  - **Smart auto-sorting (`InpSmartSort`, on) & `[Eligible]` / `[All]` header toggle (`InpEligibleOnly`, on):** active `BUY` / `SELL` signals float to the very top, followed by `touch` pullbacks, then eligible pairs sorted by strongest CSM gap, with labeled dividers separating FX/Extras, `INDICES & OIL (C = TODAY · F = IMM)`, and inactive rows (`NOT ON LIST`). Clicking `[Eligible n]` or `[All N]` switches views immediately (saved per chart via `SES_V_<ChartID>`).
  - **Recent Alerts strip:** shows the last 3 alerts fired this session right under the header (`LAST` + timestamp, pair, TF, direction, `C+F` / `C` / `F` agreement, `R²`, `gap` / `val`) — click any row to jump straight to that chart and timeframe.
  - **`GAP` column:** shows live CSM strength spread (`base - quote`) for FX/Extras or IMM `VALUE` for indices & oil, so you can pick the strongest pair at a glance during same-currency waves.
  - **Modern visual chrome:** shaded header card + left accent bar (`InpAccentColor`), color-coded status pills (`CSM list`, window open/quiet, `Push`, `Ledger`), subtle zebra row shading, and soft tinted pill boxes around active `BUY` / `SELL` / `touch` cells. Fixed stale `H1 / H2` text in `ListsTip()`.
- Zero signal rule, alert timing, CSV (`LogAlert`), or Ledger heartbeat changes.

### 1.61 (2026-12-09)
- **Default list mode switched to `CSM only` (`SRC_CSM`, Galib's request):**
  - Renames `InpPairSource` to `InpListSource` defaulting to `SRC_CSM` (`CurrencyStrengthMatrix's POTENTIAL TRADES`), so existing charts switch automatically from `Both lists` (which stays an option). Indices and oil still use `IMM + TODAY`.
  - **Why:** With v1.58 (`R²`), v1.59 (A–D), and CSM 3.40's `0.50` floor already filtering out chop and dead days, requiring faster `M15 + H1` FMM (`Both`) filtered out 54–62% of taken scanner trades — including 20 winning Nov 13+ pullback setups (`70%` WR, `+8.07R`) where M15 dipped during the pullback to the 20 SMA. Switching to `CSM only` keeps 61–68% of taken trades (`89/145` overall `+23.57R`; `61/90` Nov 13+ `+28.24R`) while still cutting `18W / 38L` (`-13.35R` overall) and lowering alert volume ~41–52% vs v1.57 (~`4.4–4.8` setups/day).

### 1.60 (2026-12-09)
- **Built-in CSM and FMM synced (Galib's request):**
  - `SesCsm`: adds `InpMinRawSd = 0.50` matching CurrencyStrengthMatrix 3.40 (dampens flat/sideways days before z-scoring so CSM doesn't manufacture fake 1.0+ gaps on dead market hours).
  - `SesFmm`: switches from `H1 + H2` to **`M15 + H1`** (`0.65 M15 + 0.35 H1`, matching FxMomentumMatrix_H1 1.17 and IMM's timeframe speed), cutting CSM/FMM agreement redundancy from 67.9% to 43.6% on Fusion's 2026 data.
- **Tested on Galib's Nov 13+ Core-28 trades and logged setups (with `SRC_BOTH`):**
  - Keeps 32 of 67 Nov 13+ FX trades (`65.6%` WR, `+0.317R` avg), catching **9/9** of the visually-verified choppy Tier A trades (`54.3%` WR, `+0.089R` avg on the 35 filtered) while keeping 7 of 12 clean Tier C trades.
  - Across all 242 Core-28 setups in Ledger (1:1 what-if), reduces "Didn't like the chart" rejections on kept setups (`29.7%` -> `27.6%`, dropped setups `34.3%` DL and `-0.066R`), at the trade-off of roughly half as many FX alerts per day. BandReversalScanner remains on its original `H1 + H2` and un-dampened CSM rules (`1.06`).

### 1.59 (2026-12-09)
- **Pullback & trend quality filters (Galib's request):** four independent, toggleable filters on top of 1.58's `R²` chop filter (`Pullback & trend quality filters (1.59)`):
  - **A. Room to recent swing (`InpSwingRoomFilter`, `InpSwingRoomBars = 20`, `InpSwingRoomMinR = 0.80`):** requires at least `0.80R` (stop distances) of open room between the signal close and the prior 20-bar high (BUY) / low (SELL), avoiding double-top/bottom ceilings.
  - **B. Max trigger candle size (`InpMaxTriggerFilter`, `InpMaxTriggerAtr = 1.50`):** skips oversized spike triggers wider than `1.50 × ATR(14)`.
  - **C. Prior outer-band push (`InpOuterBandFilter`, `InpOuterBandBars = 15`, `InpOuterBandDev = 2.0`):** requires price to have reached the trend-side Bollinger Band (`≥ 2.0 SD` from the 20 SMA) within the 15 candles before the signal. Also gates `touch` cells.
  - **D. M30 EMA 200 clearance (`InpEmaClearFilter`, `InpEmaClearAtr = 3.0`):** requires the signal close to be at least `3.0` entry-TF `ATR(14)` past the M30 EMA 200, avoiding whipsaw right around the line. Also gates `touch` cells.
- **Tested on Galib's post-`R²` setups and Nov 13+ trades:** keeps `NZDCHF #1` M10 (`+1.01R`); across all 228 post-`R²` `SmaEngulfScanner` setups in Ledger (1:1 what-if rule), the 77 filtered setups averaged `-0.299R` (`35.1%` WR) vs `+0.219R` (`60.9%` WR) on the 151 kept (`5.0/day`); across his 78 matched Nov 13+ taken trades passing 1.58, cuts 15 trades (11 losers, 4 winners, `-6.40R` saved) and keeps 63 (`74.6%` WR, `+0.496R`).

### 1.58 (2026-12-09)
- **Trend straightness filter (`R²`, Galib's request):** skips signals and `touch` states during choppy/sideways price action where candles oscillate back and forth across a flat SMA. Fits a straight line through the last `InpTrendR2Bars` (30) closes ending on the signal candle; the line must slope in the trade's direction with `R² >= InpTrendR2Min` (`0.30`, `InpTrendR2Filter` on by default). `TrendR2At` / `TrendR2Ok`, shown in the cell tooltip.
- **Tested on Galib's trades and logged setups:**
  - Keeps yesterday's clean `NZDCHF M10` winner (`R² = 0.62`) and filters out the choppy `NZDCHF M6` loser (`R² = 0.21`).
  - Across his 96 `trend continuation` trades from 13 Nov – 8 Dec 2026: catches 8 of the 12 visually choppy trades (with 3/80 clean false positives); filtered (`n = 12`) averaged `+0.002R` (50.0% WR) vs kept (`n = 84`) `+0.272R` (63.1% WR).
  - Across all 293 logged `SmaEngulfScanner` setups in Ledger (using Ledger's 1:1 what-if rule): filtered (`n = 65`) averaged `-0.231R` vs kept (`n = 228`) `+0.044R` (gap `+0.275R`, 95% CI `[0.00, +0.56]`), and blocks 35% of alerts manually rejected as "Didn't like the chart" vs 13% of taken setups.

### 1.57 (2026-12-01)
- **Charts opened from the grid are checked:** MT5 now and then applies a template to a brand-new chart with two candle colours crossed: on 1 December an AUDCAD M6 chart opened from the grid had red outlines and turquoise bodies on every candle (Bar up and Bear candle swapped), although the template, the saved charts and every other template say turquoise up and red down, and the indicators had all loaded. Nothing in the indicators sets chart colours. Now, 3 s after SES opens a chart, it compares each candle's body and outline colours (the click-to-open templates give them one colour per direction); when they differ, it applies the template once more. If they are still crossed after that, an Experts-log line says so. New include `Include/ChartTemplateCheck.mqh`.
- No rule, alert or list changes.

### 1.56 (2026-12-01)
- **JP225 and AUS200 dropped from the indices** (Galib's request), with IndexMomentumMatrix 2.12's default list: US500, NAS100, US30, US2000, GER40 and UK100 (`SES_INDICES`). The pairs, the other indices, oil and the rules don't change.
- In Fusion's alert log they gave 7 of the 23 index alerts from 16 November to 1 December (JP225 4, AUS200 3), all between 01:25 and 03:45 UAE; on the 6 July – 19 October replay (`research/ses_test/ses_index_vwap.js`) JP225 gave 5 of 46 and AUS200 none. Index alerts from 1.56 come only from the 6, so keep earlier JP225 / AUS200 alerts apart when comparing.

### 1.55 (2026-11-23)
- **A candle closing at the window's end alerts** (Galib's request): a pair signal on a candle that closes at 15:00 London (19:00 UAE in winter) was checked a second after the window ended and never alerted. Now it alerts when the scan comes within `InpAlertWithin` (15 s) of the close (`ClosedAtWindowEnd`); later than that it stays quiet. The start (07:00 London), the MXN pairs' start and the indices' sessions don't change.
- **How many:** On Fusion's cached bars (`research/ses_test/ses_end_close.js`, the 28 pairs, both lists, 14 September – 23 October, 30 weekdays; not in git) that adds 12 alerts to the window's 317, about 0.4 a day: M30 4, M5 2, M15 2, and 1 each on M6, M10, M12 and M20. The replays before 1.55 count closes before 15:00 only (`ses_extra_daily.js` has `SES_END_INCL=1` for this).
- Alerts on candles closing at 15:00 London reach Ledger from 1.55.

### 1.54 (2026-11-19)
- **USDMXN and EURMXN from the London open** (Galib's request): their alerts start at 08:00 London instead of 07:00 (the Frankfurt open, where the other pairs' window starts) and stop at 15:00 with the rest. New input "USDMXN / EURMXN: start alerts this many minutes before the London open" (`InpMxnStartMinutes`, 0). A setup between 07:00 and 08:00 gets the fate "quiet hours". The other pairs and the rules don't change.
- On the replay (`research/ses_test/ses_zm_hours.js`, Fusion's caches, 21 September – 13 November) the MXN pairs had 1 of their 4 listed setups in 07:00–08:00 London: about 0.24 alerts a day instead of 0.26.
- The pair's name tooltip and the info line's tooltip say when the MXN pairs start.

### 1.53 (2026-11-19)
- **USDMXN and EURMXN again** (Galib's request), as in 1.41–1.45 but without the ZAR pairs: after XAGUSD under the same input ("Add the SGD pairs, gold, XAGUSD, USDMXN and EURMXN", on), with CSM 3.30's and FMM 1.16's lists, and the pairs' alert window (07:00–15:00 London) like every pair. 41 pair rows on Fusion, 34 on FTMO (no EURMXN). The setup rules are the same as for the 28.
- **How many:** about 0.3 alerts a day in the pairs' window: USDMXN 6 and EURMXN 3 in the 1.41 replay's 30 days (14 September – 23 October), and 0.24 and 0.03 a day on Fusion's caches from 21 September to 13 November (`research/ses_test/ses_zm_hours.js`; few days on the short timeframes). In London and New York hours it would have been about 0.8 a day; he chose the pairs' window.
- No other pair's list changes: each extra currency is measured against the 8 alone. MXN alerts reach Ledger from 1.53, so keep them apart when comparing.

### 1.52 (2026-11-18)
- **1.51 undone** (Galib's choice): the code is 1.50's again. The index and oil rows need TODAY in full: price past the first 30 minutes' range and on the same side of the session VWAP. The input "Indices: TODAY also needs the session VWAP" is gone, so a chart that saved it doesn't keep it. Popups end `TODAY UP` / `DOWN` and the alert log says `IMM + TODAY`, as in 1.43–1.50.
- Fusion's chart was still running 1.50 while 1.51 was out (its heartbeat), so no logged alert used 1.51's rule.

### 1.51 (2026-11-17)
- **Index and oil rows without the VWAP** (Galib's request): TODAY now needs only its opening range: price above the high of the session's first 30 minutes for a BUY, below its low for a SELL (`TodayDir`, IndexCashTrend's `orb`). The session VWAP no longer counts. "Indices: TODAY also needs the session VWAP" (`InpTodayVwap`, off) brings back 1.43–1.50's rule. The pairs don't change.
- **Why so little changes:** On Fusion's cached bars (`research/ses_test/ses_index_vwap.js` on `ses_index_daily.js`'s setups: 8 indices, the 1.48 pip, M5–M30, 6 July – 19 October 2026, 76 weekdays; not in git) 79 setups were in cash hours with IMM's momentum that way. TODAY let 46 through. VWAP alone stopped 2, the opening range alone 16, both 9, and 6 came in the first 30 minutes. The 2 were JPN225 and AUS200 SELLs judged on 15-minute bars (no 1-minute bars then), with price within 4 points of VWAP; of the 65 setups with 1-minute bars, VWAP alone stopped none. On oil (`ses_oil_daily.js`, 10 August – 16 November) TODAY kept 28 of 34 with or without VWAP. Price beyond the first 30 minutes' high is nearly always above a VWAP that began at the open.
- **Shown:** an index row's `C` is the opening range (▲ above, ▼ below, · inside), with the range in its tooltip, then IMM's full TODAY. Popups end `above opening range` / `below opening range` instead of `TODAY UP` / `DOWN`, and the alert log's `list_mode` is `IMM + opening range`, so Ledger can tell these index alerts from 1.43–1.50's.
- IndexMomentumMatrix's TODAY column and IndexMomentumPanel's today row are unchanged (`Include/IndexCashTrend.mqh` unchanged).

### 1.50 (2026-11-16)
- **Oil** (Galib's request): XTIUSD and XBRUSD, the ones the broker has, as two more index rows after the indices ("Add oil", `InpOil`, on). They use the index rules unchanged: IMM's momentum (VALUE ±0.5, M15 + H1) and TODAY as their list, and alerts only in their session, 08:00 London (03:00 New York) to the NYMEX settlement (14:30 New York). The pairs and indices don't change.
- **Session:** oil moves from the London open to the settlement. On Fusion's hourly bars (November 2025 – October 2026) every London hour from 08:00 to 19:59 averaged above oil's average hour, with the peak at 14:00–16:00 London; before and after it was 0.5–0.9 of an average hour, and the 22:00 London bar holds the daily reopen gap. The minimum spread ($0.02) is 7–11% of an M5 bar's range in those hours and 13–29% outside (`research/ses_test/oil_hours.js`, `oil_spreads.js`). NYMEX's day session alone (09:00–14:30 New York) gave 4 alerts in 71 weekdays.
- **IMM and TODAY on oil:** Run through the test that picked TODAY for the indices (`research/imm_test/oil_twostep.js`, `imm_twostep.js` on oil's M15 export, 2022–2026): in this session TODAY was on 69% of the time and right 67% of it, and caught 75% of oil's trend legs in the same session, 1.75 hours after they began, with 58% of the move still ahead; IMM's arrow was right 75% of the time it showed. On the indices (IMM 2.09's test): 73% right, 57% caught, 1.5 hours, 55% ahead. As on the indices, neither predicted the next hour (49–51% the right way).
- **How many:** On FxHistoryExport 1.40's Fusion export (`research/ses_test/ses_oil_daily.js`, the JavaScript copy): 10 August – 16 November 2026 (71 weekdays, M1 bars for TODAY) gave 28 alerts, 0.39 a day (XTIUSD 0.23, XBRUSD 0.17), on 16 of the 71 days, most of them 04:00–08:00 New York (09:00–13:00 London); TODAY kept 28 of the 34 that IMM's momentum allowed. July 2025 – November 2026 (no M1 for TODAY, and no M6 / M12): 0.38 a day in the session with IMM agreeing, 0.09–0.86 by month. The two oils alerted the same way within 30 minutes 5 times out of 16.
- Names and session come from `Include/IndexSessions.mqh` 1.10 (FTMO: USOIL.cash / UKOIL.cash). Oil alerts reach Ledger from 1.50 with list mode "IMM + TODAY", like the indices'.

### 1.49 (2026-11-16)
- **M3 on the indices off by default** (Galib's request). The input is now `InpM3Indices` ("Scan M3 on the indices only", off), replacing `InpIndexM3`, so a chart that saved it on doesn't keep it on. Turn it on to get 1.44–1.48's M3 column back.
- The panel is back to 7 timeframes and 70 characters. Nothing else changes.

### 1.48 (2026-11-16)
- **Index rows: a pip is 0.01% of the candle's close** for the candle rules' tolerances (Galib's request; `InpIndexPipPct`, 0 = as before). Index quotes have 1 or 2 digits, so CandleSetups' pip was one quote point and the 2-pip engulfing tolerance was 0.02 points on JPN225 (60,000): a JPN225 M3 SELL on 16 November at 06:03 server time missed by 2.5 points after a small red doji. Now 12 points there, about the slack a pair gets.
- On Fusion's cached bars (`research/ses_test/ses_index_daily.js` with `SES_INDEX_PIP=0` against the default; not in git) the index setups on M5–M30, 2–16 November, went from 121 to 206, and those in cash hours with IMM's momentum that way from 12 to 22; on M3, 6–16 November, from 4 to 10. TODAY wasn't applied (no 1-minute bars for most indices), so fewer reach an alert. The pairs don't change.

### 1.47 (2026-11-16)
- **XAGUSD (silver)** (Galib's request), with CurrencyStrengthMatrix 3.20 and FxMomentumMatrix 1.15: a row after the gold pairs under "Add the SGD pairs, gold and XAGUSD", with both lists like the other pairs. 39 pair rows on Fusion, 33 on FTMO.
- Silver is measured against the 8 alone, so no other pair's list changes; the rules are unchanged. Not replayed.

### 1.46 (2026-11-16)
- **ZAR and MXN pairs removed** (Galib's request: USDZAR, EURZAR, USDMXN, EURMXN), with CurrencyStrengthMatrix 3.11 and FxMomentumMatrix 1.14. "Add the SGD pairs and gold" is back to its 1.40 list: 38 pair rows on Fusion, 32 on FTMO.
- Each extra currency is measured against the 8 alone, so no other pair's list changes; the rules are unchanged. On the 1.41 replay the 4 pairs gave 0.7 alerts a day of 13.8.

### 1.45 (2026-11-16)
- **EU50, FRA40, E35 and HK50 dropped from the index rows** (Galib's request), following IndexMomentumMatrix 2.10's default list. 8 indices are left: US500, NAS100, US30, US2000, GER40, UK100, JP225 and AUS200; Fusion has all 8. The pairs, the other indices and the rules are unchanged.
- In the replays they gave 7 of the 26 index alerts on M5–M30 (1.43, 26 days) and 6 of the 14 on M3 (20 days).

### 1.44 (2026-11-15)
- **M3 for the indices only** (Galib's request; "Scan M3 on the indices only", `InpIndexM3`, on). An M3 column sits before M5. The index rows are scanned and alert on it with the same rules; the pairs' M3 cells stay empty and are never scanned, so their signals and alerts don't change.
  - **"Scan M3"** (`InpM3`) still scans every row on M3. Without index rows there's no M3 column.
  - **Panel:** 8 timeframes by default, so rows are 78 characters (70 before).
- **Not replayed on M3.** A check on Fusion's M1 bars found an index candle covers the same share of its day as an FX candle on the same timeframe (M3 7.5% against 7.2%), and index spreads take a bigger part of an M3 candle; Galib chose to add it.

### 1.43 (2026-11-15)
- **An index needs IMM's TODAY to agree too** (Galib's choice: both must agree). A BUY alerts only when IMM's momentum is up (VALUE +0.5 or more) and TODAY reads UP: price above the high of the cash session's first 30 minutes and above the session VWAP. A SELL needs down and DOWN.
  - **The rule:** `Include/IndexCashTrend.mqh`, included unchanged, the same reading as IMM 2.09's TODAY column.
  - **Hours:** TODAY says `wait` for the first 30 minutes and reads nothing outside cash hours. So an index alerts only in its cash session after its first 30 minutes, even with "Indices alert only in their cash session" off.
- **Panel:** an index's `C` column is now TODAY (▲ UP, ▼ DOWN, · mixed, `?` waiting, `-` closed) with IMM's tooltip; `F` stays IMM's momentum. A signal cell's tooltip says which of the two disagrees.
- **Alerts:** popups end `IMM up +0.62, TODAY UP`, pushes `IMM+TODAY`; the alert log's list_mode is `IMM + TODAY`.
- **Not replayed:** IMM's two-step test had TODAY alone, not with VALUE. The pairs are unchanged.

### 1.42 (2026-11-15)
- **IndexMomentumMatrix's indices** (Galib's request): US500, NAS100, US30, US2000, GER40, UK100, EU50, FRA40, E35, JP225, HK50 and AUS200, the ones the broker has, as rows after the pairs ("Add IMM's indices", `InpIndices`, on). Fusion has 11 (no EU50). Found with IMM's lookup and aliases (FTMO's `.cash` names too).
- **IMM's momentum is their list** (his choice): a BUY alerts at VALUE +0.5 or more, a SELL at −0.5 or less, whatever the CSM / FMM mode; CSM and FMM don't cover indices.
  - **The math:** IMM 2.09's, `IndexMomentumCore.mqh` on M15 + H1. MQL5 includes a file only once, so `ImmCalc` runs `SesFmm`'s copy with its timeframes switched to M15 / H1; every other setting already equals IMM's.
  - **Loading:** IMM's rule (all indices on M15 and H1, or 60 s); the lists line adds `IMM loading` / `IMM off` only while it isn't ready.
- **Each index alerts in its own cash session** (his choice; `InpIndexCashOnly`, on): IMM's sessions from `IndexSessions.mqh`, in exchange time with daylight saving. Outside it, a signal shows on the grid only ("quiet hours"). The pairs keep 07:00–15:00 London.
- **Panel:** `C` is a dim `-` on an index and `F` is IMM's arrow with its VALUE in the tooltip; the name tooltip gives the cash session; the header and lists line say symbols. Clicking an index opens `regular index template (clean)` (`InpTemplateIndex`).
- **Alerts:** popups end `IMM up +0.62`, pushes `IMM`; the alert log writes csm 0, fmm = IMM's direction and list_mode `IMM list`.
- **The pairs are unchanged:** their signals, lists and alerts are as in 1.41. Index alerts reach Ledger from 1.42.

### 1.41 (2026-11-14)
- **The ZAR and MXN pairs** (Galib's request, with CurrencyStrengthMatrix 3.10 and FxMomentumMatrix 1.13): USDZAR, EURZAR, USDMXN and EURMXN join the SGD / gold rows under "Add the SGD, gold, ZAR and MXN pairs" (`InpExtraPairs`, `SES_EXTRA`), the ones the broker has. Fusion: 42 rows; FTMO: 34 (adds USDZAR and USDMXN). The row limit goes from 40 to 48 (`MAX_PAIRS`).
- **Their lists:** CSM's from `CurrencyStrengthExtra.mqh` (now 4 extra currencies), FMM's from the same momentum math. Each extra currency is measured against the 8 alone, so the 28's and the SGD / gold rows' lists are as in 1.40.
- **Signal rules unchanged,** now also on the 4 new rows; nothing is tuned for exotic pairs (wide spreads, see SessionSpreads).

### 1.40 (2026-11-14)
- **The SGD pairs and gold** (Galib's request, after CurrencyStrengthMatrix 3.00 and FxMomentumMatrix 1.12 added them): AUDSGD, CHFSGD, EURSGD, GBPSGD, NZDSGD, SGDJPY, USDSGD, XAUUSD, XAUEUR and XAUAUD, the ones the broker has. "Add the SGD pairs and gold" (`InpExtraPairs`, on) appends them after the pair list, as FMM does; any the broker lacks are left out with one Experts-log line. Fusion: 38 rows; FTMO: 32 (USDSGD and the 3 gold pairs).
- **Their lists, from the indicators' own code:**
  - **CSM:** `Include/CurrencyStrengthExtra.mqh` (SGD and XAU as a 9th member against the 8) is included unchanged in `SesCsm`, with CSM 3.00's list loop over the 10 currencies (`CSX_FindPair`). SGD and XAU never change the 8's strengths, so the 28 pairs' lists are the same as in 1.39.
  - **FMM:** the same momentum math as the 28; the extra rows count in its loading rule, as in FMM 1.12.
- **List check:** skips a pair the running indicator doesn't publish (the SGD / gold pairs from a CSM before 3.00 or an FMM before 1.12), and its log line now gives SGD / XAU strengths too.
- **Signal rules unchanged:** the same pattern, direction, stochastic, EMA, R3 / S3 and alert rules, now also on the new rows. The 28 pairs' signals and alerts are as in 1.39.

### 1.39 (2026-11-11)
- **The eligible count moves to the lists line, as in BandReversalScanner 1.01** (Galib's choice: make them match): `Eligible: 6/28 pairs, on both lists  |  CSM ready  |  FMM ready`. The header is back to `28 pairs x 7 TF`.
  - **The words after the count** name the mode: on both lists, on either list, on the CSM list or on the FMM list. With All pairs the line still says the lists are ignored.
  - **Tooltip:** BandReversalScanner's text, `Eligible now (6 of 28): AUDCAD (BUY only), EURJPY (SELL only), ...`, then the rule.
- **Display only:** the count is 1.38's (`EligibleCount`, the same rule as the bright names); the signal, list and alert rules are unchanged.

### 1.38 (2026-11-11)
- **The header counts the eligible pairs** (Galib's request): `SMA20 ENGULF + STO 20/80  |  6/28 pairs eligible  |  2 buy  1 sell`, instead of `28 pairs x 7 TF`.
  - **Eligible:** a pair the list mode lets alert now in either direction, the same rule as the bright pair names. With Both (the default), CSM and FMM have it the same way.
  - **`?/28`** while a list the mode uses is still loading; with All pairs, every pair found at the broker.
  - **Tooltip:** the eligible pairs under BUY / SELL, before the direction rule.
- **Display only:** the signal, list and alert rules are 1.37's.

### 1.37 (2026-11-11)
- **The lists line describes the built-in lists** (Galib asked why it still said `CSM live | FMM live`): it reads `Alerts: CSM and FMM lists (built in)  |  CSM ready  |  FMM ready`. `ready` means the list's H1 / H4 (CSM) or H1 / H2 (FMM) candles have loaded and it is rebuilt every scan; `loading` (was `wait`) means they are still loading, and `off` still loading after a minute. Until 1.36 the words were `live` / `wait` / `off`, from when the lists came from the running indicators.
- **Lists tooltip:** explains `ready` too.
- **Nothing else changed:** display only; the signal, list and alert rules are 1.36's.

### 1.36 (2026-11-10)
- **The lists are built in** (Galib's request): the scanner builds CurrencyStrengthMatrix's POTENTIAL TRADES and FxMomentumMatrix_H1's UPTRENDS / DOWNTRENDS itself, so neither has to run. Until 1.35 it read the global variables they publish.
  - **Their own code:** `Include/CurrencyStrengthCore.mqh` and `Include/IndexMomentumCore.mqh`, included unchanged, each in its own namespace (`SesCsm`, `SesFmm`), because the two use the same global names. A math change in either changes the scanner's lists with the indicators'.
  - **Their settings:** constants equal to CSM 2.93's and FMM_H1 1.11's defaults, which are also the settings on Galib's FTMO charts.
  - **The list rules on top, copied:** CSM's `ComputeScanner` (strong vs weak with a gap of at least 1.0) and FMM's `SectionOf` (VALUE at least 0.5 either way), with both loading rules (all pairs ready, or 60 s).
  - **Same timing:** the lists are rebuilt at every scan, and a signal still goes by the first build after its candle was seen closed, a second later, as it went by CSM's / FMM's first update.
- **Checked against the indicators** (`InpListCheck`, on): while CSM or FMM still run in the terminal, the scanner compares each pair whenever one of them published in the same second as its own build. Differences go to the Experts log with the numbers behind them, with a count every hour; the lists tooltip gives the totals.
- **Texts:** `wait` / `off` and the "alerts paused" popup now mean a list's H1 / H4 / H2 candles are still loading, not a missing indicator.
- **Signal rules unchanged:** the same pattern, stochastic, EMA, pivot and list rules; the lists come from the same code with the same settings.

### 1.35 (2026-11-07)
- **Busy days off by default** (Galib's choice): alerts stop at 15:00 London (19:00 UAE) every day, whatever FXVolIndex says. "Busy days" (`InpBusyDays`, off) replaces 1.28's `InpVolExtend` (on).
  - **Why a new name:** a changed default alone would have left charts that saved the old setting, FTMO's chart03 among them, with busy days on. The new name loads them off. Turn it on to get 1.29's busy days back; the level and New York end inputs are unchanged.
- **Why:** a replay of 1.34's alerts from 07:00 London to 15:00 New York (15 September – 30 October, n=35 days), each scored with Ledger's what-if rule plus Fusion's spread and commission (`research/ses_test/ses_after_close.js`). At a 1.4R target:
  - **The window (07:00–15:00 London):** −0.09R (n=378, 95% range −0.29 to +0.10).
  - **After 15:00 London:** −0.27R (n=154, 95% range −0.45 to −0.07), and worse each hour later.
  - **The busy days' own:** −0.33R for the 25 that 1.29's rule kept, against −0.26R for the 129 it cut, so FXVolIndex didn't pick better ones.
  - **His trades:** only 2 after 15:00 London.
- **The forward test:** no alerts after 15:00 London from 1.35. Before it, they came only on busy days from 1.28 (5 November).
- **FXVolIndex is unchanged** and still publishes `FXV_TODAY` and the hours, for a chart with busy days on.

### 1.34 (2026-11-07)
- **Mondays alert again by default** (Galib's request): "Alerts on Mondays too" (`InpMondays`), on. It replaces 1.25's "No alerts on Mondays" (`InpNoMonday`, on).
  - **Why a new name:** MT5 keeps a chart's saved inputs, so a changed default alone would have left charts that saved the old setting, FTMO's chart03 among them, with Mondays off. The new name loads Mondays on. Turn it off to keep Mondays quiet.
  - **On a Monday:** popups, pushes and alert-log lines in the usual hours (07:00–15:00 London, busy days to 15:00 New York), so Ledger records Monday's setups.
  - **Panel:** `quiet till Mon 11:00` after Friday's window; the info tooltip says "Monday to Friday".
- **What it adds:** on the replay (1.33 rules, 15 September – 30 October), Mondays would send 15.4 alerts a day (n=7 Mondays) against 9.6 on Tuesday to Friday. That is 10.8 a day over all weekdays (95% range 8.6–13.2, n=35), about 40% more a week. Most of the extra comes 12:00–15:00 London, as the lists fill during Monday.
- **The forward test** gains Monday alerts from 1.34. Tuesday to Friday are unchanged. Galib's Monday trades so far are too few to judge: 7 M5–M30 decisions, 2 of them in these hours.

### 1.33 (2026-11-07)
- **Stochastic rule** (Galib's choice):
  - **At or beyond:** a SELL needs StochDivergence's blue line at or above 80 on the engulfing candle or the 2 before it, a BUY at or below 20. Until 1.32 it had to be strictly beyond.
  - **The signal candle:** the engulfing candle's own line must also be above 50 for a SELL, below 50 for a BUY (`InpStochSigSide`, `InpStochMid`). The `touch` display applies it to the forming candle.
- **What it changes:**
  - **Replay:** 9.6 alerts a day (95% range 7.5–12.0) against 11.2 (8.6–13.9). That is direction Both, both lists, 07:00–15:00 London, Tuesday to Friday, 15 September – 30 October, n=28 days.
  - **Logged alerts:** 152 of 169 would still alert, including all 36 setups Galib took.
  - **His 37 trend continuation trades:** none lost.
- **The forward test splits at 1.33:** the 50 rule removes signals that alerted before.
- **Tooltip:** the cell tooltip gives the signal candle's own value. Alerts, pushes and the alert CSV are unchanged.

### 1.32 (2026-11-06)
- **Back to 1.30's alert rules** (Galib's choice): 07:00–15:00 London, Tuesday to Friday, and busy days to 15:00 New York.
  - **Why:** on his 78 M5–M30 trend continuation trades, 1.30's hours would have alerted 47 at +0.36R. 1.31's volatility filter would have alerted 29 at −0.38R.
  - **The code** is 1.30's, unchanged apart from the version.
- **1.31's alerts:** it ran on FTMO from about 05:22 UAE and sent 6 alerts (M15 at 03:30 MT5). They stay in the alert log and Ledger.

### 1.31 (2026-11-06)
- **A volatility filter instead of alert hours** (Galib's request). A BUY / SELL notifies only when both of the pair's currencies read above 1.00 in FXVolIndex 1.04 (`FXV_C_<CCY>`: each currency's last hour against normal for that hour, the WHO'S MOVING box's figure), compared at 2 decimals.
  - **Without FXVolIndex,** no alerts: it is handled like a missing list (`wait`, then `off` and `PAUSED` after a minute, with one popup).
  - **New inputs:** "Alert only when both currencies are busier than normal" (`InpVolFilter`, on). `InpVolAbove` (1.0) keeps its name with this new meaning.
- **Quiet hours:** no alerts for candles closing from 22:00 to 02:00 MT5 time, every day (`InpQuietHours`, `InpQuietFrom`, `InpQuietTo`). It is the only time rule left.
- **Removed:**
  - the London window (07:00–15:00 London), Mondays off and busy days, with their nine inputs;
  - `WindowOn`, `NextWindow`, `InAlertWindow`, `WindowState`, `MondayOff`, `VolBusy` and their helpers.

  Mondays alert and reach the alert log and Ledger again.
- **No delay:** a signal waits until FXVolIndex has read the bar its candle closed on (`FXV_UPTO`, at most 10 s), and FXVolIndex now recalculates 1 s into each bar. Alerts still come about 2–3 s after the close.
- **Panel:**
  - a `V` column (`●` both currencies busy, `·` not, `?` no reading); D / C / F moved one character left, so rows stay 70 characters;
  - the info line shows the busy currencies, `quiet till 02:00 MT5 · 04:00 PC` or `NO FXVOLINDEX`;
  - blocked signals are grey;
  - `+ vol` on the lists line.
- **Alerts:** the popup names both figures (`EUR 1.32x, USD 1.15x`), the push `vol 1.32/1.15`. The Experts log marks blocked signals `(no alert: USD not busy)`.
- **Replay** (15 Sep – 30 Oct, Both, both lists):
  - 10.6 alerts a day Monday to Friday (95% range 7.2–14.1, n=35 days);
  - 10.5 Tuesday to Friday, against 1.30's 11.8;
  - 1.31 keeps 42% of 1.30's alerts.
- **Galib's trades:** 24 of his 78 FX trades from 16–29 Oct had both currencies above 1.0 at entry.
- **The forward test splits here;** the setup rules are unchanged.

### 1.30 (2026-11-06)
- **Pairs in alphabetical order** (Galib's request): the grid's rows run AUDCAD to USDJPY instead of the majors first. The new input "Pairs in alphabetical order" (`InpSortPairs`, on) sorts whatever the pairs input lists, so charts that saved the old order sort too; off keeps the order listed.
- The signal rules, alert hours and the alert log are unchanged.

### 1.29 (2026-11-05)
- **A quiet hour ends the busy day** (Galib's request): after 15:00 London, busy-day alerts stop for the rest of the day after the first full hour whose own reading (its bar in FXVolIndex's Last 12h strip) is 1.0 or below, even if later hours are busy. Today must still be above 1.0. An hour counts once it has finished, so 15:00–16:00 depends on Today alone.
- **Needs FXVolIndex 1.02**, which publishes its finished hours. With 1.01 the hours are missing: only Today decides, as in 1.28, and busy-part alerts come 10 s after the close.
- **On the hour:** in the busy part, a candle closing as an hour ends waits up to 10 s for FXVolIndex to read that hour (it does 5 s in), so those alerts come about 6 s after the close. Other candles and the London part aren't held.
- **Panel:** `cooled off: quiet till 11:00` once an hour was quiet; the info tooltip lists each hour's reading since 15:00 London.
- **Replay, Tuesday to Friday, 15 Sep–30 Oct (n=28 days, direction Both, both lists):** busy days add 0.6 alerts a day (95% range 0.1–1.2) instead of 1.3, so 11.8 in all (95% range 9.2–14.5). 17 of 1.28's 35 busy-day alerts remain, on 6 days. A quiet hour ended 7 of the 14 days that were busy at 15:00 London.
- **Checked** with the JavaScript copy of the window at 30 times: 1.28's 21 and 9 for the stop (an hour above, below and at exactly 1.00, before and after it finishes, a quiet hour before 15:00 London, the next day, Friday, UK summer time).
- The signal rules and the alert log's columns are unchanged.

### 1.28 (2026-11-05)
- **Busy days** (Galib's request; "Busy days: after that, carry on...", on): after 15:00 London, alerts carry on until 2 hours before the New York close (15:00 New York) while FXVolIndex's Today is above 1.0. In UAE time that's to 00:00 now and 23:00 while the US is on summer time. On other days they stop at 15:00 London, as before.
- **How it knows:** FXVolIndex 1.01 publishes Today as `FXV_TODAY` / `FXV_TIME`; the scanner reads them every scan, with the lists' 30 s heartbeat rule, and checks them at each alert. Without a live FXVolIndex in the same terminal, nothing changes from 1.27.
- **New inputs:** `InpVolExtend` (on), `InpVolAbove` (1.0), `InpNyClose` (17:00 New York time, US daylight saving followed), `InpNyStopBefore` (120).
- **Panel:** `alerts till 19:00 (busy: 00:00)` during the window, then `busy day: alerts till 00:00` or `not busy: quiet till 11:00` (`no FXVolIndex` / `no vol reading`). The info tooltip gives Today's figure.
- **Replay, Tuesday to Friday, 15 Sep–30 Oct (n=28 days, direction Both, both lists):** 1.3 more alerts a day (95% range 0.4–2.3), 12.4 in all (95% range 9.7–15.2) instead of 11.2. The 35 extra alerts came on 8 days; Today was above 1.0 at 15:00 London on 14 of the 28 days. Without the Today rule those hours would add 4.1 a day.
- **Checked** with a JavaScript copy of the window at 21 times from 27 Oct 2026 to 30 Mar 2027, across the UK and US clock changes, with FXVolIndex busy, not busy, missing and without a reading.
- The signal rules and the alert log's columns are unchanged. Busy-day alerts go to the alert log and Ledger like any other.

### 1.27 (2026-11-05)
- **Alerts start an hour before the London open** (Galib's request): "Start alerts this many minutes before the London open" defaults to 60 instead of 120, so the window is 07:00–15:00 London. In UAE time that's 11:00–19:00 now and 10:00–18:00 in UK summer time. 1.22 had the same start; 1.23–1.26 started at 06:00.
- **Charts pick it up on reload:** the input was renamed `InpStartMinutes` (was `InpStartBefore`), as 1.26 did for the direction, so a chart's saved 120 no longer applies. A value set by hand goes back to 60 too. 1.26's rename worked: the FTMO chart saved Both after reloading.
- **Panel:** `quiet till 11:00` before the window, `quiet till Tue 11:00` from Friday's close and all through Monday.
- **Replay, Tuesday to Friday, 15 Sep–30 Oct (n=28 days, direction Both):** 11.2 alerts a day (95% range 8.6–13.9) instead of 12.0 (95% range 9.4–14.8). In the real alert logs (26 Oct–4 Nov), 8 of 102 alerts came between 06:00 and 07:00 London.
- **Galib's trades:** of the 70 from 16 to 29 October, 30 were entered before 07:00 London, 4 more than before 06:00; those would get no alert now.
- **Checked** with the JavaScript copy of the window at 13 times from 8 Nov 2026 to 30 Mar 2027, across the UK clock change, with Mondays on and off.
- The signal rules and the alert log's columns are unchanged.

### 1.26 (2026-11-01)
- **"BUY / SELL direction from" now defaults to Both must agree** (Galib's choice): a BUY needs the close above the day's PP and the 20 SMA higher than 5 candles ago; a SELL is the mirror. Daily bias alone was the default from 1.02 to 1.25 and stays an option.
- **Charts pick it up on reload:** the input was renamed `InpDirFrom` (was `InpDirRule`), so a chart's saved Daily bias no longer applies. A chart set by hand to another rule goes to Both too.
- **Panel:** cells with no setup show ▲ / ▼ / ─ instead of `·`. `─` means the daily bias and the slope disagree on that timeframe, so no signal can come. `touch` shows only where they agree.
- **Alerts:** popups and pushes read `above PP, SMA rising`. The alert log's columns are unchanged.
- **Fix:** with Both, the cell tooltip put the PP's price after the slope (`below PP, SMA falling 1.16600`). It now reads `below PP 1.16600, SMA falling`.
- **Replay, Tuesday to Friday, 15 Sep–30 Oct (n=28 days):** 12.0 alerts a day (95% range 9.4–14.8) instead of 14.9 (95% range 11.8–18.1). A day ranged from 1 to 29 alerts. Checked against real alerts: on 26–30 Oct the Daily bias replay gave 49 alerts against 52 real ones, 46 of them the same.
- **Galib's 37 trades:** Both loses one, NZDCAD M12 SELL of 19 Oct, which the lists already blocked. The same 23 still alert. Of the 91 logged alerts, Both would have removed 22.
- **The forward test splits here:** alerts logged before 1.26 used the daily bias alone.

### 1.25 (2026-11-01)
- **No alerts on Mondays** (Galib's request): "No alerts on Mondays" (`InpNoMonday`), on by default. On a Monday in London time there is no popup, push or alert-log line, so Ledger doesn't record that day's setups. They don't fire on Tuesday either. "Alerts paused / resumed" is silent that day too.
- **Still on:** the grid, tooltips, Experts log and Ledger heartbeat. A trade placed on a Monday is still recorded by Ledger as a trade.
- **Panel:** `quiet till Tue 10:00` from Friday's close and all through Monday.
- **Past records stay:** Ledger keeps the setups it has, including 15 from Monday 26 October (22 alerts in the log).
- **Checked** with a JavaScript copy of the window logic at 17 times from 1 Nov 2026 to 30 Mar 2027, across the UK clock change and with the setting off.
- A chart must reload the scanner to get 1.25.

### 1.24 (2026-11-01)
- **Trendline break** (Galib's request): the panel and every alert now say whether the pattern closed through a trendline, and whether the break is weak or strong. The rule comes from the hand-drawn lines on his 112 Ledger screenshots: against the trade, from the swing's wick tip, as steep as it can be with every close on the far side and up to 2 wicks through.
  - **Panel:** `BUY+` strong, `BUY~` weak, `BUY` no break, with a new legend. The tooltip names the line's start, so it can be found on the chart.
  - **Popup:** `... | trendline STRONG | ...`, `trendline weak` or `no trendline break`. **Push:** `TL strong`, `TL weak` or `no TL`. The Experts log says the same.
- **"Alert only when the pattern broke a trendline"** (`InpTlOnly`), off by default, so the same signals alert as in 1.23. On, a signal with no break gets no popup, push or log line, and its cell turns grey.
- **Tested on his lines:** a break on the same candle on 23 of 29 lines from 15–23 Oct, used to choose the settings, and 30 of 35 from 26–30 Oct, checked once. It fires on 42% of engulfing candles.
- **On the 91 alerts in the log (26–30 Oct):** 60% strong, 21% weak, 19% none, so the setting would have removed 17. Strong doesn't show better what-if R than weak (n=53, +0.002R, range −0.344 to +0.359; n=31, +0.041R, range −0.394 to +0.482). No break is not enough data (n=15).
- The alert log's columns are unchanged, and a chart must reload the scanner to get 1.24.

### 1.23 (2026-10-29)
- **Alerts start two hours before the London open** (Galib's request): "Start alerts this many minutes before the London open" (`InpStartBefore`) defaults to 120 instead of 60, so the window is 06:00–15:00 London time.
  - **In UAE time:** 10:00–19:00 while the UK is on winter time (now, until 28 March 2027), 09:00–18:00 in UK summer time.
  - **Checked** with the JavaScript copy of the window: on 29 Oct `quiet till 10:00` at 09:30 and `alerts till 19:00` at 10:00; after Friday 30 Oct `quiet till Mon 10:00`; on 29 Mar 2027 09:00–18:00.
- **Replay** (15–23 Oct, UK summer time, so 09:00–18:00 UAE): "Both lists" 15.1 alerts a day (14.0 with 1.22's 07:00 start, 23.4 with 1.21's Tokyo open), "Either list" 28.6.
- **Galib's trades:** 26 of the 70 in Ledger since 16 Oct were entered before 06:00 London (1.22: 30 before 07:00). None were after 15:00 London.
- Charts that saved 1.22's 60 keep it until the input is changed or the indicator re-added.

### 1.22 (2026-10-29)
- **Alerts start an hour before the London open** (Galib's request), at 07:00 London time instead of the Tokyo open (09:00 Tokyo). They still end an hour before the London close (15:00 London, 1.17).
  - **In UAE time:** 11:00–19:00 while the UK is on winter time (now, until 28 March 2027), 10:00–18:00 in UK summer time. Daylight saving is followed, as before.
  - **Inputs:** new "London open" (`InpLondonOpen`, 08:00 London) and "Start alerts this many minutes before the London open" (`InpStartBefore`, 60); "Tokyo open" is gone.
  - **Checked** with the JavaScript copy of the window: on 29 Oct `quiet till 11:00` at 10:00 and `alerts till 19:00` at 14:00; after Friday 30 Oct `quiet till Mon 11:00`; on 29 Mar 2027 10:00–18:00.
- **Replay** (15–23 Oct, UK summer time, so 10:00–18:00 UAE): "Both lists" alerts 23.4 → 14.0 a day, "Either list" 42.8 → 26.2.
- **Galib's trades:** 30 of the 70 in Ledger since 16 Oct were entered before 07:00 London; those would get no alert now. None were after 15:00 London.
- Alerts, the log and the Ledger link are otherwise unchanged. Charts keep the old window until MT5 reloads the indicator.
- Rolled back to 1.21 and restored the same day (Galib's choice), unchanged.

### 1.21 (2026-10-28)
- **Ledger link** (Galib's request: the scanner and Ledger talk to each other constantly). A heartbeat for Ledger every 10 s and right after each alert, `Common\Files\SmaEngulfScanner\<trade server>_scanner.json` (version, terminal, last alert, alert log on). Ledger's own heartbeat, `ledger.txt` (Ledger 1.10+), is read back every 10 s.
- **The info line** ends with Ledger's state: `Ledger OK`, or in the warning colour `LEDGER OFF` (no word from Ledger for a minute), `LEDGER BEHIND` (the last alert isn't in Ledger after 30 s) or `RESTART MT5` (Ledger found a newer scanner installed than the one running). The tooltip says what to do.
- **Why:** on 27 Oct Fusion's MT5 kept running the copy it loaded before 1.20 was deployed, so that day's 46 alerts went to the old `FusionMarkets-Demo.csv` and neither side noticed. Ledger 1.10 reads that file's alerts too.
- New input `InpLedgerLink` (on). Alerts themselves are unchanged.
- The design notes no longer name the Fusion account number.

### 1.20 (2026-10-27)
- **The CSV holds only alerts now** (Galib's request: Ledger will record each alert as an accepted or rejected trade, built in Ledger). New file `Common\Files\SmaEngulfScanner\<trade server>_alerts.csv` (`LogAlert`, was `LogSignal`).
  - **Columns:** `alert_id` (`PAIR-TF-yyyymmddhhmm`, candle open in UTC), `alert_utc`, `alert_pc`, `candle_open_utc`, then the signal's columns as before without `fate`.
  - **UTC** comes from the server's offset at the moment, so it stays right across the broker's 1 November clock change.
- **The 1.13–1.19 file** (`FusionMarkets-Demo.csv`, every signal with its fate) was archived as `FusionMarkets-Demo_all_signals_26-27Oct.csv`; its 22 alerts of 26 Oct were converted into the new file.
- Alerts themselves are unchanged.

### 1.19 (2026-10-27)
- **The engulfed candle may be either colour again** (Galib's choice): `EB_PrevOppColor` back off by default, as in CandleSetups and 1.00–1.17. 1.18's rule lost the EURCAD M6 SELL of 23 Oct (+2.65 R); no other timeframe (M4–M30) gave a SELL in the hour before that entry. The rule stays an input.
- **Replay:** back to 1.17's: 24 / 27 of Galib's 37 trades; about 28 "Both lists" alerts a day in his hours (13–23 Oct).
- Charts that ran 1.18 keep its saved setting until the input is changed or the indicator re-added.

### 1.18 (2026-10-27)
- **The engulfed candle must be the opposite colour** (Galib's strict requirement): a bearish engulfing must engulf a bullish candle, a bullish engulfing a bearish one. `EB_PrevOppColor` is now on by default (CandleSetups' default stays off). The 3- / 4-candle engulfing already required it of its first candle.
- **Replay (13–23 Oct):**
  - **Galib's trades:** 22 on the entry candle, 25 within 2 (was 24 / 27). It drops EURCAD M6 SELL on 23 Oct (+2.65 R; it engulfed a bearish candle) and EURNZD M3 SELL on 20 Oct (−1 R; M3 isn't scanned).
  - **Signals:** 150 → 104 a day with the lists ignored.
  - **Alerts:** "Both lists" in the alert hours 28 → 19 a day.
- Charts keep the saved setting until the input is changed or the indicator re-added.

### 1.17 (2026-10-26)
- **Alerts end an hour before the London close** (Galib's rule: no new trades in London's last hour). New input `InpStopBefore` (60 minutes) moves the alert window's end from 16:00 to 15:00 London time, daylight saving still followed. In UAE time: 19:00 in UK winter time (now), 18:00 in UK summer time.
  - **Why:** on 26 Oct, the day after the UK clocks went back, alerts came until 19:36 UAE, because the London close had moved to 20:00 UAE.
  - **Checked:** with the JavaScript copy of the window: till 19:00 on 26 Oct, till 18:00 on 29 Mar 2027.
  - **Replay (12–23 Oct, summer time):** the hour removed held about 1.4 "Both lists" alerts a day, and none of Galib's trades.

### 1.16 (2026-10-26)
- **Alert limit 15 s** (Galib's choice; `InpAlertWithin` default, was 60): no popup or push more than 15 seconds after the candle close; later signals are logged as `late`.
- The scanner scans every second for the first 15 s of each minute (`CLOSE_SECONDS`, was 10), so a candle whose next first price arrives within about 10 s is still decided in time.
- Charts keep the saved 60 until the input is changed or the indicator re-added.

### 1.15 (2026-10-26)
- **No alert more than a minute after the candle close** (Galib's choice; he enters at the next candle's open). With `InpAlertWithin` (60 s; 0 = no limit), a signal allowed later is recorded as alerted and logged with the new fate `late`, without a popup or push.
  - It covers a pair that joins the lists after the close (CADCHF M10 / M12 alerted 3–5 minutes late on 26 Oct) and a scanner that has just started or woken.

### 1.14 (2026-10-26)
- **Alerts as soon as the candle closes, with the lists of that moment** (Galib's request):
  - **Timer:** a 1-second timer. The scanner scans every second in the first 10 seconds of each minute (`CloseSeconds`), otherwise every `InpRescanSeconds` as before.
  - **Fresh lists:** a new signal is decided only once CSM's and FMM's lists have been updated after the scanner first saw its candle closed (`ListsUpdatedSince`, `Cell.seenAt`).
- **Measured before (26 Oct, forward-test log):** signals were logged 0–6 s after the close, and the pushes left MT5 1–2 s later.
  - On the hour the lists could be the hour before's: EURCHF M30 alerted at 08:00:00 as "CSM buy, FMM up", and both had dropped it by 08:00:05.
  - Alerts that came minutes late were pairs joining the lists after the close (CADCHF M10 / M12 at 15:15:32), which still alert while the candle is fresh; that is unchanged.
- **Needs** CurrencyStrengthMatrix 2.93 and FxMomentumMatrix 1.11, which recalc every second as candles close. With older builds it waits up to their 5 s.

### 1.13 (2026-10-25)
- **Forward-test log** (Galib tests the system forward only; it's discretionary): with `InpLogSignals` (on), every new BUY / SELL on the last closed candle is written to `Common\Files\SmaEngulfScanner\<trade server>.csv`, alerted or not (`LogSignal`).
  - **Columns:** PC time, the candle's server open time, pair, symbol, timeframe, side, trigger, close / high / low, close %, SMA, M30 EMA, stochastic, PP, CSM / FMM values, fate and list mode.
  - **Fates:** `alert`, `quiet hours`, `not on the lists`, `start-up` or `alerts off`.
- `CheckNew` now returns what became of a new signal (the log's fate); alerts themselves are unchanged.

### 1.12 (2026-10-25)
- **Default list mode is now "Both lists"** (Galib's choice; it was "Either list"). A BUY / SELL alerts only when CurrencyStrengthMatrix and FxMomentumMatrix_H1 both list the pair that way. With either one not running, alerts pause.
- **Replay (12–23 Oct, 1.11 rules):** 44 alerts a day instead of 78, and 29 instead of 48 inside the alert window.
  - Of the 27 of Galib's trades the scanner catches, it keeps 23.
  - On the 4 it drops, FMM's value was 0.37–0.45, under its 0.5 gate. In Ledger they were 3 losers and one +0.46 R.
- **Charts that already run the scanner keep their saved setting.** Set "Alert only for pairs listed by" to Both in the indicator's inputs, or remove and re-add it.

### 1.11 (2026-10-25)
- **EMA filter** (Galib's filter: he uses the 200 EMA on the M30 chart): with `InpEmaFilter` (on, new "EMA filter" group), a BUY's trigger must close above the M30 EMA 200 and a SELL's below it; on it fails.
  - **The line:** MT5's Moving Average (200, Exponential, Close), the white line in both LTF templates, on `InpEmaTf` (M30); `InpEmaPeriod` sets the period.
  - **Computed here** from the last 1,000 closed M30 bars, recomputed when an M30 bar closes (`UpdateEma`), seeded as MT5 seeds its EMA.
  - **At the close:** the EMA is the one the M30 chart shows when the trigger closes, the forming M30 bar's at that close (`EmaAt`, `EmaSideOk`).
  - **Panel:** `touch` needs the forming candle on the trade side too. The `D` mark is grey while the bid is on the other side of the EMA from the bias, and its tooltip gives the EMA. Signal tooltips give the EMA at the close.
  - **Loading:** a pair whose M30 bars are still loading is pending and gives no signals.
- **Replay (12–23 Oct, 9.5 trading days; the cache window moved a day since 1.10's run):**
  - All 37 of Galib's entry candles closed on the trade side of the M30 EMA 200: still 24 on the entry candle, 27 within 2.
  - Signals with the lists ignored: 184 → 153 a day (−17%).
  - "Either list" alerts: 80 → 78 a day; "Both" unchanged at 44; inside the alert window 50 → 48. The lists already hold back most of what the EMA removes.
  - The docs' replay table is rerun on this window for every version.

### 1.10 (2026-10-24)
- **Fix: false "alerts paused / resumed" after the PC wakes.** On Saturday 24 October the PC woke at 02:50 and 07:46 UAE, and each time the scanner popped up "alerts paused, no list from CurrencyStrengthMatrix and FxMomentumMatrix_H1" and, 4 s later, "alerts resumed". CSM's and FMM's last updates were hours old until their timers ran again, and the scanner's ran first.
  - Now a list that stops updating shows `wait` and gets a minute (`LIST_GRACE`) to come back before it's `off`; the notice comes only when what the mode needs is off (`ListState`, `ListsPaused`).
  - A gap of over a minute in the scanner's own reading (PC asleep, terminal frozen) restarts that minute.
  - While a list waits, its pairs' alerts wait too, rather than going out on values that may be hours old. A signal still on the last closed candle alerts once the list is back.
  - The start-up grace (`PAUSE_GRACE`, 60 s after loading) is replaced by the same minute.
- **No alerts at the weekend** (Galib's request): the alert window runs Monday to Friday, from Monday's Tokyo open to Friday's London close (`WindowDay`, `NextWindow`). BUY / SELL alerts couldn't fire at the weekend anyway (Friday's candles are never fresh), but the paused / resumed notice could be pushed on Saturday or Sunday between 04:00 and 19:00 UAE.
  - After Friday's London close the info line shows `quiet till Mon 04:00`; its tooltip names the current or next window (`next Mon 04:00-20:00`).
- No change to signals, so the replay counts are 1.09's.

### 1.09 (2026-10-24)
- **Pivot stop** (Galib's rule: patterns shouldn't fire once the day has hit R3 or S3): with `InpPivotStop` (on, new "Daily pivots" group), a trigger is no signal if its day's high had reached R3 or its low S3 by the trigger's close. Either level stops both directions until the next (server) day.
  - **Levels:** DailyPivots' Fibonacci R3 / S3, PP ± 1.000 × the day before's range, rounded to the digits as DailyPivotHit.mqh (`DayR3S3`).
  - **Per trigger:** `PivotExtremeHit` reads the timeframe's highs / lows from the day's open to the trigger, so signals from before the hit stay.
  - **Panel:** once today reached one, the `D` mark is grey, `touch` doesn't show, and the tooltips give R3 / S3 and say no new signals until tomorrow.
- **Replay (13–23 Oct):**
  - R3 or S3 was reached on 38% of pair-days (86 of 224, 13–22 Oct).
  - Signals fall from 224 to 183 a day with the lists ignored; "Either list" from 113 to 78; "Both" from 69 to 43; inside the alert window from 68 to 49.
  - Galib's 37 trades: unchanged at 24 on the entry candle, 27 within 2; none came after its day reached R3 / S3.

### 1.08 (2026-10-24)
- **Alert window** (Galib's request: he stops looking for trades from the London close to the next Asian open):
  - popups and pushes only go out from the Tokyo open (`InpTokyoOpen`, 09:00 Tokyo time) to the London close (`InpLondonClose`, 16:00 London time); `InpAlertWindow` turns it off.
  - Each end follows its city's clocks (IndexSessions' `ZoneOffsetSec`), worked out in GMT from the PC's clock, so the broker's DST switch doesn't move it. In UAE time: 04:00–19:00 now, 04:00–20:00 from 26 October.
  - Outside it the grid and log still show every signal. Signals there are recorded as alerted, so nothing fires when the window opens. The "alerts paused" notice isn't pushed then.
  - The info line shows `alerts till 19:00` / `quiet till 04:00` (PC clock).
- **Replay (13–23 Oct, "Either list"):** 68 of 113 alerts a day fall inside the window, and all 37 of Galib's trades.

### 1.07 (2026-10-24)
- **3- and 4-candle engulfing** (Galib's definition): for a SELL, a bullish candle, then 1 or 2 indecision candles, then a bearish candle that engulfs the bullish one; mirror for a BUY.
  - **Indecision candles:** CandleSetups' pin bars and hanging men (ported from its `Detect()` with its input names), either way.
  - **Pin bars:** need their tip just beyond the last 5 candles (`PB_ClearPips` 0; CandleSetups: 10).
  - **Engulfing:** CandleSetups' rule, measured against the first candle (`TriggerAt`, `EngulfOf`, `IndecisionAt`).
  - **Inputs:** `InpMaxMiddle` (2) and CandleSetups' `PB_*` / `HM_*` settings.
- **Bollinger rule** (Galib's rule): a trigger that touches the middle band and the upper or lower band (20, 2, as MT5's Bollinger Bands) is invalid (`BandInvalid`). Inputs `InpBandRule`, `InpBandDev`.
- **Windows:** with a 3- / 4-candle pattern, the SMA touch and the stochastic may be anywhere from the engulfed candle to the trigger.
- **Clarified, unchanged:** a SELL's trigger closes below the 20 SMA and a BUY's above it (`InpCloseTrendSide`, on since 1.00).
- **Replay on the 37 trades:** still 24 on the entry candle and 27 within 2 candles.
  - The Bollinger rule rejected none of them and cut signals by about 12% (252 → 224 a day, 13–23 Oct, lists ignored).
  - The 3- / 4-candle engulfing added about 1 signal a day and none of the trades.
  - *Corrected 24 Oct:* first published as 285 → 254; the per-day counts had used 7.5 trading days instead of 8.5.
- **Alert rate with the lists** (docs only, 24 Oct): CSM's and FMM's lists replayed at every signal (`research/ses_test/ses_lists.js`, checked against Galib's screenshots to 0.01):
  - "Either list" lets through about 113 alerts a day across 28 pairs × M5–M30 (M5 33, M6 28, M10 17, M12 13, M15 10, M20 8, M30 5);
  - "Both lists" lets through about 69;
  - the lists agree with all 37 of Galib's trades (FMM with 32).

### 1.06 (2026-10-23)
- **Close rule** (Galib's rule): the trigger must close at or beyond the 78.6% fib level of its own range. For a BUY that's measured from its low to its high (close ≥ low + 0.786 × range); for a SELL from its high to its low. New input "Trigger must close at or beyond this fib % of its own range" (78.6; 0 = off).
- Tooltips and the log show where the trigger closed (`closed at 91% of its range`).
- **Replay on the 37 trades:**
  - signals on the entry candle for 24 (1.05: 26) and within 2 candles for 27 (1.05: 29);
  - the two dropped trades closed at 72% (EURUSD M15) and 77% (USDCAD M30) of their range;
  - signals per day fall by about 22% (324 → 252, 28 pairs × M5–M30, lists ignored, 13–23 Oct). MT5 had trimmed the M5 / M6 caches, so the earlier 1–23 Oct counts aren't comparable. *Corrected 24 Oct* from 367 → 285, which used 7.5 trading days instead of 8.5.
- Design doc: the rule, input, replay table (rerun on 13–23 Oct for every version) and test step are written up.

### 1.05 (2026-10-23)
- **A click opens the template of the list the setup is on** (Galib's request; CSM and FMM use different templates):
  - CSM's `regular currency pair ltf (clean)` when CSM lists the pair in the cell's direction, also when FMM does too (Galib's choice);
  - FMM's `regular currency pair ltf fx (clean)` when only FMM does;
  - `InpTemplate` (also FMM's, Galib's choice) when neither does, or in "All pairs" mode.
- **Direction and lists used:** the signal's, else the cell's direction, else today's bias. Only the lists the alert mode uses count.
- **New inputs** `InpTemplateCsm` / `InpTemplateFmm`. Cell tooltips name the template a click will use.
- **Fix:** the BUY / SELL tooltip ended with a doubled full stop.

### 1.04 (2026-10-23)
- **Phone notifications** (Galib's request): every BUY / SELL alert also goes to the MT5 app on his phone through the MetaQuotes ID set in the terminal (Tools > Options > Notifications). "Push to your phone" is now on by default.
  - **One short line per signal:** `EURUSD M15 BUY (above PP, sto 14, CSM+FMM)`. The "alerts paused / resumed" notices go out too.
  - **Queued to MT5's limits** (10 pushes a minute, 255 characters), packing several lines per push. Nothing is cut off; a "too frequent" answer is retried. Before, a scan's signals went in one push, cut at 255 characters.
  - **If MT5 isn't set up** (notifications off, or no MetaQuotes ID): one popup with the fix, and `PUSH NOT SET UP` in amber on the info line. Otherwise the info line shows `push on`.
- **Saved inputs:** charts that already run the scanner keep push off; remove and re-add it, or turn "Push to your phone" on.

### 1.03 (2026-10-23)
- **Touch tolerance** (Galib's choice): price within 0.15 ATR(14) of the 20 SMA now counts as a touch. New input "Touch counts within this many ATR(14) of the SMA" (0 = must reach it). On Galib's trades, 4 of 37 had turned 0.1–0.7 pips before the middle band.
- **The stochastic stays strict** at 80 / 20 (Galib's choice), although 6 of the trades missed it by 0.2–5.5 points.
- **Outside bars are off by default** (Galib's choice): on his trades they added no trade and about 11 signals a day. "Outside bars count as triggers too" turns them back on.
- **Replay on the 37 trades:** signals on the candle before the entry for 26 (1.02: 23) and within 2 candles for 29 (1.02: 26). The upper bound of signals per day across 28 pairs × M5–M30 is 283 (1.02: 276).
- **Charts that already run 1.02** keep outside bars on (saved input); remove and re-add the indicator to get the new defaults.

### 1.02 (2026-10-23)
- **Direction from the daily bias** (Galib's choice after reviewing his 37 Ledger "trend continuation" trades from 16–23 Oct, all of which followed it):
  - a BUY needs the trigger candle to close above its day's PP, DailyPivots' rule ((H + L + C) / 3 of the day before); a SELL needs a close below it.
  - The 20 SMA's slope (1.00–1.01's trend) is now optional. New input "BUY / SELL direction from": Daily bias (default) / SMA slope / Both.
- **Outside bars are triggers too:** CandleSetups' Original outside-bar rule, in the trade's direction. New input "Outside bars count as triggers too" (on). `EngulfAt` became `PatternsAt`, which returns engulfing and outside-bar bits.
- **Panel:**
  - a new `D` column shows today's bias from the bid, as DailyPivots shows it, with the PP in the tooltip;
  - with the daily bias, cells with no setup show `·` instead of the SMA slope arrows;
  - rows are 70 characters with 7 timeframes.
- **Alerts and the log** name the trigger (`engulfing`, `outside bar`, `engulfing + outside bar`) and the direction (`above PP` / `below PP`, or the SMA slope).
- **Tested on Galib's trades** (Fusion's MT5 cache files, `research/ses_test/`, not in git):
  - 1.02 signals on the candle before the entry for 23 of 37 trades and within 2 candles for 26; 1.01 managed 22 and 25.
  - Most misses were near-misses (the SMA missed by under a pip, the stochastic 1–2 points short of 80 / 20). Tolerances that would catch more are in the docs, not in the defaults.
- Inputs: the "SMA setup" group is now "Setup"; input variable names are unchanged.

### 1.01 (2026-10-23)
- **Stochastic filter** (Galib's request): a BUY now also needs StochDivergence's blue line (Sto Main, 5,3,3) below 20 on the engulfing candle or one of the 2 before it. A SELL needs it above 80.
  - The line is recomputed with StochDivergence's formula (`EvalCell`, `StochReached`), so StochDivergence doesn't need to be on a chart.
  - Engulfings that fail only this rule aren't shown (Galib's choice).
- `touch` now also needs the stochastic beyond its level, so it still means "an engulfing now would signal".
- New inputs (group "Stochastic filter"): on / off, %K 5, slowing 3, levels 80 / 20, candles 3.
- **Display:** the header shows `+ STO 20/80`. Alerts and the log add the line's low / high (`stoch 14`), and cell tooltips add its value.

### 1.00 (2026-10-23)
- **New indicator** for pullback entries on the 28 FX pairs (Galib's request): a grid of pair × timeframe. Each cell shows one of:
  - the 20 SMA trend (its slope);
  - `touch`: price at the SMA, in the trend;
  - BUY / SELL: an engulfing in the trend after price touched the SMA.
- **Rules,** all chosen by Galib:
  - **Trend:** the SMA is higher / lower than 5 candles ago.
  - **Touch:** the engulfing candle or one of the 2 before reached the SMA.
  - **Close:** the engulfing closes on the trend side of the SMA.
- **Timeframes:** M5, M6, M10, M12, M15, M20 and M30 are on by default. Every timeframe from M1 to W1 has an input.
- **Engulfing:** CandleSetups 3.10's rule (separate repo), ported with its input names and defaults. The exception is `EB_SkipIfOutside`, which is off: an engulfing that is also an outside bar counts.
- **List mode** (default: either list): a BUY / SELL alerts only when CurrencyStrengthMatrix's POTENTIAL TRADES or FxMomentumMatrix_H1's UPTRENDS / DOWNTRENDS has the pair that way. The lists are read from global variables the two publish (CSM 2.92, FMM 1.07). When no list is available, alerts pause with one popup.
- **Alerts:** TrendPatternScanner's rules (fresh candle only, no repeats after a reload), popup on, push off.
- **Panel:** click a cell to open that chart with `regular currency pair ltf fx (clean)`. The panel fits the chart's height and scrolls.
- Details: [docs/SmaEngulfScanner.md](docs/SmaEngulfScanner.md).

## FxMomentumMatrix (H1 and HTF)

`FxMomentumMatrix_H1.mq5` and, since 1.08, `FxMomentumMatrix_HTF.mq5`, with their code in `Include/FxMomentumMatrix.mqh` and one version number. 1.00–1.05 also had `FxMomentumMatrix_M30.mq5`, which shared that include and the version number.

### 1.17 (2026-12-09)
- **`FxMomentumMatrix_H1.mq5` switched to `M15 + H1` (Galib's request):** changes the default blend from `65% H1 + 35% H2` to **`65% M15 + 35% H1`** (matching IMM's faster intraday timeframe speed while CSM stays on `H1 + H4`). Cuts CSM/FMM agreement overlap from `67.9%` to `43.6%` on Fusion's 2026 bars while keeping London/NY average list size at `9.7/28`.
- **Panel title & preserved links:** `FMM_VERSION` changed from `"H1"` to `"M15"` so the panel reads `FX MOMENTUM M15` (`M15+H1 · LR14 · ATR14`). The filename (`FxMomentumMatrix_H1.mq5`), object prefix (`FMMH1_`), and published globals (`FMMH1_L_<PAIR>`, `FMMH1_L_TIME`) stay unchanged so saved charts and SmaEngulfScanner stay linked.
- **Inputs renamed (`InpPrimTF`, `InpConfTF`):** replacing `InpTimeframe` / `InpConfirmTF` lets attached charts automatically pick up `M15 + H1` instead of keeping saved `H1 + H2`.
- **Stretch thresholds checked on Fusion 2026 M15+H1 (`|VALUE| >= 0.5`, `ADX >= 23`, `n = 44,980`):** M15 stretch median is `2.94` ATR and p95 is `5.36` ATR, matching the existing `InpStretchEarly = 3.0` and `InpStretchMax = 5.5`.

### 1.16 (2026-11-19)
- **USDMXN and EURMXN again** (Galib's request), after XAGUSD in `FMM_EXTRA` (= CurrencyStrengthExtra's `g_pairsX` = SmaEngulfScanner's `SES_EXTRA`), the ones the broker has: 41 rows on Fusion, 34 on FTMO (no EURMXN). They tested the same as the 28 in 1.13. No other row changes.

### 1.15 (2026-11-16)
- **XAGUSD (silver)** (Galib's request) joins `FMM_EXTRA` after the gold pairs, in both versions; the input reads "Add the SGD pairs, gold and XAGUSD (those the broker has)". Every other row and `FMMH1_L_<PAIR>` value is as before. Not tested on exports as the SGD / gold pairs were.

### 1.14 (2026-11-16)
- **The ZAR and MXN pairs removed** (Galib's request), in both versions: `FMM_EXTRA` is back to the SGD pairs and gold, and the input reads "Add the SGD pairs and gold (those the broker has)". Every other row and `FMMH1_L_<PAIR>` value is as before. `MAX_ROWS` stays 48.

### 1.13 (2026-11-14)
- **The ZAR and MXN pairs** (Galib's request): USDZAR, EURZAR, USDMXN and EURMXN join `FMM_EXTRA`, in both versions. The input is now "Add the SGD, gold, ZAR and MXN pairs (those the broker has)" (`InpExtraPairs`, on), so charts that already have FMM get them. Fusion has all four; FTMO USDZAR and USDMXN. A pair the broker lacks is left out, as before.
- **Row limit 40 → 48** (`MAX_ROWS`; `MAX_DISP` 52): the 28 + 14 extra pairs are 42.
- **Nothing else changes:** each pair is its own measure, so every other row and `FMMH1_L_<PAIR>` value is as before.
- **Tested on FxHistoryExport 1.30's export (docs only, same day):** settings unchanged, `fmm_extra.js` and `fmm_htf_long.js extra`. The ZAR and MXN pairs score as the 28 do:
  - **H1, November 2022 – October 2026:** label right ZAR pairs 76.5% (623 legs), MXN pairs 75.1% (663), the 28 75.0%; found 96% / 95% / 96%; wrong-way 4.1% / 4.8% / 4.7%. Every pair falls within the 28's range.
  - **HTF (H12 alone), February 2020 – October 2026:** ZAR 76.2%, MXN 72.5%, the 28 76.9%, on 71 and 75 legs.
  - **Null result as for the 28:** shuffled prices score about as well (H1: ZAR 76.0%, MXN 77.0%).

### 1.12 (2026-11-14)
- **The SGD pairs and gold** (Galib's request): AUDSGD, CHFSGD, EURSGD, GBPSGD, NZDSGD, SGDJPY, USDSGD, XAUUSD, XAUEUR and XAUAUD are added after the pair list, in both versions. New input "Add the SGD pairs and gold (those the broker has)" (on). Being a new input, it reaches charts that already have FMM; the saved pair list is left alone.
- **Only pairs the broker has:** an SGD or gold pair the broker lacks is left out (one Experts line names them), not counted under "without data". FTMO, for one, has only USDSGD and the three gold pairs.
- **Nothing else changes:** each pair is measured on its own move (no z-score), so the 28's values, sections and `FMMH1_L_<PAIR>` values are as before, and SmaEngulfScanner's built-in FMM list keeps matching. `PublishList` also writes the new pairs' names. Up to 38 rows (the limit is 40); the panel already scrolls.
- **Same results as the 28** with the H1 version's settings unchanged (`research/fmm_test/fmm_extra.js`, not in git; the same replay and measures as the 2022–2026 test, on the same months for both groups). The terminal's M15 history for these pairs starts only in January 2026 (NZDSGD and gold: July), so the test covers January–October 2026:
  - SGD pairs: found 94% (the 28: 95%), label right 72.9% (72.9%), wrong-way 4.4% (4.8%), rows labelled 28% (32%); 319 legs.
  - gold, July–October only: found 100% (93%), label right 70.0% (68.6%), wrong-way 6.0% (4.9%), labelled 36% (32%); 57 legs, too few for more than "about the same, a little busier". (The first run, from 27 July, had 72.7% (69.2%) on 51 legs.)
  - each new pair falls within the 28's pair-by-pair range, except EURSGD's found (84%, the 28: 86–98%).
  - **The same null result:** shuffled, trendless prices score as well for the new pairs (SGD 78.1%, gold 74.8% label right) as for the 28 (76.9%). The labels describe moves that have happened. They don't separate trends from noise for any of the pairs.
- **HTF version:** not tested on the new pairs. Their H12 history in the terminal is too short (SGD: 2026 only, about 6 legs a pair a year at that scale).
- **Retested on FxHistoryExport 1.20's export (docs only, same day):** the full test periods, both versions, settings unchanged. The new pairs still score as the 28 do:
  - **H1, November 2022 – October 2026:** found 96% for each group, label right 74.9% (SGD, 2,048 legs) and 74.6% (gold, 942) against 74.9% (the 28, 8,758). Wrong-way 4.1% / 5.3% / 4.7%. SGD stays quieter (29% of readings labelled against 32%), gold busier (35%). Year by year within about 2–4 points of the 28.
  - **HTF (H12 alone), February 2020 – October 2026:** found 92% / 92% / 93%, label right 75.8% (SGD, 253 legs), 80.1% (gold, 126) and 76.9% (the 28, 1,107). Gold: 73.0% in 2020–2022, 84.2% in 2023–2026 (its long rise).
  - **Pair by pair** every new pair falls within the 28's range on both versions, except EURSGD on H1 (found 90% against 93–98%).
  - **Null result again:** shuffled prices score as well or higher for every group on both versions.

### 1.11 (2026-10-26)
- **Recalcs every second in the first 5 seconds of each minute** (server time, `CloseSeconds`), as candles close, besides every `InpRefreshSec` (5) seconds.
  - SmaEngulfScanner 1.14 waits for the list's first update after a candle closes, so this gets its alert out within a second or two.
  - The alert is then judged with the new hour's list on the hour.
- Both versions; nothing on the panel changes.

### 1.10 (2026-10-24)
- **HTF version: no PIVOT column** (Galib's choice). Its rows end after STR, 50 characters instead of 56. It no longer computes the daily pivots or downloads D1 for them.
- **H1 version keeps PIVOT,** unchanged. A new define in each `.mq5`, `FMM_PIVOT` (H1 `true`, HTF `false`), switches the column in the shared include.

### 1.09 (2026-10-24)
- **HTF default is now H12 alone** (Galib's choice, after both settings passed on unseen 2020–2022 data): blend off, gate 0.75, ADX trending 23, EARLY 3.0, EXT 5.0. That is the test grid's own pick, with EXT from the same rule; nothing was re-tuned (`PROTOCOL.md` Amendment 7).
  - **Against 1.08's H12 + D1:** it labels about 4 days sooner and finds 93% of the trend legs against 85%, with label right 1 point lower (75.1% against 76.4%, all data). About 4 pairs are in a section at a time, against 3.
  - **Second broker:** FTMO, run once, is within 1 point of Fusion.
  - **Unchanged:** the D1 blend is still an input. Charts that already have 1.08 keep its saved inputs until they are reset or the indicator is added again.
  - **Title tooltip:** now says price didn't follow through in the 1–2 days after a new EARLY / RUN on 2020–2026 data.
- **H1 version:** no change in behaviour; only the version number.

### 1.08 (2026-10-24)
- **New HTF version,** `FxMomentumMatrix_HTF.mq5` (Galib's request): the same matrix on H12 + D1 candles, for the higher-timeframe picture.
  - **Momentum:** 65% H12 + 35% D1, the H1 version's 2× blend one step up. MOVE, ADX and STR are on H12.
  - **Thresholds:** gate 0.75, ADX trending 20, EARLY 3.0, EXT 5.5. Every other input is the H1 version's.
  - **Same panel:** sections, today's daily PIVOT, scrolling, a click opens the pair's M5 chart with `regular currency pair ltf fx (clean)`.
  - **Names:** title `FX MOMENTUM HTF`, prefix `FMMHTF_`, published list `FMMHTF_L_<PAIR>` / `FMMHTF_L_TIME` (nothing reads it yet).
- **Test** (`research/fmm_test/fmm_htf.js`, `PROTOCOL.md` Amendments 3–5; Fusion Feb 2023 – Oct 2026, FTMO once):
  - **Choice:** H1's gate 0.5 / ADX 23, carried over, failed the 5% wrong-way limit on train by 0.1 point, so the pre-registered grid ran. Its pick was H12 alone at gate 0.75. With D1 kept, as Galib asked, the same rule picks gate 0.75 / ADX 20.
  - **All data:** 85% of 759 legs found after a median 15 days, wrong-way 2.3%, label right 76% (random arrow 37%). FTMO is within 3 points.
  - **Weak spots:** 2025 and 2026 fail the 5-point check (found −11, label right −11 points), as every setting tried does. Shuffled prices score as well, and price drifted slightly against a fresh EARLY / RUN over 1–2 days.
- **Unseen history** (docs only, 24 Oct; `fmm_htf_long.js`, `PROTOCOL.md` Amendment 6): FxHistoryExport 1.10's H12 export adds 2020 – October 2022, which no HTF setting was chosen on. Fusion's history has one bar a day before mid-October 2019, so it starts there.
  - **Both pass,** frozen: the default finds 85% of 451 legs, label right 79.2% (train 82.8%); H12 alone finds 94%, label right 76.2% (train 80.9%).
  - **Years swing on their own:** 2020 alone was about as low as 2025–2026, so those failures look like normal spread at this scale.
  - **No follow-through** after a new EARLY / RUN in 2020–2022, either way. Shuffled prices score as well again.
- **H1 version:** no change in behaviour. The title tooltip's test note now comes from the `.mq5` (`FMM_TEST_NOTE`), so each version quotes its own test.

### 1.07 (2026-10-23)
- **Publishes its sections for SmaEngulfScanner:**
  - temporary global variables `FMMH1_L_<PAIR>`: +1 under UPTRENDS, −1 under DOWNTRENDS (RANGE rows included), 0 otherwise;
  - a heartbeat `FMMH1_L_TIME`, written after every recalc once loading is done (`PublishList`).
  - Removing the indicator deletes them.
- Nothing on the panel changes, and FMM itself still has no alerts.

### 1.06 (2026-10-22)
- **The M30 version is removed** (Galib uses only H1).
  - `FxMomentumMatrix_M30.mq5` / `.ex5` are gone from the repo. Their copies in the five terminals and in Documents went to the Recycle Bin.
  - Its stacking code (`FMM_BELOW`, `OtherKey`: the M30 panel sat under the H1 panel) is gone from the include.
- **H1 is unchanged:** same numbers, same panel, same inputs.
- **Old charts:** a chart that still has the M30 version shows it as missing after a restart; remove it there.

### 1.05 (2026-10-22)
- **The panel no longer runs off the bottom of the chart.** It now stops `InpY` above the chart's bottom edge.
  - **Why:** on Fusion's 2022–2026 data the H1 panel had 10 rows at the median, 17 at the 90th percentile and up to 25. At 150% scaling that ran past a 1080p chart in the busiest hours, and the bottom rows couldn't be seen.
  - **When the pairs don't fit,** the list scrolls, as in TrendPatternScanner:
    - the mouse wheel over the panel scrolls 3 rows, the ▲ / ▼ arrows 1, a click on the track a page;
    - the chart's own wheel scrolling pauses while the mouse is over the panel;
    - the footer shows `▲n ▼n · scroll`, and its tooltip names the hidden pairs.
  - When everything fits, nothing changes except the column-header move below.
- **Column headers** now sit above the UPTRENDS title, so they stay put while the list scrolls. The small gap before DOWNTRENDS is gone; its divider line stays.

### 1.04 (2026-10-22)
- **Click a pair** now opens it with the new template `regular currency pair ltf fx (clean)`: CSM's `regular currency pair ltf (clean)` with FxMomentumPanel in place of PairStrengthSpread, everything else unchanged. It's in `Templates/` and Fusion's `MQL5\Profiles\Templates`. CSM's OPEN button keeps the old template.
- `PivotHit` moved, unchanged, into the new `Include/DailyPivotHit.mqh`, shared with FxMomentumPanel. No change on the panel.
- Charts that already have the indicator keep their saved template input until the inputs are reset or it's added again.

### 1.03 (2026-10-22)
- **Both panels sit top-left** (1.02 put them top-right; Galib meant the left side). The M30 panel still goes under the H1 panel on a chart with both. Charts that already have the indicator keep their saved corner until the inputs are reset or it's added again.

### 1.02 (2026-10-22)
- **New PIVOT column:** the furthest daily Fibonacci pivot each pair has reached today in its direction, ported from CurrencyStrengthMatrix's `PairPivotHit` with DailyPivots' levels.
  - R1 / R2 / R3 for UPTRENDS (today's high), S1 / S2 / S3 for DOWNTRENDS (today's low).
  - `—` when not even R1 / S1 has been reached; `--` while daily data loads.
  - Colours are CSM's (1 green, 2 gold, 3 amber). The tooltip gives today's high / low, PP and the three levels.
- **Both panels sit top-right** (the M30 panel was top-left). On a chart with both, the M30 panel goes under the H1 panel and follows it within a second as it grows or shrinks. In a lower corner it goes above instead.
- Rows are 56 characters (were 50).
- **FTMO check:** the settings frozen in 1.01, run once on FTMO's export (28 pairs, Oct 2022 – Oct 2026), came within about 1 point of Fusion on every measure.
  - M30: 69% found, 2.9% wrong-way, 75.9% label right.
  - H1: 97% found, 4.7% wrong-way, 74.8% label right.
  - The null test and the slight reversal after a new label repeat on FTMO.
- Charts that already have the indicator keep their saved corner until the inputs are reset or it's added again.

### 1.01 (2026-10-22)
- **Defaults set by a pre-registered test** on Fusion's FX history: 28 pairs, Oct 2022 – Oct 2026, 2.7 million readings, exported with FxHistoryExport. Fusion only: the Ultima and FTMO demo servers don't have the data.

  | | 1.00 | 1.01 |
  |---|---|---|
  | M30 version | M30 + H2, gate 0.5, ADX 23, EARLY ≤ 3, EXT > 6 | **M30 alone**, gate **0.75**, ADX **20**, EARLY ≤ 3, EXT > 6 |
  | H1 version | H1 + H4, gate 0.5, ADX 23, EARLY ≤ 3, EXT > 6 | H1 + **H2**, gate 0.5, ADX 23, EARLY ≤ 3, EXT > **5.5** |

- **How they were chosen:**
  - **Tuned:** 36 settings per version, on 14 pairs to the end of 2024: confirmation timeframe, gate, ADX level.
  - **Rule:** wrong-way ≤ 5% and label right ≥ 70%, then the most trend legs found.
  - **EARLY / EXT:** from the stretch distribution.
- **Checks:** the other 14 pairs, 2025 and a 2026 hold-out all came within 2 points of the training numbers.
  - M30: finds 70% of intraday legs after a median 7 h, 3% wrong-way, 76% label right.
  - H1: finds 96% of the longer legs after a median 18 h, 5% wrong-way, 75% label right.
- **Caveat:** on shuffled, trendless prices the same measures score as well, so they don't show real trend structure.
- **Follow-through:** after a row turns EARLY / RUN, price moved slightly against the arrow over the next 1–2 h (47% the arrow's way). The panel shows where momentum is, not where it goes. The title tooltip says so.
- Full tables in `docs/FxMomentumMatrix.md`; scripts in `research/fmm_test/` (not in git).
- Charts that already have 1.00 keep its saved values until the inputs are reset or the indicator is added again.

### 1.00 (2026-10-22)
- New: IndexMomentumMatrix for the 28 major FX pairs, in two versions for M15–M5 entries:
  - **M30:** momentum on M30 + H2, move state on M30; panel top-left.
  - **H1:** momentum on H1 + H4, move state on H1; panel top-right.
  - Attach both to one chart to see both views.
- **Panel:** UPTRENDS (VALUE ≥ +0.5, strongest first) above DOWNTRENDS (VALUE ≤ −0.5, strongest down first).
  - **Columns:** rank, pair, VALUE with a bar, arrow + MOVE (EARLY / RUN / PULL / EXT / RANGE), ADX, STR. RANGE rows are dimmed.
  - **Footer:** NO CLEAR MOVE with the number of flat pairs; its tooltip lists them.
  - **Click a pair:** opens its M5 chart with `regular currency pair ltf (clean)`.
- **Math:** IndexMomentumMatrix's, from `Include/IndexMomentumCore.mqh`, unchanged. Each pair is measured on its own move, without CSM's z-score.
- **Thresholds are provisional:** gate 0.5, ADX 23, EARLY ≤ 3 ATR, EXT > 6 ATR, taken from IMM 2.03 (tested on indices). The FX test on exported Fusion and FTMO history will set them.
- Object prefixes `FMM30_` and `FMMH1_`, so both versions can run on one chart.

## FxMomentumPanel

### 1.01 (2026-12-09)
- **Switched to `M15 + H1` (Galib's request):** matches FxMomentumMatrix_H1 1.17 (`65% M15 + 35% H1`). Inputs renamed to `InpPrimTF` / `InpConfTF` so attached charts and `regular currency pair ltf fx (clean).tpl` pick up `M15 + H1` automatically.

### 1.00 (2026-10-22)
- New: PairStrengthSpread's top-right panel for the chart's own FX pair, with FxMomentumMatrix_H1's numbers. It is IndexMomentumPanel without the cash session.
  - **Title strip:** the symbol, and the furthest daily Fibonacci pivot hit today in VALUE's direction (`pivot R2`, `pivot S1`, `pivot —`), with FMM's PIVOT colours and a tooltip with the prices.
  - **Timeframes row:** momentum on H1 and H2.
  - **Status chip:** the move state and the blended VALUE.
- **Engine:** the same as FxMomentumMatrix (`Include/IndexMomentumCore.mqh`, `Include/DailyPivotHit.mqh`), with FxMomentumMatrix_H1's input names and defaults.
- In the new template `regular currency pair ltf fx (clean)`, in PairStrengthSpread's place. Object prefix `FMP_`.

## DailyPivotHit (include)

### 1.00 (2026-10-22)
- `PivotHit` taken out of FxMomentumMatrix 1.03, unchanged (CSM's `PairPivotHit`, DailyPivots' levels). Shared by FxMomentumMatrix and FxMomentumPanel.

## IndexMomentumMatrix

### 2.12 (2026-12-01)
- **JP225 and AUS200 left out of the default indices** (Galib's request) and of `InpSessions`: US500, NAS100, US30, US2000, GER40 and UK100. SmaEngulfScanner 1.56 follows.
- The input is renamed `InpIndexList` (was `InpSymbols`), so a chart that saved the 8 loads the 6. A list typed by hand has to be typed again. The two stay in `IndexSessions.mqh`, so they can be typed back in.

### 2.11 (2026-11-16)
- **The panel opens top-right** (Galib's request; top-left before). "Panel corner" is renamed `InpPanelCorner` (was `InpCorner`), so a chart that already runs IMM moves too instead of keeping its saved top-left. X still counts from the nearest edge.
- On a chart that also has IndexMomentumPanel or another top-right panel, set one of them to another corner.

### 2.10 (2026-11-16)
- **Default indices:** US500, NAS100, US30, US2000, GER40, UK100, JP225 and AUS200 (Galib's request). EU50, FRA40, E35 and HK50 are out of `InpSymbols` and `InpSessions`.
  - They stay in `IndexSessions.mqh` (names, aliases, sessions), so typing one back into the input brings it back, and IndexMomentumPanel works on their charts as before.
  - A chart that already runs IMM keeps its saved list until the input is reset or IMM is added again.
- SmaEngulfScanner 1.45 copies the list.

### 2.09 (2026-11-15)
- **TODAY replaces NOISE** (Galib's choice: quick trend detection in cash hours, so he can look for his pattern on that side). In cash hours, `↑ UP` (bold green) when price is above the high of the session's first 30 minutes and above the session VWAP; `↓ DOWN` (bold red) when below both; `—` when mixed; `wait` for the first 30 minutes; `·` while the cash session is closed. The tooltip gives since when, the range and the VWAP.
  - The range from M1 bars; the VWAP from M1 typical prices weighted by tick volume (index CFDs have no real volume). Input `InpRangeMinutes` (30).
- **Why** (two-step test, Fusion's export 2022 – 16 Oct 2026, cash hours, 8,065 trend legs; `research/imm_test/imm_twostep.js`): of about 30 index versions of SES's two-list filter, it caught the most trends soonest: 57% in the same session, about 1.5 h after they began, with 55% of the move still ahead, right 73% of the time it was on (42% by chance). IMM's EARLY / RUN alone: 41%, 3.25 h, 41% left, 79% right. None of them predicted the next hour (49–51% the right way).
- **NOISE is gone:** the column, its inputs (`InpNoiseDays`, `InpNoiseMult`) and `Include/IndexNoiseArea.mqh`. With MOVE it made labels a little more accurate (83% right against 79%) but caught fewer trends, later, and predicted nothing.
- VALUE, MOVE, ADX, STR, PIVOT and CASH are unchanged; rows stay 70 characters.

### 2.08 (2026-11-15)
- **NOISE column** (Galib's request: insight into solid trends during cash hours, not a signal): how far price has moved from the cash open, in usual moves for this time of day. It is the Noise Area of Zarattini, Aziz & Barbon, "Beat the Market" (Swiss Finance Institute 24-97, 2024).
  - **Usual move:** the average |move from the open| at each 5-minute step of the session over the last 14 sessions (`InpNoiseDays`).
  - **Bands:** max(open, last cash close) × (1 + sigma) and min(open, last cash close) × (1 − sigma), so a gap alone doesn't count; `InpNoiseMult` (1.0) scales the band. These are the paper's defaults, untuned.
  - **Display:** `↑1.8×` bold green / red when outside the noise area, muted inside, `·` while the cash session is closed. The tooltip gives the bands, the time held outside at every 5-minute close, the open, the last close and the gap.
  - Cash hours only, on M5. VALUE, MOVE, PIVOT and CASH are unchanged.
- **How often** (Fusion's M15 export, 2022 – 16 Oct 2026, 13,070 sessions; `research/imm_test/noise_freq.js`, frequency only): outside 29% of cash time; a break on 70% of sessions; outside for 2 hours or more on 32%; closing outside on 30%. At 1.5: 16%, 49%, 18%, 17%.
- Rows are 70 characters (64 before). The math is in the new `Include/IndexNoiseArea.mqh`, shared with IndexMomentumPanel 1.30.

### 2.07 (2026-10-25)
- **PIVOT column** (CurrencyStrengthMatrix's and FxMomentumMatrix's pivot feature): the furthest daily Fibonacci pivot today's price has reached in the row's direction.
  - R1–R3 when VALUE is up (today's high), S1–S3 when down (today's low); `—` = not even R1 / S1 yet.
  - The same `PivotHit` as FMM (`Include/DailyPivotHit.mqh`), with DailyPivots' levels. The tooltip gives the prices.
  - Rows with no clear move (`—`) show `--`, as they get no arrow.
- The bar track is 6 characters narrower so rows stay 64 characters wide.

### 2.06 (2026-10-17)
- Clicking an index opens its chart with `regular index template (clean)`, the input "Click an index: template for new charts" (was empty). A chart that's already open is still only brought to the front, so its drawings aren't wiped.
- The clean template is Galib's `regular index template` without its 449 saved drawings (StochDivergence lines, pivot lines and a panel copy from the FRA40 chart it was saved on, which would have been pasted onto every new chart). It keeps Bollinger Bands, the moving average, CandleCountdown, DailyPivots, StochDivergence and IndexMomentumPanel with their settings.
- It's in `Templates/` and in Fusion's `MQL5\Profiles\Templates`; other terminals open the chart with MT5's default template and log the error. Charts that already have IMM keep the empty saved input until it's set or IMM is added again.

### 2.05 (2026-10-17)
- No change on the panel. The index names, aliases, cash sessions, DST rules and time helpers moved, unchanged, into the new `Include/IndexSessions.mqh`. IndexMomentumPanel uses it for its close countdown. Each index row holds its session in `IdxRow.ss`.

### 2.04 (2026-10-17)
- No change on the panel. The VALUE and MOVE math moved, unchanged, into the new `Include/IndexMomentumCore.mqh` (`IMC_*` functions and the `IMC_State` struct), so IndexMomentumPanel shows exactly the same numbers. Each index row holds its state in `IdxRow.m`.

### 2.03 (2026-10-17)
- **Fixes 2.01–2.02 showing almost only `—` or EXT.** The 1.0 gate let through only rows that had already moved about 2–4 ATR from EMA50, so CSM's "EXT above 3 ATR" fired on nearly every label. On real data: `—` 93% of the time, EXT 6%, EARLY / RUN / PULL each 0%.
- **New defaults** (IMM only; CSM unchanged):

  | Input | 2.01–2.02 | 2.03 |
  |---|---|---|
  | MOVE gate (`InpMinValue`) | 1.0 | 0.5 |
  | EARLY up to (`InpStretchEarly`) | 1.5 ATR | 3.0 ATR |
  | EXT above (`InpStretchMax`) | 3.0 ATR | 6.0 ATR |

  The DI check stays.
- **Tested on Fusion's real M15 data** (12 indices, from 2022, 487,000 readings; read from the terminal's history cache without opening MT5):
  - **Label mix:** `—` 64%, RUN 20%, EARLY 8%, RANGE 4%, PULL 2%, EXT 2%.
  - **Real trends:** of 7,093 trend legs (at least 3 H1 ATRs and 2 h, marked with hindsight), 2.03 finds 88% (2.02: 44%). The median wait is 4.5 h (2.02: 12.3 h), and 42% of the move is still ahead at the first label (2.02: 25%).
  - **Accuracy:** 75% of label time falls inside a real trend going the same way; a random arrow would score 39%.
  - **Follow-through:** the next 1–4 h after a label are a coin flip on every setting tested, so the panel shows where momentum is, not whether it continues.
  - Full tables in the docs. Scripts in `research/imm_test/` (not in git).
- Charts that already have IMM keep the old saved values until the inputs are reset or it's added again.

### 2.02 (2026-10-17)
- **Timeframes default to M15 + H1** (were H1 + H4, as in CSM). The 14-bar windows are now 3.5 hours and 14 hours, an intraday view. ADX, EMA50 and ATR for MOVE are now on M15.
- In a simulation of the formulas:
  - A strong new trend reached the top 2 of 12 within 4 hours 78% of the time, against 36%.
  - A steady trend's MOVE label came after about 3 hours instead of 12.
  - Noise rows beyond ±1 rose from 8% to 10%.
- Charts that already have IMM keep their saved H1 / H4 until the inputs are reset or it's added again.
- For CSM's slower view, set Primary H1 and Confirmation H4.

### 2.01 (2026-10-17)
- **MOVE and the arrow only from |VALUE| 1.0** (new input "MOVE and arrow only from this |VALUE|"). Below it the row shows `—`, with no arrow and no stretch.
  - This is CSM's own filter: CSM only labels pairs with a strength gap of at least 1.0. 2.00 had dropped it and labelled every row, so a flat row got a direction from noise.
- **EARLY and RUN need ADX's +DI / −DI to agree with the direction.** Otherwise the row shows `PULL`, and the tooltip says the last bars push against the move.
- **Bar and colour full at ±2.0** (was 3.0). A strong trend reads about 1.2–2.5.
- Effect in a simulation of the formulas: on pure noise, EARLY / RUN fell from 39% of readings to 0.4%.
  - The cost: on H1 + H4 a steady trend gets its label about 12 h in, instead of 4 h, and EARLY effectively never shows.
  - Lower the new input (0.5–0.75) for earlier, noisier labels. The table is in the docs.
- These two rules are IMM only; CSM is unchanged. Timeframe defaults are unchanged.

### 2.00 (2026-10-17)
- Redesigned as CurrencyStrengthMatrix for indices: where the intraday momentum is, which way and what kind of move. Insight, not prediction. Galib's spec: `research/IndexMomentumMatrix_v2_Prompt.md` (not in git).
  - **VALUE**: CSM's momentum math per index, ported from `CurrencyStrengthCore.mqh`. It is the 14-bar log return ÷ (ATR(14) / price × √14), EMA(3) across bars, blended 0.65 H1 + 0.35 H4.
  - **No z-score.** An index isn't priced against the other indices, so + is up and − is down. Rows sort from strongest up to strongest down.
  - **MOVE**: CSM's `PairMoveState` on the primary timeframe, in the value's direction. EARLY / RUN / PULL / EXT / RANGE, with ADX and stretch columns and CSM's colours.
  - **Timeframe mode** as in CSM: Fixed (H1 + H4) or Chart timeframe.
  - **CASH** dot while the cash session is open. It is information only; values and states now show around the clock. 1.02 showed nothing outside cash hours, and 9 of Galib's 11 index trades on 12–15 Oct were outside cash hours.
  - E35 and HK50 added to the default list.
- Removed:
  - SESS, T-H1, T-H4, REL and rank, STR5, VOL;
  - LONG CONT, SHORT CONT, FADE WATCH, `vs US` and the shorts mode;
  - the pinned US500 row;
  - alerts and the CSV log.
- Buffer 0 now holds the chart index's momentum value (it was the state code).
- **Inputs changed.** Charts and templates that already have IMM must have it removed and added again.

### 1.02 (2026-10-16)
- LONG / SHORT CONT trigger on SESS. T-H1 and T-H4 now only have to not point against it: "CONT: T-H1 at least" default 0.0, was 2.0.
  - The old gate missed clear session moves. GER40 at +1.32 daily sigmas, T-H1 +0.9, T-H4 +1.6 showed no state.
  - Raise the input to about 2 to demand a clean trend again.
  - Charts that already have the indicator keep their saved 2.0 until the inputs are reset.

### 1.01 (2026-10-16)
- T-H1 and T-H4 default to 14 bars (were 48 H1 / 30 H4), the same lookback as CurrencyStrengthMatrix's 14-bar return: about 14 hours on H1 and 2.3 trading days on H4. The 2.0 threshold is unchanged. Charts that already have the indicator keep their saved 48 / 30 until the inputs are reset or it's added again.

### 1.00 (2026-10-16)
- First version, built from Galib's spec (`IndexMomentumMatrix_Plan.md`). Panel of equity indices with the US500 driver pinned on top: OPEN (time to the cash close, final 30 minutes highlighted), SESS (return since the prior cash close / 20-day daily sigma), T-H1 / T-H4 (fixed-window t-stats over 48 H1 / 30 H4 closed bars, not the TSMomentum engine), REL and rank among open indices, STR5 (5-day stretch vs the basket), VOL (range against the same point of past sessions) and a state: LONG CONT, SHORT CONT (½ by default), FADE WATCH, with a `vs US` caution.
- Changes from the spec:
  - Sessions are entered in exchange time with automatic DST for New York, Europe, Tokyo, Hong Kong and Sydney; the spec's server-time defaults were wrong for JP225 and AUS200 much of the year.
  - Broker names are found from built-in aliases and a suffix scan, without adding anything else to Market Watch.
  - VOL is compared with the same elapsed part of past sessions, not the whole day.
  - Alerts and the CSV use the closed M5 bar's close.
  - The CurrencyStrengthMatrix template pattern is used.
  - The CSV has a `server` column.
- Alerts: popup / push / sound, once per index, state and session. CSV log `MQL5\Files\IMM_log.csv`. Buffer 0 holds the chart index's state for a future bridge EA. Object prefix `IMM_`.
- Design notes: [docs/IndexMomentumMatrix.md](docs/IndexMomentumMatrix.md).

## IndexMomentumPanel

### 1.41 (2026-11-16)
- **Oil charts:** `Include/IndexSessions.mqh` 1.10 knows XTIUSD and XBRUSD (and USOIL / UKOIL names), so on their charts the countdown and the today row use oil's session, 03:00–14:30 New York, the same as SmaEngulfScanner 1.50's oil rows. No code change in the panel; index charts are as before.

### 1.40 (2026-11-15)
- **Today row replaces the noise row:** IndexMomentumMatrix 2.09's TODAY for this index (`today ↑ UP`), and on the right how long it has held (`for 1h05`, `just now`, `mixed`); `wait` with `till 17:00` while the 30-minute range forms, `cash closed` outside cash hours.
- Same `Include/IndexCashTrend.mqh` and the same input as IMM (`InpRangeMinutes` 30). The noise inputs are gone.

### 1.30 (2026-11-15)
- **Noise row** in cash hours, under the status chip: IndexMomentumMatrix 2.08's NOISE for this index (`noise ↑1.8×`), and on the right how long it has stayed outside the noise area at every 5-minute close (`held 1h20`, `just out`, `inside`). `cash closed` outside cash hours.
- Same `Include/IndexNoiseArea.mqh` and the same inputs as IMM (`InpNoiseDays` 14, `InpNoiseMult` 1.0). Only for a symbol with a known cash session.

### 1.20 (2026-10-25)
- **Today's pivot level** in the status chip, between the move state and the value: `↑ RUN  pivot R2  +1.21`.
  - It is IMM's PIVOT (and FxMomentumPanel's title-strip pivot): `PivotHit` from `Include/DailyPivotHit.mqh`, same colours and tooltip.
  - Not shown for NO CLEAR MOVE.
  - The title strip keeps the close countdown.

### 1.10 (2026-10-17)
- **Close countdown** on the right of the title strip, where the timeframes used to be (they're still in the row below):
  - `closes in 2h10` while the index's cash session is open, amber and bold in the last 30 minutes ("Highlight the last N minutes before the cash close");
  - `opens in 3h20` (or `opens Mon 16:30`) when it is shut.
- **Which index:** the chart symbol is matched to IMM's index list by name or alias, with or without a broker suffix, and uses IMM's sessions and DST rules (`Include/IndexSessions.mqh`).
- **New input "Cash session override"** (e.g. `NY 09:30-16:00`). Symbols with no known session show the timeframes as before.

### 1.00 (2026-10-17)
- New: PairStrengthSpread's top-right panel for the chart's own index.
  - **Rows:** title strip, momentum on the primary and confirmation timeframe (M15 / H1), and a status chip with the move state (↑ EARLY / RUN / PULL / EXT, RANGE or NO CLEAR MOVE) and the blended VALUE.
  - **Tooltips:** the reason, ADX, +DI / −DI, the stretch and the blend.
  - **Engine:** the same as IndexMomentumMatrix (`Include/IndexMomentumCore.mqh`), with the same inputs and defaults.
  - **Housekeeping:** template-safe like PairStrengthSpread. Object prefix `IMP_`.

## IndexCashTrend (include)

### 1.00 (2026-11-15)
- **New:** the cash-hours trend side behind IndexMomentumMatrix 2.09's TODAY and IndexMomentumPanel 1.40's today row. `ICT_Update` reads the M1 bars since the cash open: the opening range (first `InpRangeMinutes`), the tick-volume VWAP, the reading (UP / DOWN / mixed) and since when it has held, judging each closed bar after the range at its close.
- Reads `InpRangeMinutes` from the including program. Needs `IndexSessions.mqh` included first.

## IndexNoiseArea (include)

Removed in IndexMomentumMatrix 2.09 / IndexMomentumPanel 1.40 (Galib dropped NOISE for TODAY).

### 1.00 (2026-11-15)
- **New:** the cash-hours Noise Area of Zarattini, Aziz & Barbon (2024) on M5 bars, for IndexMomentumMatrix 2.08's NOISE and IndexMomentumPanel 1.30's noise row. `INA_BuildProfile` builds the usual move per 5-minute step from the last `InpNoiseDays` sessions (holidays skipped, early closes only for the steps they traded), once per session; `INA_Update` gives the reading and the time held outside on every refresh.
- Reads `InpNoiseDays` / `InpNoiseMult` from the including program, like `IndexMomentumCore.mqh`. Needs `IndexSessions.mqh` included first.

## IndexSessions (include)

### 1.10 (2026-11-16)
- **Oil:** XTIUSD (aliases USOIL, WTI, XTI, USOUSD, WTIUSD) and XBRUSD (UKOIL, BRENT, XBR, UKOUSD, BRENTUSD) join the known list, with the session `NY 03:00-14:30` (08:00 London to the NYMEX settlement), for SmaEngulfScanner 1.50's oil rows. `KNOWN_COUNT` 18.
- IndexMomentumMatrix shows them if they are typed into its list; IndexMomentumPanel reads them on oil charts (1.41); SesCompanion 1.14 shows their session. Every program that includes it was recompiled; the others don't use the list.

### 1.00 (2026-10-17)
- Taken out of IndexMomentumMatrix 2.04, unchanged: index names and aliases, cash sessions, the New York / Europe / Tokyo / Hong Kong / Sydney DST rules, the server-offset logic and the string / time helpers.
  - Session fields now sit in an `IXS_Session` struct.
  - New `IXS_IndexOfSymbol`: which index a broker symbol is.
- Shared by IndexMomentumMatrix, IndexMomentumPanel and IndexHistoryExport.

## IndexMomentumCore (include)

### 1.01 (2026-10-22)
- Header comment only: FxMomentumMatrix_M30 / _H1 use it too. No code change.

### 1.00 (2026-10-17)
- Momentum and move-state engine taken out of IndexMomentumMatrix 2.03, unchanged, and shared with IndexMomentumPanel.

## CurrencyStrengthMatrix

### 3.50 (2026-12-10)
- **Visual redesign matching SmaEngulfScanner 1.62 (Galib's request):**
  - **Header & status pills:** dark slate header card (`C'22,24,32'`, gold titles, left blue accent bar) with tinted status pills (`TF · LR · volN`, pair-readiness count, directional `N BUY` / `N SELL` summary pills, and `gap >= …` badge).
  - **Upgraded strength & weakness bar graph:** wider recessed bordered tracks with subtle ±50% reference ticks, continuous zero axis, rich diverging emerald/coral fills with a subtle top highlight and luminous leading-edge caps, plus tinted row glow and rank badges on the #1 strongest and weakest currencies.
  - **Sleek cards & click-to-open UX:** boxy `OBJ_BUTTON` controls (`OPEN` and pagination arrows) replaced with tinted pills; clicking anywhere on a POTENTIAL TRADES row (or on the strongest-vs-weakest signal card) opens or focuses its chart. `BUY` / `SELL` and `R1`–`S3` pivot cells now render as color-coded pills, and the MARKET card adds a compact 0–150% activity gauge with a 100% usual marker.
- Zero strength-math, scanner-filtering, or `CSM_L_*` publishing changes.

### 3.40 (2026-12-09)
- **Dead-day z-score dampening (`InpMinRawSd = 0.50`, Galib's request):** floors the z-score standard deviation denominator in `Include/CurrencyStrengthCore.mqh` and `Include/CurrencyStrengthExtra.mqh` at `InpMinRawSd` (`0.50` expected moves; `0` disables it). On Fusion's 2025–2026 bars (`H1` n=7,348, median raw cross-currency SD `0.416`, p75 `0.517`; `H4` n=1,867, median `0.426`, p75 `0.506`), active days (`SD >= 0.50`) remain unchanged while quiet sideways days shrink smoothly toward `0` so currencies don't inflate into fake `gap >= 1.0` pairs.
- **Visual scaling:** `DrawPanel()` now floors `maxAbs` at `1.5` when `InpMinRawSd > 0`, so flat days visibly shrink bars and muted colours toward zero instead of stretching small scores to full bar width.
- **Sync:** PairStrengthSpread 1.45 and SmaEngulfScanner 1.60 use `InpMinRawSd = 0.50`; BandReversalScanner 1.06 sets `InpMinRawSd = 0.0` to keep its original reversal rules unchanged.

### 3.30 (2026-11-19)
- **MXN again** (Galib's request), as in 3.10 but without ZAR: from USDMXN and EURMXN, its other 6 comparisons filled through USD. USDMXN and EURMXN can appear in POTENTIAL TRADES. The input reads "Add SGD, gold, silver and MXN".
- `Include/CurrencyStrengthExtra.mqh`: MXN as a 4th extra currency (12 in all, 41 unified pairs). No other value changes: each extra currency is measured against the 8 alone.

### 3.20 (2026-11-16)
- **XAG (silver) as a row** (Galib's request), from XAGUSD; its other 7 comparisons are filled through USD, as gold's missing ones are. XAGUSD can appear in POTENTIAL TRADES. The input reads "Add SGD, gold and silver".
- No other value changes: each extra currency is measured against the 8 alone. Not tested on exports as the SGD / gold pairs were.

### 3.11 (2026-11-16)
- **ZAR and MXN removed** (Galib's request): the extra rows are SGD and XAU again, and POTENTIAL TRADES no longer lists USDZAR, EURZAR, USDMXN or EURMXN. The input reads "Add SGD and gold".
- No other value changes: each extra currency is measured against the 8 alone, and the 8 never see the extras.

### 3.10 (2026-11-14)
- **ZAR and MXN as two more rows** (Galib's request), from USDZAR, EURZAR, USDMXN and EURMXN. Their pairs against GBP, JPY, AUD, NZD, CAD and CHF are filled through USD, the same way as SGD's and gold's (see CurrencyStrengthExtra below). Up to 12 strength rows.
- **Nothing else moves:** each extra currency is measured against the 8 alone and scored as a 9th member, so the 8's values, SGD's and XAU's, and the list rows of all earlier pairs are as in 3.01.
- **POTENTIAL TRADES** can list the four new pairs (real pairs only), and `PublishList` writes `CSM_L_USDZAR` and the rest. The input is now "Add SGD, gold, ZAR and MXN (missing pairs filled from crosses)".

### 3.01 (2026-11-14)
- **POTENTIAL TRADES scrolls** (Galib's request; with SGD and gold the list can run far below the strength rows). It shows as many rows as fit beside the strength column, and the last line reads `11-21 of 27` with page arrows ▲ ▼. A thin bar in the right margin shows where you are.
- **Mouse wheel** over the list scrolls it a row at a time. While the mouse is over a scrolling list the chart's own mouse scrolling is off, so the chart doesn't move with it; it comes back on when the mouse leaves the list or CSM is removed (only if CSM turned it off).
- New input "Rows shown, scroll for more" (0 = as tall as the strength column, at least 5); a number shows that many rows, e.g. 99 to show the whole list.
- The list stays where you scrolled it while it updates; when it gets shorter it moves up to fit. OPEN opens the pair drawn in that row.

### 3.00 (2026-11-14)
- **SGD and XAU (gold) as two more rows** (Galib's request), from the SGD pairs (AUDSGD, CHFSGD, EURSGD, GBPSGD, NZDSGD, SGDJPY, USDSGD) and gold (XAUUSD, XAUEUR, XAUAUD). The missing pairs are filled from crosses (CADSGD, XAUGBP, XAUJPY, XAUNZD, XAUCAD, XAUCHF); see CurrencyStrengthExtra below. Hover an SGD / XAU row for which pairs are real and which are filled.
- **The 8 don't change** (Galib's choice): SGD and XAU are each measured against the 8 and placed on their scale, but they never enter the 8's averages or z-scores. USD … CHF keep 2.93's values, and so do the POTENTIAL TRADES rows and `CSM_L_<PAIR>` values of the 28 FX pairs. SmaEngulfScanner's and BandReversalScanner's built-in CSM list keeps matching, and `CurrencyStrengthCore.mqh` is untouched.
- **POTENTIAL TRADES** covers the 10, with real pairs only: an SGD / gold row appears only for a pair the broker has (XAUUSD ↑, never XAUGBP). `PublishList` also writes `CSM_L_XAUUSD` and the rest for the pairs found (no reader yet). With "Max pairs to list" set, gold / SGD rows count toward it (default 0 = all).
- **Panel:** 10 strength rows, with the bar scale over all 10. A currency with no pair on the broker isn't shown; one pair is enough (FTMO has USDSGD and three gold pairs). The header count adds the SGD / gold pairs (tooltip splits them). The strongest-vs-weakest strip can now show gold or SGD (`LONG XAU/JPY` when there's no pair). The MARKET line stays the 28 FX pairs.
- **New input** "Add SGD and XAU (gold), missing pairs filled from crosses" (on). Off = 2.93's panel.
- **Market Watch:** like the 28, the SGD / gold pairs the broker has are added to Market Watch so their prices load.

### 2.93 (2026-10-26)
- **Recalcs every second in the first 5 seconds of each minute** (server time, `CloseSeconds`), as candles close, besides the `InpRefreshSeconds` (5) throttle. SmaEngulfScanner 1.14 waits for the published list's first update after a candle closes, so its alerts come within a second or two with the new candle's list. Nothing on the panel changes.

### 2.92 (2026-10-23)
- **Publishes POTENTIAL TRADES for SmaEngulfScanner:**
  - temporary global variables `CSM_L_<PAIR>`: +1 listed as BUY, −1 as SELL, 0 not listed, from the list as shown (`InpScanCount` applies);
  - a heartbeat `CSM_L_TIME`, written after every recalc once the strengths have loaded and while the list is turned on (`PublishList`).
  - Removing the indicator deletes them.
- Nothing on the panel changes.

### 2.91 (2026-10-21)
- Fix: MARKET showed `CLOSED` on a weekday with the market open (Galib's screenshot, Fusion, indicator loaded at 08:03 and still CLOSED at 21:14 UAE). 2.90 took each pair's newest bar time from `SeriesInfoInteger(SERIES_LASTBAR_DATE)` and only re-read the M15 bars when that time changed. Nothing else on the chart reads those M15 series, so the terminal stopped updating them, the time froze, and an hour later every pair looked stale.
- `CLOSED` now uses each pair's last quote time (`SYMBOL_TIME`, live for Market Watch symbols): no new quote on most pairs for over an hour. The new-bar check uses `iTime()`, which reads the series and so keeps the terminal updating it.

### 2.90 (2026-10-21)
- New **MARKET** line under the BUY / SELL strip (Galib's request: are the 28 pairs busy or quiet?). It shows `QUIET` (grey), `NORMAL` (white) or `ACTIVE` (amber) and the market's % of usual. `CLOSED` when most pairs have had no new bar for over an hour (weekends, holidays); `--` while history loads. The tooltip gives the % and how many pairs are moving more than usual.
- How it's measured: per pair, the average high-low of the last 4 closed M15 bars (the last hour) / the average of the last 480 (about a week, so every session counts). The market % is the mean of the 28 ratios, so each pair counts the same. A pair is re-measured only when it starts a new bar. `ComputeActivity()`, `PairActivity()`.
- Bars opening in the first 75 minutes after server midnight are left out. Rollover spreads make their bid range about 2x the bars either side, which showed the dead 00:00-01:00 hour as ACTIVE 39% of the time.
- Tested on Fusion's real M15 history (28 pairs, 12 weeks to 2026-10-20) with `research/activity_test/act_real.js`: overall 33% QUIET / 47% NORMAL / 21% ACTIVE, about 11 state changes a day. By server hour, readings taken at 16:00-18:00 (London / New York overlap) are ACTIVE 56-73% of the time, and readings taken at 21:00-02:00 are QUIET 63-83%. Close-to-close movement instead of high-low was noisier (17 changes a day) and didn't remove the rollover effect.
- New inputs: Show MARKET activity line, Activity: timeframe (M15), recent closed bars (4), usual = average of this many bars (480), QUIET below (75%), ACTIVE above (125%), skip bars this many min after server midnight (75, 0 = off).

### 2.80 (2026-10-20)
- POTENTIAL TRADES: the STATE column is replaced by **PIVOT** (Galib's request). It shows the furthest daily Fibonacci pivot reached today in the trade direction:
  - BUY rows (↑): R1 / R2 / R3 from today's high.
  - SELL rows (↓): S1 / S2 / S3 from today's low.
  - `—` means not even R1 / S1 yet; `--` means daily data is still loading.
- The levels use DailyPivots' formula and day: PP = (H + L + C) / 3 of the previous D1 bar, R/S = PP ± 0.382 / 0.618 / 1.000 × its range, and "today" is the newest D1 bar (server time). They are rounded to the symbol's digits like DailyPivots' labels, so a high that touches the shown level counts. `PairPivotHit()`.
- Colours: R1/S1 green, R2/S2 yellow, R3/S3 amber, `—` grey. The row's marker bar uses the same colour.
- The row tooltip lists today's high or low, PP and the three levels. The old move state (EARLY / RUN / PULL / EXT / RANGE) is still calculated and is now in the tooltip (`Move: …`). ADX and STR columns are unchanged.

### 2.70 (2026-10-16)
- OPEN button applies a template to the charts it opens: input "OPEN button: template for new charts", default `regular currency pair ltf (clean)` (DailyPivots, StochDivergence, CandleCountdown, PairStrengthSpread, no saved drawings). A chart that's already open is only brought to the front, so its drawings aren't wiped. Template names resolve to `MQL5\Profiles\Templates\<name>.tpl`, `.tpl` optional, same rule as TrendPatternScanner (the old code passed a bare file name, which MT5 doesn't look up in Profiles\Templates). Only Fusion has this template; other terminals open the chart with MT5's default and log the error to the Experts tab.

### 2.60 (2026-10-09)
- Added to the repo (2026-10-16). New input "Strength timeframe": Fixed (Primary + Confirmation TF, H1 + H4 by default) or Chart timeframe (follows the chart, no blend; the POTENTIAL TRADES states use it too).
- Earlier, outside the repo: POTENTIAL TRADES moved to a column beside the strength rows (2.50); template-load fixes: stale saved objects cleared on load, panel rebuilt if its background is missing (2.41); OPEN button per row (brings an open chart of that pair to the front, else opens one, optional template), strength engine moved to `Include/CurrencyStrengthCore.mqh` with bar-based smoothing so values no longer shift on a chart timeframe change (2.40); POTENTIAL TRADES list: every strong (> 0) vs weak (< 0) pair with gap >= "Potential trade: min strength gap" (2.30); redesigned panel, DPI-aware layout, tooltips (2.20); original strength matrix + move scanner (2.10). Object prefix `CSM_`.

## PairStrengthSpread

### 1.45 (2026-12-09)
- **Adds `InpMinRawSd = 0.50`**, matching CurrencyStrengthMatrix 3.40 so chart panels show identical dampened strengths on quiet days.

### 1.44 (2026-11-19)
- **USDMXN and EURMXN again**, with CurrencyStrengthMatrix 3.30's numbers.

### 1.43 (2026-11-16)
- **XAGUSD too**, with CurrencyStrengthMatrix 3.20's numbers.

### 1.42 (2026-11-16)
- **ZAR and MXN removed** with CurrencyStrengthMatrix 3.11: on a ZAR or MXN chart it says "not a major FX pair", as on any other exotic.

### 1.41 (2026-11-14)
- **ZAR and MXN pairs too** (USDZAR, EURZAR, USDMXN, EURMXN, and any other pair of the 12 currencies a broker has): CurrencyStrengthMatrix 3.10's values. Input text as CSM's.

### 1.40 (2026-11-14)
- **SGD and gold pairs** (Galib's choice, so CurrencyStrengthMatrix's OPEN button lands on a panel with numbers): on AUDSGD … USDSGD and XAUUSD / XAUEUR / XAUAUD charts it shows CurrencyStrengthMatrix 3.00's SGD / XAU values (`CurrencyStrengthExtra.mqh`). Any pair of the 10 works, e.g. XAUJPY if a broker has it.
- Worked out only on charts with SGD or XAU; every other chart does exactly what 1.30 did.
- When the broker reports the same currency for base and profit (some gold CFDs say USD / USD), the currencies come from the symbol name.
- **New input** "Add SGD and XAU (gold), missing pairs filled from crosses" (on), the same as CurrencyStrengthMatrix's.

### 1.30 (2026-10-16)
- Candle close timer removed (CandleCountdown does that job).
- More compact: three rows instead of five. The strength gap moved from its own large-font row onto the right of the status chip, the "opposed but gap too small" status is now "GAP < 1.00", and padding / spacing are tighter. Hover the chip for the full reason and the gap sum.
- Redraws only when the strength is recalculated (every "Strength recalc throttle" seconds, every second while loading) instead of every second.

### 1.20 (2026-10-09)
- Added to the repo (2026-10-16). New input "Strength timeframe", same as CurrencyStrengthMatrix.
- Earlier, outside the repo: template-load fixes (1.11); smaller default font and spacing (1.10); first version: top-right panel with base / quote strength, gap, opposite-phase status and a candle close timer (1.00). Object prefix `PSS_`.

## CurrencyStrengthCore (include)

### 2026-10-09
- Added to the repo (2026-10-16). Strength engine shared by CurrencyStrengthMatrix and PairStrengthSpread: resolves the 28 pairs, ATR-normalized log-returns, z-score per bar, EMA across bars, H1 + H4 blend or chart timeframe. Values stay hidden until every pair has loaded (60 s timeout).

## CurrencyStrengthExtra (include)

### 2026-11-16 (CSM 3.20)
- **XAG (silver)** joins SGD and XAU (`CSX_COUNT` 3, `CCY_ALL` 11). Real pair XAGUSD, appended to `g_pairsX` so the first 10 keep their unified index (`CSX_PAIRS` 11, `CSX_LINKS` 24, `CSX_PAIR_TOTAL` 39); the other 7 comparisons are filled through USD. `CSX_PairLabel` names its filled pairs XAG first (XAGEUR).

### 2026-11-16 (CSM 3.11)
- **ZAR and MXN removed** (Galib's request): `CSX_COUNT` 2, `CCY_ALL` 10, `CSX_PAIRS` 10, `CSX_LINKS` 16, `CSX_PAIR_TOTAL` 38, as in CSM 3.00. SGD and XAU are unchanged and keep their unified pair index.

### 2026-11-14 (CSM 3.10)
- **ZAR and MXN** join SGD and XAU (`CSX_COUNT` 4, `CCY_ALL` 12). Real pairs: USDZAR, EURZAR, USDMXN, EURMXN, appended to `g_pairsX` so the first 10 keep their unified index (`CSX_PAIRS` 14, `CSX_PAIR_TOTAL` 42). Their comparisons with GBP, JPY, AUD, NZD, CAD and CHF are filled through USD. No logic changed.
- **Shared by** CurrencyStrengthMatrix, PairStrengthSpread and SmaEngulfScanner (since 1.40). Each extra currency is measured against the 8 alone, so adding two changes no other currency's value.
- **Fill check on the terminal's cache** (`research/csx_test/csx_check.js`, `out_csx_check_zar_mxn.txt`; ZAR / MXN history only in 2026, USDMXN H1 from July 2023, no EURMXN H1). Rebuilt through USD against the real pair:
  - EURZAR: correlation 0.98 (H1) / 0.99 (H4), typical gap 0.04 expected moves; USDZAR through EUR 0.99.
  - EURMXN (H4): 0.98, gap 0.05, a little wider than the real pair (spread 0.63 against 0.56).
  - Strength from the USD pair alone matches both pairs (correlation 1.00).
  - Both currencies come out as active as gold or USD: spread 0.97–1.02, beyond ±1 35–39% of the time (the 8 together: 0.94, 32%).
- **Tested in CSM on FxHistoryExport 1.30's export (docs only, same day):** `csm_extra_test.js` with all 42 pairs and 12 currencies, November 2022 – October 2026, settings unchanged:
  - **Both behave like ordinary currencies** (blended H1 / H4 values). ZAR: spread 0.87, beyond ±1 28% of the time, strongest of the 12 7% and weakest 7%, about 8 hours on one side, close to AUD / NZD. MXN: 0.89, 30%, 10% / 7%, 8.2 hours, close to USD. The 8 range 0.67–0.92.
  - **POTENTIAL TRADES rows, label right:** ZAR pairs 70.3%, MXN pairs 70.1%, the 28 71.2%, with wrong-way 6.3% / 5.6% / 6.4%. ZAR pairs are listed 35% of the time, MXN pairs 30% (the 28: 37%). Each pair falls within the 28's range (68–79%): USDZAR 70.3%, EURZAR 70.4%, USDMXN 71.3%, EURMXN 68.8%. They do a little better than gold (67.5%), a little worse than SGD (73.0%).
  - **Null result as for the others:** jointly shuffled prices score higher (ZAR 73.9%, MXN 73.3%, the 28 74.4%).
  - SGD's and gold's figures don't change with ZAR / MXN added, within 0.2 points (the scoring window starts a week later); only the shares of time strongest / weakest spread over 12 currencies instead of 10.

### 2026-11-14
- **New:** SGD and XAU for CurrencyStrengthMatrix 3.00 and PairStrengthSpread 1.40, outside the core's 8 so the 8's values don't change.
- **How each is measured:** against the same 8 currencies the core uses, one normalized 14-bar return per currency (log return ÷ (ATR% × √14)):
  - **real pair** when the broker has one: the core's `PairReturnSeries`, sign flipped when SGD / XAU is the quote;
  - **filled pair** otherwise, from two real legs through a hub currency, USD first, then EUR, then the rest: ln(XAU/GBP) = ln XAUUSD − ln GBPUSD. The other leg's closes are lined up to the SGD / XAU leg's bar times (gold's daily break). A filled pair has no highs and lows, so its ATR% is its mean absolute close-to-close move times its two legs' average ratio of ATR% to that same measure. One SGD or gold pair is enough to fill the rest.
- **Per bar:** the mean of the 8 returns × 8/7, z-scored as a 9th member (the 8 core rows plus its own; the 8's own z-scores aren't touched), capped, EMA-smoothed across bars and blended H1 / H4 as the core does. The 8/7: a core currency is left out of its own basket, so its average is 8/7 × its move against the 8's mean, while a currency outside the basket gets 1 ×.
- **Why as a 9th member:** scored against the 8's spread alone (the first draft), gold read beyond ±2 on 22% of Fusion's H1 bars, against 2% for the 8, and squeezed the 8's bars. As a member its z has the same kind of bound as theirs: beyond ±2 on 6%, spread 1.17 vs the 8's 0.94; SGD 0.63, never beyond ±2.
- **Checked on Fusion's H1 / H4 caches** (`research/csx_test/csx_check.js`, not in git; a math check, nothing tuned). The terminal holds these pairs' history only from 2 January 2026 (SGD pairs), late October 2025 (XAUUSD, XAUAUD) and January 2025 (XAUEUR), to 23–30 October 2026:
  - each real SGD / gold pair, left out and filled through USD (EUR for USDSGD and XAUUSD), against the real one: correlation 0.94–0.99 on H1 and 0.97–0.99 on H4, typical gap 0.03–0.09 expected moves, same spread;
  - SGD from USDSGD alone vs from all 7 SGD pairs: correlation 0.98 (H1) / 0.99 (H4); XAU from XAUUSD alone vs all 3: 1.00.
- **Waits** for the core to finish loading and for every comparison to have data (or 60 s, then at least 4 of 8). Hidden when the broker has no pair with that currency.
- `CSX_MajorStats` is a copy of `StrengthOnTF`'s averaging, since the core doesn't expose its per-bar rows. Keep them in step.
- **Tested in CSM on the full export (docs only, same day):** `research/csx_test/csm_extra_test.js` (not in git) replays CSM 3.01's math at every M15 close, November 2022 – October 2026. It runs all 38 pairs on one time grid from the FxHistoryExport M15 files, settings unchanged. POTENTIAL TRADES rows are scored as in the FMM test. The export's holes (GBPUSD and GBPCHF, as in the FMM test) are flat bars here.
  - **XAU behaves like the busiest of the 8:** strength spread 0.97 (the 8: 0.67–0.92). It is beyond ±1 35% of the time (USD 30%, JPY 32%), strongest of the 10 16% of the time and weakest 9%, and stays about 8 hours on one side (the 8: 7.6–8.9).
  - **SGD is the quiet one:** spread 0.51, beyond ±1 only 5% of the time, strongest or weakest 1% each, and it changes side more often (6.7 hours). So the SGD pairs are listed less often: 26% of readings, against 37% for the 28 (USDSGD 11%). CSM catches fewer of their trend legs (86% against 93%; USDSGD 66%).
  - **POTENTIAL TRADES rows, label right:** SGD pairs 72.8%, the 28 71.2%, gold pairs 67.7% (each gold pair 67.6–67.7%, just under the 28's 68–79%). Wrong-way: 4.1% / 6.5% / 7.0%. Gold trailed the 28 in 4 of the 5 years, by 0.5–8 points. When CSM lists an SGD pair it is as often right as for the 28; gold rows are a little less often right.
  - **The null result, as for the 28:** prices shuffled jointly (the same shuffled order of bars for every pair, so the crosses stay consistent) score higher for every group (75.7% / 74.8% / 71.6%).
  - **The 9th-member scoring holds up:** scored against the 8's spread alone (the first draft, `ZMODE=8`), XAU is strongest 24% of the time and beyond ±2 16%, and the gold rows come out a little worse (66.9%, wrong-way 7.7%).

## ZScoreReversion

On no template since 2026-11-01 (Galib's choice). From 2026-10-31 it was on Fusion's and FTMO's regular and clean templates. The indicator is unchanged and stays installed; add it to a chart by hand.

### 1.10 (2026-10-30)
- **Random-walk line** (Galib's request), under the chip in small type: `random walk 55%   +9 pts`.
  - **What it counts:** the same % on this symbol's own candles, shuffled 20 times (`RW_SHUFFLES`). Each candle opens at the previous close and keeps its own size, so nothing pulls price back. It's built when a candle opens, with a fixed seed.
  - **The gap:** this symbol's % minus the random walk's, in points. Green / red from ±10 (`EDGE_PTS`), grey below, and grey under FEW CASES. Hidden at AT THE MEAN. Hover for both counts.
- **Offline check** (`research/zmr_test/zmr_rules.js` now mirrors the .mq5's shuffle exactly), 9 symbols × M15 / H1 / H4:
  - **Pooled:** random walk 46–67% against the real 50–68%; real prices are on average 1–3 points higher.
  - **Gaps of 10+ points:** 33 of 162 cells.
  - **Consistent across z:** EURGBP (H1, H4), NZDCAD H4 and AUDNZD H4 above the SMA are 12–23 points over their random walks. NAS100 H1 and gold H4 above the SMA are 7–16 under.

### 1.00 (2026-10-30)
- New (Galib's request: a simple panel saying how likely price is to go back to the 20 SMA; he finds the trades with EngulfingOutsideScanner's engulfing at a stretch). Top-right panel, PairStrengthSpread's design:
  - **z:** (close − SMA 20) / population std dev of the same closes on the forming candle, MT5's Bollinger formula, so ±2 = the Bollinger Bands (20, 2).
  - **The %:** of the last 5000 closed candles on the chart's timeframe with z within 0.25 of now's (same side), how many had a wick touch the SMA within 10 candles. Only candles with 10 closed candles after them count. `n` shows how many; hover for the median candles taken.
  - **States:** AT THE MEAN below |z| 1 (no %), FEW CASES under 30 similar candles (grey).
  - **Placement:** sits under PairStrengthSpread / FxMomentumPanel / IndexMomentumPanel when one is on the chart (`InpMarginY` 0).
- **Checked offline** (`research/zmr_test/`, not in git) on Fusion's cache files, 9 symbols × M15 / H1 / H4:
  - **The %:** about 66% at z ±1.5, 56% at ±2, 50% at ±2.5, median about 5 candles.
  - **Random walk:** one built from the same candles shuffled (20 shuffles) scored on average 1–3.5 points lower; real prices beat it in about 60% of cases. EURGBP is clearly above it, and NAS100, GER40 and gold above the SMA below it.
- Object prefix `ZMR_`.

## CandleFib

### 1.00 (2026-10-29)
- New (Galib's request: a fib drawn by hand over a candle lands slightly off its high and low). Hover the mouse over a candle and press F: Fibonacci levels from exactly its high to its low, as a normal MT5 Fibonacci object.
  - **Levels:** 0, 23.6, 38.2, 50, 61.8, 78.6, 100, 138.2, 161.8, labelled `price level` (`0.83008 23.6`), yellow, with a red dashed line between the anchors. They run 10 bars right of the candle.
  - **Direction:** 0 at the end where the candle opened, extensions the way it closed. Bearish: 0 at the high, 161.8 below the low; bullish: the mirror image.
  - **Keys:** F on another candle moves the fib (one at a time); F on the same candle or Shift+F removes it. Keys typed into an edit box are ignored.
  - **Live candle:** the fib follows its high and low until it closes.
  - **Timeframes:** shown on the candle's own timeframe and the lower ones. Removing the indicator deletes the fib; a timeframe change keeps it.
- Object prefix `CFIB_`.

## CandleCountdown

### 1.00 (2026-10-08)
- Countdown to the close of the current candle, updated every second from a timer using broker server time. Shown next to the current candle at the bid, in a chart corner, or both. Format adapts to the timeframe (`mm:ss`, `h:mm:ss`, `Nd hh:mm:ss`); monthly bars count to the real end of the month. Warning colour when `InpWarnSeconds` (30) or less is left, optional sound, optional timeframe prefix. Shows "Waiting for tick" when the bar's time is up but no new bar has started. Object prefix `CandleCD_`.

## DailyPivots

### 1.43 (2026-11-03)
- **No more flicker** (Galib's report: charts flickered when a template loaded, clean ones too). Lines and labels are now updated in place instead of deleted and recreated.
  - **Round lines:** until 1.42 every one was deleted and recreated whenever the visible price range changed. That happened on every scroll or zoom step, on ticks that moved the price scale, and many times while a chart opened: FTMO's log shows up to 9 redraws a second. Now the lines still in range move, and only the ones that left the screen are deleted.
  - **Pivot lines and labels:** the full redraw (new day, history reset, first run) no longer deletes every object first.
- Objects a template saved are deleted once when the indicator starts.
- Levels, colours and inputs are unchanged.

### 1.42 (2026-10-14)
- Close chart button (and the distance box) now work when a pivot line, round-number line or drawing is behind them: both get click priority (`OBJPROP_ZORDER` 1000), and a click inside the button's area closes the chart whichever object MT5 reports.

### 1.41 (2026-10-14)
- Small "Close chart" button on the row under the "Round lines every" box; one click closes the chart window. New input "Show the Close chart button" (on).

### 1.40 (2026-10-13)
- Round-line distance per instrument: a "Round lines every [ ]" box under the bias. Type a distance in price (500 on US30, 0.005 on EURUSD) and press Enter; it's saved for that symbol in `Common\Files\DailyPivots_RoundLines.csv`, used by every chart and every MT5 terminal on the PC, and picked up by open charts within 2 seconds. Blank / `auto` goes back to the automatic spacing. The word after the box shows the source: auto, saved or chart input.
- Input "Spacing of 00 levels" replaced by "Distance between round lines, this chart only" (the gap between neighbouring lines, same as the box). It overrides the saved value on that chart. Charts that had the old input set fall back to the saved / automatic distance.
- New input "Show the Round lines every box".

### 1.32 (2026-10-12)
- US30, NAS100 and HK50 round numbers: 00 every 1000 with the 50s halfway, so a line every 500 points (was every 50). Fixed, not range-based. Also matches the same indices under other broker names (DJ30, WS30, US100, USTEC, NDX, HK33, HSI). Other indices stay at 100.

### 1.31 (2026-10-11)
- Added to the repo. Round-number spacing moved to `Include/RoundNumberStep.mqh` (shared with the RoundNumberAudit script): a power of ten sized to the symbol's 60-day average daily range, starting from 100 pips for forex, 100 points for indices and $1 for oil. The last choice per symbol is kept in the terminal global variable `RN2_STEP_<symbol>` so it doesn't flip day to day.
- Earlier, outside the repo: Fibonacci pivots by default (1.21); "Today only" view with full-width lines as the default, plus yesterday's H / L / C under the bias (1.20); round-number lines with price labels (1.10-1.11); first version with standard / Fibonacci pivots over the last N days and a bias label (1.00).
- Design notes: [docs/DailyPivots.md](docs/DailyPivots.md).

## RoundNumberAudit (script)

### 1.10 (2026-10-11)
- Writes symbol, path, class (forex / index / oil / other), price, 60-day average daily range, 00 spacing and lines per day for every broker symbol to `MQL5\Files\RoundNumberAudit.csv`. Read-only.

## SpreadAudit (script)

### 1.00 (2026-10-22)
- New: writes every broker symbol's usual spread to `MQL5\Files\SpreadAudit-<server>.csv`: median, mean and 90th percentile of the last 28 days' M1 bar spreads, in points, as a % of the median daily range and in basis points. Read-only; symbols it adds to Market Watch are removed again.

## FxHistoryExport (script)

### 1.40 (2026-11-16)
- **Pair set "Oil"** (Galib's request, data for adding XTIUSD / XBRUSD to SmaEngulfScanner): XTIUSD and XBRUSD on M1, M5, M15, H1 and D1 in one run, manifests `manifest_oil_<TF>.csv`. M1 carries the tick volume that a session VWAP (IMM's TODAY) needs; Fusion's terminal cache has no oil M1.
  - M1 and M5 start in 2025 at the earliest (`OIL_FAST_FROM`), so the default "Export from" 2000 doesn't pull 20 years of minute bars; M15, H1 and D1 go back as far as "Export from" and the broker allow.
  - Where XTIUSD / XBRUSD don't exist, other brokers' names are tried (`OIL_ALIASES`: USOIL, UKOIL, WTI, BRENT ..., with any suffix, so FTMO's USOIL.cash / UKOIL.cash). The files keep the names XTIUSD / XBRUSD.

### 1.30 (2026-11-14)
- **Pair set "ZAR and MXN pairs"** (for testing FxMomentumMatrix 1.13 and CurrencyStrengthMatrix 3.10 on them): USDZAR, EURZAR, USDMXN and EURMXN on M15, H12 and D1 in one run, manifests `manifest_zar_mxn_<TF>.csv`, the same way as 1.20's SGD / gold set.

### 1.20 (2026-11-14)
- **New input "Pair set"** (Galib's request, for a longer FxMomentumMatrix test of the SGD pairs and gold). "SGD pairs and gold" exports AUDSGD, CHFSGD, EURSGD, GBPSGD, NZDSGD, SGDJPY, USDSGD, XAUUSD, XAUEUR and XAUAUD on M15, H12 and D1 in one run, ignoring the pair and timeframe inputs. The default, "Pairs and timeframes below", works as 1.10 did.
- Its files go to the same `FMM_export\<server>` folder (`<PAIR>_<TF>.csv`, names the 28 don't use), with their own manifests (`manifest_sgd_gold_<TF>.csv`), so the 28's export is left as it is.
- `research/fmm_test/fmm_extra.js` picks the files up instead of the terminal's cache.

### 1.10 (2026-10-24)
- **Several timeframes in one run** (Galib's request, for the HTF version's data): the Timeframe input is now `InpTimeframes`, a comma-separated list of MT5 names. Unknown names are logged and skipped.
- **New defaults:** H12 and D1 from 2000.01.01, or from as far back as the broker has. Wait per pair 300 s (was 180). For the old M15 export, set Timeframes to `M15` and Export from to `2020.01.01`.
- **One manifest per timeframe** (`manifest_<TF>.csv`), so a run doesn't overwrite another timeframe's. The old `manifest.csv` is left alone.
- The bar files are unchanged: `<PAIR>_<TF>.csv`, same columns.

### 1.00 (2026-10-22)
- New: IndexHistoryExport for the 28 major FX pairs (M15 from 2020 by default), to test FxMomentumMatrix outside MT5.
  - **Output:** `Common\Files\FMM_export\<server>\<PAIR>_M15.csv`, in IndexHistoryExport's format.
  - **Manifest:** also gives each pair's digits and point and the server's GMT offset.
- Broker names: the suffix input, the bare name, then any common suffix. Only the pairs found are added to Market Watch.
- Warns before it starts if "Max bars in chart" is too small for the requested history.

## IndexHistoryExport (script)

### 1.01 (2026-10-17)
- Uses the shared index names and aliases from `Include/IndexSessions.mqh` instead of its own copy. No change in output.

### 1.00 (2026-10-17)
- New. Loads the history of the IndexMomentumMatrix indices from the broker's server and writes it to CSV for testing IMM outside MT5.
  - Defaults: M15 from 2022.01.01.
  - Output: `Common\Files\IMM_export\<server>\<INDEX>_<TF>.csv` plus `manifest.csv`.
  - Broker names are found with IMM's aliases and suffix scan. Files are named by IMM's names, so the tests work on every broker.
  - History length is capped by "Max bars in chart".
- Read-only.

## OpenAllCharts (script)

### 1.20 (2026-10-15)
- New first input "Only close charts (don't open new ones)" (off). On: closes every chart, including the one the script ran on, keeps the charts running an EA (if "Keep charts that run an Expert Advisor" is on), and opens nothing.

### 1.11 (2026-10-14)
- Fix: 1.10 kept every chart as "running an EA" and closed nothing. A chart without an EA returns a NULL string for `CHART_EXPERT_NAME`, and NULL isn't equal to "" in MQL5; it now checks the length instead.
- Each kept chart is logged in the Experts tab with the EA it runs.

### 1.10 (2026-10-14)
- "Close all other charts first" now closes the old charts before opening the new ones and waits (up to 10 s) until MT5 has really closed them. `ChartClose` only queues the request, so in 1.00 the old charts still counted towards the 100-chart limit: with 81 charts open, only 18 of 81 new charts opened (error 4105).
- New input "Keep charts that run an Expert Advisor" (on): charts with an EA are never closed, including the chart the script was started from. 1.00 closed the TradeJournalBridge chart it was started on.
- The template is still checked on the first new chart before anything is closed. The summary line also reports how many charts were closed and kept.

### 1.00 (2026-10-14)
- Opens one chart per Market Watch symbol on the chosen timeframe (default H4) and applies a template to each (default `regular currency pair (clean)`, looked up in `MQL5\Profiles\Templates`). With "Close all other charts first" on, it closes the other charts once the template has loaded on the first new chart, then closes the chart it ran on. Stops with an alert if the template can't be loaded; caps at `CHARTS_MAX` charts.

## TrendPatternScanner

### 1.13 (2026-11-01)
- **A clicked row opens `regular currency pair (clean)`** (Galib's request), instead of `regular currency pair`. It has the same indicators without the 420 saved drawings, which were pasted onto every chart opened.
- The input is renamed `InpOpenTemplate` (was `InpTemplate`), the name CSM, FMM and IMM use, so charts that saved the old template load the new default. A chart with another template typed in goes back to the default too.

### 1.12 (2026-10-14)
- A chart opened by clicking a row gets a template: new input "Template for charts opened from the list", default `regular currency pair` ("" = none). Charts that are already open are only brought to the front, so their drawings stay.

### 1.11 (2026-10-11)
- Alerts only fire while the pattern candle is still the latest closed candle (closed less than one bar ago). Patterns on candles from before a market closed, or found late because history loaded slowly, are still listed but no longer alert.
- A symbol is scanned only once it has been in Market Watch for two scans in a row. Scripts that add every broker symbol for a moment (RoundNumberAudit) no longer cause alerts for symbols you don't watch.

### 1.10 (2026-10-10)
- Follows the TSMomentum v4.10 two-state trend: a pattern is listed when the trend on its symbol / timeframe is on (UPTREND or DOWNTREND) and points the same way.
- Added "Trend stays on until |t| falls below" (default 1.0), same as TSM.
- Removed the per-phase filter toggles and the Baz and phase settings; the trend state doesn't use them.
- Trend column reads UPTREND / DOWNTREND / NO TREND with the t-stat.

### 1.00 (2026-10-10)
- First version. Scans M5, M6, M10, M12, M15, M20, M30 and H1 for engulfing and outside bars on the last closed candle, and lists only the ones in the direction of the TSMomentum v4 trend.
- TSM v4 trend engine built in (same inputs and defaults), computed once per closed candle for symbol / timeframe pairs that have a pattern.
- Per-phase filter toggles, optional dimmed list of filtered patterns, Trend column, trend in alert text.
- Compact rows (time before trend) so the time stays visible on narrow charts at 150% display scaling.
- Rescans every 10 s.

## EngulfingOutsideScanner

### 2.98 (2026-11-05)
- **The time left on each candle** (Galib's ask): under each timeframe's tab, a countdown to its candle's close, e.g. `42m05s`, `5h42m`, `2d09h`. It ticks every second, turns gold in the last 5 minutes, and is white under the selected tab. `ALL` has the caption `closes in`. Hovering over a countdown gives the close time in server time.
  - **Market closed:** `closed` once no scanned symbol has had a price for 5 minutes and the candle has none yet, so over a weekend everything but W1 says `closed` until Monday.
- **A rescan 5 seconds after each candle closes**, as well as every 60 seconds. So a timeframe's rows leave `ALL` when its countdown runs out, and its new signals and alerts come within seconds of the close instead of up to a minute later.
- The panel is about 4 characters wider (about 64), for the countdowns. The rules are unchanged. Details are in [docs/EngulfingOutsideScanner.md](docs/EngulfingOutsideScanner.md#298-the-time-left-on-each-candle).

### 2.97 (2026-11-04)
- **`ALL` shows each timeframe's latest candle** (Galib's choice): only the signals on each timeframe's latest closed candle, the bright rows that can alert, grouped by timeframe, H2 first. In 2.96 it was the newest 30 across all timeframes, so the higher timeframes hardly showed.
  - **Rows:** about 20 at a time in market hours on Fusion's Market Watch. A timeframe with no signal on its latest candle has no rows. A row goes once its timeframe's next candle closes.
  - **Weekends:** only W1 rows, because no other candle can alert then.
- The timeframe tabs are unchanged: each holds its newest 30, however old.
- **Title:** `LIVE SIGNALS` on `ALL`. Hovering over it says what the list holds.
- **Log:** the Experts log prints the `ALL` list, so it lists the latest candles' signals.
- Alerts and the rules are unchanged. Details are in [docs/EngulfingOutsideScanner.md](docs/EngulfingOutsideScanner.md#297-all-shows-each-timeframes-latest-candle).

### 2.96 (2026-11-02)
- **A tab per timeframe** (Galib's choice): buttons above the list, `ALL` and one for each timeframe turned on. `ALL` is 2.95's list. A timeframe's tab holds its own last 30, so higher timeframes aren't crowded out: on Fusion's Market Watch D1's 30 go back about 22 days and W1's about 18 weeks. A click switches at once, without a rescan, and returns to the top of the list.
- **Bright and dim rows:** a row is bright while its candle is still that timeframe's latest closed candle, the only rows that can alert, and dim after that (`InpBullOldColor`, `InpBearOldColor`). About 15 of `ALL`'s 30 are bright on average. Over a weekend every row but W1 is dim.
- **A Sto column:** the stochastic at the signal candle's close, on each row.
- **Shorter candle times:** `Fri 12:00` or `29 Oct` instead of `2026.10.30 12:00`, and `23 Oct 12:00` once the weekday would be ambiguous. Rows are about 60 characters instead of 68.
- **Title:** `LAST 30 D1 SIGNALS` on a tab. New tab colours `InpTabColor`, `InpTabOnColor`.
- **Log:** the Experts log always shows the `ALL` list, so tab clicks don't write to it.
- Alerts, the pattern rules and the stochastic rule are unchanged. Details are in [docs/EngulfingOutsideScanner.md](docs/EngulfingOutsideScanner.md#296-tabs-and-rows-that-say-more).

### 2.95 (2026-11-02)
- **The list holds the last 30 signals** (Galib's request), newest first, across all symbols and timeframes (`InpMaxSignals`). Until 2.94 it held only each timeframe's latest closed candle, so an H2 row went after 2 hours while a Friday H12 row stayed until Monday's first H12 candle closed. The panel's title now reads `LAST 30 SIGNALS`.
- **A row stays until 30 newer signals have come.** On Fusion's history (Oct 2025 – Oct 2026) the 30 go back a median of 6 hours on the Market Watch's 55 symbols, and 12 on the 28 FX pairs. So a D1 or W1 row now leaves within hours instead of lasting as long as its candle: an average list holds 0.6 D1 rows and 0.1 W1.
- **Finding them:** each scan checks the last 50 closed candles on each timeframe (`InpLookback`). That never cut the list short in the test, even on 7 symbols (47 H2 candles back at most).
- **Alerts are unchanged:** only a timeframe's latest closed candle can alert, so the older rows never do. A new W1 pattern still alerts even if 30 newer rows keep it off the list.
- A symbol with too little history for the 50 candles is checked on what it has.
- The pattern and stochastic rules are unchanged. Details are in [docs/EngulfingOutsideScanner.md](docs/EngulfingOutsideScanner.md#295-the-last-30-signals).

### 2.94 (2026-11-01)
- **A clicked row opens `regular currency pair (clean)`** (Galib's request), instead of `regular currency pair`. It has the same indicators without the 420 saved drawings, which were pasted onto every chart opened.
- The input is renamed `InpOpenTemplate` (was `InpTemplate`), the name CSM, FMM and IMM use, so charts that saved the old template load the new default. A chart with another template typed in goes back to the default too.

### 2.93 (2026-10-29)
- **Stochastic on the engulfing candle itself** (Galib's choice): a bullish pattern is listed only when the blue line is below 50 on the engulfing candle, a bearish one only when it is above 50 there. Until 2.92 it was enough for the line to get there on the engulfing candle or one of the 2 before it, so a bullish engulfing could be listed with the line above 50 at its close.
  - **Why:** H12 USDMXN on 29 Oct (Fusion) was listed as `Bull Engulfing, stoch 46`. The 46 was two candles earlier; the engulfed candle was at 54.8 and the engulfing above 60.
  - The input is renamed `InpStochCandles` (was `InpStochBars`), default 1 (was 3), so charts that saved 3 load 1. At 2 or more it works as before, the window stretching over a whole 3- / 4-candle engulfing.
- **Shorter list:** on Fusion's history for the 28 pairs (Oct 2025 – Oct 2026), 43% of engulfings pass instead of 61%, and the panel holds about 11 rows at a time instead of 16. Details are in [docs/EngulfingOutsideScanner.md](docs/EngulfingOutsideScanner.md#293-the-engulfing-candle-only).
- Rolled back to 2.92 and restored the same day (Galib's choice), unchanged.

### 2.92 (2026-10-29)
- **Push notifications on by default** (Galib's request): each scan's new patterns go to the MT5 app on the phone in one push, through the MetaQuotes ID set in Tools > Options > Notifications. Until 2.91 push was off.
- The input is renamed `InpPushNotify` (was `InpPush`), so a chart that saved 2.91's "off" turns push on.
- **Not set up:** if MT5 has push turned off or no MetaQuotes ID, one popup at start-up says how to set it up. `SendNotification()` fails without a word otherwise.
- Patterns in one push are separated by `; ` instead of `, `, which the `, stoch 64` part also uses.

### 2.91 (2026-10-29)
- **Stochastic levels 50 / 50** (Galib's request): a bearish pattern is listed only right after the blue line was above 50, and a bullish one right after it was below 50. 2.90 used SmaEngulfScanner's 80 / 20. The window (the pattern candle or the 2 before it) is unchanged, and exactly 50 doesn't count.
- The inputs are renamed `InpStochBearAbove` / `InpStochBullBelow` (were `InpStochHigh` / `InpStochLow`), so a chart that saved 2.90's 80 / 20 loads 50. Each level can be set from 0 to 100 on its own.
- **Longer list:** on Fusion's history for the 28 pairs (Oct 2025 – Oct 2026), 61% of engulfings pass instead of 22%, and the panel holds about 16 rows at a time instead of 6. Details are in [docs/EngulfingOutsideScanner.md](docs/EngulfingOutsideScanner.md#291-levels-50--50).

### 2.90 (2026-10-29)
- **Stochastic filter**, as in SmaEngulfScanner (Galib's request). A bearish pattern is listed only right after StochDivergence's blue line (Sto Main, 5,3,3) was above 80, and a bullish one right after it was below 20.
  - "Right after" means on the pattern candle or one of the 2 before it. For a 3- / 4-candle engulfing, the window covers the whole pattern.
  - New inputs `InpStochFilter` (on), `InpStochK`, `InpStochSlowing`, `InpStochHigh`, `InpStochLow` and `InpStochBars`, with SmaEngulfScanner's names and defaults. `StochLine` and `StochReached` are copied from it.
  - The header shows `+ STO 20/80`. Alerts and the row tooltip give the line's low / high (`stoch 86`).
- **Outside bars off** by default (Galib's choice). They can still be turned on, and the stochastic filter applies to them too.
- **Much shorter list:** on Fusion's history for the 28 pairs (Oct 2025 – Oct 2026), 22% of engulfings pass the stochastic, and the panel holds about 6 rows at a time instead of 47.
- **Bars read:** 10 closed bars per symbol and timeframe (was 9).
- **Existing charts:** a chart that already runs the scanner keeps its saved `Outside bar` = on. Turn it off in the inputs, or remove the scanner and add it again.

### 2.81 (2026-10-29)
- `EB_PrevOppColor` is on by default: an engulfing must follow a candle of the opposite colour (Galib's choice for this scanner; SmaEngulfScanner keeps it off). In 2.80, 23% of engulfings followed a same-colour candle.
- On Fusion's history (28 pairs, Oct 2025 – Oct 2026), the panel holds about 47 rows at a time: 52 in 2.80, 67 in 2.72. 3- / 4-candle engulfings show up more often (H2: 424 vs 66), because a candle that covers a same-colour candle is now checked as one. Details are in [docs/EngulfingOutsideScanner.md](docs/EngulfingOutsideScanner.md#272-vs-280--281-on-fusions-history).

### 2.80 (2026-10-29)
- Engulfings now follow SmaEngulfScanner's rules (CandleSetups 3.10's), with the same input names and defaults. Galib asked for SmaEngulfScanner's pattern parts. The code is copied from SmaEngulfScanner, not shared, because its rules are frozen for the forward test.
  - **`EngulfRule`** replaces `Engulfing rule`. The default is CandleSetups' **Original**: full body cover (2-pip tolerance) and a close in the top / bottom 40%. Close beyond previous open (the old default), Strict and Either remain options. Charts that run the scanner load the new default, because the input was renamed.
  - **3- and 4-candle engulfing:** an engulfing of the candle 1 or 2 further back when the candles between are pin bars or hanging men (`InpMaxMiddle` 2, `PB_*` / `HM_*`). The panel shows `Engulfing 3c` / `4c`.
  - **Close in its range:** an engulfing must close at or beyond the 78.6% fib of its own range (`InpCloseFib`, 0 = off).
- Outside bars are unchanged.
- **The list gets shorter:** on Fusion's history for the 28 pairs (Oct 2025 – Oct 2026), about 52 rows at a time instead of 67. On D1, engulfings fall from 24% to 12% of candles. Details are in [docs/EngulfingOutsideScanner.md](docs/EngulfingOutsideScanner.md#272-vs-280--281-on-fusions-history).
- **Bars read:** 9 closed bars per symbol and timeframe (was 2). The Pattern column is 2 characters wider. The row tooltip names the pattern in full with its close %.
- TrendPatternScanner keeps the old engulfing rules (Galib's choice).

### 2.72 (2026-10-14)
- Same as TrendPatternScanner 1.12: a chart opened by clicking a row gets the template set in "Template for charts opened from the list" (default `regular currency pair`, "" = none). Charts that are already open are left as they are.

### 2.71 (2026-10-11)
- Renumbered from 2.01. The code came into this repo as 2.70 but was labelled 2.00, so the fixed build looked older than 2.70. The old standalone `EngulfingOutsideScanner` repo then reinstalled its 2.70 (without the fixes below) in every terminal. That repo is archived; this repo is the only master copy now.
- User guide moved here from that repo: [docs/EngulfingOutsideScanner.md](docs/EngulfingOutsideScanner.md).

### 2.01 (2026-10-11)
- Same alert fixes as TrendPatternScanner 1.11: alerts only for the latest closed candle, and only for symbols that stayed in Market Watch for two scans in a row.

### 2.00 (2026-10-10)
- Added to the repo as-is. The code was 2.70 (below) but `#property version` said 2.00.

### 2.70 (2026-10-09)
- New **Engulfing rule** input. The default is now *Close beyond previous candle's open*: the candle only needs to close past the previous candle's open, wherever it opened. The old strict *body engulfs body* rule is still available. Fixes missed patterns where the engulfing candle opened slightly inside the previous body.

### 2.60
- Scrolling is flicker-free. Panel objects are updated in place instead of being deleted and recreated on every scroll step. Rows are mapped by screen slot.

### 2.50
- Clicking a row opens the symbol / timeframe in a new chart window, or brings an existing chart to the front. Removed the "switch this chart" option.

### 2.40
- Added the Ago column: time since the pattern candle closed, in broker server time.

### 2.30
- The list is scrollable: mouse wheel, ▲ ▼ buttons, and page-click on the scrollbar track. A `Rows visible at once` input replaces `Max rows`. The scroll position is kept across re-initialisation.

### 2.20
- The list is sorted newest first by candle close time, instead of highest timeframe first.

### 2.10
- Added the H3 timeframe.

### 2.00 (original numbering, before this repo)
- Added bullish engulfing and bullish outside bars, plus `Show bullish` / `Show bearish` inputs and bull / bear colours.
- Renamed from `BearishPatternScanner` to EngulfingOutsideScanner.

### 1.00
- First version, `BearishPatternScanner`: bearish engulfing (body engulfs body) and bearish outside bars on the last closed candle, across Market Watch symbols on H2, H4, H6, H8, H12, D1 and W1. On-chart panel, click to open, popup / push alerts.

## TSMomentum_v4

### 4.10 (2026-10-10)
- Replaced the 7 phases (EMERGING, HEALTHY, OVEREXTENDED, PULLBACK, RE-ENTRY, BREAKING DOWN, NO TREND) with two states: a trend (UP or DOWN), or NO TREND.
- A trend turns on when |t| reaches the threshold (1.5) and stays on until |t| falls below the new exit level (1.0) or flips sign.
- Why: on simulated prices RE-ENTRY almost never fired, EMERGING also labelled mature trends that had weakened, and |t| hovering around 1.5 flickered between EMERGING and BREAKING DOWN. The two states with the exit buffer turn on / off about 60% less often, and alerts drop from ~9 to ~2 a week per H1 chart.
- Buffer 4 is now the trend state: +1 up, 0 none, -1 down (was phase codes 0-6).
- The BUY / SELL signal is gated on the trend state.
- Alerts fire only when the state switches.
- Removed inputs: healthy t-stat, Baz dead zone, peak level, fade amount, peak window, re-entry window, breakdown bars.
- Panel: headline is UPTREND / DOWNTREND / NO TREND, the hint says when conviction is against the trend, and the threshold shows entry / exit.

### 4.00
- Added to the repo as-is.

## StochDivergence

Popup alert off on every template since 2026-11-06 (Galib's choice): `displayAlert=false` in the 7 templates of each of the 5 MT5 terminals and the 4 clean templates in `Templates/`. Email and push were already off. The indicator is unchanged: added to a chart by hand, its popup is still on by default. Charts that are already open keep the setting they were saved with.

### 2.10 (2026-10-13)
- Fixed lines flashing on and off on lower timeframes. A full recalculation used to delete every line and redraw it, and MT5 forces those often on low and custom timeframes. Now lines that are still valid are left in place, and only lines that no longer apply are removed.
- A full recalculation also runs when the oldest bar is dropped ("Max bars in chart" reached). Before, every bar index moved by one and the next pivot could be skipped.
- New input `LogRebuilds` (on): at most one line a minute in the Experts tab with how many full recalculations happened and why.
- A line saved by a template in a different subwindow is recreated in the right one.

### 2.00 (2026-10-10)
- Detection switched to the FX5 divergence rules so the arrows match the proprietary Stochastic_Divergence(5,3,3). A swing is confirmed by 1 closed bar, and it is compared with the previous main-line swing found behind a signal-line swing at least 5 bars back. Price is compared on the exact pivot bars' Low / High, with no other filters.
- Plots reduced to 4 in this order: Bullish arrow, Bearish arrow, Sto Main, Sto Signal. Same arrow for regular and hidden; the line style tells them apart (solid regular, dotted hidden).
- Inputs renamed to match the proprietary indicator (`KPeriod`, `drawIndicatorTrendLines`, `displayAlert`, ...). Added `MaxPivotDistance` (0 = no limit) and `pushAlert`.
- Scale no longer fixed. Levels at 80 / 50 / 20.
- `OnInit` forces the draw types, so a template saved with an older version can't turn the lines into arrows.
- Added to the repo. Design notes: [docs/StochDivergence.md](docs/StochDivergence.md).

### 1.00 (2026-10-08 to 2026-10-10, outside the repo)
- First version: the indicator's own pivot detection (3 bars left, 2 right), price tolerance, line-break and OB/OS filters, 6 plots, fixed -10 to 110 scale, 14,3,3.
- Then restyled to look like the proprietary indicator (5,3,3, CornflowerBlue / Red, gold and red lines, 80 / 50 / 20) but with the same detection, so its signals still differed.
