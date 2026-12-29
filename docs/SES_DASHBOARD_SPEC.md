# Single-Chart 3×2 SES Command Center — Implementation Spec

> **Purpose:** Combine all **6 MT5 scanner/context indicators** (currently spread across 3 separate MT5 charts in the `my setup` profile) into **one single full-chart MT5 dashboard** with a clean **3×2 tile grid**, while preserving the exact workflow where clicking a symbol/alert in `SmaEngulfScanner` opens a **new chart** running `SesChart` (`SES Chart (clean).tpl`).

---

## 1. Environment & Verified Baseline

- **Repo Path:** `C:\Users\galib\OneDrive\Desktop\Projects\mt5 indicator`
- **Target MT5 Terminal:** Fusion Markets MetaTrader 5 (build 6410)
  - Data folder: `C:\Users\galib\AppData\Roaming\MetaQuotes\Terminal\930119AA53207C8778B41171FBFFB46F`
  - Clean templates folder: `...\MQL5\Profiles\Templates\`
  - Active profile inspected: `...\MQL5\Profiles\Charts\my setup\chart01.chr`, `chart02.chr`, `chart03.chr`
- **Measured Chart Dimensions (from `my setup\chart01–03.chr`):**
  - Width: **`1447 px`**
  - Height: **`~470–560 px`** with Toolbox/toolbars open (higher when Toolbox is hidden or on a larger monitor).
  - **Design requirement:** Must fit cleanly with **zero overlap and zero text overflow** at **`1447 × 470 px`**, AND scale cleanly up to `1920 × 1000+` / `2560 × 1440` when resized.
- **Deploy / Build Commands (PowerShell 5.1):**
  - Compile & deploy: `powershell -ExecutionPolicy Bypass -File .\deploy.ps1 -Name <IndicatorName> -Rebuild`
  - Build installer: `powershell -ExecutionPolicy Bypass -File .\make-kit.ps1`
  - Never commit `research/` (untracked intentionally).
  - Do **not** commit, push, or publish a GitHub release without explicit user approval.

---

## 2. Target 3×2 Grid Layout & Indicator Inventory

All 6 indicators already have **distinct object prefixes** (zero object-name collisions):

| Slot | Grid Position | Indicator File | Version | Prefix | Role & Click Behavior |
| :---: | :--- | :--- | :---: | :---: | :--- |
| **1** | Top-Left | `SmaEngulfScanner.mq5` | `2.13` | `SES_` | Primary signal scanner (`M5/M6/M10/M12`, CSM-only, R² ≥ 0.30, MaxTrig ≤ 1.50 ATR, PDH off, COIL 3+ GVs). Click cell/alert → **opens new chart** with `SES Chart (clean)`. |
| **2** | Top-Middle | `SesCompanion.mq5` | `1.24` | `SCP_` | Session hours (`PAIRS`, `US IDX`, `GER40`, `UK100`, `OIL`) + today's economic news (`H+M`), phone/Ledger calendar export, and `SCP_RN_*` red-news GVs for `SesChart`. |
| **3** | Top-Right | `CurrencyStrengthMatrix.mq5` | `3.50` | `CSM_` | 12-currency strength bar graph (`8` majors + `SGD/XAU/XAG/MXN`) + scrollable `POTENTIAL TRADES` table (`gap >= 1.00`, `BIAS`, `PIVOT`, `ADX`, `STR`, `GAP`). Click row → opens new chart (`SES Chart (clean)`). |
| **4** | Bottom-Left | `FXVolIndex.mq5` | `1.13` | `FXV_` | 12h volatility bar strip + Day/Week/Month percentile gauges across FX28, SGD/MXN, Metals, Indices, Oil + daily CSV export for Ledger. |
| **5** | Bottom-Middle | `FxMomentumMatrix_H1.mq5` (+ `Include/FxMomentumMatrix.mqh`) | `1.17` | `FMMH1_` | `M15+H1` FX momentum split into `UPTRENDS` / `DOWNTRENDS` (`VALUE`, `MOVE`, `ADX`, `STR`, `PIVOT`). Click row → opens new chart (`SES Chart (clean)`). |
| **6** | Bottom-Right | `IndexMomentumMatrix.mq5` | `2.12` | `IMM_` | `M15+H1` index momentum (`US500, NAS100, US30, US2000, GER40, UK100`, plus optional `XTIUSD, XBRUSD` if desired) with `VALUE`, `MOVE`, `ADX`, `STR`, `PIVOT`, `TODAY`, `CASH`. Click row → opens new chart (`SES Chart (clean)`). |

> **Current profile note:** In `chart03.chr`, `SmaEngulfScanner` still had the legacy `InpTemplate=regular currency pair ltf fx (clean)` saved. In the new single-chart dashboard template, set `InpTemplate=SES Chart (clean)` (and `InpOpenTemplate=SES Chart (clean)` on CSM, FMM, IMM) so every symbol click opens **`SesChart`** (`v2.06` with 1-bar trigger-wick SL, 2h COIL row, and 1h-before/10m-after RED news warning).

---

## 3. Recommended Architecture (Zero Code Duplication)

**Do NOT merge all 6 indicators into one monolithic `.mq5` file.** That would duplicate ~14,000 lines of MQL5 and break maintainability every time `SmaEngulfScanner` or `SesCompanion` is updated.

Instead, build a **lightweight shared dock layout helper** (`Include/DashGrid.mqh`) and attach all 6 existing indicators to **one clean chart** via a ready-to-use template (`SES Dashboard (clean).tpl`):

### A. Shared Helper: `Include/DashGrid.mqh`
Provide a single tiny include (~60 lines) used by all 6 indicators:
- `enum ENUM_DASH_SLOT`:
  - `DASH_OFF = 0` *(Standalone — existing behavior 100% unchanged!)*
  - `DASH_TL  = 1` *(Top-Left: `SmaEngulfScanner`)*
  - `DASH_TM  = 2` *(Top-Middle: `SesCompanion`)*
  - `DASH_TR  = 3` *(Top-Right: `CurrencyStrengthMatrix`)*
  - `DASH_BL  = 4` *(Bottom-Left: `FXVolIndex`)*
  - `DASH_BM  = 5` *(Bottom-Middle: `FxMomentumMatrix_H1`)*
  - `DASH_BR  = 6` *(Bottom-Right: `IndexMomentumMatrix`)*
- `DashTileRect(const int slot, const int chartW, const int chartH, int &x, int &y, int &w, int &h)`:
  - Outer padding: `6 px`, gutter between tiles: `6 px`.
  - **Column split (asymmetric to fit wide right-hand tables cleanly):**
    - Col 0 (Left: `SES`, `FXV`): **`31%`** (`~442 px` at `1447 px`)
    - Col 1 (Middle: `SCP`, `FMM`): **`31%`** (`~442 px` at `1447 px`)
    - Col 2 (Right: `CSM`, `IMM`): **`38%`** (`~539 px` at `1447 px`)
  - **Row split:**
    - Row 0 (Top): **`50%`** (`~226–271 px` at `470–560 px`)
    - Row 1 (Bottom): **`50%`** (`~226–271 px` at `470–560 px`)
  - Always forces `CORNER_LEFT_UPPER` when `slot > 0` so all 6 tiles share one exact coordinate system and never collide on resize.
- `DashFitFont(const int baseFont, const int tileW, const int targetCols)`:
  - Automatically steps font size down (`9 → 8 → 7 → 6`) when docked on compact chart widths (`1447 px`) so text never overflows the tile's right edge, while keeping `8–9 pt` on large monitors (`1920+ px`).
- `DashHitTile(const int mx, const int my, const int x, const int y, const int w, const int h)`:
  - Used for mouse-wheel / click routing so scrolling or clicking inside one tile only affects **that** tile.

### B. Per-Indicator Changes (Minimal & Backwards-Compatible)
Add `input ENUM_DASH_SLOT InpDashSlot = DASH_OFF;` to each of the 6 indicators (default `DASH_OFF`, so standalone charts remain 100% untouched):

1. **`SmaEngulfScanner.mq5` (Slot 1 — Top-Left):**
   - When docked (`InpDashSlot != DASH_OFF`):
     - Anchor panel at `(tx, ty)` with fixed outer box `(tw, th)`.
     - Compute `maxVisibleRows` strictly from `th` (never exceed `ty + th`).
     - Keep compact header + active/recent alert strip + `Eligible / All` pill + scrollable pair rows + COIL 3+ strip inside `(tw, th)`.
     - **Important:** Do **not** overwrite global chart mouse/scroll flags destructively when multiple docked indicators share one chart — guard `CHART_EVENT_MOUSE_WHEEL` safely so all 6 scrollable tiles can receive wheel events based on cursor `(x, y)` inside their tile!
     - Keep `ChartOpen(..., _Period)` + `ChartApplyTemplate(..., InpTemplate)` opening a **new chart** with `SES Chart (clean)`.

2. **`SesCompanion.mq5` (Slot 2 — Top-Middle):**
   - Already supports height-capped scrolling (`g_newsFit`) and Compact hours mode (`g_hourMode = 0`)!
   - When docked: force `CORNER_LEFT_UPPER`, box `(tx, ty, tw, th)`, cap `g_newsFit` strictly inside `th`, default Compact hours mode, truncate news titles cleanly to fit `tw`, and render click-detail popups inside or anchored cleanly within the tile (never off-screen).

3. **`CurrencyStrengthMatrix.mq5` (Slot 3 — Top-Right — Tightest Fit!):**
   - Currently the widest panel (~760 px standalone at font 10).
   - In Slot 3 (`38%` width = **`~539 px`** at `1447 px`):
     - Auto-step font to `7 pt` (or `8 pt` on 1920+ px), tighten column padding, shorten bar track width slightly, and drop the redundant `OPEN` button column in dock mode (since **clicking anywhere on a trade row already opens the chart** in v3.50!).
     - Cap both the 12-currency strength column and the `POTENTIAL TRADES` list strictly inside `th` with independent scroll inside the tile.

4. **`FXVolIndex.mq5` (Slot 4 — Bottom-Left):**
   - Currently tall standalone because it shows all 5 market groups (`FX 28`, `SGD·MXN`, `METALS`, `INDICES`, `OIL`) vertically (~550 px tall).
   - When docked into `th` (`~230–270 px` at `470–560 px` height):
     - Keep the compact header + `Last 12h` mini bar strip at the top, and make the 5 market-group gauge blocks **scrollable inside `(tx, ty, tw, th)`** (mouse wheel or compact `▲/▼` page toggle, showing `FX 28` + `SGD·MXN` first and scrolling smoothly to `METALS`, `INDICES`, `OIL` — exactly matching the mockup!).

5. **`FxMomentumMatrix_H1.mq5` / `Include/FxMomentumMatrix.mqh` (Slot 5 — Bottom-Middle):**
   - When docked: lock to `(tx, ty, tw, th)`, auto-fit font (`7–8 pt`), show compact `UPTRENDS` / `DOWNTRENDS` summary pills at top, and cap + scroll the pair list strictly inside `th`.

6. **`IndexMomentumMatrix.mq5` (Slot 6 — Bottom-Right):**
   - In Slot 6 (`38%` width = `~539 px`, `6–8` rows):
     - Fits all 6 indices (`US500, NAS100, US30, US2000, GER40, UK100`) — and even `XTIUSD, XBRUSD` if added to `InpIndexList` — comfortably inside `th` with zero scrolling needed!
     - Auto-fit font + compact column spacing so `INDEX | VALUE + BAR | MOVE | ADX | STR | PIVOT | TODAY | CASH` all fit inside `tw` cleanly.

### C. Shared-Chart Thread & Interaction Rules (Critical MT5 Guardrails)
Because all 6 indicators run on **one MT5 chart** (one indicator thread):
1. **Unique Prefixes Already Verified:** `SES_`, `SCP_`, `CSM_`, `FXV_`, `FMMH1_`, `IMM_`. Never call `ObjectsDeleteAll(0)` without a prefix!
2. **No Chart-Wide Visual Fighting:** Only the template hides candles/grid/axes (`background_color=723723` / `C'11,13,18'`, `mode=2`, `chartline_color=clrNONE`, `grid=0`, `volume=0`, `bidline=0`, `ticker=0`, `ohlc=0`, `one_click=0`, `show_date_scale=0`, `show_price_scale=0`). Individual indicators must **not** reset chart colors/flags in `OnDeinit()` when `InpDashSlot != DASH_OFF`.
3. **Mouse-Wheel Routing:** Every scrollable indicator checks `CHARTEVENT_MOUSE_MOVE` (track last `(g_mx, g_my)` or use `lparam/dparam` on wheel) and only scrolls if the cursor is inside its own tile `(tx..tx+tw, ty..ty+th)`.
4. **Redraw Discipline:** Keep diffed draw signatures (`g_lastDrawSig`) and staggered/throttled `5s` timers (`InpRefreshSeconds = 5`) so the shared thread stays snappy with zero flicker.
5. **Chart Resize:** All 6 indicators redraw cleanly on `CHARTEVENT_CHART_CHANGE` whenever `CHART_WIDTH_IN_PIXELS` or `CHART_HEIGHT_IN_PIXELS` changes.

---

## 4. Template Deliverable: `SES Dashboard (clean).tpl`

Create & deploy `SES Dashboard (clean).tpl` in `MQL5\Profiles\Templates\` (and copy into `Templates\` in repo if tracked):
- Dark canvas background (`C'11,13,18'`), hidden candles/bars/line, hidden grid, hidden volume, hidden bid/ask lines, hidden OHLC/ticker, hidden price & date scales (`CHART_SHOW_PRICE_SCALE=0`, `CHART_SHOW_DATE_SCALE=0`).
- Pre-attaches all 6 indicators with:
  - `SmaEngulfScanner`: `InpDashSlot=1`, `InpTemplate=SES Chart (clean)`, current v2.13 defaults (`M5/M6/M10/M12`, `CSM-only`, `R²=0.30`, `MaxTrig=1.50`, `EligibleOnly=true`)
  - `SesCompanion`: `InpDashSlot=2`, `InpMinImportance=1` (H+M), `InpPhoneExport=true`, `InpLedgerExport=true`
  - `CurrencyStrengthMatrix`: `InpDashSlot=3`, `InpOpenTemplate=SES Chart (clean)`, `InpExtraCcy=true`
  - `FXVolIndex`: `InpDashSlot=4`, `InpExtraPairs=true`, `InpIndices=true`, `InpOil=true`, `InpHistoryFile=true`
  - `FxMomentumMatrix_H1`: `InpDashSlot=5`, `InpOpenTemplate=SES Chart (clean)`, `InpExtraPairs=true`
  - `IndexMomentumMatrix`: `InpDashSlot=6`, `InpOpenTemplate=SES Chart (clean)` (and optionally include `XTIUSD,XBRUSD` if user wants all 8 instruments shown in the mockup!)

---

## 5. Acceptance Criteria & Verification Plan

1. **Deterministic Compilation:** All 6 indicators compile via `deploy.ps1 -Rebuild` with **`0 errors, 0 warnings`** on Fusion Markets MetaTrader 5.
2. **Zero Standalone Regression:** With `InpDashSlot = DASH_OFF` (default), every indicator renders identically to before.
3. **Zero Overlap / Clipping at Target Size:** Loading `SES Dashboard (clean).tpl` on a **`1447 × 470` to `1447 × 560`** chart (and maximized full-screen) shows all 6 tiles cleanly separated with `6 px` gutters, no overlapping labels, and working per-tile scrollbars.
4. **Click-to-Chart Workflow Verified:** Clicking any symbol/alert in `SmaEngulfScanner` (and pairs in CSM/FMM/IMM) opens a **new separate chart** with `SES Chart (clean)` (`SesChart v2.06` — 1-bar trigger-wick SL, 2h COIL row, 1h-before/10m-after RED news warning), leaving the 6-in-1 dashboard chart untouched.
5. **All Background Services Intact:** `SmaEngulfScanner` alerts + Ledger heartbeat + `SES_CLG_*` COIL GVs, `SesCompanion` calendar JSON exports + `SCP_RN_*` red-news GVs, and `FXVolIndex` daily CSV all continue working normally.
6. **Git / Release:** Do **not** commit, push, or publish a GitHub release until the user inspects the dashboard in MT5 and confirms.
