# IndexMomentumMatrix: design and maintenance notes

Current version: **1.02** (`#property version` in `IndexMomentumMatrix.mq5`). Object prefix `IMM_`.

These notes cover what the indicator shows, why it's built this way, every input, the code map, known behaviour and how to test a change. Read them before changing it.

## Purpose

A chart panel that does for equity indices what CurrencyStrengthMatrix does for FX: one glance shows which index has a tradable intraday trend right now, so lower-timeframe (M3–H1) pullbacks can be taken in it. Decision support only; it never places trades.

It is not a copy of a currency strength meter. For indices the evidence is mainly for **absolute (time-series) momentum within the session**, not for ranking indices against each other. Rank is kept only as a tiebreaker, and multi-day relative extremes are flagged as fade / reaction candidates rather than continuation.

Galib's original spec is the starting point (`IndexMomentumMatrix_Plan.md`, outside the repo). The [design decisions](#design-decisions) say where 1.00 differs from it and why.

## Research basis

| Finding | Source | Consequence |
|---|---|---|
| The return from the prior close into the session predicts the **last 30 minutes** of the session; stronger on volatile, high-volume and news days | Gao, Han, Li & Zhou (2018, JFE); Baltussen, Da, Lammers & Martens (2021, JFE) | SESS (return since the prior cash close, in sigmas) is the main column. VOL shows the volatility regime. OPEN highlights the final minutes. |
| That intraday momentum partly reverses over the following days | Baltussen et al. (2021) | Yesterday's strong session is not today's trend: closed sessions show no state. |
| Daily to weekly index returns now show negative serial dependence; weekly reversal across index futures | Baltussen, van Bekkum & Da (2019, JFE) | STR5 (5-day stretch) marks fade / reaction candidates, not continuation. |
| Momentum works in time series but poorly cross-sectionally for indices (a global factor dominates) | Baz, Granger, Harvey, Le Roux & Rattray (2015) | Trend columns are absolute, not demeaned. REL is only a tiebreaker. |
| Lagged U.S. returns predict other markets, not the reverse | Rapach, Strauss & Zhou (2013, JF), **monthly data** | US500 driver row and the "vs US" caution. Using it intraday is an extension. |
| Volatility scaling helps momentum | Barroso & Santa-Clara (2015, JFE), for **cross-sectional stock** momentum | Every score is in sigmas, so NAS100 isn't "strongest" just because it moves more. |

**Caveat, also in the code header:** the papers test fixed windows into the close using futures and ETFs. Using these scores to time M3–M5 pullback entries earlier in the day is an extrapolation. Every threshold is a starting heuristic, not a research value, so all of them are inputs. The CSV log exists so 30–50 live signals can be reviewed against the trade journal.

## How it works

### Timer

`OnCalculate` only fills the state buffer; it fires on the chart symbol's ticks, which say nothing about the other indices. Everything else runs from a 1-second timer (`OnTimer` → `Recalc`): every second while any row is still loading, then every `InpRefreshSec` seconds. Values don't depend on the host chart's symbol or timeframe.

`Recalc`: server time and offset → `UpdateRow` per index → `CrossSection` (REL, STR5) → live state per index → `CheckBarState` per index (alerts, log) → `UpdateChartCode` (buffer) → `BuildOrder` → `DrawPanel`.

### Symbols (`ParseSymbols`, `ResolveRow`)

Brokers name the same index differently: Fusion uses `EUSTX50` and `JPN225`; others use `US100.cash`, `DE40`, `SPX500`. A suffix input alone can't cover that, so for each name in `InpSymbols`:

