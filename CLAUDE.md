# MT5 indicators

MQL5 indicators for MetaTrader 5. GitHub: https://github.com/galibuddinahmed-create/mt5-indicators (private).

## This folder is the master copy

Copies also live in `Documents` and in `MQL5\Indicators` of 5 MT5 terminals (LiteFinance, Ultima Markets, FTMO, Fusion Markets, City Traders Imperium). Don't edit those; edit here and deploy.

## Making a change

1. Edit the `.mq5` here.
2. Bump `#property version` and add an entry to `CHANGELOG.md`. If the indicator has a design doc in `docs/` (TrendPatternScanner does), update it too: behaviour, inputs, code map, decisions.
3. Deploy (copies to every MT5 terminal, compiles, copies the `.ex5` back here and to Documents):
   ```
   powershell -ExecutionPolicy Bypass -File .\deploy.ps1
   ```
   It must end with `0 errors, 0 warnings` in every terminal. Fix warnings too.
4. Commit the `.mq5`, `.ex5` and docs, then push.

If `deploy.ps1` stops because a copy was edited outside the repo, someone changed it in MetaEditor or Documents after the last deploy. Diff it (`git diff --no-index <that copy> <repo file>`) and bring the changes in before deploying; use `-Force` only to throw that edit away. `.deployed` (git-ignored) is the script's record of what it last deployed on this PC.

Adding an existing indicator from Documents: copy its `.mq5` and `.ex5` here, add a README row and a CHANGELOG entry, then run `deploy.ps1`. It should report "up to date" if the terminals already have it.

## Conventions

