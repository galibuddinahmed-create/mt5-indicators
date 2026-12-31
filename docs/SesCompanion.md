# SesCompanion: design and maintenance notes

Current version: **1.25**, object prefix `SCP_`. One file, `SesCompanion.mq5`. It includes `Include/IndexSessions.mqh` (index names, aliases, cash sessions, DST) and `Include/DashGrid.mqh` (3×2 Command Center docking, `1.25`).

## Purpose

Galib asked (15 November 2026) for a companion dashboard on the right side of the chart, beside SmaEngulfScanner's panel (and since `1.25`, docked in Slot 2 Top-Middle of `Templates/SES Dashboard (clean).tpl`). It handles four responsibilities:

- **When SES alerts (`1.00`, `1.21`):** the pairs' alert window, each index's cash session, and oil (`1.14`). Defaults to **Compact** grouping (`US IDX` + `OIL` grouped into 5 rows instead of 9); click the pill to cycle **Compact → Open → Full**.
- **Today's economic news (`1.00`, `1.20`, `1.21`):** MT5's built-in calendar (high + medium by default) for SES's 10 currencies (`USD, EUR, GBP, JPY, AUD, NZD, CAD, CHF, SGD, MXN`), with an **imminent HIGH-impact banner** (amber within 2h, red-tinted within 15m), a `NOW` divider separating released vs upcoming events, 1-click `H+M` / `HIGH` toggle, and collapse `[−]` / `[+]` toggle.
- **Calendar exports (`1.10`, `1.22`):** saves `calendar.json` for the Market Hours phone app (`NOK, SEK, SGD, MXN, ZAR`) and `calendar-ledger.json` for Ledger (all 10 SES currencies, 35 days back / 14 days ahead, plus optional one-time historical seed).
- **Red-news chart warning globals (`1.24`):** publishes each currency's nearest high-impact event to terminal globals (`SCP_RN_T_<CCY>`, `SCP_RN_E_<CCY>`, `SCP_RN_N_<CCY>`, `SCP_RN_HB`) so `SesChart 2.06+` displays imminent red-news warnings directly on open charts.

## The panel

```
▌SES HOURS + NEWS                              Mon 17 Nov 14:42 ›
 WHEN SES ALERTS
 PAIRS   OPEN  LON 07:00-15:00                    closes 4h18 ›
 US500   closed  NY 09:30-16:00                    opens 2h48 ›
 GER40   OPEN  EU 09:00-17:30                      closes 4h48 ›
 ...
 NEWS today, high + medium                                   12
 11:00 ● GBP  CPI y/y                           3.4% f 3.2% ›
 17:30 · USD  Retail Sales m/m                      in 2h48 ›
```

