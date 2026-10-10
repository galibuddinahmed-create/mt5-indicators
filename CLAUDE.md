# MT5 indicators

MQL5 indicators for MetaTrader 5. GitHub: https://github.com/galibuddinahmed-create/mt5-indicators (private).

## This folder is the master copy

Copies also live in `Documents` and in `MQL5\Indicators` of 5 MT5 terminals (LiteFinance, Ultima Markets, FTMO, Fusion Markets, City Traders Imperium). Don't edit those; edit here and deploy.

## Making a change

1. Edit the `.mq5` here.
2. Bump `#property version` and add an entry to `CHANGELOG.md`.
3. Deploy (copies to every MT5 terminal, compiles, copies the `.ex5` back here and to Documents):
   ```
   powershell -ExecutionPolicy Bypass -File .\deploy.ps1
   ```
   It must end with `0 errors, 0 warnings` in every terminal. Fix warnings too.
4. Commit the `.mq5`, `.ex5` and docs, then push.

If `deploy.ps1` says a copy outside the repo is newer, someone edited it in MetaEditor or Documents. Diff it and bring the changes in before deploying; use `-Force` only to throw that edit away.

## Conventions

- MetaEditor style: 3-space indent, braces on their own line indented 2, `//+---` separators between functions.
- Each indicator uses its own object / global-variable prefix (`EOS_`, `TPS_`, `TSM4_`) so they can run on the same terminal side by side. Keep new ones unique.
- The display runs at 150% scaling. Keep panel rows short (TrendPatternScanner rows are about 70 characters); wide rows get cut off at the chart edge.
- `TrendPatternScanner.mq5` contains a port of the `TSMomentum_v4.mq5` trend engine (`UpdateState`, `LookbackAt`, `ReturnTStat`, `LegacyTrendTStat`, `BazSignalAt`, `ComputePhase`, and the setup from `OnInit`). If the TSM trend math or its defaults change, port the change into the scanner so the two keep agreeing.
- No way to run MT5 from here: compile cleanly, then ask the user to check behaviour on a chart.