- MetaEditor style: 3-space indent, braces on their own line indented 2, `//+---` separators between functions.
- Each indicator uses its own object / global-variable prefix (`EOS_`, `TPS_`, `TSM4_`, `SDiv_`, `DPV_`, `CandleCD_`, `CSM_`, `PSS_`, `IMM_`, `IMP_`, `FMMH1_`, `FMMHTF_`, `FMP_`, `SES_`, `CFIB_`, `ZMR_`; terminal global variables `RN2_STEP_<symbol>` from RoundNumberStep.mqh, and the published lists `CSM_L_*` / `FMMH1_L_*` / `FMMHTF_L_*`) so they can run on the same terminal side by side. Keep new ones unique. If the round-number rule changes, bump `RN_GV_PREFIX` so old saved spacings are ignored.
- Layout: indicators in the root, scripts in `Scripts/`, shared include files in `Include/`. `deploy.ps1` handles all three.
- Setup kit: `make-kit.ps1` packs everything Galib added to Fusion's `MQL5` (not just this repo: also EAs, services and templates, minus MetaQuotes's files) into a zip. It compiles `Kit/Installer.cs` around it into `dist/MT5 Kit Installer.exe` (git-ignored), a WinForms app: tick terminals, Install, no overwrites unless asked. It is built with Windows' own .NET Framework `csc.exe`, so the C# must stay C# 5 (no `$""`, `?.`, `=>` members). Keep `make-kit.ps1` ASCII-only, because Windows PowerShell 5.1 reads BOM-less files as ANSI.
- Compiling by hand: `MetaEditor64.exe /compile:"C:/...file.mq5" /log:"C:/...log"` needs a Windows path. A `/c/...` path makes it do nothing silently, and a reused log still shows the old "0 errors". A failed compile deletes the existing `.ex5`. Prefer `deploy.ps1`.
- The display runs at 150% scaling. Keep panel rows short (TrendPatternScanner rows are about 70 characters); wide rows get cut off at the chart edge.
- `TrendPatternScanner.mq5` contains a port of the `TSMomentum_v4.mq5` trend engine (`UpdateState`, `LookbackAt`, `ReturnTStat`, `LegacyTrendTStat`, `ComputePhase`, and the setup from `OnInit`). Baz conviction isn't ported: it only sizes TSM's signal, not the trend state. If the TSM trend math or its defaults change, port the change into the scanner so the two keep agreeing. Read [docs/TrendPatternScanner.md](docs/TrendPatternScanner.md) before changing the scanner (alert rules, panel width limits, what is shared with EngulfingOutsideScanner).
- `EngulfingOutsideScanner.mq5` (2.80): its engulfing rules (`EngulfAt`, `EngulfOf`, `IndecisionAt`, `ClosePct` and helpers) are a copy of SmaEngulfScanner's, with the same input names and defaults, minus `EB_SkipIfOutside`, and with `EB_PrevOppColor` on (2.81, Galib's choice; SES has it off). They are copied, not shared through an include, because SmaEngulfScanner's rules are frozen for Galib's forward test. If SmaEngulfScanner's (CandleSetups') engulfing rules change, port the change by hand. Since 2.90 it also has SES's stochastic filter (`StochLine`, `StochReached`), with its own levels since 2.91: bearish above 50, bullish below 50 (`InpStochBearAbove` / `InpStochBullBelow`, Galib's choice; SES keeps 80 / 20), checked on the engulfing candle alone since 2.93 (`InpStochCandles` 1; SES looks 3 candles back). `research/eos_test/eos_replay.js` (not in git) replays these rules on Fusion's cache files. If StochDivergence's formula or default %K / slowing change, change it too. Outside bars keep EOS's own rule and are off by default since 2.90. TrendPatternScanner keeps EOS 2.72's engulfing rules. Update [docs/EngulfingOutsideScanner.md](docs/EngulfingOutsideScanner.md) with each change.
- `SmaEngulfScanner.mq5`: read [docs/SmaEngulfScanner.md](docs/SmaEngulfScanner.md) before changing it and update it with each change.
  - **Triggers:** `PatternsAt` / `EngulfOf` (engulfing and, since 1.02, outside bars) and `IndecisionAt` (pin bars and hanging men for the 3- / 4-candle engulfing, 1.07, `PB_ClearPips` 0) are a port of CandleSetups 3.10's `Detect()` (separate repo `galibuddinahmed-create/CandleSetups`, not deployed from here), with CandleSetups' input names and defaults except `EB_SkipIfOutside` (off, Galib's choice); `EB_PrevOppColor` was on in 1.18 only. Port rule changes from there.
  - **Stochastic filter (1.01):** `EvalCell` recomputes StochDivergence's Sto Main (the blue line) with its formula. If StochDivergence's formula or default %K / slowing change, change the scanner too.
  - **Direction (1.02):** the daily bias is DailyPivots' rule (close against the previous day's (H + L + C) / 3, `DayPP` / `DirAt`). If DailyPivots' PP or bias rule changes, change the scanner too.
  - **EMA filter (1.11):** `UpdateEma` / `EmaAt` compute MT5's Moving Average (200, Exponential, Close) on M30, the templates' white line read on the M30 chart. If Galib changes that line, change `InpEmaPeriod` / `InpEmaTf`.
  - **Replay test:** `research/ses_test/` (not in git) replays the rules on Fusion's MT5 cache files against Galib's Ledger trades. After a rule change, update the JavaScript copy of the rules there, rerun it, and update the docs' "Tested on Galib's trades" table.
  - **List mode:** it reads the global variables CurrencyStrengthMatrix (`CSM_L_<PAIR>`, `CSM_L_TIME`, since 2.92) and FxMomentumMatrix_H1 (`FMMH1_L_<PAIR>`, `FMMH1_L_TIME`, since 1.07) write in their `PublishList`. Keep those names and values (+1 / −1 / 0, heartbeat = local time) when changing either indicator.