- **Place and size:** top right (`InpCorner` `CORNER_RIGHT_UPPER`, `InpX` / `InpY`). It is 48 characters wide (`CONTENT_CHARS`), so it fits beside SES's 70 at 150% scaling. The figures are right-aligned at character 46 (`FIG_RIGHT`) in the small font; the click mark is at 47.
- **Style:** Galib's "dashboards in words" rule from FXVolIndex 1.03. Rows are led by words with each row's figure at its right, and a click opens a detail box under the panel (or above it when it doesn't fit, and since 1.17 beside it, to its left on the right side, when it fits neither). There are no hover-only details.
- **Click mark:** a dim `›`, or an accent `‹` while that row's box is open. Clicking the same row or the box's `×` closes it.
- **Timer:** 1 s, for the countdowns and the clock.

### Hours rows (`DrawHourRow`, `RowOpen`)

| Part | Meaning |
|---|---|
| Name | `PAIRS` (the alert window), then each SES index the broker has, in `SES_INDICES` order, then (1.14) SES's oil rows (`SES_OIL`) |
| Word | `OPEN` (green, bold), `OPEN, no quotes` (amber: an open session without a quote for 15 min, `IXS_QUOTE_STALE`, likely a holiday), `closed` (grey), `ANY TIME` (the window or cash-only is off) |
| Session | exchange-time spec, e.g. `LON 07:00-15:00`, `NY 09:30-16:00` (`SessText`) |
| Figure | `closes 4h18` while open (amber in the last 30 min); `opens 2h48` within 12 hours, else `opens Mon 11:00` on the local clock |
| Box | the session in exchange time and on the local clock, now / next, the broker symbol, and what SES does then |

### News rows (`DrawNewsRow`, `NewsFig`)

| Part | Meaning |
|---|---|
| Time | local clock; `day` (all-day event), `tent` (tentative), `-` (no time) |
| Mark | red `●` high impact, `·` medium |
| Currency | bold while a high-impact event is still to come |
| Name | cut with `…` to fit beside the figure |
| Figure | released: the actual and `f` forecast, green / red by the calendar's impact on the currency (`impact_type`); coming: `in 2h48` (amber in the last 15 min); `due` while an expected actual hasn't come in; `out` for events with no numbers (speeches) |
| Box | name, country, impact, time (local and MT5), countdown, actual (good / bad for the currency), forecast, previous (and revised), the source page |

- **Order:** by time, then the more important first.
- **Which rows:** at most `InpNewsRows` (14), and since 1.17 only as many as fit the chart's height, `InpY` from its top and bottom (`g_newsFit`, at least 1). With SES's 11 hour rows at 150% scaling a short chart shows fewer. The list starts `InpNewsPast` (3) released events above the first one still to come. When there are more, ▲ / ▼ in the news heading scroll 3 rows, and the heading shows `n (first-last)`.

## Where the data comes from

### The pairs' alert window (copy of SES)

SES's inputs with the same names and defaults:
- `InpAlertWindow` (on), `InpMondays` (on);
- `InpLondonOpen` 08:00, `InpStartMinutes` 60;
- `InpLondonClose` 16:00, `InpStopBefore` 60;
- `InpMxnStartMinutes` 0 (1.16): SES 1.54 starts USDMXN / EURMXN at the London open. The pairs' detail box says so, and the About box has a "MXN pairs" line (`MxnStartHHMM`); the PAIRS row itself shows the other pairs' window.

They make a session spec `LON 07:00-15:00` (`ParseSessSpec`). `LastSession` / `NextSession` from `IndexSessions.mqh` then give London's daylight saving and weekdays. With `InpMondays` off, a window that opens on a Monday in London is skipped (`MondayOff`, `LastRowSession`, `NextRowSession`). One indicator can't read another's inputs, so a change on SES's chart must be made here too; the About box says so.

### Index sessions (copy of SES)

- **Oil (1.14):** `SES_OIL` is SmaEngulfScanner 1.50's XTIUSD and XBRUSD, with their session from `IndexSessions.mqh` (03:00–14:30 New York, 08:00 London to the NYMEX settlement). Their detail box is titled "SESSION".
- **Which indices:** `SES_INDICES` is SES 1.56's list (IndexMomentumMatrix 2.12's default indices: US500, NAS100, US30, US2000, GER40, UK100; 1.00–1.11 also had EU50, FRA40, E35 and HK50, and 1.12–1.17 JP225 and AUS200).
- **Lookup:** `ResolveIndex` copies SES's `ResolveIndexRow`, with `TrySymbol`, `ScanSymbol`, `AddCand` and `LoadBrokerSymbols`. It tries the name, then IndexSessions' canonical name and aliases, each with `InpSymbolSuffix` and bare, then any broker suffix. Indices the broker lacks are left out with one Experts-log line.
- **Sessions:** `g_kSess[known]`, with SES's `CashOpen` rule: open while server time is inside the session on an exchange weekday. "OPEN" here means SES can alert that index now. `InpIndexCashOnly` off shows `ANY TIME` (SES then uses the pairs' hours).

### News (MT5's economic calendar)