1. Candidates: the forced name (`NAS100=USTEC`), else the typed name plus the built-in aliases (`g_kAlias`, 16 indices).
2. For each candidate: name + `InpSymbolSuffix`, then the bare name, as exact matches (`SymbolExist`).
3. Otherwise `ScanSymbol`: any broker symbol that is the candidate plus a suffix, ignoring case. The suffix must start with `.` `-` `_` `#`, or be `CASH`, `M`, `C`, `I`, `R`, `PRO` or `ECN`, so `US30` never matches `US3000`. Preference goes to no suffix, then a `cash` suffix, then the shortest; symbols in a path containing "FUT" rank last.
4. Only the name that is found goes through `SymbolSelect`. Existence checks never add symbols to Market Watch (the RoundNumberAudit script once filled Fusion's Market Watch with ~35 extra symbols).

A name that isn't found shows `N/A`, and the Experts log lists the names tried. The driver (`InpDriverSymbol`) is added as the first row if the list doesn't contain it. The cap is 20 rows (`MAX_ROWS`).

### Sessions and DST (`ParseSessions`, `SessionOn`, `FindSession`)

Each index has a cash session in **exchange local time**: built-in (`g_kSess`), overridden by `InpSessions` entries `NAME=ZONE HH:MM-HH:MM`.

| Zone | Rule |
|---|---|
| `NY` | UTC−5, UTC−4 from the 2nd Sunday of March to the 1st Sunday of November |
| `LON` | UTC+0, UTC+1 from the last Sunday of March to the last Sunday of October |
| `EU` | UTC+1, UTC+2 on the same dates as LON |
| `TKY` | UTC+9, no DST |
| `HKG` | UTC+8, no DST |
| `SYD` | UTC+10, UTC+11 from the 1st Sunday of October to the 1st Sunday of April |
| `SRV` or no zone | server time as typed, no DST handling (the spec's original format) |

The server offset is `TimeTradeServer() − TimeGMT()`, rounded to 30 minutes. For past dates (the prior close, the VOL baseline): if the live offset fits the New York close rule (GMT+2 in U.S. winter, GMT+3 in U.S. summer), that rule is applied to past dates; otherwise the offset is assumed constant. DST changes fall on weekends and sessions run on weekdays, so DST is decided by date alone.

The spec typed sessions in server time with a note that they'd be "off by an hour for 2–3 weeks a year". That is true for the European indices, but Tokyo has no DST and Sydney's runs the other way. On a New York close server (Fusion, 2026):

| Index | Server window | When |
|---|---|---|
| US500, NAS100, US30, US2000 | 16:30–23:00 | all year |
| GER40, EU50, FRA40, UK100 | 10:00–18:30 | most of the year |
| | 11:00–19:30 | 9–27 March and 26–30 October (U.S. and EU DST don't line up) |
| JP225 | 02:00–08:30 | U.S. winter (2 Nov – 6 Mar) |
| | 03:00–09:30 | U.S. summer |
| AUS200 | 01:00–07:00 | 2 Nov – 6 Mar |
| | 02:00–08:00 | 9 Mar – 3 Apr and 5–30 Oct |
| | 03:00–09:00 | 6 Apr – 2 Oct |

A session is **open** when server time is inside the window on an exchange weekday and the symbol has quoted in the last 15 minutes (`QUOTE_STALE`). `CurrentSession` picks the current session, or the last one that traded: a closed window with no M5 bars was a holiday and is skipped.

### Calculations

Timeframe statistics use **closed bars only** and are recomputed only when a new bar opens on that symbol and timeframe; a failed attempt (history still loading) is retried next refresh and keeps the previous values. Only the panel's SESS uses the live Bid.

| Column | Formula | Function |
|---|---|---|
| σd | stdev of the last `InpVolDays` daily log returns, closed D1 bars | `CalcDaily` |
| P0 | close of the last M5 bar before the prior session's close (the 22:55 bar for a 23:00 close); holidays skipped | `CalcP0` |
| SESS | ln(Bid / P0) / σd while open; frozen at the session's last M5 close when shut | `CalcLive` |
| T-H1, T-H4 | t = Σr / (stdev(r) · √N) over the last N closed bars (14 H1, 14 H4) | `TStat` |
| REL | SESS minus the mean SESS of the open indices; rank 1 = strongest. Needs 3 open, else `—` | `CrossSection` |
| STR5 | ret5 = ln(D1 close[1] / close[6]) / (σd · √5), minus the mean ret5 of all indices with daily data (3 or more) | `CalcDaily`, `CrossSection` |
| VOL | session range so far ÷ average range over the same elapsed part of the session on the last `InpVolDays` sessions | `CalcBaseline`, `CalcLive` |

**T-H1 and T-H4 are deliberately not the TSMomentum engine** (Galib's choice). They are a fixed window with no adaptive lookback and no on/off hysteresis. Reasons:

- A short fixed window measures the current trend that M3–M5 trades held for 1–3 candles depend on. TSM adapts between 32 and 288 bars.
  - The defaults are 14 bars on both timeframes (since 1.01; 1.00 used 48 H1 / 30 H4): about 14 hours on H1 and 2.3 trading days on H4.
  - That is the same lookback as CurrencyStrengthMatrix's 14-bar return on H1 + H4, which works for Galib's FX day trades.
  - Consequence: on H1 the window is mostly today's move, so T-H1 overlaps SESS; T-H4 supplies the 2–3 day context.
- Every row uses the same window, so values compare across indices.
- A slow trend measure would read "strong trend" exactly when STR5 flags a stretched move.
- It can be checked by hand, and there's no third copy of the TSM engine to keep in sync.

The cost: on an H1 or H4 chart the panel won't always agree with TSMomentum_v4. The column tooltips say so.

**VOL baseline:** for each past session, the range from the open to the end of each M5 step, averaged per step (`base[]`). "x1.0" at 11:00 means a normal range for 11:00, not for the whole day. The spec's version (partial session range ÷ full 24-hour daily range) always reads low early in the session. The baseline is built once per session. For the first 60 s (`LOAD_PATIENCE`) it waits for the full `InpVolDays` sessions; after that it accepts 3 or more.

### State (`StateOf`)

First match wins:

| State | Rule (defaults) |
|---|---|
| `LONG CONT` | SESS ≥ +0.5 and T-H1 ≥ 0 and T-H4 ≥ 0 and STR5 < +1.5 |
| `SHORT CONT` | the mirror; labelled `SHORT (½)` in Reduced mode, never shown in Off mode |
| `FADE WATCH` | \|STR5\| ≥ 1.5 and (SESS has the opposite sign to STR5, or \|T-H1\| < 1.0) |
| `—` | anything else |

- **SESS is the trigger; the trend columns only have to not point against it** (since 1.02). In 1.00–1.01, CONT needed T-H1 ≥ 2.0. A t-stat of 2 needs roughly a 2-sigma move inside its own window, and that missed clear session moves.
  - Example, 16 Oct 2026 at 12:03 server: GER40 SESS +1.32, T-H1 +0.9, T-H4 +1.6, STR5 +0.8 showed no state.
  - The research's signal is the session return itself, so the trend columns now only confirm direction.
  - To demand a cleaner trend, raise `InpTH1Min` (about 2 = a clean trend).
- A state shows only while the cash session is open. A shut row shows `—`, because yesterday's session isn't today's trend.
- `vs US` is appended on non-driver rows when the US500 SESS points against the state's direction (LONG up, SHORT down, FADE against the stretch).
- An unknown STR5 (fewer than 3 indices with data) counts as 0: it doesn't block CONT and doesn't trigger FADE.

## Alerts and log (`CheckBarState`, `FireAlert`, `LogCsv`)

- **Evaluated once per closed M5 bar** of each index, with SESS from that bar's close (not the live Bid), so popup, push and CSV show the same numbers. A bar outside the cash session evaluates to `—`.
- The first evaluation after loading seeds the state **without** an alert. A timeframe change reloads the indicator, and without seeding every active state would alert again. The cost: a state entered while the terminal was off isn't alerted.
- An alert fires when the closed-bar state changes into LONG CONT, SHORT CONT or FADE WATCH, at most **once per index, per state, per session** (`alerted[]`, reset when the session changes).
- Message: `IMM: NAS100 → LONG CONT | SESS +0.8 | T-H1 +2.6 | VOL x1.3`, plus `| STR5 +1.7` for FADE and `| vs US` when it applies. Channels: popup, push (`SendNotification`), sound, each an input.
- **CSV** (`InpLogCSV`, default on): every closed-bar state change, including back to `none`, is appended to `MQL5\Files\IMM_log.csv` in that terminal's data folder. Columns: `server_time, symbol, state, SESS, T_H1, T_H4, REL, STR5, VOL, driver_SESS, server`.
  - `server_time` is the close of the bar that changed the state, written as `2026-10-16 14:05:00` so Excel reads it as a date.
  - `server` is `ACCOUNT_SERVER`, so logs from several terminals can be merged.
- **Debug** (`InpDebugLog`): one Experts-log line per index per closed M5 bar, with σd, P0 and its time, the bar close, SESS, T-H1, T-H4, STR5, VOL and the state. That is enough to check SESS by hand.

Buffer 0 (`IMM state`, `DRAW_NONE`) holds the closed-bar state of the chart's own index: 1 LONG CONT, −1 SHORT CONT, 2 FADE WATCH, 0 none. It's there for a future ntfy bridge EA via `iCustom`. Older bars keep the value they had while current; after a reload, history is 0.

## Panel

```
INDEX MOMENTUM
SESS in daily σ (20d) · T-H1 14 · T-H4 14 · GMT+3 17:05     5/10 open
INDEX  OPEN      SESS  T-H1  T-H4    REL  # STR5   VOL STATE
US500  5h55     +0.62  +2.4  +0.9  +0.21  2 +0.3  x1.3 LONG CONT
NAS100 5h55     +0.81  +2.6  +1.2  +0.40  1 +0.8  x1.4 LONG CONT
GER40  1h25     -0.30  -1.1  -0.4  -0.71  5 -1.6  x0.9 FADE WATCH vs US
...
JP225  shut     +0.44  +0.7  +0.2      —    -0.2  x1.0 —
```

- The driver row is pinned on top with a tint and a separator under it. The other rows sort by the input: |SESS| (open sessions first, the default), REL rank, or list order.
- Colours: SESS, T-H1, T-H4 and REL on a green / red ramp, full colour at 1.5σ / t 3 / 1.0. STR5 amber and bold when stretched. VOL accent and bold at or above `InpHighVol`. State green / red / dimmer red (½) / amber. Shut rows are grey.
- OPEN shows the time to the cash close and gets a chip in the last `InpCloseWindowMin` minutes. A shut row's tooltip says when it next opens.
- Every header and cell has a tooltip. The index name's tooltip shows the broker symbol, the session in exchange and server time, P0 and σd.
- **Click an index** to open its chart on `InpOpenTF` (M5). An already open chart is only brought to the front; a new one gets `InpOpenTemplate` if set (`OpenChart` and `OpenTemplatePath`, the same as CurrencyStrengthMatrix).
- A row is 69 characters (`W_CHARS`), inside the ~70 that fit at 150% display scaling. Font metrics are measured each draw (`MeasureFont`, from CurrencyStrengthMatrix).
- **Template safety** uses the CurrencyStrengthMatrix 2.41 pattern:
  - `OnInit` deletes leftover `IMM_` objects (templates save chart objects).
  - `CHART_EVENT_OBJECT_DELETE` is on, and deleting `IMM_bg` (an outgoing instance's `OnDeinit`) triggers a redraw.
  - `DrawPanel` rebuilds everything when `bg` is missing, because objects draw in creation order.
  - `MakeLabel` / `MakeRect` set every property on every call.
- Corners: objects are always placed from the top-left, so for other corners the position comes from the chart's pixel size, redrawn on `CHARTEVENT_CHART_CHANGE`.

## Inputs

| Group | Input | Default | |
|---|---|---|---|
| Universe | Indices (`InpSymbols`) | US500, NAS100, US30, US2000, GER40, UK100, EU50, FRA40, JP225, AUS200 | comma-separated; canonical names or aliases; `NAME=BROKERSYMBOL` forces a name |
| | Broker suffix (`InpSymbolSuffix`) | "" | tried first; common suffixes are found anyway |
| | U.S. lead row (`InpDriverSymbol`) | US500 | pinned on top; added if not in the list |
| Sessions | Cash sessions (`InpSessions`) | the 10 defaults, in exchange time | `NAME=ZONE HH:MM-HH:MM;...`; unlisted indices use the built-in table, unknown ones the whole server day |
| | Highlight the last N minutes (`InpCloseWindowMin`) | 30 | |
| Scores | Days (`InpVolDays`) | 20 | daily sigma and VOL baseline; minimum 5 |
| | T-H1 bars / T-H4 bars | 14 / 14 | minimum 5; 1.00 used 48 / 30 |
| State rules | `InpSessMin` | 0.5 | CONT: \|SESS\| at least |
| | `InpTH1Min` | 0.0 | CONT: T-H1 at least this in the trade direction; 0 = not against (1.00–1.01: 2.0) |
| | `InpTH4Min` | 0.0 | CONT: T-H4 at least this in the trade direction; 0 = not against |
| | `InpStretchZ` | 1.5 | stretched \|STR5\| |
| | `InpFadeTH1Max` | 1.0 | FADE also below this \|T-H1\| |
| | `InpHighVol` | 1.2 | VOL highlight |
| | Short states (`InpShortsMode`) | Reduced | Full / Reduced (`SHORT (½)`) / Off |
| Display | Corner, X, Y | top-left, 10, 22 | |
| | Font size / Row height | 9 / 0 (from font) | |
| | Colours | Dark | Dark / Light |
| | Row order | \|SESS\| | \|SESS\| / REL rank / list order |
| | Click: timeframe / template | M5 / "" | |
| | Refresh every N seconds | 5 | |
| Alerts | Popup / Push / Sound | on / off / off | sound file `alert.wav` |
| | Log to CSV | on | `MQL5\Files\IMM_log.csv` |
| | Debug log | off | |

## Names it uses in the terminal

| Name | What |
|---|---|
| `IMM_*` chart objects | the panel; `IMM_r<row>_<cell>` per row, `IMM_h_*` header, `IMM_bg` background |
| `MQL5\Files\IMM_log.csv` | state-change log (per terminal) |
| Buffer 0 `IMM state` | closed-bar state of the chart's index |
| Market Watch | the resolved index symbols are selected; nothing else is added |

## Code map

| Area | Functions |
|---|---|
| Lifecycle | `OnInit`, `OnDeinit`, `OnCalculate` (buffer only), `OnTimer`, `OnChartEvent` (bg deleted, corner, row click), `Recalc` |
| Symbols | `KnownIndex`, `KeyOf`, `LoadBrokerSymbols`, `TrySymbol`, `SuffixOk`, `ScanSymbol`, `ResolveRow`, `ParseSymbols`, `FindRow` |
| Sessions | `ParseSessSpec`, `ParseSessions`, `LogSetup`, `UsDst` / `EuDst` / `AuDst`, `UpdateServerOffset`, `ServerOffsetAt`, `ZoneOffsetSec`, `SessionOn`, `FindSession`, `NextSession`, `CurrentSession` |
| Calculations | `CalcDaily`, `TStat`, `CalcP0`, `CalcBaseline`, `CalcLive`, `UpdateRow`, `CrossSection`, `StateOf` |
| Alerts | `CheckBarState`, `FireAlert`, `LogCsv`, `DebugLine`, `UpdateChartCode` |
| Panel | `SetTheme`, `BuildTips`, `MeasureFont`, `CX`, `Mix`, `ScaleColor`, `MakeLabel`, `MakeRect`, `SortsBefore`, `BuildOrder`, `DrawPanel`, `DrawRow`, `OpenChart` |

## Known behaviour and pitfalls

- **Holidays:** with no holiday calendar, a cash holiday whose CFD still quotes (e.g. JP225 on a Japanese holiday) shows as open. A closed window with no bars at all is recognised and skipped for P0 and the baseline.
- **Lunch breaks** (Tokyo 11:30–12:30, Hong Kong 12:00–13:00) aren't modelled; the CFD trades through them.
- **Past-date server offset:** a broker on EU DST rules (EET / EEST) is treated as New York rule for past dates outside the mismatch weeks, so P0 or a baseline day inside a past mismatch week can be an hour off. Today's session always uses the live offset.
- **Run it on one chart per terminal.** Two instances alert and log twice.
- After a reload (timeframe change, template, recompile) the active states are seeded silently: no repeat alerts, but also no alert for a state that started while the terminal was off.
- Rows move as SESS changes in the default sort. Use list order to keep them fixed.
- On first load, rows show `loading…` until D1, H1, H4 and the prior close are in, and VOL can show `--` for up to a minute while M5 history downloads.
- FundingPips and FundedNext terminals aren't on this PC, so `deploy.ps1` doesn't reach them; copy the `.ex5` into their `MQL5\Indicators` by hand.

## Design decisions

| Decision | Why |
|---|---|
| Sessions in exchange time with DST rules (spec: server time, manual) | The spec's defaults were wrong for JP225 about 8 months a year and AUS200 about 10. A wrong window breaks P0, OPEN and REL. `SRV` keeps the spec's way available. |
| Built-in aliases and a suffix scan (spec: suffix only) | Fusion is `EUSTX50` / `JPN225`; FTMO uses `.cash` names. The symbol list stays the only thing to edit, and usually nothing needs editing. |
| Existence check before `SymbolSelect` | Trying aliases must not fill Market Watch. |
| T-H1 / T-H4 fixed window, not the TSM engine | Galib's choice; see [Calculations](#calculations). |
| SESS triggers CONT; trend columns only confirm direction (1.02; spec: T-H1 ≥ 2.0) | The spec's gate missed clear moves such as GER40 +1.32σ on 16 Oct 2026. The research's signal is the session return. |
| VOL against the same elapsed part of past sessions | A partial session range against a full-day range is always low early in the session. |
| Time to close and the final-minutes highlight | That is the window the cited papers actually predict. |
| No state while the session is shut | Intraday momentum reverses over the following days; yesterday's session isn't today's trend. |
| Alerts and CSV on the closed M5 bar's close | Popup, push, log and later review all agree; no flicker from the live price. |
| Silent seeding at start-up | A timeframe change reloads the indicator; without seeding every active state would alert again. |
| CurrencyStrengthMatrix template pattern (spec: skip `ObjectsDeleteAll` on some deinit reasons) | Already proven in this repo. It doesn't depend on the order in which MT5 runs the old `OnDeinit` and the new `OnInit`, and it doesn't leave an orphaned panel when a template without the indicator is applied. |
| CSV `server` column (not in the spec) | Logs from several terminals can be merged. |

## Testing a change

MT5 can't run from the repo. Compile with `deploy.ps1` (`0 errors, 0 warnings` in every terminal), then on a chart:

- [ ] The Experts log at start lists each index with its broker symbol and today's server window. Fusion on 16 Oct 2026: US500 16:30–23:00, GER40 10:00–18:30, JP225 03:00–09:30, AUS200 02:00–08:00. From 26 to 30 Oct GER40 should read 11:00–19:30; from 2 Nov JP225 02:00–08:30.
- [ ] A missing index shows `N/A` (tooltip lists the names tried) and the other rows still work. Market Watch gains no symbols except the indices themselves.
- [ ] Shut sessions are grey, show `—` as state and are left out of REL. OPEN counts down and gets the chip in the last 30 minutes.
- [ ] The values are the same on two host charts with different symbols and timeframes.
- [ ] A timeframe change, a template load, a recompile and a terminal restart each leave one panel (the Ctrl+B count of `IMM_` objects stays the same).
- [ ] One alert per state change per index per session; `IMM_log.csv` opens cleanly in Excel.
- [ ] With "Debug log" on, check one line by hand: ln(close / P0) ÷ sigma = SESS.
- [ ] Click an index: its M5 chart opens, or comes to the front if already open.