- `StochDivergence.mq5`: read [docs/StochDivergence.md](docs/StochDivergence.md) before changing it. Keep the plot order (Bullish, Bearish, Sto Main, Sto Signal, then calc HH / LL), the input names and the `SDiv_<K>_<D>_<S>_` object prefix; saved templates depend on all three. Pivots must use closed bars only.
- `DailyPivots.mq5` / `Include/RoundNumberStep.mqh` / `Scripts/RoundNumberAudit.mq5`: read [docs/DailyPivots.md](docs/DailyPivots.md) before changing them, and update it (and the audit CSV in `docs/data/`) with each change.
- `IndexMomentumMatrix.mq5`: read [docs/IndexMomentumMatrix.md](docs/IndexMomentumMatrix.md) before changing it and update it with each change. Since 2.00 it is CurrencyStrengthMatrix for indices. Its math lives in `Include/IndexMomentumCore.mqh` (since 2.04), shared with `IndexMomentumPanel.mq5` (the one-index top-right panel, PairStrengthSpread's design):
  - the momentum (`IMC_ReturnSeries`, `IMC_SmoothSeries`, `IMC_CalcMomentum`) is a port of `Include/CurrencyStrengthCore.mqh` without the z-score;
  - the move state (`IMC_CalcMove`) is a port of CSM's `PairMoveState`.

  Change the math there, not in either indicator. Keep the two indicators' momentum and move-state inputs identical (names and defaults). If CSM's momentum or move-state math changes, port the change into the include. Some move-state rules are IMM only: `—` below |VALUE| `InpMinValue` (0.5); EARLY / RUN need +DI / −DI to agree with the direction; and EARLY ≤ 3 / EXT > 6 ATR instead of CSM's 1.5 / 3. They were tuned on Fusion's real data (2.03). Don't port them back into CSM unless Galib asks. After changing IMM's math, rerun `research/imm_test/imm_real.js` (reads the terminal's M15 caches, read-only) and compare with the docs' "Tested on real data" tables. Insight only (Galib's choice): no prediction-based states, alerts or logs. PIVOT (IMM 2.07) and the panel's chip pivot (1.20) use `PivotHit` from `Include/DailyPivotHit.mqh`, the same as FMM: no pivot on `—` rows. Sessions drive IMM's CASH dot and the panel's close countdown. They are in exchange time, and the index list, aliases, sessions and DST rules (`UsDst` / `EuDst` / `AuDst`) live in `Include/IndexSessions.mqh` (since IMM 2.05), shared by IMM, the panel and `Scripts/IndexHistoryExport.mq5`.
- `FxMomentumMatrix_H1.mq5` / `FxMomentumMatrix_HTF.mq5`: read [docs/FxMomentumMatrix.md](docs/FxMomentumMatrix.md) before changing them and update it with each change.
  - **Structure:** IMM for the 28 FX pairs, in two versions with one version number: H1 + H2, and HTF (since 1.08; H12 alone since 1.09, 1.08 blended in D1). Each `.mq5` holds only the inputs, `FMM_VERSION`, `PREFIX`, `FMM_TEST_NOTE` (its test result, for the title tooltip) and `FMM_PIVOT` (the PIVOT column: H1 on, HTF off since 1.10); everything else is in `Include/FxMomentumMatrix.mqh`. The M30 version was removed in 1.06.
  - **Math:** `Include/IndexMomentumCore.mqh`, unchanged, so a math change there changes IMM, the index panel, FMM and FxMomentumPanel. FMM keeps IMM's input names but has its own defaults.
  - **Includes:** each `.mq5` names all three includes directly, because `deploy.ps1` only recompiles a source whose own text names the changed include.
  - **PIVOT:** `PivotHit` lives in `Include/DailyPivotHit.mqh`, shared with `FxMomentumPanel.mq5`, `IndexMomentumMatrix.mq5` and `IndexMomentumPanel.mq5`. It is a copy of CurrencyStrengthMatrix's `PairPivotHit` (DailyPivots' Fibonacci levels). If CSM's pivot rule changes, change it there too.
  - **FxMomentumPanel:** the one-pair top-right panel, prefix `FMP_`. Keep its momentum and move-state inputs equal to FxMomentumMatrix_H1's (names and defaults).
  - **Template:** FMM opens charts with `Templates/regular currency pair ltf fx (clean).tpl`. That is CSM's `regular currency pair ltf (clean)` with only the PairStrengthSpread block swapped for FxMomentumPanel. It is UTF-16 LE with BOM and CRLF, and lives in Fusion only.
  - **Defaults:** set by the test in `research/fmm_test/` (not in git) on `Scripts/FxHistoryExport.mq5` exports. Follow its `PROTOCOL.md` and don't re-tune on the hold-out data. The HTF version's come from `fmm_htf.js` and `fmm_htf_long.js` (Amendments 3–7). Its 2026 hold-out has been seen; 2020–2022 (H12 export) was the unseen check. Since 1.09 it uses the grid's pick, H12 alone (Galib's choice).
- No way to run MT5 from here: compile cleanly, then ask the user to check behaviour on a chart.
