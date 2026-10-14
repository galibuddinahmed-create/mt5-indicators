# EngulfingOutsideScanner (MT5)

An MT5 indicator that you attach to **one chart**. It scans **every symbol in Market Watch** on **H2, H3, H4, H6, H8, H12, D1 and W1** for **bullish and bearish engulfing** candles and **outside bars**, then lists what it finds in a scrollable panel on that chart.

- Source: [`EngulfingOutsideScanner.mq5`](../EngulfingOutsideScanner.mq5)
- Compiled build: [`EngulfingOutsideScanner.ex5`](../EngulfingOutsideScanner.ex5)
- Install / update: [`deploy.ps1`](../deploy.ps1)
- History: [`CHANGELOG.md`](../CHANGELOG.md)

Current version: **2.72**

---

## What the panel shows

```
PATTERN SCANNER  |  28 symbols x 8 TF  |  5 bull  4 bear
Last scan 14:32:05  |  click a row to open
TF   Symbol       Pattern                Candle           Ago
H2   EURUSD       Bull Engulfing         2026.10.09 12:00 35m
H4   XAUUSD       Bear Outside Bar       2026.10.09 08:00 3h 35m
D1   GBPJPY       Bear Engulf + Outside  2026.10.08       1d 2h
...
Rows 1-20 of 57  |  mouse wheel or arrows to scroll
```

| Column  | Meaning |
|---------|---------|
| TF      | Timeframe where the pattern formed |
| Symbol  | Market Watch symbol |
| Pattern | `Bull`/`Bear` + `Engulfing`, `Outside Bar`, or `Engulf + Outside` when the candle is both |
| Candle  | **Open** time of the pattern candle (date only for D1/W1), as shown on the chart |
| Ago     | Time since the pattern candle **closed** (the moment the pattern was confirmed), in broker server time |

- **Order:** newest first, by candle close time. When several candles close at the same time, the lower timeframe comes first, then symbols A to Z.
- **Colours:** green rows are bullish and red rows are bearish. A brighter shade means the candle is both an engulfing and an outside bar.
- **Clicking a row** opens that symbol and timeframe in a **new chart window** with your template applied (input "Template for charts opened from the list", default `regular currency pair`). If that chart is already open, it's brought to the front instead and left as it is.
- **Scrolling:** use the mouse wheel over the panel (3 rows per notch), the ▲ ▼ buttons (1 row), or click the scrollbar track above or below the thumb (1 page). While the pointer is over the panel, the chart underneath does not scroll.
- **Header:** shows the symbol count, timeframe count, and bullish/bearish totals. While MT5 is still downloading history for some symbol/timeframe pairs, it also shows `loading history: N`.

---

## Pattern rules

All patterns are checked on the **last closed candle** (bar 1) against the candle before it (bar 2). The candle that is still forming is never used. Once the next candle closes, a pattern drops off the list.

A doji (close == open) is neither bullish nor bearish, so it is never reported.

### Engulfing: rule set by the `Engulfing rule` input

**`Close beyond previous candle's open` (default)**
- Bearish: the previous candle is bullish **and** the current candle is bearish **and** `close < previous open`.
- Bullish: the previous candle is bearish **and** the current candle is bullish **and** `close > previous open`.
- Where the current candle opened does not matter, so it may open slightly inside the previous body. This catches the common forex case where the new candle opens a tick or two away from the previous close.

**`Strict: body engulfs previous body`**
- Bearish: previous bullish, current bearish, `open >= previous close` **and** `close <= previous open`, and the bodies are not identical.
- Bullish: the mirror image.

### Outside bar

- `high > previous high` **and** `low < previous low`.
- The direction comes from the current candle: `close > open` means bullish, `close < open` means bearish.

---

## Inputs

| Group | Input | Default | Notes |
|-------|-------|---------|-------|
| Timeframes | Scan H2 / H3 / H4 / H6 / H8 / H12 / D1 / W1 | all on | Turn each timeframe on or off |
| Patterns | Show bullish patterns | on | |
| | Show bearish patterns | on | |
| | Engulfing | on | |
| | Engulfing rule | Close beyond previous candle's open | or Strict body engulfing |
| | Outside bar | on | |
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
- **Scan loop:** for each `SymbolName(i, true)` (Market Watch) × each enabled timeframe, it calls `CopyRates(sym, tf, 1, 2, rates)`. With a non-series array, `rates[0]` is bar 2 (the previous candle) and `rates[1]` is bar 1 (the last closed candle).
- **History not ready:** `CopyRates` returns fewer than 2 bars while MT5 downloads data for another symbol or timeframe. Those pairs are counted as *pending*, and the timer drops to 5 s (up to 12 retries) before returning to the normal interval.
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
- On displays with Windows scaling above 100%, mouse-wheel hit-testing over the panel may be offset. The ▲ ▼ buttons and the track always work.
- **Ago** keeps counting through weekends and market closures.