- **Fetch** (`FetchNews`): `CalendarValueHistory(values, from, to, NULL, ccy)` for each of the 10 currencies. The window is from today's local midnight to the next, converted to server time, because the calendar's times are trade-server time. Gold has no calendar; EUR covers every euro-area country.
- **Details:** `CalendarEventById` (name, importance, unit, multiplier, digits, time mode, source URL) and `CalendarCountryById` (code). Values are `long` × 10^6, with `LONG_MIN` meaning none (`ValText` formats them with K / M / B / T and %).
- **Importance:** `InpMinImportance`, high + medium by default (`CALENDAR_IMPORTANCE_MODERATE` and up).
- **Refresh** (`NeedFetch`):
  - every 60 s (`FETCH_EVERY`);
  - every 10 s (`FETCH_FAST`) while the calendar can't be read;
  - every 10 s for 10 minutes after an event whose actual is still due (`FAST_FOR`);
  - and at local midnight, when the day turns over and the scroll resets.
- **Calendar not ready:** the news heading says `calendar loading` (amber), and one line goes to the Experts log until it can be read.

## Phone sync (1.10)

`ExportCalendar` runs at start and every 2 minutes (`EXPORT_EVERY`) when `InpPhoneExport` is on. It is separate from the panel's news read. It skips while MT5 isn't connected and calls `UpdateServerOffset` first (1.11): just after MT5 starts, `TimeTradeServer()` equals `TimeGMT()`, which made the first file's times server time.

- **What:** `CalendarValueHistory` for each of `InpPhoneCurrencies` (default `NOK,SEK,SGD,MXN,ZAR`), from yesterday to 10 days ahead in server dates (`EXPORT_BACK` / `EXPORT_AHEAD`), every importance but none.
- **File:** `Terminal\Common\Files\SesCompanion\calendar.json`, written to `calendar.tmp` first and then moved over it, so a reader never sees half a file. Rewritten only when the events change, or hourly (`EXPORT_BEAT`) so `generated` stays fresh.
- **Format** (version `v` 1):
  ```
  {"v":1,"source":"MT5 calendar via SesCompanion 1.10","server":"FusionMarkets-Demo","generated":<Unix UTC>,
   "from":<Unix UTC>,"to":<Unix UTC>,"events":[
   {"id":<value id>,"ccy":"MXN","country":"MX","name":"CPI y/y","imp":3,"t":<Unix UTC>,"mode":0,
    "actual":"3.4%","forecast":"3.2%","previous":"3.1%","revised":""}, ...]}
  ```
  `imp` 1 low / 2 medium / 3 high; `mode` is `ENUM_CALENDAR_EVENT_TIMEMODE` (0 exact time, 1 all day, 2 no time, 3 tentative); figures are `ValText`'s text, "" when none. Times are server time minus `ServerOffsetAt` on that date (IndexSessions.mqh), so they are right across daylight-saving changes on a New York close server.
- **Upload:** MT5 indicators can't use `WebRequest`, so a Windows scheduled task in the market-hours repo (`pc-sync/upload-calendar.ps1`) copies the file to a secret GitHub gist every 15 minutes when it changed. The app reads the gist.
- Several terminals with SesCompanion on a chart all write the same file; the last one wins, which is harmless.

## Ledger sync (`1.22`) & Red news globals (`1.24`)

- **Ledger calendar export (`InpLedgerExport`, `Common\Files\SesCompanion\calendar-ledger.json`):** shares `ExportCalendarFile` with phone sync. Exports all 10 SES currencies (`InpLedgerCurrencies`) from `InpLedgerBack` (35) days before today to `InpLedgerAhead` (14) days ahead. Setting `InpLedgerBackfillDays > 0` (e.g. `180`) runs a one-time historical seed on startup and holds it on disk for 1 hour (`g_ledgerSeededAt`, `1.23`) before resuming normal rolling exports.
- **Red news globals (`PublishRedNews`, `1.24`):** runs after calendar fetches and publishes the nearest high-impact event per currency for `SesChart 2.06+`:
  - `SCP_RN_T_<CCY>` — event time in Unix UTC seconds (`0` if none)
  - `SCP_RN_E_<CCY>` — MT5 calendar `event_id`
  - `SCP_RN_N_<CCY>` — count of simultaneous high-impact events at that timestamp
  - `SCP_RN_HB` — `TimeGMT()` heartbeat so `SesChart` ignores stale values if `SesCompanion` is closed

