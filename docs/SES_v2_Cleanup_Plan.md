# SmaEngulfScanner v2.0 — Post-January Cleanup Plan

> **Timing:** Execute **after** the January 2027 forward test completes (do not modify scanner core during the frozen forward test).
> **Goal:** Strip ~1,200+ lines of dead/legacy code and trim ~156 inputs down to ~25 active inputs while keeping **100% bit-identical signal logic** to `v1.77` (`M5, M6, M10, M12`, CSM-only for FX, IMM + Today for Indices/Oil, `R² >= 0.30`, `B <= 1.50 ATR`, M30 EMA200, R3/S3 stop, **and the trendline break `+` / `~` marker** used daily for discretionary decisions).

---

## 1. Safe Pre-Cleanup Quick Win (Optional Anytime)
- Gate `UpdateLists()`'s `SesFmm::IMC_CalcMomentum` loop behind `if(UsesFmm())` (and skip creating FMM `iATR` handles in `InitLists()` when `!UsesFmm()`).
- Saves ~80 `iATR` handles and ~40 FX momentum calculations per scan with zero effect on CSM or Index/Oil IMM.

---

## 2. Subsystems to Remove in `SES 2.0` (~1,200+ lines)

> **Explicitly KEEP:** Trendline break detector (`+` strong / `~` weak TL, `TlText` / `TlShort`) — used daily for live trade selection.

| Subsystem | Approx. Lines | Why Safe to Remove |
|---|---:|---|
| **`InpListCheck` external indicator cross-checker** | ~320 | Built in v1.36 to verify built-in CSM/FMM against standalone CSM/FMM charts that are no longer run. |
| **`FXVolIndex` / Busy Days (`FXV_*`, `InpBusyDays`)** | ~200 | Permanently off since v1.35 (Nov 7) after OOS replay showed post-15:00 London alerts lost −0.27R to −0.33R. |
| **Built-in FX FMM (`SesFmm` namespace + FMM list mode)** | ~220 | FX runs CSM-only; Indices/Oil use IMM (`IndexMomentumCore.mqh`) separately. |
| **Disabled Quality Filters A, C, D** | ~135 | SwingRoom, OuterBand, and EmaClear permanently off since v1.71 after failing 10-month unseen OOS validation. |
| **Redundant template inputs & legacy TF toggles** | ~150+ | Collapse 4 template inputs into 1 (`SES Chart (clean)`); trim unused M3/M15/M20/M30 & micro-tolerance inputs. |
| **Verbose prose tooltips & 150-line header changelog** | ~200+ | Move historical changelog to `CHANGELOG.md`; keep tooltips short and scannable. |

---

## 3. Target Shape of `SES 2.0`
- **Size:** ~5,578 lines → **~2,200–2,500 lines** (or split cleanly into `Include/Ses*.mqh` modules like `SesChart`).
- **Inputs:** 156 inputs → **~25 clean, everyday inputs** (timeframes, symbols, session hours, `R²`, `B`, CSM min spread, alerts/push, template, theme).
- **Logging:** Optionally review audit items **H1 / H3 / H4** (recording scanner version & active filter settings in Ledger CSV) together with a coordinated `Ledger-app` update once the January dataset is closed.

---

## 4. Verification Before Shipping `SES 2.0`
1. Replay 30 days of historical bars side-by-side (`v1.77` vs `v2.0`) and confirm **100% identical alert timestamps, symbols, timeframes, and directions**.
2. Compile with `deploy.ps1 -Name SmaEngulfScanner` (`0 errors, 0 warnings`).
3. Verify `SesChart` (`CSM_SC_*`, `SES_LT_*`, `SES_LD_*`) and `Ledger` (`_alerts.csv`, `_scanner.json`, `ledger.txt`) contracts remain intact.
