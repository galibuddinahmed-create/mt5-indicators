# EngulfingOutsideScanner (MT5)

An MT5 indicator that you attach to **one chart**. It scans **every symbol in Market Watch** on **H2, H3, H4, H6, H8, H12, D1 and W1** for **bullish and bearish engulfing** candles and **outside bars**, then lists each timeframe's latest signals in a scrollable panel on that chart, with a tab per timeframe for its newest 30 and the time left on that timeframe's candle under it.

- **Countdowns (2.98):** under each timeframe's tab, the time left until its candle closes. The scanner rescans 5 seconds after each close.
- **The list (2.97):** `ALL` shows the signals on each timeframe's latest closed candle, the only ones that can alert, H2 first. Each timeframe's tab holds its newest 30, however old (2.96). In 2.95–2.96 `ALL` was the newest 30 overall; until 2.94 the list was each timeframe's last closed candle, without tabs.
- **Engulfing rules (2.80):** SmaEngulfScanner's (CandleSetups 3.10's), including the 3- and 4-candle engulfing.
- **Stochastic filter (2.90, levels 50 since 2.91, engulfing candle only since 2.93):** a bearish pattern is listed only when StochDivergence's blue line is above 50 on the engulfing candle, and a bullish one only when it is below 50 there. 2.90 used SmaEngulfScanner's 80 / 20, and until 2.92 the line could get there up to 2 candles earlier.
- **Outside bars:** off by default since 2.90.

- Source: [`EngulfingOutsideScanner.mq5`](../EngulfingOutsideScanner.mq5)
- Compiled build: [`EngulfingOutsideScanner.ex5`](../EngulfingOutsideScanner.ex5)
- Install / update: [`deploy.ps1`](../deploy.ps1)
- History: [`CHANGELOG.md`](../CHANGELOG.md)

Current version: **2.98**

---

## What the panel shows

```
LIVE SIGNALS + STO 50/50 | 28 symbols x 8 TF | 2 bull 3 bear
Last scan 14:32:05  |  click a row to open
[  ALL  ]  H2     H3     H4     H6     H8     H12    D1     W1
closes in 1h27m 27m55s 1h27m  3h27m  1h27m  9h27m  9h27m  1d09h
TF   Symbol      Pattern           Sto Candle       Ago
H2   EURUSD      Bull Engulfing     38 Fri 12:00    32m
H4   AUDCAD      Bull Engulfing 3c  41 Fri 08:00    2h 32m
H6   XAUUSD      Bear Engulfing     63 Fri 06:00    2h 32m
D1   GBPJPY      Bear Engulfing     72 8 Oct        14h 32m
W1   NZDCHF      Bear Engulfing     58 27 Sep       5d 14h
```

With outside bars turned on, the list can also show `Outside Bar` and `Engulf + Outside` rows.

| Column  | Meaning |
|---------|---------|
| TF      | Timeframe where the pattern formed |
| Symbol  | Market Watch symbol |
| Pattern | `Bull`/`Bear` + `Engulfing`, `Outside Bar`, or `Engulf + Outside` when the candle is both. `3c` / `4c` marks a 3- or 4-candle engulfing (2.80), e.g. `Bull Engulfing 3c`, `Bear Engulf 4c + Outside` |
| Sto     | The stochastic at the pattern candle's close, rounded (2.96), so a bearish row at 50.4 shows `50`. With `InpStochCandles` above 1, its low / high in the window |
| Candle  | **Open** time of the pattern candle, as shown on the chart, in server time: `29 Oct` on D1/W1, `Fri 12:00` under 6 days old, else `23 Oct 12:00` (2.96; the full date and time until 2.95). A W1 candle shows the day its week opened |
| Ago     | Time since the pattern candle **closed** (the moment the pattern was confirmed), in broker server time |

- **Row tooltip (2.80):** names the pattern in full, where the candle closed in its range and (2.90) the stochastic's low / high in the pattern's window, e.g. `Click to open AUDCAD H4 | engulfing after 1 indecision candle, close 86%, stoch 38`.