## Inputs

| Group | Input | Default | Notes |
|---|---|---|---|
| SmaEngulfScanner's alert hours | `InpAlertWindow`, `InpMondays`, `InpLondonOpen`, `InpLondonClose`, `InpStartMinutes`, `InpStopBefore`, `InpMxnStartMinutes` (1.16) | on, on, 08:00, 16:00, 60, 60, 0 | copies of SES's; keep them equal |
| | `InpIndices` / `InpOil` / `InpIndexCashOnly` / `InpSymbolSuffix` | on / on / on / `""` | SES indices, oil rows, cash-session rule, broker suffix |
| News | `InpNews`, `InpMinImportance`, `InpNewsRows`, `InpNewsPast` | on, high + medium, 14, 3 | fewer rows shown if chart/tile is shorter; rest scroll via wheel or `▲`/`▼` |
| Phone sync (`1.10`) | `InpPhoneExport`, `InpPhoneCurrencies` | on, `NOK,SEK,SGD,MXN,ZAR` | writes `Common\Files\SesCompanion\calendar.json` |
| Ledger sync (`1.22`) | `InpLedgerExport`, `InpLedgerCurrencies`, `InpLedgerBack`, `InpLedgerAhead`, `InpLedgerBackfillDays` | on, 10 SES ccys, `35`, `14`, `0` | writes `Common\Files\SesCompanion\calendar-ledger.json` |
| Display | `InpDashSlot` (`1.25`), `InpCorner`, `InpX`, `InpY`, `InpFontSize`, `InpBgColor`, `InpAccentColor` | `DASH_OFF`, top right, 10, 20, 9, dark, blue | `DASH_SLOT_2` docks in Top-Middle of 3×2 SES Command Center |

## Names it uses in the terminal

| Name | What |
|---|---|
| `SCP_*` | chart objects (`SCP_bg`, `SCP_hd_*`, `SCP_h<i>_*`, `SCP_n<i>_*`, `SCP_up` / `SCP_dn`, `SCP_d_*`); deleted on remove |
| `SCP_RN_T_<CCY>`, `SCP_RN_E_<CCY>`, `SCP_RN_N_<CCY>`, `SCP_RN_HB` | terminal globals (`1.24`): nearest high-impact news per currency + GMT heartbeat for `SesChart 2.06+` |
| `Common\Files\SesCompanion\calendar.json` | Market Hours phone app calendar export (`1.10`) |
| `Common\Files\SesCompanion\calendar-ledger.json` | Ledger trade journal calendar export (`1.22`) |
| Market Watch | the resolved indices and oil symbols are selected |

## Code map

| Section | Functions |
|---|---|
| Lifecycle | `OnInit`, `OnDeinit`, `OnCalculate` (does nothing), `OnTimer`, `OnChartEvent` |
| Rows | `BuildRows`; index lookup `LoadBrokerSymbols`, `TrySymbol`, `ScanSymbol`, `AddCand`, `ResolveIndex` (copies of SES) |
| Sessions | `MondayOff`, `LastRowSession`, `NextRowSession`, `RowOpen`, `NoQuotes`; `IndexSessions.mqh`'s `ParseSessSpec`, `LastSession`, `NextSession`, `UpdateServerOffset`, `SessText` |
| Time text | `LocalOff`, `ToLocal`, `Left`, `DateText`, `LocalWhen`, `Pad`, `Cut` |
| News | `MinImportance`, `ImpOf`, `FetchNews`, `NeedFetch`, `ValText`, `NewsTime`, `NewsFig`, `NewsFirst`, `NewsById` |
| Phone sync | `JsonStr`, `ServerToUtc`, `ExportCalendar` |
| Clicks | `OnPanelClick` |
| Drawing | `MeasureFont`, `CX`, `Mix`, `MakeLabel`, `MakeRect`, `Fig`, `Mark`, `DrawPanel`, `DrawHourRow`, `DrawNewsRow` |
| Detail box | `DL`, `KV`, `DLWrap`, `DetAbout`, `DetHours`, `DetNews`, `DrawDetail` |

