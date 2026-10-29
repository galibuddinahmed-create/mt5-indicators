# EngulfingOutsideScanner (MT5)

An MT5 indicator that you attach to **one chart**. It scans **every symbol in Market Watch** on **H2, H3, H4, H6, H8, H12, D1 and W1** for **bullish and bearish engulfing** candles and **outside bars**, then lists what it finds in a scrollable panel on that chart. Since 2.80 the engulfing rules are SmaEngulfScanner's (CandleSetups 3.10's), including the 3- and 4-candle engulfing.

- Source: [`EngulfingOutsideScanner.mq5`](../EngulfingOutsideScanner.mq5)
- Compiled build: [`EngulfingOutsideScanner.ex5`](../EngulfingOutsideScanner.ex5)
- Install / update: [`deploy.ps1`](../deploy.ps1)
- History: [`CHANGELOG.md`](../CHANGELOG.md)

Current version: **2.81**

---

## What the panel shows

```
PATTERN SCANNER  |  28 symbols x 8 TF  |  5 bull  4 bear
Last scan 14:32:05  |  click a row to open
TF   Symbol       Pattern                  Candle           Ago
H2   EURUSD       Bull Engulfing           2026.10.09 12:00 35m
H4   XAUUSD       Bear Outside Bar         2026.10.09 08:00 3h 35m
H4   AUDCAD       Bull Engulfing 3c        2026.10.09 08:00 3h 35m
D1   GBPJPY       Bear Engulf + Outside    2026.10.08       1d 2h
...
Rows 1-20 of 57  |  mouse wheel or arrows to scroll
```

| Column  | Meaning |
|---------|---------|
| TF      | Timeframe where the pattern formed |
| Symbol  | Market Watch symbol |
| Pattern | `Bull`/`Bear` + `Engulfing`, `Outside Bar`, or `Engulf + Outside` when the candle is both. `3c` / `4c` marks a 3- or 4-candle engulfing (2.80), e.g. `Bull Engulfing 3c`, `Bear Engulf 4c + Outside` |
| Candle  | **Open** time of the pattern candle (date only for D1/W1), as shown on the chart |
| Ago     | Time since the pattern candle **closed** (the moment the pattern was confirmed), in broker server time |

- **Row tooltip (2.80):** names the pattern in full and where the candle closed in its range, e.g. `Click to open AUDCAD H4 | engulfing after 1 indecision candle, close 86%`.

- **Order:** newest first, by candle close time. When several candles close at the same time, the lower timeframe comes first, then symbols A to Z.
- **Colours:** green rows are bullish and red rows are bearish. A brighter shade means the candle is both an engulfing and an outside bar.
- **Clicking a row** opens that symbol and timeframe in a **new chart window** with your template applied (input "Template for charts opened from the list", default `regular currency pair`). If that chart is already open, it's brought to the front instead and left as it is.
- **Scrolling:** use the mouse wheel over the panel (3 rows per notch), the ▲ ▼ buttons (1 row), or click the scrollbar track above or below the thumb (1 page). While the pointer is over the panel, the chart underneath does not scroll.
- **Header:** shows the symbol count, timeframe count, and bullish/bearish totals. While MT5 is still downloading history for some symbol/timeframe pairs, it also shows `loading history: N`.

---

## Pattern rules

All patterns are checked on the **last closed candle** (bar 1) against the candle before it (bar 2). The candle that is still forming is never used. Once the next candle closes, a pattern drops off the list.

A doji (close == open) is neither bullish nor bearish, so it is never reported. The direction of every pattern is the candle's colour.

### Engulfing (SmaEngulfScanner's rules since 2.80)