- **Order:** newest first, by candle close time. When several candles close at the same time, the lower timeframe comes first, then symbols A to Z.
- **Tabs (2.96):** `ALL` holds the signals on each timeframe's latest closed candle, grouped by timeframe, H2 first, A to Z within (2.97; the newest 30 across everything in 2.96). Each timeframe's button shows that timeframe's own newest 30. Only timeframes turned on get a button. A click switches at once and returns to the top of the list; the tab stays when a chart re-initialises.
- **Countdowns (2.98):** under each timeframe's button, the time left until its running candle closes: `27m55s` under an hour, `5h42m` under a day, else `1d09h`. They tick every second.
  - **Colours:** gold in the last 5 minutes, white under the selected tab, silver otherwise. Under `ALL` is the caption `closes in`.
  - **Tooltip:** the close time in server time, e.g. `The H4 candle closes Fri 16:00 server time`. For the week's last candle it adds that MT5 counts it closed at Monday's first price.
  - **`closed`:** while the market is closed, i.e. no scanned symbol has had a price for 5 minutes and the candle has had none yet. Over a weekend everything but W1 says `closed`; W1 counts down to Sunday 00:00, then says `closed` until Monday's first price.
  - **At zero:** the scanner rescans 5 seconds later, so that timeframe's rows leave `ALL` and its new signals and alerts come within seconds of the close. The regular rescan every 60 seconds catches symbols whose first price comes later.
- **How long a row stays:** in `ALL`, until its timeframe's next candle closes: 2 hours on H2, a day on D1, a week on W1 (2.97). In a tab, until 30 newer signals have come on that timeframe (2.95): H2's 30 go back about 0.8 days on Fusion's Market Watch, D1's about 22. The same symbol and timeframe can have several rows in a tab.
- **Weekends:** `ALL` holds only W1 rows, because no other candle can alert then. The tabs keep the week's signals.
- **Colours:** green rows are bullish and red rows are bearish.
  - **Bright or dim (2.96):** a row is bright while its candle is still that timeframe's latest closed candle, the only rows that can alert (`IsFresh`), and dim after that (`InpBullOldColor`, `InpBearOldColor`). Over a weekend every row but W1 is dim, because none of them can alert.
  - A brighter shade of a bright row means the candle is both an engulfing and an outside bar.
- **Clicking a row** opens that symbol and timeframe in a **new chart window** with your template applied (input "Template for charts opened from the list", default `regular currency pair (clean)` since 2.94). If that chart is already open, it's brought to the front instead and left as it is.
- **Scrolling:** use the mouse wheel over the panel (3 rows per notch), the ▲ ▼ buttons (1 row), or click the scrollbar track above or below the thumb (1 page). While the pointer is over the panel, the chart underneath does not scroll.
- **Header:** shows `LIVE SIGNALS` on `ALL` (2.97; `LAST 30 SIGNALS` in 2.95–2.96, `PATTERN SCANNER` until 2.94), or `LAST 30 D1 SIGNALS` on a tab (`InpMaxSignals`); hovering over it says what the list holds. Then `+ STO 50/50` (bullish level / bearish level) while the stochastic filter is on, the symbol count, the timeframe count on `ALL`, and bullish/bearish totals of the rows in the list. While MT5 is still downloading history for some symbol/timeframe pairs, it also shows `loading history: N`.
- **Alerts (2.90):** the popup and push end with the stochastic's low / high, e.g. `Pattern scanner: H4 EURUSD Bear Engulfing, stoch 64`. Only a timeframe's latest closed candle can alert; the older rows the list holds since 2.95 never do.
- **Push to your phone (on by default since 2.92):** each scan's new patterns go out in one push, separated by `; `, e.g. `Pattern scanner: H4 EURUSD Bear Engulfing, stoch 64; D1 AUDCAD Bull Engulfing 3c, stoch 38`.
  - **Setup:** in the terminal running the scanner, Tools > Options > Notifications: tick "Enable Push notifications", enter the MetaQuotes ID shown in the MT5 app on your phone (Settings > Messages), and press Test. If that isn't done, one popup at start-up says so.
  - **One terminal:** every terminal running the scanner sends its own pushes. Turn the input off in all but one to avoid duplicates.
  - The PC and terminal must be running.

---

## Pattern rules

Each **closed candle** is checked against the candle before it, as it stood when it closed: nothing after it is used. The candle that is still forming is never used. Since 2.95 each scan checks the last `InpLookback` (50) closed candles on each timeframe and keeps the newest `InpMaxSignals` (30), for each timeframe's tab since 2.96. `ALL` takes the ones on each timeframe's latest closed candle (2.97). Until 2.94 it checked only the last closed candle, and a pattern dropped off the list once the next candle closed.

A doji (close == open) is neither bullish nor bearish, so it is never reported. The direction of every pattern is the candle's colour.

### Engulfing (SmaEngulfScanner's rules since 2.80)

