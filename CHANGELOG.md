# Changelog

Versions match `#property version` in each `.mq5`.

## TrendPatternScanner

### 1.00 (2026-10-10)
- First version. Scans M5, M6, M10, M12, M15, M20, M30 and H1 for engulfing and outside bars on the last closed candle, and lists only the ones in the direction of the TSMomentum v4 trend.
- TSM v4 trend engine built in (same inputs and defaults), computed once per closed candle for symbol / timeframe pairs that have a pattern.
- Per-phase filter toggles, optional dimmed list of filtered patterns, Trend column, trend in alert text.
- Compact rows (time before trend) so the time stays visible on narrow charts at 150% display scaling.
- Rescans every 10 s.

## EngulfingOutsideScanner

### 2.00
- Added to the repo as-is.

## TSMomentum_v4

### 4.00
- Added to the repo as-is.

## StochDivergence

### 2.00
- Added to the repo as-is.