Since 2.80 the engulfing rules are a copy of SmaEngulfScanner's, which ports CandleSetups 3.10's `Detect()` (separate repo `galibuddinahmed-create/CandleSetups`). The input names, labels and defaults are the same as in SmaEngulfScanner, with two exceptions:
- `EB_SkipIfOutside` is not here, because a candle that is both patterns is listed as `Engulf + Outside`.
- `EB_PrevOppColor` is **on** since 2.81 (Galib's choice for this scanner). SmaEngulfScanner and CandleSetups have it off. The details are in [SmaEngulfScanner.md](SmaEngulfScanner.md#triggers-candlesetups-rules-patternsat-bodypct-inbody-closetop-closebot).

A bullish engulfing needs all three of these (bearish is the mirror):

1. **The engulfing**, by `EngulfRule`:

   | `EngulfRule` | Bullish engulfing (bearish is the mirror) |
   |---|---|
   | **Original** (default) | A bullish candle whose body is at least `EB_SizeRatioPct` % (100) of the previous body. Its body top ≥ the previous body top − tol and its body bottom ≤ the previous body bottom + tol, where tol = `EB_TolerancePips` (2 pips). Its body is `EB_MinBodyPct`…`EB_MaxBodyPct` % of its range. It closes in the top `EB_CloseWithinXpct` % (40) of its range. With `EB_PrevOppColor` (on since 2.81), the previous candle must be bearish. Option: `EB_MustBreak` (close above the previous high). |
   | Close beyond previous open | The previous candle is bearish, this one bullish, and close > the previous open. This was the default until 2.72. |
   | Strict | The previous candle is bearish, open ≤ the previous close, close ≥ the previous open, and the bodies are not identical. |
   | Either | Close OR Original. |

2. **Or a 3- or 4-candle engulfing:** when the candle doesn't engulf the one before it, the candle 1 or 2 further back (up to `InpMaxMiddle`, 0–2) counts as the engulfed candle when:
   - it is the opposite colour;
   - every candle between is a CandleSetups pin bar or hanging man, pointing either way;
   - the engulfing candle engulfs it by `EngulfRule`.

   The 2-candle engulfing is tried first, then 1 candle between, then 2. The panel shows `3c` / `4c`.

   | Pattern | Rule (either way; CandleSetups' defaults) |
   |---|---|
   | Pin bar | The outer wick is at least `PB_MinOuterWickPct` (50) % of the range, and the close is in the other `PB_CloseWithinXpct` (50) %. The tip goes beyond the lowest low / highest high of the `PB_ClearBars` (5) candles before it, by `PB_ClearPips`. **`PB_ClearPips` is 0** (SmaEngulfScanner's choice; CandleSetups uses 10). `PB_CheckColor` is off. |
   | Hanging man | The inner wick is at least `HM_MinInnerWickPct` (50) % of the range, and the close is in the `HM_CloseWithinXpct` (50) % at that end. The candle is at the extreme of the `HM_MinTrendBars` (5) candles before it (within `HM_TolerancePips`, 2). The close before it is above / below the close 5 candles back. |

3. **The close in its range:** with `InpCloseFib` (78.6), the engulfing candle closes at or beyond that fib level of its own range. For a bullish candle that is `close ≥ low + 0.786 × (high − low)`, and for a bearish one `close ≤ high − 0.786 × (high − low)`. 0 = off. This is stricter than the Original rule's own "top 40%". It applies to engulfings only, not to outside bars.

**Pip:** worked out per symbol: `SYMBOL_POINT` × 10 on 3- and 5-digit symbols, else one point (CandleSetups' rule). On indices and some metals one pip is one point.

### Outside bar

- `high > previous high` **and** `low < previous low`.
- The direction comes from the current candle: `close > open` means bullish, `close < open` means bearish.
- Unchanged in 2.80. The close-in-range filter doesn't apply to it. So a candle whose engulfing fails the filter can still be listed as an outside bar.

### 2.72 vs 2.80 / 2.81 on Fusion's history

The test replayed the rule sets on Fusion's H2–W1 cache files: the 28 FX pairs, candles from 1 Oct 2025 to 29 Oct 2026, with a JavaScript copy of the rules (read-only, not in the repo). Each closed candle was treated as the last closed candle. 2.80 had `EB_PrevOppColor` off; 2.81 has it on.

| TF | Engulfing 2.72 | 2.80 | 2.81 | 2.81's 3c / 4c | Listed 2.72 → 2.81 |
|---|---|---|---|---|---|
| H2 | 23.6% | 18.7% | 14.4% | 424 / 32 | 30.1% → 23.1% |
| H4 | 23.8% | 17.1% | 13.6% | 134 / 13 | 31.3% → 23.9% |
| H12 | 23.4% | 14.0% | 11.4% | 62 / 6 | 29.7% → 20.8% |
| D1 | 24.1% | 11.8% | 9.2% | 26 / 2 | 29.3% → 17.9% |
| W1 | 25.4% | 7.2% | 6.5% | 3 / 0 | 29.0% → 14.7% |

The percentages are shares of all pair-candles; "Listed" is engulfing or outside bar.

- **Panel:** about 67 rows at a time on the 28 pairs × 8 timeframes in 2.72, 52 in 2.80 and 47 in 2.81. The cut grows with the timeframe, because the 2-pip tolerance and the 78.6% close matter more on big candles.
- **Which engulfings (2.81):**
  - 35,225 were found by both 2.72 and 2.81.
  - 29,880 were only in 2.72. They are dropped, mostly by the full-body cover and the close filter.
  - 2,080 are only in 2.81 (12,042 in 2.80).
- **Same-colour engulfed candle:** 23% of 2.80's engulfings followed a candle of the same colour, because `EB_PrevOppColor` was off as in CandleSetups and SmaEngulfScanner 1.19. Galib turned it on for this scanner in 2.81, so there are none now.
- **3- / 4-candle engulfings:** more in 2.81 than in 2.80 (H2: 424 vs 66). A candle that covers a same-colour candle is no longer a 2-candle engulfing, so the 3- / 4-candle check runs on it. Even so, they are under 0.5% of candles.

---

## Inputs

| Group | Input | Default | Notes |
|-------|-------|---------|-------|
| Timeframes | Scan H2 / H3 / H4 / H6 / H8 / H12 / D1 / W1 | all on | Turn each timeframe on or off |
| Patterns | Show bullish patterns | on | |
| | Show bearish patterns | on | |
| | Engulfing | on | |
| | Outside bar | on | |
| | Engulfing must close at or beyond this fib % of its own range (`InpCloseFib`) | 78.6 | 0 = off. Engulfings only (2.80) |
| Engulfing (CandleSetups 3.10's rule) | `EngulfRule` | Original | or Close beyond previous open, Strict, Either. Until 2.72 this was `Engulfing rule`, with the default Close |
| | `EB_CloseWithinXpct`, `EB_MinBodyPct`, `EB_MaxBodyPct`, `EB_SizeRatioPct`, `EB_TolerancePips` | 40, 0, 100, 100, 2 | Original rule only |
| | `EB_MustBreak`, `EB_PrevOppColor` | off, on | Original rule only. `EB_PrevOppColor` is on since 2.81 (SmaEngulfScanner: off) |
| Engulfing after indecision candles | `InpMaxMiddle` | 2 | Up to this many pin bars / hanging men between the engulfed candle and the engulfing (0–2). 0 = 2-candle engulfing only |
| | `PB_CloseWithinXpct`, `PB_MinOuterWickPct`, `PB_ClearBars`, `PB_ClearPips`, `PB_CheckColor` | 50, 50, 5, 0, off | Pin bars |
| | `HM_CloseWithinXpct`, `HM_MinInnerWickPct`, `HM_MinTrendBars`, `HM_TolerancePips` | 50, 50, 5, 2 | Hanging men |
| Scanning & alerts | Rescan every N seconds | 60 | Minimum 5. Retries every 5 s while history is loading (up to 12 times) |
| | Popup alert when a new pattern appears | on | One `Alert()` per new pattern |
| | Push notification when a new pattern appears | off | One combined push per scan (max 255 chars, because MT5 limits push rate) |
| | Print the list to the Experts log when it changes | on | Printed only when the set of patterns changes |
| Panel | Panel X / Y offset | 10 / 25 | Pixels from the top-left corner |
| | Font size | 9 | Uses the Consolas font (monospace) so the columns line up |
| | Rows visible at once | 20 | Minimum 5. Scroll to see the rest |
| | Colours | | Background, border, header, info, bull, bull+both, bear, bear+both, scrollbar track, thumb |
| | Template for charts opened from the list | `regular currency pair` | Name of a template in `MQL5\Profiles\Templates` (with or without `.tpl`). Applied only to charts the scanner opens, not to ones already open. Empty = no template. A terminal without that template opens the chart with MT5's default |

---

## Installing and updating

From the repo root:

```powershell
powershell -ExecutionPolicy Bypass -File .\deploy.ps1 -Name EngulfingOutsideScanner
```

It copies the `.mq5` to every MT5 terminal on this PC, compiles it there, and copies the `.ex5` back into the repo and Documents. See the repo's `CLAUDE.md` for the full workflow.

Then, in MT5: **Navigator → right-click Indicators → Refresh**. If an older copy is already on a chart, remove it and attach it again so the new build loads.

---

## How it works (for developers)

- **No buffers or plots** (`indicator_plots 0`). All work happens in `OnTimer()`, not `OnCalculate()`, so the scan doesn't depend on ticks arriving on the host chart.
- **Scan loop:** for each `SymbolName(i, true)` (Market Watch) × each enabled timeframe, it calls `CopyRates(sym, tf, 1, BarsNeeded(), rates)`. With a non-series array, the last element is bar 1 (the last closed candle) and the one before it is bar 2.
- **Bars copied (2.80):** `BarsNeeded()` = `max(PB_ClearBars, HM_MinTrendBars) + InpMaxMiddle + 2`, which is 9 with the defaults (2 until 2.72). That covers the 4-candle engulfing and the look-back of its oldest indecision candle. It is the same count SmaEngulfScanner uses for its last closed candle.
- **Pattern code (2.80):**
  - `DetectPattern` → `EngulfAt` (SmaEngulfScanner's `TriggerAt` without the outside bar) → `EngulfOf` / `IndecisionAt`. The outside-bar test is in `DetectPattern`.
  - `ClosePct`, `BodyPct`, `InBody`, `CloseTop`, `CloseBot`, `EngulfOf` and `IndecisionAt` are copied verbatim from `SmaEngulfScanner.mq5`, not shared through an include. SmaEngulfScanner's rules are frozen for Galib's forward test, so it shouldn't be edited or recompiled for this.
  - If SmaEngulfScanner's (CandleSetups') engulfing rules change, port the change here by hand.
  - `Hit.mid` and `Hit.closePct` feed `PatternName` (`3c` / `4c`) and the row tooltip (`PatternDetail`).
- **History not ready:** `CopyRates` returns fewer bars than asked while MT5 downloads data for another symbol or timeframe. Those pairs are counted as *pending*, and the timer drops to 5 s (up to 12 retries) before returning to the normal interval.
- **Sorting:** insertion sort by candle close time (`barTime + PeriodSeconds(tf)`) descending, then timeframe ascending, then symbol.
- **Panel:** built from `OBJ_RECTANGLE_LABEL`, `OBJ_LABEL` and `OBJ_BUTTON` objects, all prefixed `EOS_`. Objects are **updated in place**, never deleted and recreated, so scrolling doesn't flicker. Row labels are named by screen slot (`EOS_row_0..N`), and `g_slotHit[]` maps each slot to its index in `g_hits[]`. Unused objects are removed after each draw. Panel width is measured with `TextGetSize()` over all rows, so it doesn't change while scrolling.
- **Mouse:** turns on `CHART_EVENT_MOUSE_MOVE` and `CHART_EVENT_MOUSE_WHEEL`. While the cursor is over the panel, it turns off `CHART_MOUSE_SCROLL` and `CHART_KEYBOARD_CONTROL`. The original values are restored in `OnDeinit`.
- **Alert memory:** a terminal global variable `EOS_A_<symbol>_<tf>` stores the last bar time alerted, so reloading the indicator or switching charts never repeats an alert. The very first time a pair is seen (no global variable yet), the bar is recorded silently so attaching the indicator doesn't flood you with alerts.
- **Alert rules (2.71):** a pattern alerts only while its candle is still the latest closed candle in real time (`IsFresh`); older ones (market closed, history that loaded late) are listed but never alerted. A symbol is scanned only once it was in Market Watch at the previous scan too (`g_prevSyms`), so scripts that add every broker symbol for a moment (RoundNumberAudit) don't cause alerts. Same rules as TrendPatternScanner 1.11.
- **Scroll memory:** a temporary global variable `EOS_S_<chartId>` keeps the scroll position across re-initialisation. It is deleted when the indicator is removed.
- **Opening charts:** `ChartFirst`/`ChartNext` look for an existing chart with the same symbol and timeframe (`CHART_BRING_TO_TOP`). Otherwise it calls `ChartOpen`, then `ChartApplyTemplate` on the new chart with `TemplatePath()` (`\Profiles\Templates\<name>.tpl`; the leading backslash makes MT5 look relative to the terminal's `MQL5` folder). Existing charts are never re-templated, so drawings on them survive (2.72).

---

## Known limitations and checks when a pattern seems missing

- Only the **last closed candle** is checked. Older patterns are not listed.
- Only **Market Watch** symbols are scanned. Add a pair there to include it.
- Timeframes below H2 are not scanned.
- With the **Strict** engulfing rule, a candle that opens even one tick inside the previous body is rejected. This was the cause of missed patterns before v2.70.
- With the **Original** rule (default since 2.80), the engulfing body must cover the previous body to within `EB_TolerancePips` (2 pips). On H4–W1 that is a small allowance, so a candle that opens a few pips inside the previous body is rejected. The rule must also close in the top / bottom 40%, and the close filter needs 78.6%. Use `EngulfRule` = Either, `InpCloseFib` = 0 or `EB_PrevOppColor` off for a longer list.
- An engulfing that fails the close filter is still listed when the candle is also an outside bar, as `Outside Bar`.
- On displays with Windows scaling above 100%, mouse-wheel hit-testing over the panel may be offset. The ▲ ▼ buttons and the track always work.
- **Ago** keeps counting through weekends and market closures.