Since 2.80 the engulfing rules are a copy of SmaEngulfScanner's, which ports CandleSetups 3.10's `Detect()` (separate repo `galibuddinahmed-create/CandleSetups`). The input names, labels and defaults are the same as in SmaEngulfScanner, with two exceptions:
- `EB_SkipIfOutside` is not here, because a candle that is both patterns is listed as `Engulf + Outside`.
- `EB_PrevOppColor` is **on** since 2.81 (Galib's choice for this scanner). SmaEngulfScanner and CandleSetups have it off.

The details are in [SmaEngulfScanner.md](SmaEngulfScanner.md#triggers-candlesetups-rules-patternsat-bodypct-inbody-closetop-closebot).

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

### Stochastic filter (2.90; levels 50 since 2.91)

Galib's request (2.90): a bearish engulfing right after the stochastic was above 80, and a bullish one right after it was below 20, as in SmaEngulfScanner. In 2.91 he moved both levels to 50: bearish above 50, bullish below 50. With `InpStochFilter` (on), every pattern must pass this check.

- **The line:** StochDivergence's **Sto Main**, the blue line in Galib's templates, with its default settings (5, 3, 3). It is worked out here with StochDivergence's formula (`StochLine`, copied from SmaEngulfScanner's `EvalCell`), which is the same as MT5's built-in Stochastic on Low/High:
  - `HH` / `LL` = the highest high / lowest low of the last `InpStochK` (5) bars;
  - main = 100 × Σ(close − LL) / Σ(HH − LL) over the last `InpStochSlowing` (3) bars, or 100 when the range is 0.
- **When:** on the pattern's own timeframe, the line must be below `InpStochBullBelow` (50) for a bullish pattern, or above `InpStochBearAbove` (50) for a bearish one, **on the pattern candle itself** (`InpStochCandles` 1, since 2.93). That is the value the chart shows for that candle once it has closed.
  - With `InpStochCandles` above 1, it may get there on the pattern candle or one of the `InpStochCandles − 1` candles before it (`StochReached`, copied from SmaEngulfScanner), and with a 3- / 4-candle engulfing the window stretches to cover the whole pattern, from the engulfed candle to the engulfing. That was the rule until 2.92, with 3.
  - Galib's choice (2.93): with the 3-candle window, H12 USDMXN on 29 Oct was listed as a bullish engulfing with the line above 50 at its close, because it was at 46 two candles earlier.
  - The check is strict, as in SmaEngulfScanner: exactly 50 doesn't count.
  - 2.90 had SmaEngulfScanner's input names, `InpStochHigh` (80) and `InpStochLow` (20). 2.91 renamed them, so a chart that saved 2.90's 80 / 20 loads 50.
- **Shown:** the qualifying low (bullish) or high (bearish) appears in the alert and the row tooltip as `stoch 64`, and in the Sto column since 2.96.
- **Off:** with `InpStochFilter` off, patterns are listed whatever the stochastic does, and the header and alerts leave the stochastic out. The Sto column still shows its value.
- **Matching the chart:** use StochDivergence with the same %K and slowing on the clicked chart. If yours uses other settings, set `InpStochK` / `InpStochSlowing` to them.

### Outside bar (off by default since 2.90)

- `high > previous high` **and** `low < previous low`.
- The direction comes from the current candle: `close > open` means bullish, `close < open` means bearish.
- Off by default since 2.90 (Galib's choice). Turn on `Outside bar` to list outside bars again. The rule is the same as before, and the stochastic filter applies to them too.
- The close-in-range filter doesn't apply to outside bars. So a candle whose engulfing fails the filter can still be listed as an outside bar.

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

### 2.90: the stochastic filter, outside bars off

The same 28 pairs, candles and JavaScript copy, plus the stochastic (5, 3, 3; below 20 / above 80 on the candle or the 2 before it, stretched to the whole pattern).

| TF | Engulfing 2.81 | + stochastic 2.90 | 2.90's 3c / 4c | Bull / bear | Rows at a time 2.81 → 2.90 |
|---|---|---|---|---|---|
| H2 | 14.4% | 3.2% | 172 / 16 | 1,248 / 1,683 | 6.5 → 0.9 |
| H4 | 13.6% | 3.1% | 53 / 6 | 682 / 740 | 6.7 → 0.9 |
| H12 | 11.4% | 2.5% | 23 / 3 | 188 / 195 | 5.8 → 0.7 |
| D1 | 9.2% | 1.7% | 11 / 0 | 85 / 47 | 5.0 → 0.5 |
| W1 | 6.5% | 1.0% | 1 / 0 | 8 / 7 | 4.1 → 0.3 |

"Rows at a time 2.81" counts engulfings and outside bars.

- **Engulfings:** 22% pass the stochastic (8,277 of 37,305).
- **Panel:** about 6 rows at a time on the 28 pairs × 8 timeframes, instead of 47 in 2.81. Market Watch symbols beyond the 28 pairs add to that.
- **Higher timeframes** pass a little less often: 18% of D1 engulfings against 22% on H2.

### 2.91: levels 50 / 50

The same test with the levels at 50 (bullish below 50, bearish above 50), the rest unchanged.

| TF | Engulfing 2.81 | + stochastic 2.90 (20 / 80) | 2.91 (50 / 50) | 2.91's 3c / 4c | Bull / bear | Rows at a time 2.90 → 2.91 |
|---|---|---|---|---|---|---|
| H2 | 14.4% | 3.2% | 8.8% | 304 / 27 | 3,877 / 4,222 | 0.9 → 2.5 |
| H4 | 13.6% | 3.1% | 8.4% | 96 / 13 | 1,962 / 1,915 | 0.9 → 2.4 |
| H12 | 11.4% | 2.5% | 7.0% | 54 / 4 | 591 / 482 | 0.7 → 2.0 |
| D1 | 9.2% | 1.7% | 5.5% | 20 / 2 | 287 / 135 | 0.5 → 1.5 |
| W1 | 6.5% | 1.0% | 3.6% | 3 / 0 | 33 / 20 | 0.3 → 1.0 |

- **Engulfings:** 61% pass (22,721 of 37,305), against 22% at 20 / 80.
- **Panel:** about 16 rows at a time on the 28 pairs × 8 timeframes, instead of 6 in 2.90 and 47 in 2.81.
- **The window matters little at 50:** checking only the engulfing's own candles (`InpStochBars` = 1, which in 2.91 still covered the engulfed candle) passes 57% (about 15 rows).

### 2.93: the engulfing candle only

The same test, rebuilt in `research/eos_test/eos_replay.js` (not in git; reads Fusion's `cache/<TF>.hc` files read-only). On the same 28 pairs and dates it gives 2.91's numbers again (H2 14.4% / 8.8%, 61% of engulfings passing; 37,760 engulfings because the cache has grown since). Then it checks the line on the engulfing candle alone.

| TF | Engulfing | 2.91 (3-candle window) | 2.91, `InpStochBars` 1 | 2.93 (engulfing candle) | 2.93's 3c / 4c | Bull / bear | Rows at a time 2.91 → 2.93 |
|---|---|---|---|---|---|---|---|
| H2 | 14.4% | 8.8% | 8.2% | 6.3% | 241 / 19 | 2,686 / 3,121 | 2.5 → 1.8 |
| H4 | 13.6% | 8.4% | 7.9% | 6.1% | 77 / 10 | 1,405 / 1,422 | 2.4 → 1.7 |
| H12 | 11.4% | 7.0% | 6.5% | 4.9% | 41 / 3 | 415 / 337 | 2.0 → 1.4 |
| D1 | 9.1% | 5.5% | 5.1% | 3.6% | 14 / 0 | 190 / 87 | 1.5 → 1.0 |
| W1 | 6.3% | 3.5% | 3.3% | 2.6% | 3 / 0 | 25 / 16 | 1.0 → 0.7 |

- **Engulfings:** 43% pass (16,418 of 37,760), against 61% with the 3-candle window.
- **Panel:** about 11 rows at a time on the 28 pairs × 8 timeframes, instead of 16.
- **Why fewer:** a strong engulfing candle usually moves the line its own way, so a bullish one often closes with the line above 50 even when it was below 50 just before.

### 2.95: the last 30 signals

Galib's request: the list holds the last 30 signals. Until 2.94 a row lasted as long as its timeframe's candle, so H2 rows went after 2 hours while Friday's H12 rows stayed into Monday. The rules are unchanged; only how many candles are listed changed.

`research/eos_test/eos_last30.js` (not in git; reads Fusion's `cache/<TF>.hc` files read-only) took the newest 30 at every H2 close from 1 Oct 2025 to 30 Oct 2026 (3,360 moments). The hours are calendar hours, so they include weekends.

| Symbols | Signals | The 30 go back: median | 95% | Max | H2 candles back: median | Max |
|---|---|---|---|---|---|---|
| Fusion's Market Watch (55) | 29,719 | 6 h | 54 h | 64 h | 4 | 11 |
| 28 FX pairs | 17,973 | 12 h | 62 h | 74 h | 7 | 15 |
| 7 majors | 4,547 | 60 h | 118 h | 137 h | 24 | 47 |

- **`InpLookback` 50 is enough:** it never cut the list short at any size above. 30 would have on the 7 majors, at 20% of the moments. H2 needs the most candles, because it is the shortest timeframe scanned.
- **What's in the 30, on average (Market Watch):** H2 10.6, H3 6.5, H4 5.1, H6 3.3, H8 2.4, H12 1.5, D1 0.6, W1 0.1. The higher timeframes form fewer signals, so they get few rows and lose them fast.
- **Not checked on a chart:** MT5 can't be run from here. The list was compiled, and the numbers come from the JavaScript copy of the rules.

### 2.96: tabs, and rows that say more

Galib asked for a better list design and chose tabs over one section per timeframe (H2's 5 rows would go back only about 2.5 hours) and one row per pair (the biggest change, and no longer a plain last-30 list). He also chose all three row changes: bright newest / dim older, the stochastic on each row, and shorter candle times. The rules and alerts are unchanged.

The same script measured each tab's newest 30, at each candle close of that timeframe from 1 Apr to 30 Oct 2026, on Fusion's Market Watch (55 symbols):

| Tab | Signals a week | The 30 go back (median) | In its own candles: median | Max |
|---|---|---|---|---|
| H2 | 180 | 0.8 days | 10 | 20 |
| H3 | 114 | 1.4 days | 11 | 25 |
| H4 | 90 | 1.8 days | 11 | 18 |
| H6 | 56 | 3.8 days | 11 | 18 |
| H8 | 40 | 5.7 days | 12 | 20 |
| H12 | 25 | 8 days | 13 | 22 |
| D1 | 9 | 22 days | 17 | 24 |
| W1 | 1.8 | 126 days | 19 | 27 |

- **`InpLookback` 50 is enough for every tab:** on the 28 FX pairs the most is 45 candles (W1). With far fewer symbols the W1 and D1 tabs can hold fewer than 30.
- **`ALL` on average:** 15 of the 30 are on their timeframe's latest closed candle, so about half the rows are bright. They come from 21 symbols, and on about 6 of those at least 2 timeframes point the same way.
- **Row width:** about 60 characters instead of 68, for the 150% display.

### 2.97: ALL shows each timeframe's latest candle

Galib's choice: `ALL` shows the signals on each timeframe's latest closed candle, grouped by timeframe, H2 first. He picked it over each timeframe's newest 3 and each timeframe's newest 1. The tabs are unchanged.

- **Which candle:** the one `IsFresh` accepts, closed less than one of its own candles ago in real time. These are the bright rows, the only ones that can alert, so every row in `ALL` is bright.
  - Until 2.94 the list took bar 1 instead. Over a weekend that is Friday's second-to-last candle, and on Monday morning it is Friday's last H12 / D1 candle, which is how Friday's rows stayed into Monday.
- **Rows:** about 20 at a time in market hours on Fusion's Market Watch (55 symbols, Apr–Oct 2026). Each timeframe's latest candle holds on average: H2 3.0, H3 2.9, H4 2.9, H6 2.7, H8 2.5, H12 2.2, D1 1.6, W1 1.8. A timeframe with no signal on its latest candle has no rows.
- **Weekends:** only W1 rows, because no other candle can alert then.
- **Title:** `LIVE SIGNALS`. Hovering over it says what the list holds.
- **Log:** the Experts log still prints the `ALL` list, so it lists the latest candles' signals again, as until 2.94.

### 2.98: the time left on each candle

Galib asked for the time to each timeframe's candle close, on `ALL` and on each tab. A countdown sits under each timeframe's button, so all of them show on every tab, and the selected tab's is white.

- **Server time:** a candle's close comes from server time alone (`CandleEnd`): MT5 starts H2 to D1 candles at midnight and W1 candles on Sunday, server time, so it is the same for every symbol.
- **Weekends:** a countdown says `closed` once no scanned symbol has had a price for 5 minutes and its candle has had none yet. A symbol that trades over the weekend (crypto) keeps them running, which is right for it.
- **Rescan at the close:** 5 seconds after a countdown runs out, besides every `InpRescanSeconds` (60). Until 2.97 a closed candle's signals and alerts waited up to a minute for the next rescan, and its rows stayed in `ALL` that long.
- **Width:** the button row with the countdowns is about 64 characters, 4 more than the rows; `ALL`'s button is wider to fit its caption.

---

## Inputs

| Group | Input | Default | Notes |
|-------|-------|---------|-------|
| Timeframes | Scan H2 / H3 / H4 / H6 / H8 / H12 / D1 / W1 | all on | Turn each timeframe on or off |
| Patterns | Show bullish patterns | on | |
| | Show bearish patterns | on | |
| | Engulfing | on | |
| | Outside bar | off | Off since 2.90 (on until 2.81) |
| | Engulfing must close at or beyond this fib % of its own range (`InpCloseFib`) | 78.6 | 0 = off. Engulfings only (2.80) |
| Stochastic filter (2.90) | `InpStochFilter` | on | Bullish only after the blue line was below its level, bearish only after it was above its level |
| | `InpStochK`, `InpStochSlowing` | 5, 3 | StochDivergence's %K and slowing |
| | `InpStochBearAbove`, `InpStochBullBelow` | 50, 50 | Strictly above / below. Since 2.91; 2.90 had `InpStochHigh` 80, `InpStochLow` 20 |
| | `InpStochCandles` | 1 | On the pattern candle or the N − 1 before it. 1 = the pattern candle only (2.93); above 1, a 3- / 4-candle engulfing stretches it to the whole pattern. Until 2.92 `InpStochBars`, 3 |
| Engulfing (CandleSetups 3.10's rule) | `EngulfRule` | Original | or Close beyond previous open, Strict, Either. Until 2.72 this was `Engulfing rule`, with the default Close |
| | `EB_CloseWithinXpct`, `EB_MinBodyPct`, `EB_MaxBodyPct`, `EB_SizeRatioPct`, `EB_TolerancePips` | 40, 0, 100, 100, 2 | Original rule only |
| | `EB_MustBreak`, `EB_PrevOppColor` | off, on | Original rule only. `EB_PrevOppColor` is on since 2.81 (SmaEngulfScanner: off) |
| Engulfing after indecision candles | `InpMaxMiddle` | 2 | Up to this many pin bars / hanging men between the engulfed candle and the engulfing (0–2). 0 = 2-candle engulfing only |
| | `PB_CloseWithinXpct`, `PB_MinOuterWickPct`, `PB_ClearBars`, `PB_ClearPips`, `PB_CheckColor` | 50, 50, 5, 0, off | Pin bars |
| | `HM_CloseWithinXpct`, `HM_MinInnerWickPct`, `HM_MinTrendBars`, `HM_TolerancePips` | 50, 50, 5, 2 | Hanging men |
| Scanning & alerts | Rescan every N seconds | 60 | Minimum 5. Also 5 s after each candle closes (2.98). Retries every 5 s while history is loading (up to 12 times) |
| | Signals in each timeframe's tab (`InpMaxSignals`) | 30 | The newest (2.96). In 2.95–2.96 also the size of `ALL`, which since 2.97 holds the latest closed candles' signals |
| | Candles checked back on each timeframe (`InpLookback`) | 50 | Raise it if a short Market Watch lists fewer signals than you asked for (2.95) |
| | Popup alert when a new pattern appears | on | One `Alert()` per new pattern |
| | Push notification when a new pattern appears (`InpPushNotify`) | on | One combined push per scan (max 255 chars, because MT5 limits push rate). On since 2.92; until 2.91 `InpPush`, off |
| | Print the list to the Experts log when it changes | on | Printed only when the set of patterns changes |
| Panel | Panel X / Y offset | 10 / 25 | Pixels from the top-left corner |
| | Font size | 9 | Uses the Consolas font (monospace) so the columns line up |
| | Rows visible at once | 20 | Minimum 5. Scroll to see the rest |
| | Colours | | Background, border, header, info, bull, bull+both, bear, bear+both, dim bull, dim bear (`InpBullOldColor`, `InpBearOldColor`, 2.96), tab, selected tab (`InpTabColor`, `InpTabOnColor`, 2.96), scrollbar track, thumb |
| | Template for charts opened from the list (`InpOpenTemplate`) | `regular currency pair (clean)` | Name of a template in `MQL5\Profiles\Templates` (with or without `.tpl`). Applied only to charts the scanner opens, not to ones already open. Empty = no template. A terminal without that template opens the chart with MT5's default. Until 2.93 `InpTemplate`, `regular currency pair` |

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
- **Timer (2.98):** runs every second. Between scans it calls only `UpdateTimers`, which sets the countdown labels whose text changed and redraws only then. The scan runs once `g_nextScan` (local time) is due: `InpRescanSeconds` after the last scan, 5 s during a history retry, or `CLOSE_SCAN_SECS` (5) after any timeframe's `CandleEnd` moves on (`g_closeAt`). Until 2.97 the timer itself was reset to the scan interval.
- **Countdowns (2.98):** `CandleEnd(tf, now)` rounds server time (`TimeTradeServer`) up to the candle boundary, shifted to Sunday for W1. `CandleRunning` is false when `g_lastTick` (`LastTick`: the newest `SYMBOL_TIME` over `g_prevSyms` and the chart's symbol) is before the candle's start and over `MARKET_IDLE_SECS` (300) old. `TimerInfo` gives each label's text, colour and tooltip, and `LeftText` the format. The labels `EOS_left_N` are centred under `EOS_tab_N` (`ANCHOR_UPPER`) on the line `EOS_clk` reserves.
- **Scan loop:** for each `SymbolName(i, true)` (Market Watch) × each enabled timeframe, it calls `CopyRates(sym, tf, 1, BarsNeeded() + InpLookback − 1, rates)`. With a non-series array, the last element is bar 1 (the last closed candle) and the one before it is bar 2. `DetectPattern` runs on each of the last `InpLookback` candles, newest first, and each hit goes to `AddHit` (2.95), into that timeframe's `g_lists[t].hits` (2.96).
- **Bars copied:** `BarsNeeded()` is what the oldest candle checked needs before it. It is the larger of two counts, 10 with the defaults (9 in 2.80–2.81, 2 until 2.72):
  - the pattern: `max(PB_ClearBars, HM_MinTrendBars) + InpMaxMiddle + 2` (9), for the 4-candle engulfing and the look-back of its oldest indecision candle;
  - the stochastic (2.90): `max(InpStochCandles, InpMaxMiddle + 2) + InpStochK + InpStochSlowing − 2` (10). The oldest value in the longest window needs `InpStochK + InpStochSlowing − 1` bars. Since 2.93 the default window is 1 candle, so this is more than needed, and still the longer count.
- **Stochastic (2.90):** `StochLine` and `StochReached` are copied from SmaEngulfScanner. `DetectPattern` works out the line only for a candle that has a pattern. `Hit.sto` holds the low / high for the tooltip and alerts (`StochText`).
- **Pattern code (2.80):**
  - `DetectPattern` → `EngulfAt` (SmaEngulfScanner's `TriggerAt` without the outside bar) → `EngulfOf` / `IndecisionAt`. The outside-bar test is in `DetectPattern`.
  - `ClosePct`, `BodyPct`, `InBody`, `CloseTop`, `CloseBot`, `EngulfOf` and `IndecisionAt` are copied verbatim from `SmaEngulfScanner.mq5`, not shared through an include. SmaEngulfScanner's rules are frozen for Galib's forward test, so it shouldn't be edited or recompiled for this.
  - If SmaEngulfScanner's (CandleSetups') engulfing rules change, port the change here by hand.
  - `Hit.mid` and `Hit.closePct` feed `PatternName` (`3c` / `4c`) and the row tooltip (`PatternDetail`).
- **History not ready:** `CopyRates` returns fewer bars than asked while MT5 downloads data for another symbol or timeframe. A pair with fewer than `BarsNeeded()` is counted as *pending*, and the next scan comes 5 s later (up to 12 retries) before returning to the normal interval. Between that and the full count, it checks the candles it got (2.95), so a symbol with little W1 history isn't stuck as pending.
- **Sorting (`AddHit`, 2.95):** each hit is inserted in place by candle close time (`barTime + PeriodSeconds(tf)`) descending, then timeframe ascending, then symbol (`HitLess`), and the list never grows past `InpMaxSignals`. A whole-list sort would be slow now that a scan can find about 1,000 hits.
- **Tabs (2.96):** `g_lists[]` holds one sorted list per entry in `g_tfs`. `g_hits` is the selected tab's rows, the only array the panel, scrolling and tooltips read. `BuildList(out, tab)` copies one list, or for `ALL` (tab 0) the rows of every list that pass `IsFresh`, in `g_tfs` order (2.97; 2.96 merged the newest 30 with `AddHit`). Only the most recently closed candle can pass `IsFresh`, so these are a subset of what `CheckNew` sees. A click on `EOS_tab_N` calls `SetTab`, which only rebuilds `g_hits`, so it's instant and can't fire alerts. `g_tab` is the selected tab: 0 = `ALL`, else its index in `g_tfs` + 1.
- **Alerts and the look-back (2.95):** `CheckNew` runs only for the last closed candle, whichever tab is showing.
- **Log (2.96):** `PrintHits` always logs the `ALL` list (since 2.97 the latest closed candles' signals), so a tab click writes nothing. It compares symbol, timeframe, pattern and candle time rather than the row's text, because `CandleText` changes as a row ages.
- **Rows (2.96):** `RowLine` holds the column widths for the rows and the column titles: TF 4, Symbol 11, Pattern 17 (24 with `InpOutside` on), Sto 3, Candle 12, Ago 8.
- **Panel:** built from `OBJ_RECTANGLE_LABEL`, `OBJ_LABEL` and `OBJ_BUTTON` objects, all prefixed `EOS_`. Objects are **updated in place**, never deleted and recreated, so scrolling doesn't flicker. Row labels are named by screen slot (`EOS_row_0..N`), and `g_slotHit[]` maps each slot to its index in `g_hits[]`. Unused objects are removed after each draw. Panel width is measured with `TextGetSize()` over all rows, so it doesn't change while scrolling.
- **Mouse:** turns on `CHART_EVENT_MOUSE_MOVE` and `CHART_EVENT_MOUSE_WHEEL`. While the cursor is over the panel, it turns off `CHART_MOUSE_SCROLL` and `CHART_KEYBOARD_CONTROL`. The original values are restored in `OnDeinit`.
- **Alert memory:** a terminal global variable `EOS_A_<symbol>_<tf>` stores the last bar time alerted, so reloading the indicator or switching charts never repeats an alert. The very first time a pair is seen (no global variable yet), the bar is recorded silently so attaching the indicator doesn't flood you with alerts.
- **Alert rules (2.71):** a pattern alerts only while its candle is still the latest closed candle in real time (`IsFresh`); older ones (market closed, history that loaded late) are listed but never alerted. A symbol is scanned only once it was in Market Watch at the previous scan too (`g_prevSyms`), so scripts that add every broker symbol for a moment (RoundNumberAudit) don't cause alerts. Same rules as TrendPatternScanner 1.11.
- **Push check (2.92):** `SendNotification()` fails without a word when MT5 can't push, so `OnInit` checks `PushReady()` (`TERMINAL_NOTIFICATIONS_ENABLED` and `TERMINAL_MQID`, as SmaEngulfScanner's `PushState`) and shows one `Alert()` if push is on but not set up.
- **Scroll and tab memory:** temporary global variables `EOS_S_<chartId>` and `EOS_T_<chartId>` (2.96) keep the scroll position and the tab across re-initialisation. They are deleted when the indicator is removed.
- **Opening charts:** `ChartFirst`/`ChartNext` look for an existing chart with the same symbol and timeframe (`CHART_BRING_TO_TOP`). Otherwise it calls `ChartOpen`, then `ChartApplyTemplate` on the new chart with `TemplatePath()` (`\Profiles\Templates\<name>.tpl`; the leading backslash makes MT5 look relative to the terminal's `MQL5` folder). Existing charts are never re-templated, so drawings on them survive (2.72).

---

## Known limitations and checks when a pattern seems missing

- A tab lists only that timeframe's **newest 30** (`InpMaxSignals`). `ALL` lists only the signals on the latest closed candles (2.97), so a timeframe with none there has no rows in it.
- **Friday's last candle:** MT5 counts a timeframe's last candle of the week as closed only when Monday's first price arrives. So it is checked on Monday, and by then it is too old to alert or to be in `ALL`. It shows, dim, in its tab.
- A tab with fewer than 30 rows has run out of candles: raise `InpLookback`. That takes a short Market Watch, or a symbol with little history.
- Only **Market Watch** symbols are scanned. Add a pair there to include it.
- Timeframes below H2 are not scanned.
- With the **Strict** engulfing rule, a candle that opens even one tick inside the previous body is rejected. This was the cause of missed patterns before v2.70.
- With the **Original** rule (default since 2.80), the engulfing body must cover the previous body to within `EB_TolerancePips` (2 pips). On H4–W1 that is a small allowance, so a candle that opens a few pips inside the previous body is rejected. The rule must also close in the top / bottom 40%, and the close filter needs 78.6%. Use `EngulfRule` = Either, `InpCloseFib` = 0 or `EB_PrevOppColor` off for a longer list.
- An engulfing that fails the close filter is still listed when the candle is also an outside bar, as `Outside Bar` (outside bars on).
- **Stochastic (2.90):** a pattern is dropped when the blue line isn't beyond 50 (below for bullish, above for bearish) on the pattern candle (since 2.93; until 2.92 the candle or the 2 before it). Exactly 50 doesn't count. Check the line on the pattern's own timeframe. Turn `InpStochFilter` off to see every engulfing.
- On displays with Windows scaling above 100%, mouse-wheel hit-testing over the panel may be offset. The ▲ ▼ buttons and the track always work.
- **Ago** keeps counting through weekends and market closures.
- **Countdowns** use MT5's estimate of server time, which follows the PC clock between prices, so a PC clock that is off shifts them. With a symbol that trades at weekends (crypto) in Market Watch, they keep counting through the weekend instead of saying `closed`.