## Keeping it in sync

- **SmaEngulfScanner:**
  - its alert-window inputs and defaults;
  - `SES_INDICES`, `SES_OIL` (1.14), the index lookup (`ResolveIndexRow` and helpers);
  - the cash-session rule (`CashOpen`, `InpIndexCashOnly`);
  - the news currencies (`g_ccy`, `CCY_N`): the currencies of SES's pairs, gold and silver left out (no calendar).

  If SES's alert hours, index list or index rules change, change them here too.
- **IndexSessions.mqh:** sessions, aliases and daylight saving come from there, shared with SES and IMM; a change there reaches this panel.
- **FXVolIndex 1.03:** the panel's look and its click / detail-box code come from there.

## Design decisions

| Decision | Why |
|---|---|
| A separate indicator, not part of SES | SES's rules are frozen for the forward test, and its panel is already 70 characters wide. A companion on the other side adds the information without touching SES. |
| The pairs' row is SES's alert window, not the four FX sessions | Galib's answer: "just the SES session when the setups will be alerted". |
| Copies of SES's inputs | MT5 indicators can't read each other's inputs. Copying SES's names and defaults keeps them equal out of the box; the About box warns that changes must be made in both. |
| MT5's built-in calendar | No web access or files needed. It is MetaQuotes' calendar, the same one as Toolbox > Calendar, and it carries actual / forecast / previous and the impact direction. |
| High + medium, today, no alerts | Galib's choices. |
| Times on the local clock | Galib reads times in UAE time; the detail boxes also give exchange / MT5 time. |
| News rows fit the chart (1.17) | With the oil rows (1.14) the panel was 11 hour rows plus 14 news rows, taller than Galib's chart, and ran off its bottom. Fewer news rows, with the scroll arrows for the rest, keep every hour row and the heading on screen; the hour rows are the part SES's alerts depend on. The detail box then has no room under or above, so it goes beside the panel. |

## Testing a change

No way to run MT5 from here: compile cleanly with `deploy.ps1`, then check on a chart.

1. `deploy.ps1 -Name SesCompanion` ends with `0 errors, 0 warnings` in every terminal.
2. **Placement:** add it to SES's chart. The panel sits top right, beside SES's, without overlapping on Galib's usual chart width. Its bottom stays inside the chart (1.17): make the chart shorter and the news list loses rows, with ▲ / ▼ and `n (first-last)` in its heading; a detail box opens beside the panel when there's no room under or above it.
3. **Pairs row:** in UK winter time it reads `OPEN … closes …` between 11:00 and 19:00 UAE and `closed … opens …` outside, as SES's info line says. At the weekend it says `opens Mon 11:00`.
4. **Index rows:** Fusion shows all 6 (since 1.18), then the 2 oil rows. US500 opens 17:30 UAE (09:30 New York) and closes 00:00. Its box shows the session in both times and the symbol.
5. **News:**
   - Today's high / medium events for those currencies match Toolbox > Calendar at the same times on the local clock.
   - A released one shows the actual with `f` forecast; a coming one counts down.
   - After a release, the actual appears within about a minute.
   - With more than 14 events the arrows scroll.
6. **Remove it:** no `SCP_` objects are left.
