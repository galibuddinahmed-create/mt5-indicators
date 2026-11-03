# DailyPivots: design notes

Everything needed to change DailyPivots later without rediscovering it: what it draws, every input, how the code is laid out, how the round-number spacing is chosen and why, the data behind those choices, known issues and how to test a change.

| File | Role |
|---|---|
| `DailyPivots.mq5` | the indicator (version 1.43) |
| `Include/RoundNumberStep.mqh` | round-number spacing rule, shared with the audit script |
| `Scripts/RoundNumberAudit.mq5` | script: runs the rule over every broker symbol and writes a CSV (version 1.10) |
| `docs/data/RoundNumberAudit-FusionMarkets-2026-10-11.csv` | the audit used to tune the rule (see [Audit data](#audit-data)) |

## 1. What it draws

Chart-window indicator with no buffers; everything is chart objects.

1. **Pivot levels** for today: PP, R1-R3, S1-S3, from the previous daily bar's high, low and close.
2. **Corner block** (top-left by default):
   - `Daily bias: BULLISH (above PP 1.12345)`, in support colour above PP, resistance colour below, PP colour when exactly on it
   - `Yesterday  H … L … C …`
3. **Round-number lines** on "00" levels (solid) and "50" levels (dashed, halfway), across the visible price range, each with a price label.

Timeframes: pivots and the corner block draw from M1 up to H4. On D1 and above only the round numbers draw, because a daily pivot is meaningless there.

"Days" are the broker's D1 bars in server time. Fusion Markets closes its day at the New York close (GMT+2/+3), which is the usual standard for pivots. Brokers with a different day boundary produce different pivots for the same market.

## 2. Pivot formulas

`H`, `L`, `C` = previous D1 bar. `PP = (H + L + C) / 3`, `range = H - L`.

| Level | Fibonacci (default) | Standard (floor) |
|---|---|---|
| R3 | PP + 1.000 × range | PP + 2 × range |
| R2 | PP + 0.618 × range | PP + range |
| R1 | PP + 0.382 × range | 2 × PP - L |
| PP | (H + L + C) / 3 | (H + L + C) / 3 |
| S1 | PP - 0.382 × range | 2 × PP - H |
| S2 | PP - 0.618 × range | PP - range |
| S3 | PP - 1.000 × range | PP - 2 × range |

Check against a real chart (US2000, Fusion, 2026-10-09): H 2797.04, L 2762.14, C 2794.74 gives PP 2784.64, Fib R1 2797.97, R2 2806.21, R3 2819.54, S1 2771.31, S2 2763.07, S3 2749.74, matching the third-party pivot indicator the user compared against. (Standard R1 would be 2807.14.)

## 3. Inputs

| Input | Default | Notes |
|---|---|---|
| Pivot type | Fibonacci | Standard / Fibonacci |
| View | Today only | Today only: one `OBJ_HLINE` per level, full chart width, price tag on the axis. Last N days: one `OBJ_TREND` segment per level per day (day open to +24h) |
| Days to draw | 5 | Last N days view only |
| Show R3 / S3 | on | |
| Show level labels | on | `R1 1.12345` text next to the levels |
| Add price to labels | on | |
| Show bias label | on | |
| Show yesterday's H / L / C | on | second row of the corner block |
| Bias label corner | left upper | in bottom corners the rows stack upward and the order flips so the bias stays on top |
| Bias label X / Y offset | 10 / 25 px | |
| Font size | 8 | corner block uses +2 |
| Pivot (PP) colour | gold | |
| Resistance colour | `C'240,84,84'` red | |
| Support colour | `C'38,208,124'` green | |
| Pivot line width | 2 | PP is always solid |
| R/S line width | 1 | |
| R/S line style | dash | MT5 only draws styles at width 1 |
| Show round numbers | on | |
| Include the 50 levels | on | |
| Distance between round lines, this chart only | 0 | > 0 overrides the instrument's saved distance and the automatic rule on this chart only; the box then shows `chart input` and is read-only. (Replaced "Spacing of 00 levels" in 1.40, which was the 00-to-00 spacing.) |
| Show the "Round lines every" box | on | the per-instrument distance box (section 5, "Per-instrument distance") |
| Show the "Close chart" button | on | small red button on the row under the box; one click closes the chart window (`ChartClose(0)`), no confirmation, as the user asked on 2026-10-14 |
| Price labels on round numbers | on | |
| 00 level colour | `C'0,170,255'` bright blue | |
| 50 level colour | `C'0,110,170'` darker blue | |
| 00 / 50 line style | solid / dash | |

Defaults were chosen by the user: Fibonacci (2026-10-11, to match the pivots they already used), Today-only view (2026-10-11, "only today's pivot points"), round numbers on.

## 4. Code layout (`DailyPivots.mq5`)

| Function | Does |
|---|---|
| `CalcLevels(h, l, c, lv[])` | the formulas above, `lv[]` ordered S3, S2, S1, PP, R1, R2, R3 (index 3 = PP) |
| `DrawSegment` | one level: `OBJ_HLINE` in Today view, `OBJ_TREND` (no rays) in Last N days view |
| `DrawLabel` | `OBJ_TEXT` label for a level |
| `DeleteOutside(start, lo, hi)` | deletes the objects named `<start><n>…` whose number `n` is outside `lo`..`hi` (all of them when `lo > hi`) |
| `DrawAll()` | copies `days + 1` D1 bars and draws each day, updating the objects in place; deletes only the days no longer drawn (`DeleteOutside`). Until 1.42 it deleted every `DPV_` object first. Returns false while D1 history is still loading (OnCalculate then returns 0 and retries next tick). Stores today's PP and yesterday's H/L/C |
| `RoundStep()` | 00 spacing, first that applies: chart input, the instrument's saved distance, `AutoStep()`. A distance `d` becomes a 00 spacing of `2d` with the 50s on (`d` with them off): `DistToStep` / `StepToDist` |
| `AutoStep()` | `RN_Step()` from the include, cached once per trading day (only cached once real daily history exists) and logged to the Experts tab |
| `LoadUserDistances` / `UserDistance` / `SaveUserDistance` | the shared per-instrument file. Save re-reads first so values saved from other charts meanwhile are kept, then writes it sorted by symbol |
| `DrawRoundBox(force)` | the "Round lines every [ ] source" row. Only rewrites the box when its value changed, so a tick never wipes what the user is typing. Sizes measured with `TextGetSize` (150% scaling). In right corners an edit box is still placed by its top-left corner, so its x includes its own width |
| `OnBoxEdited()` | `CHARTEVENT_OBJECT_ENDEDIT` on the box: number → save, blank / `auto` / `0` → clear, anything else (negative, below one point, above the price) → logged and the old value put back |
| `OnTimer` | every 2 s: if the file's modify time changed (another chart, terminal or a hand edit), reload; redraw if this symbol's value changed |
| `DrawRoundNumbers()` | when the chart's visible price range (`CHART_PRICE_MIN/MAX`) changes: moves the `DPV_RN_*` lines and labels still in range, creates the new ones, deletes only those that left it (1.43) |
| `PlaceTodayLabels(barTime)` | today's level labels at 2 bars right of the newest bar, moved on every new bar |
| `InfoLine` / `UpdateInfo` | corner block, updated every tick |
| `OnCalculate` | full redraw on a new D1 bar, first run, or when `DPV_L0_PP` is missing (user deleted objects). Then labels on a new bar, corner block, round numbers |
| `OnChartEvent` | `CHARTEVENT_CHART_CHANGE` (scroll / zoom / resize) → round numbers; `CHARTEVENT_OBJECT_ENDEDIT` → `OnBoxEdited` |
| `OnInit` | deletes any `DPV_` objects a template saved (since 1.43 nothing else would clear them), loads the distances file, starts the timer |
| `OnDeinit` | kills the timer, deletes every `DPV_` and `DPVB_` object |

Object names (prefix `DPV_`, all hidden from the object list and not selectable):

| Name | Object |
|---|---|
| `DPV_L<d>_<level>` | level line for day `d` (0 = today), e.g. `DPV_L0_PP` |
| `DPV_T<d>_<level>` | level label |
| `DPV_Info0`, `DPV_Info1` | corner block rows |
| `DPV_RN_<n>` / `DPV_RN_<n>_T` | round-number line / its label, `n` = price ÷ spacing |
| `DPVB_Close` | the Close chart button (`OBJ_BUTTON`, `DrawCloseButton` / `OnCloseClicked` on `CHARTEVENT_OBJECT_CLICK`). MT5 gives a click to the object with the highest `OBJPROP_ZORDER`, and every line is 0, so in 1.41 a line behind the button swallowed the click. Since 1.42 the button and the edit box have `CONTROL_ZORDER` (1000), and `InCloseButton(x, y)` also checks every `CHARTEVENT_CLICK` / `OBJECT_CLICK` position against the button's rectangle (converted from its corner) as a backup; `g_closing` stops a double close. Corner block order top-down: bias, yesterday, box, button; in bottom corners the order is mirrored (`InfoRows` / `BoxRows` / `ButtonRows`) so the button stays last |
| `DPVB_Label`, `DPVB_Edit`, `DPVB_Source` | the distance box row. Own prefix because until 1.42 `DrawAll()` deleted every `DPV_` object at each new day |

Round-number details:

- Zoomed far out, the 50 levels are dropped first, then all round lines, so a chart never gets more than `MAX_ROUND_LINES` (200).
- **No flicker (1.43):** objects are updated in place, never deleted and recreated, as in the scanners and StochDivergence. Until 1.42 every round line and label was deleted and recreated whenever the visible price range changed: on every scroll / zoom step, on ticks that moved the price scale, and many times while a chart opened (FTMO's log on 2026-11-02 shows up to 9 redraws a second). `DrawAll()` also deleted everything at each history reset. Charts flickered with every template, Galib reported on 2026-11-03.
- `DrawAll()` resets the cached visible range, so the round lines are checked again after a new day, or after a template swap or the user deleted them along with `DPV_L0_PP`.
- Round lines and labels are drawn in front of candles (`OBJPROP_BACK = false`). In 1.10 they were dotted grey and drawn behind, and the user couldn't tell them from the chart grid.
- Labels move with each new bar (the cached visible range is reset on a new bar).

## 5. Round-number spacing

Which distance a chart uses, first that applies:

1. the chart input "Distance between round lines, this chart only"
2. the instrument's saved distance (below)
3. the automatic rule (`Include/RoundNumberStep.mqh`, below)

### Per-instrument distance (1.40)

Asked for on 2026-10-13: "be able to set the round number distance for every instrument I am trading".

- **Distance** = the gap between two neighbouring lines, as seen on the chart (500 on US30 = 51000 / 51500 / 52000). With the 50s on, every other line is a solid 00 line.
- Typed in the **Round lines every [ ]** box (bottom row of the corner block, `DPVB_` objects); Enter saves. The grey word after the box says where the value comes from: `auto`, `saved` (blue) or `chart input`.
- Stored in `%APPDATA%\MetaQuotes\Terminal\Common\Files\DailyPivots_RoundLines.csv` (`FILE_COMMON`), one `symbol,distance` line per instrument after a header line, sorted by symbol. The Common folder is shared by every MT5 terminal on the PC, so one value covers LiteFinance, Ultima, FTMO, Fusion and City Traders Imperium. Keys are exact symbol names, so a broker that calls it `US30.cash` needs its own line.
- Open charts notice a changed file within 2 s (`OnTimer`), including hand edits in Notepad.
- Why a shared file and not an input list: inputs live per chart, so a list would have to be set again on every chart (or kept in a template), and terminal global variables are per terminal. The file covers every chart and terminal with one entry.

### The automatic rule

The 00 spacing is always a power of ten (…, 0.01, 0.1, 1, 10, 100, 1000, …); 50 levels sit halfway.

1. **Class** (`RN_Class`):
   - **forex**: both `SYMBOL_CURRENCY_BASE` and `SYMBOL_CURRENCY_PROFIT` are in the fiat list (`RN_FIAT`: USD EUR GBP JPY CHF CAD AUD NZD SEK NOK DKK PLN HUF CZK TRY ZAR MXN SGD HKD CNH CNY ILS RUB BRL INR IDR KRW THB). This keeps gold, silver, crypto (BTC is not fiat) and USDX (base = profit) out of forex without depending on the broker's calc mode.
   - **oil**: symbol name starts with `XTI` or `XBR`, or contains `WTI`, `BRENT` or `OIL`
   - **wide index**: name contains one of `RN_WIDE_NAMES` (`US30 DJ30 WS30 DJI NAS100 US100 USTEC NDX HK50 HK33 HSI`, the Dow, Nasdaq 100 and Hang Seng under common broker names). **Fixed 1000 (`RN_WIDE_STEP`)**, so with the 50s there is a line every 500 points (51500 / 52000 / 52500). No range fit, nothing saved; steps 2-5 below are skipped. On Fusion only US30, NAS100 and HK50 match.
   - **index**: symbol path (`SYMBOL_PATH`) contains `INDIC` or `INDEX` (Fusion: `Indices\GER40`)
   - **other**: everything else (metals, natural gas, softs, crypto, stocks)
2. **ADR** = mean high-low of the last 60 completed D1 bars (`RN_ADR_DAYS`). Fewer than 5 bars → fallback (below).
3. **Starting spacing**:
   - the spacing saved last time for this symbol, from terminal global variable `RN2_STEP_<symbol>`, if any
   - else the class anchor: forex **100 pips** (pip = 10 points on 3/5-digit symbols, 1 point otherwise), index **100**, oil **1.00**, other **10^round(log10(ADR))**, the power of ten nearest the ADR
4. **Fit**: while `ADR > hi × spacing`, × 10; while `ADR < 0.2 × spacing`, ÷ 10. `hi` = 4 (`RN_FIT_HI`), or 8 for index and oil (`RN_FIT_HI_IDX`) so 100-point index levels survive up to an ADR of 800. Then rounded to an exact power of ten to remove float drift.
5. **Save** the result in `RN2_STEP_<symbol>` (indicator only; the audit script passes `persist = false`).

Because the fit band is [0.2, 4] (a factor of 20, wider than one power of ten), a symbol whose ADR sits near a boundary keeps its previous spacing instead of flipping day to day. That's why the choice is persisted.

**No daily history yet:** forex 100 pips, index 100, oil 1, other a tenth of the price's order of magnitude. The indicator doesn't cache this provisional value, so it re-evaluates once history loads.

### Why it's built this way (decision history)

| Version | Rule | Problem found |
|---|---|---|
| 1.10 | 3/5-digit symbols (not metals) = 100 pips; everything else = a tenth of the price's order of magnitude | USDMXN / USDZAR / USDTRY got 0.01 lines (dozens a day); US500 1000s; BTC 10000s; natural gas 1.00 (a day fits between two lines); 3-digit CFDs treated as forex; spacing jumps 10× when price crosses a power of ten |
| 1.30 | forex 100 pips with ADR fit; others power of ten nearest ADR; persisted | audit (below) showed symbols near a boundary landing on the sparse side: oil at $10, US30 / NAS100 / HK50 at 1000s while GER40 got 100s, USCOCOA 1000 vs UKCOCOA 100 |
| 1.31 | + index anchor 100 (fit up to 8 × ADR) and oil anchor $1 | user chose these on 2026-10-11: "100s" for big indices, "every $1" for oil. On a HK50 H4 chart the 100 / 50 lines (7-11 a day) were "too close together" |
| 1.32 | + wide index class: US30 / NAS100 / HK50 fixed at 1000 with 50s = a line every 500 points | user's choice on 2026-10-12: "make the spacing 500 points for those 3 instruments". A pixel-based thinning (drop 50s when lines are closer than N px on screen) was proposed and turned down |

Why ADR-based and not a per-symbol table: Fusion has ~250 symbols and other terminals (LiteFinance, Ultima, FTMO, City Traders Imperium) name and quote them differently. The ADR rule works for any symbol on any broker. The class anchors keep the conventions traders actually watch (100 pips, 100 index points, whole dollars on oil).

The global-variable prefix is versioned (`RN_GV_PREFIX`). 1.30 saved under `RN_STEP_`; 1.31 moved to `RN2_STEP_` so the 1000s saved for US30 etc. under the old rule were dropped. **Bump it again whenever the rule changes.** Old variables expire on their own after 4 weeks unused.

### Resulting spacing (Fusion Markets, 2026-10-11)

| Group | 00 spacing | Examples |
|---|---|---|
| Forex majors and crosses (28) | 100 pips | EURUSD 1.1200 / 1.1250 / 1.1300, USDJPY 158.00 / 158.50 |
| Exotics, wide range | 1000 pips | USDMXN, USDZAR, USDTRY, USDSEK, USDNOK, EURMXN: 18.40 / 18.45 / 18.50 |
| HUF / TRY crosses | 1.00 | USDHUF 325 / 325.5, EURTRY 54 / 54.5 |
| Low-priced JPY crosses | 0.10 | MXNJPY, ZARJPY, SEKJPY, NOKJPY, HKDJPY: 8.50 / 8.55 / 8.60 |
| Odd quotes | as needed | USDKRW 10, USDIDR 100, EURDKK 0.001 (pegged, ADR ~10 pips) |
| Wide indices | 1000, line every 500 | US30 51500 / 52000 / 52500, NAS100 30500 / 31000, HK50 24000 / 24500 |
| Indices | 100 | GER40, US500, UK100, FRA40, AUS200, EUSTX50, US2000, CA60, E35, CHINAH |
| Indices, special | | JPN225 1000 (ADR ~1700); NETH25 10 (ADR ~11); USDX 1.00 |
| Oil | 1.00 | XTIUSD, XBRUSD: 93.00 / 93.50 / 94.00 |
| Gold, platinum, palladium, aluminium, zinc, copper, nickel | 100 | XAUUSD 4100 / 4150 / 4200 |
| Silver | 1.00 | XAGUSD 60 / 60.5 / 61 |
| Natural gas | 0.10 | XNGUSD 3.10 / 3.15 |
| Crypto | by ADR | BTC 1000, ETH 100, SOL 10, LTC 1, ADA / DOGE / XLM 0.01 |
| Stocks | 1 or 10 | Apple 340 / 345 / 350, Ford 12 / 12.5, Micron 100 |
| Softs | by ADR | CORN / WHEAT / SUGAR 10, COTTON 1, UKCOCOA 100, USCOCOA 1000 (see known issues) |

## 6. Audit data

`docs/data/RoundNumberAudit-FusionMarkets-2026-10-11.csv` is the output of RoundNumberAudit 1.00 on the Fusion Markets terminal, all 251 broker symbols, all with daily history. Columns: `symbol, path, digits, class, price, adr60, step00, steps_per_day, lines_per_day_incl_50`.

The script ran with the 1.30 rule. On 2026-10-12 the `class`, `step00`, `steps_per_day` and `lines_per_day_incl_50` columns were recomputed with the **1.31 rule** from the same `price` and `adr60` values (no saved spacings, like the script). That changed six rows: US30, NAS100 and HK50 from 1000 to 100, XTIUSD and XBRUSD from 10 to 1, and CA60 from 10 to 100. Every other row was already the same under 1.31. Then for 1.32, US30, NAS100 and HK50 were set to class `wide index`, spacing 1000. Re-run the script after any rule change and replace the file to keep a current baseline.

To re-run: in MT5 drag **Scripts > RoundNumberAudit** onto any chart. It adds each symbol to Market Watch for a moment, waits up to 3 s for daily history, and removes it again. Expect 1-15 minutes (longer when markets are closed). Finished = the progress comment in the chart corner disappears and the Experts tab logs `RoundNumberAudit: wrote N symbols (…) to MQL5\Files\RoundNumberAudit.csv`. Then copy `<terminal>\MQL5\Files\RoundNumberAudit.csv` here.

Because the script briefly adds every broker symbol to Market Watch, Market Watch scanners would see those symbols. TrendPatternScanner 1.11 and EngulfingOutsideScanner 2.71 ignore symbols that weren't in Market Watch for two scans in a row.

## 7. Known issues and ideas

- **USCOCOA** gets 1000s (ADR 319, right on the 316 boundary) while UKCOCOA gets 100s. Workaround: type the distance you want in its "Round lines every" box (50 for 100 / 50 lines). Fix option: a soft-commodity anchor, or bias "other" toward the denser choice near the boundary (this would also move a few stocks such as Chevron and Exxon to $1 levels).
- **Bad broker data** in the 2026-10-11 audit: Walgreens (price 11.97, ADR 15.65, stale after delisting) and BlockInc (price 8691). Not worth handling in code.
- **Forex detection** relies on `SYMBOL_CURRENCY_BASE` / `PROFIT`. A broker that reports a non-fiat profit currency for a pair, or a fiat currency missing from `RN_FIAT`, puts that pair in "other". Add the currency to `RN_FIAT`.
- **Index / oil detection** relies on Fusion's path (`Indices\…`) and names (`XTIUSD`, `XBRUSD`). Other brokers may use different paths or names (`US30.cash`, `USOIL`, `UKOIL`). `OIL` in the name catches USOIL / UKOIL. Check the Experts-tab line (`…, index, …`) on a new broker.
- **Pivots use server-time days.** A broker whose day doesn't end at the NY close (or that has Sunday bars) gives different levels than Fusion.
- **The old `FibonacciPivots.ex5`** (no source) in Fusion's Indicators folder is a separate third-party indicator; DailyPivots replaces it.
- Ideas not done: alerts when price crosses a pivot or round number; weekly / monthly pivots; Camarilla / Woodie formulas.

## 8. Testing a change

There is no way to run MT5 from Claude Code, so:

1. `deploy.ps1` (or `-Name DailyPivots -Rebuild`) must report `0 errors, 0 warnings` in all 5 terminals. A changed `Include/RoundNumberStep.mqh` rebuilds DailyPivots and RoundNumberAudit automatically.
2. Ask the user to remove and re-add DailyPivots on a chart (existing charts keep their old inputs and the old code until re-added or the terminal restarts).
3. Read the Experts log yourself: `%APPDATA%\MetaQuotes\Terminal\<id>\MQL5\Logs\YYYYMMDD.log` (UTF-16; `iconv -f UTF-16 -t UTF-8`). Expect one line per chart like:
   `DailyPivots round numbers: US30, index, avg daily range 563.03 -> 00 every 100.00, 50 halfway`
   Load / remove events are in `%APPDATA%\MetaQuotes\Terminal\<id>\Logs\YYYYMMDD.log`.
4. For a rule change, re-run RoundNumberAudit and compare with the CSV in `docs/data/`.
5. Pivot math: compare one day by hand with section 2, or with the US2000 example.
6. Drawing: load a template, then scroll and zoom. The pivot and round lines should move without blinking, and lines leaving the screen should go.
