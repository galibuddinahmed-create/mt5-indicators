//+------------------------------------------------------------------+
//|                                      EngulfingOutsideScanner.mq5 |
//|  Scans every Market Watch symbol on H2, H3, H4, H6, H8, H12, D1, |
//|  W1                                                              |
//|  for bullish / bearish engulfing (CandleSetups' rules, also the  |
//|  3- and 4-candle engulfing) and outside bars on closed candles,  |
//|  with StochDivergence's blue line below 50 / above 50 on that    |
//|  candle, and lists the latest and newest 30 of each timeframe,    |
//|  with the time left on each timeframe's candle.                  |
//+------------------------------------------------------------------+
#property copyright   "EngulfingOutsideScanner"
#property version     "2.98"
#property description "Scans all Market Watch symbols on H2 to W1 for bullish and bearish"
#property description "engulfing (CandleSetups' rules, as SmaEngulfScanner) on closed candles, with"
#property description "StochDivergence's blue line below 50 (bullish) / above 50 (bearish) on that candle."
#property description "Lists each timeframe's latest signals (ALL) and its newest 30 (tabs), with the time left"
#property description "on each timeframe's candle under its tab. Click a row to open it."
#property indicator_chart_window
#property indicator_plots 0

//--- CandleSetups 3.10's rules, as SmaEngulfScanner: same values and labels
enum EEngulfRule
  {
   EB_RULE_ANY   = 3,   // Either: scanner rule OR original rule (most signals)
   EB_RULE_CLOSE = 0,   // Close beyond previous open (same as scanner)
   EB_RULE_BODY  = 1,   // Strict: body engulfs previous body (scanner strict)
   EB_RULE_TUNED = 2    // Original: full body cover, uses the EB_ settings below
  };

//--- inputs
input group "Timeframes"
input bool  InpH2  = true;                 // Scan H2
input bool  InpH3  = true;                 // Scan H3
input bool  InpH4 = true;                 // Scan H4
input bool  InpH6  = true;                 // Scan H6
input bool  InpH8  = true;                 // Scan H8
input bool  InpH12 = true;                 // Scan H12
input bool  InpD1  = true;                 // Scan D1
input bool  InpW1  = true;                 // Scan W1

input group "Patterns"
input bool  InpBullish   = true;           // Show bullish patterns
input bool  InpBearish   = true;           // Show bearish patterns
input bool  InpEngulfing = true;           // Engulfing
input bool  InpOutside   = false;          // Outside bar (higher high + lower low; off since 2.90)
input double InpCloseFib = 78.6;           // Engulfing must close at or beyond this fib % of its own range (0 = off)

input group "Stochastic filter (StochDivergence's blue Sto Main line, as SmaEngulfScanner)"
input bool   InpStochFilter    = true;     // Bullish only after the line was below its level, bearish above its level
input int    InpStochK         = 5;        // %K period (StochDivergence's KPeriod)
input int    InpStochSlowing   = 3;        // Slowing (StochDivergence's Slowing)
input double InpStochBearAbove = 50.0;     // Bearish: the line above this (80 until 2.90)
input double InpStochBullBelow = 50.0;     // Bullish: the line below this (20 until 2.90)
input int    InpStochCandles   = 1;        // ... on the pattern candle or the N-1 before it (1 = the pattern candle only; 3 until 2.92)

input group "Engulfing (CandleSetups 3.10's rule, as SmaEngulfScanner)"
input EEngulfRule EngulfRule     = EB_RULE_TUNED;
input double EB_CloseWithinXpct  = 40.0;
input double EB_MinBodyPct       = 0.0;
input double EB_MaxBodyPct       = 100.0;
input int    EB_SizeRatioPct     = 100;
input double EB_TolerancePips    = 2.0;
input bool   EB_MustBreak        = false;    // Close beyond previous bar's high/low
input bool   EB_PrevOppColor     = true;     // Previous bar must be opposite color (on since 2.81; SmaEngulfScanner: off)

input group "Engulfing after indecision candles (CandleSetups' pin bars and hanging men)"
input int    InpMaxMiddle        = 2;        // Up to this many pin bars / hanging men between the engulfed candle and the engulfing (0-2)
input double PB_CloseWithinXpct  = 50.0;
input double PB_MinOuterWickPct  = 50.0;
input int    PB_ClearBars        = 5;        // Nose must clear this many prior bars
input int    PB_ClearPips        = 0;        // ...by at least this many pips (CandleSetups: 10)
input bool   PB_CheckColor       = false;    // Body color must match direction
input double HM_CloseWithinXpct  = 50.0;
input double HM_MinInnerWickPct  = 50.0;
input int    HM_MinTrendBars     = 5;
input double HM_TolerancePips    = 2.0;

input group "Scanning & alerts"
input int   InpRescanSeconds   = 60;       // Rescan every N seconds (and 5 s after a candle closes)
input int   InpMaxSignals      = 30;       // Signals in each timeframe's tab: the newest
input int   InpLookback        = 50;       // Candles checked back on each timeframe to find them
input bool  InpAlerts          = true;     // Popup alert when a new pattern appears
input bool  InpPushNotify      = true;     // Push notification when a new pattern appears (on since 2.92)
input bool  InpPrintToLog      = true;     // Print the list to the Experts log when it changes

input group "Panel"
input int   InpX            = 10;          // Panel X offset (pixels)
input int   InpY            = 25;          // Panel Y offset (pixels)
input int   InpFontSize     = 9;           // Font size
input int   InpVisibleRows  = 20;          // Rows visible at once (scroll for more)
input color InpBgColor      = C'22,24,32'; // Background
input color InpBorderColor  = C'70,70,90'; // Border
input color InpHeaderColor  = clrGold;     // Header text
input color InpInfoColor    = clrSilver;   // Info text
input color InpBullColor    = clrMediumSeaGreen; // Bullish row
input color InpBullBothColor= clrLime;     // Bullish engulfing + outside row
input color InpBearColor    = clrSalmon;   // Bearish row
input color InpBearBothColor= clrTomato;   // Bearish engulfing + outside row
input color InpBullOldColor = C'85,130,105'; // Bullish row, candle no longer the latest closed
input color InpBearOldColor = C'165,105,95'; // Bearish row, candle no longer the latest closed
input color InpTabColor     = C'40,42,55'; // Tab
input color InpTabOnColor   = C'90,100,160'; // Selected tab
input color InpTrackColor   = C'40,42,55'; // Scrollbar track
input color InpThumbColor   = C'110,110,140'; // Scrollbar thumb
input string InpOpenTemplate = "regular currency pair (clean)"; // Template for charts opened from the list ("" = none)

//--- constants
#define PREFIX      "EOS_"
#define GV_PREFIX   "EOS_A_"
#define GV_SCROLL   "EOS_S_"
#define GV_TAB      "EOS_T_"
#define FONT_NAME   "Consolas"
#define PAT_ENGULF  1
#define PAT_OUTSIDE 2
#define CLOSE_SCAN_SECS  5     // rescan this long after a candle closes, once its next candle has a price
#define MARKET_IDLE_SECS 300   // no price on any symbol for this long: market closed
#define CLOSE_SOON_SECS  300   // a countdown turns gold for its last 5 minutes
#define TIMER_CAPTION    "closes in"   // under ALL, before the countdowns

struct Hit
  {
   string            symbol;
   ENUM_TIMEFRAMES   tf;
   int               pattern;   // PAT_ENGULF | PAT_OUTSIDE
   bool              bullish;
   datetime          barTime;
   int               mid;       // indecision candles in a 3- / 4-candle engulfing (0 = 2-candle)
   double            closePct;  // where the candle closed in its range, % (ClosePct)
   double            sto;       // the stochastic's low (bullish) / high (bearish) in the pattern's window
  };

struct TfList
  {
   Hit               hits[];    // one timeframe's newest signals, newest first
  };

//--- state
ENUM_TIMEFRAMES g_tfs[];
TfList          g_lists[];               // one per g_tfs
Hit             g_hits[];                // the rows of the selected tab
int             g_tab          = 0;      // 0 = ALL, else index in g_tfs + 1
int             g_symbolCount  = 0;
int             g_pending      = 0;
int             g_retries      = 0;
datetime        g_nextScan     = 0;      // local time of the next scan
datetime        g_closeAt[];             // per g_tfs: server time its running candle closes
datetime        g_lastTick     = 0;      // newest price over the symbols scanned, server time
datetime        g_lastScan     = 0;
bool            g_firstScan    = true;
string          g_lastLog      = "";
string          g_newMsgs[];
string          g_prevSyms[];            // Market Watch symbols at the previous scan

//--- scrolling
int             g_scroll       = 0;      // index of the first visible row
int             g_px1 = 0, g_py1 = 0, g_px2 = 0, g_py2 = 0;   // panel bounds
int             g_thumbY       = 0;
int             g_slotHit[];             // visible row slot -> index in g_hits
string          g_used[];                // object names in the current layout
bool            g_hover        = false;
long            g_origMouseScroll, g_origKeyboard, g_origMouseMove, g_origWheel;

//+------------------------------------------------------------------+
int OnInit()
  {
   ArrayResize(g_tfs, 0);
   AddTf(InpH2,  PERIOD_H2);
   AddTf(InpH3,  PERIOD_H3);
   AddTf(InpH4,  PERIOD_H4);
   AddTf(InpH6,  PERIOD_H6);
   AddTf(InpH8,  PERIOD_H8);
   AddTf(InpH12, PERIOD_H12);
   AddTf(InpD1,  PERIOD_D1);
   AddTf(InpW1,  PERIOD_W1);
   ArrayResize(g_lists, ArraySize(g_tfs));

   if(ArraySize(g_tfs) == 0 || (!InpEngulfing && !InpOutside) || (!InpBullish && !InpBearish))
     {
      Print("EngulfingOutsideScanner: enable at least one timeframe, one pattern and one direction.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpCloseFib < 0.0 || InpCloseFib > 100.0 || InpMaxMiddle < 0 || InpMaxMiddle > 2 || PB_ClearBars < 0
      || HM_MinTrendBars < 1)
     {
      Print("EngulfingOutsideScanner: close fib level 0 to 100, indecision candles 0 to 2, PB_ClearBars >= 0, HM_MinTrendBars >= 1.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpStochK < 1 || InpStochSlowing < 1 || InpStochCandles < 1
      || InpStochBullBelow < 0.0 || InpStochBullBelow > 100.0 || InpStochBearAbove < 0.0 || InpStochBearAbove > 100.0)
     {
      Print("EngulfingOutsideScanner: stochastic %K, slowing and candles >= 1, and both levels 0 to 100.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpMaxSignals < 1 || InpLookback < 1)
     {
      Print("EngulfingOutsideScanner: signals in the list and candles checked back >= 1.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   // SendNotification fails silently when MT5 isn't set up to push, so say so once
   if(InpPushNotify && !PushReady())
      Alert("Pattern scanner: push notifications are on, but MT5 can't send them. Tools > Options > Notifications: "
            "tick \"Enable Push notifications\" and enter the MetaQuotes ID from the MT5 app on your phone, "
            "or turn off the input \"Push notification when a new pattern appears\".");

   IndicatorSetString(INDICATOR_SHORTNAME, "EngulfingOutsideScanner");

   // mouse events for wheel scrolling; chart scrolling is paused while over the panel
   g_origMouseScroll = ChartGetInteger(0, CHART_MOUSE_SCROLL);
   g_origKeyboard    = ChartGetInteger(0, CHART_KEYBOARD_CONTROL);
   g_origMouseMove   = ChartGetInteger(0, CHART_EVENT_MOUSE_MOVE);
   g_origWheel       = ChartGetInteger(0, CHART_EVENT_MOUSE_WHEEL);
   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, true);
   ChartSetInteger(0, CHART_EVENT_MOUSE_WHEEL, true);

   // keep the tab and scroll position when a row click switches this chart
   string gv = ScrollGv();
   if(GlobalVariableCheck(gv))
      g_scroll = (int)GlobalVariableGet(gv);
   gv = TabGv();
   if(GlobalVariableCheck(gv))
      g_tab = (int)GlobalVariableGet(gv);
   if(g_tab < 0 || g_tab > ArraySize(g_tfs))
      g_tab = 0;

   ArrayResize(g_closeAt, ArraySize(g_tfs));
   for(int t = 0; t < ArraySize(g_tfs); t++)
      g_closeAt[t] = CandleEnd(g_tfs[t], TimeTradeServer());
   g_lastTick = LastTick();
   g_nextScan = 0;           // first scan on the first timer, a second from now

   DrawPanel();
   EventSetTimer(1);         // the countdowns tick every second
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   ChartSetInteger(0, CHART_MOUSE_SCROLL, g_origMouseScroll);
   ChartSetInteger(0, CHART_KEYBOARD_CONTROL, g_origKeyboard);
   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, g_origMouseMove);
   ChartSetInteger(0, CHART_EVENT_MOUSE_WHEEL, g_origWheel);
   if(reason == REASON_REMOVE)
     {
      GlobalVariableDel(ScrollGv());
      GlobalVariableDel(TabGv());
     }
   ObjectsDeleteAll(0, PREFIX);
   ChartRedraw();
  }

//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
  {
   return(rates_total);
  }

//+------------------------------------------------------------------+
// every second the countdowns tick. The scan runs every InpRescanSeconds, and also
// CLOSE_SCAN_SECS after a candle closes, so its signals don't wait for the next one
void OnTimer()
  {
   g_lastTick = LastTick();
   datetime now   = TimeTradeServer();
   datetime local = TimeLocal();
   for(int t = 0; t < ArraySize(g_tfs); t++)
     {
      datetime end = CandleEnd(g_tfs[t], now);
      if(end != g_closeAt[t] && local + CLOSE_SCAN_SECS < g_nextScan)
         g_nextScan = local + CLOSE_SCAN_SECS;
      g_closeAt[t] = end;
     }

   if(local < g_nextScan)
     {
      UpdateTimers();
      return;
     }

   Scan();
   DrawPanel();

   // retry quickly while history for some symbols is still downloading
   if(g_pending > 0 && g_retries < 12)
     {
      g_retries++;
      g_nextScan = TimeLocal() + 5;
     }
   else
     {
      if(g_pending == 0)
         g_retries = 0;
      g_nextScan = TimeLocal() + MathMax(InpRescanSeconds, 5);
     }
  }

//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   if(id == CHARTEVENT_MOUSE_MOVE)
     {
      bool over = InPanel((int)lparam, (int)dparam);
      if(over != g_hover)
        {
         g_hover = over;
         ChartSetInteger(0, CHART_MOUSE_SCROLL, over ? false : (bool)g_origMouseScroll);
         ChartSetInteger(0, CHART_KEYBOARD_CONTROL, over ? false : (bool)g_origKeyboard);
        }
      return;
     }

   if(id == CHARTEVENT_MOUSE_WHEEL)
     {
      int x = (int)(short)lparam;
      int y = (int)(short)(lparam >> 16);
      if(InPanel(x, y))
         ScrollBy(dparam > 0 ? -3 : 3);
      return;
     }

   if(id != CHARTEVENT_OBJECT_CLICK)
      return;

   if(sparam == PREFIX + "up" || sparam == PREFIX + "down")
     {
      ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
      ChartRedraw();
      ScrollBy(sparam == PREFIX + "up" ? -1 : 1);
      return;
     }
   if(sparam == PREFIX + "track")
     {
      int page = VisibleRows() - 1;
      ScrollBy((int)dparam < g_thumbY ? -page : page);
      return;
     }

   string tabPrefix = PREFIX + "tab_";
   if(StringFind(sparam, tabPrefix) == 0)
     {
      ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
      ChartRedraw();
      SetTab((int)StringToInteger(StringSubstr(sparam, StringLen(tabPrefix))));
      return;
     }

   string rowPrefix = PREFIX + "row_";
   if(StringFind(sparam, rowPrefix) != 0)
      return;

   int slot = (int)StringToInteger(StringSubstr(sparam, StringLen(rowPrefix)));
   if(slot < 0 || slot >= ArraySize(g_slotHit))
      return;
   int i = g_slotHit[slot];
   if(i < 0 || i >= ArraySize(g_hits))
      return;

   OpenChart(g_hits[i].symbol, g_hits[i].tf);
  }

//+------------------------------------------------------------------+
// open the symbol/TF in its own chart window; reuse one if it's already open
void OpenChart(const string sym, const ENUM_TIMEFRAMES tf)
  {
   for(long id = ChartFirst(); id >= 0; id = ChartNext(id))
     {
      if(id != ChartID() && ChartSymbol(id) == sym && ChartPeriod(id) == tf)
        {
         ChartSetInteger(id, CHART_BRING_TO_TOP, true);
         return;
        }
     }

   long chart = ChartOpen(sym, tf);
   if(chart == 0)
     {
      PrintFormat("EngulfingOutsideScanner: could not open %s %s chart (error %d)", sym, TfName(tf), GetLastError());
      return;
     }

   // new charts only: an already open chart keeps whatever is drawn on it
   string tpl = TemplatePath();
   if(tpl != "" && !ChartApplyTemplate(chart, tpl))
      PrintFormat("EngulfingOutsideScanner: could not apply template %s to %s %s (error %d)", tpl, sym, TfName(tf), GetLastError());
  }

//+------------------------------------------------------------------+
// template for charts opened from the list, relative to the terminal's
// MQL5 folder (where MT5 keeps Profiles\Templates); "" when none is set
string TemplatePath()
  {
   string name = InpOpenTemplate;
   StringTrimLeft(name);
   StringTrimRight(name);
   if(name == "")
      return("");
   int n = StringLen(name);
   if(n > 4 && StringCompare(StringSubstr(name, n - 4), ".tpl", false) == 0)
      name = StringSubstr(name, 0, n - 4);
   return("\\Profiles\\Templates\\" + name + ".tpl");
  }

//+------------------------------------------------------------------+
//| Scanning                                                         |
//+------------------------------------------------------------------+
void Scan()
  {
   for(int l = 0; l < ArraySize(g_lists); l++)
      ArrayResize(g_lists[l].hits, 0);
   ArrayResize(g_newMsgs, 0);
   g_pending     = 0;
   g_symbolCount = SymbolsTotal(true);

   MqlRates r[];
   ArraySetAsSeries(r, false);
   string   syms[];
   int      need = BarsNeeded();

   for(int s = 0; s < g_symbolCount; s++)
     {
      string sym = SymbolName(s, true);
      if(sym == "")
         continue;

      int k = ArraySize(syms);
      ArrayResize(syms, k + 1);
      syms[k] = sym;

      // only symbols that were in Market Watch at the previous scan too: scripts
      // that add every broker symbol for a moment (e.g. RoundNumberAudit) are ignored
      if(g_lastScan != 0 && !InList(g_prevSyms, sym))
         continue;

      // CandleSetups' pip: 10 points on 3- and 5-digit symbols
      int    digits = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
      double point  = SymbolInfoDouble(sym, SYMBOL_POINT);
      double pip    = (digits == 3 || digits == 5) ? point * 10.0 : point;

      for(int t = 0; t < ArraySize(g_tfs); t++)
        {
         ENUM_TIMEFRAMES tf = g_tfs[t];

         // closed bars from shift 1: r[last] = last closed candle, r[last - 1] = candle before.
         // A symbol with little history gets fewer than asked, which is fine down to need
         int got = CopyRates(sym, tf, 1, need + InpLookback - 1, r);
         if(got < need)
           {
            g_pending++;     // history not ready yet, retried on next timer
            continue;
           }

         int last = got - 1;
         for(int i = last; i >= need - 1; i--)
           {
            bool   bullish  = false;
            int    mid      = 0;
            double closePct = 0.0;
            double sto      = 0.0;
            int    pat      = DetectPattern(r, i, pip, bullish, mid, closePct, sto);
            if(pat == 0)
               continue;

            Hit h;
            h.symbol   = sym;
            h.tf       = tf;
            h.pattern  = pat;
            h.bullish  = bullish;
            h.barTime  = r[i].time;
            h.mid      = mid;
            h.closePct = closePct;
            h.sto      = sto;

            if(i == last)    // only the latest closed candle can alert
               CheckNew(h);
            AddHit(g_lists[t].hits, h);
           }
        }
     }

   BuildList(g_hits, g_tab);
   ArrayFree(g_prevSyms);
   ArrayCopy(g_prevSyms, syms);
   g_lastScan  = TimeLocal();
   g_firstScan = false;

   SendAlerts();
   if(InpPrintToLog)
      PrintHits();
  }

//+------------------------------------------------------------------+
//| Closed bars copied per symbol / TF, the larger of:                |
//|  - the longest engulfing (InpMaxMiddle + 2 candles) and the       |
//|    look-back of its oldest indecision candle;                     |
//|  - the stochastic window (InpStochCandles, at most stretched to   |
//|    the longest pattern), whose oldest value needs InpStochK +     |
//|    InpStochSlowing - 1 bars.                                      |
//+------------------------------------------------------------------+
int BarsNeeded()
  {
   int pat = MathMax(PB_ClearBars, HM_MinTrendBars) + InpMaxMiddle + 2;
   int sto = MathMax(InpStochCandles, InpMaxMiddle + 2) + InpStochK + InpStochSlowing - 2;
   return(MathMax(pat, sto));
  }

//+------------------------------------------------------------------+
//| Patterns of the closed candle r[i], as PAT_* bits:                |
//|  - engulfing (EngulfAt) that closes at or beyond InpCloseFib % of |
//|    its range; mid = indecision candles in it;                     |
//|  - outside bar of r[i-1], direction = candle colour;              |
//| then (InpStochFilter) the stochastic below InpStochBullBelow      |
//| (bullish) / above InpStochBearAbove (bearish) on r[i] or the      |
//| InpStochCandles - 1 before it. 1 (2.93) checks r[i] alone; above  |
//| 1 the window is stretched to cover the whole engulfing.           |
//| stoX = its low / high there.                                      |
//+------------------------------------------------------------------+
int DetectPattern(const MqlRates &r[], const int i, const double pip, bool &bullish, int &mid, double &closePct,
                  double &stoX)
  {
   mid      = 0;
   closePct = 0.0;
   stoX     = 0.0;
   if(r[i].close == r[i].open)               // doji: neither direction
      return(0);

   bullish = r[i].close > r[i].open;
   if(bullish && !InpBullish)
      return(0);
   if(!bullish && !InpBearish)
      return(0);

   int dir = bullish ? 1 : -1;
   int pat = 0;
   closePct = ClosePct(r[i], dir);

   if(InpEngulfing && EngulfAt(r, i, dir, pip, mid)
      && (InpCloseFib <= 0.0 || closePct >= InpCloseFib - 1e-9))
      pat |= PAT_ENGULF;
   else
      mid = 0;

   if(InpOutside
      && r[i].high > r[i - 1].high
      && r[i].low  < r[i - 1].low)
      pat |= PAT_OUTSIDE;

   if(pat == 0)
      return(0);
   double sto[];
   StochLine(r, i + 1, sto);
   int window = ((pat & PAT_ENGULF) != 0 && InpStochCandles > 1) ? MathMax(InpStochCandles, mid + 2) : InpStochCandles;
   if(!StochReached(sto, i, dir, window, stoX))
     {
      mid = 0;
      return(0);
     }
   return(pat);
  }

//+------------------------------------------------------------------+
// StochDivergence's Sto Main (its blue line), as SmaEngulfScanner's EvalCell:
// MT5's Stochastic on Low/High, %K over InpStochK bars smoothed over
// InpStochSlowing bars; 50 where there aren't enough bars yet
void StochLine(const MqlRates &r[], const int n, double &sto[])
  {
   double hh[], ll[];
   ArrayResize(hh, n);
   ArrayResize(ll, n);
   ArrayResize(sto, n);
   for(int i = 0; i < n; i++)
     {
      hh[i]  = 0.0;
      ll[i]  = 0.0;
      sto[i] = 50.0;
      if(i < InpStochK - 1)
         continue;
      double hi = -DBL_MAX, lo = DBL_MAX;
      for(int k = i - InpStochK + 1; k <= i; k++)
        {
         hi = MathMax(hi, r[k].high);
         lo = MathMin(lo, r[k].low);
        }
      hh[i] = hi;
      ll[i] = lo;
      if(i < InpStochK + InpStochSlowing - 2)
         continue;
      double sumLow = 0.0, sumHigh = 0.0;
      for(int k = i - InpStochSlowing + 1; k <= i; k++)
        {
         sumLow  += r[k].close - ll[k];
         sumHigh += hh[k] - ll[k];
        }
      sto[i] = (sumHigh == 0.0) ? 100.0 : 100.0 * sumLow / sumHigh;
     }
  }

//+------------------------------------------------------------------+
// SmaEngulfScanner's StochReached: the stochastic went below InpStochBullBelow
// (bullish, dir +1) / above InpStochBearAbove (bearish) on bar i or the bars-1
// before it; extreme = its lowest / highest value there. Always true with
// the filter off.
bool StochReached(const double &sto[], const int i, const int dir, const int bars, double &extreme)
  {
   extreme = sto[i];
   for(int j = i; j > i - bars; j--)
      extreme = (dir > 0) ? MathMin(extreme, sto[j]) : MathMax(extreme, sto[j]);
   if(!InpStochFilter)
      return(true);
   return(dir > 0 ? extreme < InpStochBullBelow : extreme > InpStochBearAbove);
  }

//+------------------------------------------------------------------+
//| SmaEngulfScanner's TriggerAt without the outside bar: bar i in    |
//| direction dir is                                                  |
//|  - CandleSetups' engulfing of bar i-1 (EngulfRule), mid = 0;      |
//|  - else an engulfing of the opposite-colour candle 1 or 2         |
//|    (InpMaxMiddle) candles further back, when every candle in      |
//|    between is a pin bar or hanging man (IndecisionAt), mid = their|
//|    count (Galib's 3- and 4-candle engulfing).                     |
//+------------------------------------------------------------------+
bool EngulfAt(const MqlRates &r[], const int i, const int dir, const double pip, int &mid)
  {
   mid = 0;
   bool eBull = false, eBear = false;
   EngulfOf(r[i], r[i - 1], pip, eBull, eBear);
   if(dir > 0 ? eBull : eBear)
      return(true);

   for(int m = 1; m <= InpMaxMiddle; m++)
     {
      int b = i - m - 1;                     // the engulfed candle
      if(b < 1)
         break;
      if(!(dir > 0 ? r[b].close < r[b].open : r[b].close > r[b].open))
         continue;                           // must be the opposite colour
      bool ok = true;
      for(int j = i - m; j < i && ok; j++)
         ok = IndecisionAt(r, j, pip);
      if(!ok)
         continue;
      EngulfOf(r[i], r[b], pip, eBull, eBear);
      if(dir > 0 ? eBull : eBear)
        {
         mid = m;
         return(true);
        }
     }
   return(false);
  }

//+------------------------------------------------------------------+
//| Engulfing and indecision candles: copied from SmaEngulfScanner    |
//| (its port of CandleSetups 3.10's Detect). Port changes from there.|
//+------------------------------------------------------------------+
// where a candle closed in its own range, in %: a fib drawn from its low
// to its high for a BUY (dir +1), from its high to its low for a SELL.
// 100 = closed at the high (BUY) / low (SELL); 0 for a candle with no range
double ClosePct(const MqlRates &b, const int dir)
  {
   double rng = b.high - b.low;
   if(rng <= 0.0)
      return(0.0);
   return(dir > 0 ? (b.close - b.low) / rng * 100.0 : (b.high - b.close) / rng * 100.0);
  }

//+------------------------------------------------------------------+
double BodyPct(const MqlRates &b)
  {
   double rng = b.high - b.low;
   return(rng > 0.0 ? MathAbs(b.close - b.open) / rng * 100.0 : 0.0);
  }

//+------------------------------------------------------------------+
bool InBody(const double bp, const double mn, const double mx)
  {
   return(bp >= mn && bp <= mx);
  }

//+------------------------------------------------------------------+
bool CloseTop(const MqlRates &b, const double pct)
  {
   double rng = b.high - b.low;
   return(rng > 0.0 && (b.high - b.close) <= pct / 100.0 * rng);
  }

//+------------------------------------------------------------------+
bool CloseBot(const MqlRates &b, const double pct)
  {
   double rng = b.high - b.low;
   return(rng > 0.0 && (b.close - b.low) <= pct / 100.0 * rng);
  }

//+------------------------------------------------------------------+
//| Candle b engulfs candle q by EngulfRule (CandleSetups' engulfing  |
//| rules, with q in the place of its previous bar): eBull / eBear.   |
//+------------------------------------------------------------------+
void EngulfOf(const MqlRates &b, const MqlRates &q, const double pip, bool &eBull, bool &eBear)
  {
   eBull = false;
   eBear = false;
   if(b.high - b.low <= 0.0)
      return;
   double bp   = BodyPct(b);
   double bTop = MathMax(b.open, b.close), bBot = MathMin(b.open, b.close);
   double pTop = MathMax(q.open, q.close), pBot = MathMin(q.open, q.close);
   bool   up   = b.close > b.open,         dn   = b.close < b.open;
   bool   pUp  = q.close > q.open,         pDn  = q.close < q.open;

   // scanner "Close" rule: opposite-colour previous candle, close beyond its open
   // (the open may gap inside its body)
   bool closeBull = up && pDn && b.close > q.open;
   bool closeBear = dn && pUp && b.close < q.open;

   // scanner "Strict" rule: body engulfs previous body
   bool bodyBull = up && pDn && b.open <= q.close && b.close >= q.open
                   && (b.open < q.close || b.close > q.open);
   bool bodyBear = dn && pUp && b.open >= q.close && b.close <= q.open
                   && (b.open > q.close || b.close < q.open);

   // tuned rule (CandleSetups' "Original"): driven by the EB_ settings
   bool   tunedBull = false, tunedBear = false;
   double tol = EB_TolerancePips * pip;
   double bs  = bTop - bBot, ps = pTop - pBot;
   if(InBody(bp, EB_MinBodyPct, EB_MaxBodyPct) && bs > 0.0 && bTop >= pTop - tol && bBot <= pBot + tol
      && bs >= ps * EB_SizeRatioPct / 100.0)
     {
      tunedBull = up && CloseTop(b, EB_CloseWithinXpct) && (!EB_MustBreak || b.close > q.high)
                  && (!EB_PrevOppColor || pDn);
      tunedBear = dn && CloseBot(b, EB_CloseWithinXpct) && (!EB_MustBreak || b.close < q.low)
                  && (!EB_PrevOppColor || pUp);
     }

   switch(EngulfRule)
     {
      case EB_RULE_CLOSE: eBull = closeBull; eBear = closeBear; break;
      case EB_RULE_BODY:  eBull = bodyBull;  eBear = bodyBear;  break;
      case EB_RULE_TUNED: eBull = tunedBull; eBear = tunedBear; break;
      default:            eBull = closeBull || tunedBull; eBear = closeBear || tunedBear; break;
     }
  }

//+------------------------------------------------------------------+
//| Bar j is a pin bar or a hanging man, either way: CandleSetups'    |
//| PB and HM rules (Detect), with its input names. Galib's           |
//| "indecision / rejection" candles between the engulfed candle and  |
//| the engulfing.                                                    |
//+------------------------------------------------------------------+
bool IndecisionAt(const MqlRates &r[], const int j, const double pip)
  {
   double rng = r[j].high - r[j].low;
   if(rng <= 0.0 || j <= MathMax(PB_ClearBars, HM_MinTrendBars))
      return(false);
   double bTop = MathMax(r[j].open, r[j].close), bBot = MathMin(r[j].open, r[j].close);
   bool   up   = r[j].close > r[j].open,         dn   = r[j].close < r[j].open;

   //--- pin bars: a long OUTER wick that clears the PB_ClearBars before it
   double lo = DBL_MAX, hi = -DBL_MAX;
   for(int k = 1; k <= PB_ClearBars; k++)
     {
      lo = MathMin(lo, r[j - k].low);
      hi = MathMax(hi, r[j - k].high);
     }
   double clear = PB_ClearPips * pip;
   if((bBot - r[j].low) >= PB_MinOuterWickPct / 100.0 * rng && CloseTop(r[j], PB_CloseWithinXpct)
      && r[j].low <= lo - clear && (!PB_CheckColor || !dn))
      return(true);
   if((r[j].high - bTop) >= PB_MinOuterWickPct / 100.0 * rng && CloseBot(r[j], PB_CloseWithinXpct)
      && r[j].high >= hi + clear && (!PB_CheckColor || !up))
      return(true);

   //--- hanging men: a long INNER wick at the end of a run
   int    n   = HM_MinTrendBars;
   double tol = HM_TolerancePips * pip;
   lo = DBL_MAX;
   hi = -DBL_MAX;
   for(int k = 1; k <= n; k++)
     {
      lo = MathMin(lo, r[j - k].low);
      hi = MathMax(hi, r[j - k].high);
     }
   // bottom of a down-run, long upper wick, close near the low
   if((r[j].high - bTop) >= HM_MinInnerWickPct / 100.0 * rng && CloseBot(r[j], HM_CloseWithinXpct)
      && r[j].low <= lo + tol && r[j - 1].close < r[j - n].close)
      return(true);
   // top of an up-run, long lower wick, close near the high
   if((bBot - r[j].low) >= HM_MinInnerWickPct / 100.0 * rng && CloseTop(r[j], HM_CloseWithinXpct)
      && r[j].high >= hi - tol && r[j - 1].close > r[j - n].close)
      return(true);
   return(false);
  }

//+------------------------------------------------------------------+
//| Alerts: a terminal global variable per symbol/TF remembers the    |
//| last bar alerted, so reloading or switching charts never repeats. |
//+------------------------------------------------------------------+
void CheckNew(const Hit &h)
  {
   if(!InpAlerts && !InpPushNotify)
      return;
   if(!IsFresh(h))
      return;

   string gv     = GV_PREFIX + h.symbol + "_" + IntegerToString((int)h.tf);
   bool   exists = GlobalVariableCheck(gv);
   if(exists && (datetime)GlobalVariableGet(gv) >= h.barTime)
      return;

   GlobalVariableSet(gv, (double)h.barTime);

   // very first run on this terminal: remember silently, don't flood alerts
   if(g_firstScan && !exists)
      return;

   int n = ArraySize(g_newMsgs);
   ArrayResize(g_newMsgs, n + 1);
   g_newMsgs[n] = TfName(h.tf) + " " + h.symbol + " " + PatternName(h) + StochText(h);
  }

//+------------------------------------------------------------------+
// ", stoch 86": the stochastic's extreme in the pattern's window (filter on)
string StochText(const Hit &h)
  {
   if(!InpStochFilter)
      return("");
   return(StringFormat(", stoch %.0f", h.sto));
  }

//+------------------------------------------------------------------+
// the pattern candle is still the latest closed candle in real time; older
// patterns (market closed, history that loaded late) are listed but never alerted
bool IsFresh(const Hit &h)
  {
   long age = (long)(TimeTradeServer() - (h.barTime + PeriodSeconds(h.tf)));
   return(age < PeriodSeconds(h.tf));
  }

//+------------------------------------------------------------------+
bool InList(const string &list[], const string s)
  {
   for(int i = 0; i < ArraySize(list); i++)
      if(list[i] == s)
         return(true);
   return(false);
  }

//+------------------------------------------------------------------+
void SendAlerts()
  {
   int n = ArraySize(g_newMsgs);
   if(n == 0)
      return;

   if(InpAlerts)
      for(int i = 0; i < n; i++)
         Alert("Pattern scanner: ", g_newMsgs[i]);

   if(InpPushNotify)
     {
      // one combined push (MT5 limits push rate; max 255 chars)
      string msg = "Pattern scanner: ";
      for(int i = 0; i < n; i++)
         msg += (i > 0 ? "; " : "") + g_newMsgs[i];
      if(StringLen(msg) > 255)
         msg = StringSubstr(msg, 0, 252) + "...";
      SendNotification(msg);
     }
  }

//+------------------------------------------------------------------+
// MT5 can push only with notifications on and a MetaQuotes ID entered
// (Tools > Options > Notifications)
bool PushReady()
  {
   return((bool)TerminalInfoInteger(TERMINAL_NOTIFICATIONS_ENABLED) && (bool)TerminalInfoInteger(TERMINAL_MQID));
  }

//+------------------------------------------------------------------+
// always the ALL list, whichever tab is showing
void PrintHits()
  {
   Hit rows[];
   BuildList(rows, 0);

   string text = "";
   for(int i = 0; i < ArraySize(rows); i++)
      text += StringFormat("%s %s %s %s\n", TfName(rows[i].tf), rows[i].symbol, PatternName(rows[i]),
                           TimeToString(rows[i].barTime));   // not the row's text, which changes with age: the log only prints on real changes

   if(text == g_lastLog)
      return;
   g_lastLog = text;

   PrintFormat("EngulfingOutsideScanner: %d pattern(s) on the latest closed candles", ArraySize(rows));
   for(int i = 0; i < ArraySize(rows); i++)
      Print("  ", RowText(rows[i]));
  }

//+------------------------------------------------------------------+
//| Panel                                                            |
//+------------------------------------------------------------------+
// objects are updated in place (never deleted and recreated) so scrolling doesn't flicker
void DrawPanel()
  {
   ArrayResize(g_used, 0);

   int  total  = ArraySize(g_hits);
   int  visible = VisibleRows();
   bool scroll  = total > visible;
   int  shown   = scroll ? visible : total;
   int  first   = scroll ? MathMax(0, MathMin(g_scroll, total - visible)) : 0;
   if(g_lastScan != 0)        // keep a restored position until the first scan has run
      g_scroll = first;

   int bulls = 0;
   for(int i = 0; i < total; i++)
      if(g_hits[i].bullish)
         bulls++;

   string lines[];
   color  colors[];
   string names[];

   string sto    = InpStochFilter ? StringFormat(" + STO %.0f/%.0f", InpStochBullBelow, InpStochBearAbove) : "";
   string header = (g_tab == 0)
                   ? StringFormat("LIVE SIGNALS%s | %d symbols x %d TF | %d bull %d bear",
                                  sto, g_symbolCount, ArraySize(g_tfs), bulls, total - bulls)
                   : StringFormat("LAST %d %s SIGNALS%s | %d symbols | %d bull %d bear",
                                  InpMaxSignals, TfName(g_tfs[g_tab - 1]), sto, g_symbolCount, bulls, total - bulls);
   string info;
   if(g_lastScan == 0)
      info = "Scanning...";
   else
      info = "Last scan " + TimeToString(g_lastScan, TIME_MINUTES | TIME_SECONDS)
             + (g_pending > 0 ? StringFormat("  |  loading history: %d", g_pending) : "")
             + "  |  click a row to open";

   PushLine(lines, colors, names, header, InpHeaderColor, PREFIX + "hdr");
   PushLine(lines, colors, names, info, InpInfoColor, PREFIX + "info");
   int tabLine = ArraySize(lines);
   PushLine(lines, colors, names, " ", InpInfoColor, PREFIX + "tabs");   // room for the tab buttons
   int timerLine = ArraySize(lines);
   PushLine(lines, colors, names, " ", InpInfoColor, PREFIX + "clk");    // room for the countdowns under them
   PushLine(lines, colors, names, RowLine("TF", "Symbol", "Pattern", "Sto", "Candle", "Ago"), InpInfoColor, PREFIX + "cols");

   if(g_lastScan != 0 && total == 0)
      PushLine(lines, colors, names, StringFormat("No %s %s.", InpOutside ? "engulfing / outside bars" : "engulfing",
                                                  g_tab == 0 ? "on the latest closed candles" : "found on " + TfName(g_tfs[g_tab - 1])),
               InpInfoColor, PREFIX + "none");

   // rows are named by screen slot, so scrolling only changes their text and colour
   int listStart = ArraySize(lines);
   ArrayResize(g_slotHit, shown);
   for(int k = 0; k < shown; k++)
     {
      g_slotHit[k] = first + k;
      PushLine(lines, colors, names, RowText(g_hits[first + k]), RowColor(g_hits[first + k]), PREFIX + "row_" + IntegerToString(k));
     }

   if(scroll)
      PushLine(lines, colors, names,
               StringFormat("Rows %d-%d of %d  |  mouse wheel or arrows to scroll", first + 1, first + shown, total),
               InpInfoColor, PREFIX + "foot");

   // measure text to size the panel (all rows, so the width doesn't jump while scrolling)
   TextSetFont(FONT_NAME, -InpFontSize * 10);
   int  maxW = 0, lineH = 0;
   uint w, h;
   for(int i = 0; i < ArraySize(lines); i++)
     {
      TextGetSize(lines[i], w, h);
      maxW  = MathMax(maxW, (int)w);
      lineH = MathMax(lineH, (int)h);
     }
   for(int i = 0; i < total; i++)
     {
      TextGetSize(RowText(g_hits[i]), w, h);
      maxW = MathMax(maxW, (int)w);
     }
   if(lineH <= 0)
      lineH = InpFontSize * 2;
   lineH += 4;

   // a tab fits its countdown underneath, and ALL its caption
   TextGetSize("H12", w, h);
   int tabW = (int)w + 10;
   TextGetSize("00h00m", w, h);
   tabW = MathMax(tabW, (int)w + 6);
   TextGetSize(TIMER_CAPTION, w, h);
   int allW = MathMax(tabW, (int)w + 6);
   maxW = MathMax(maxW, allW + ArraySize(g_tfs) * (tabW + 2));

   int pad    = 8;
   int sbW    = scroll ? lineH : 0;
   int width  = maxW + pad * 2 + 10 + (scroll ? sbW + 6 : 0);
   int height = ArraySize(lines) * lineH + pad * 2;

   g_px1 = InpX;
   g_py1 = InpY;
   g_px2 = InpX + width;
   g_py2 = InpY + height;
   CreateRect(PREFIX + "bg", InpX, InpY, width, height, InpBgColor, InpBorderColor, 0);

   int y = InpY + pad;
   for(int i = 0; i < ArraySize(lines); i++)
     {
      int    slot    = i - listStart;
      bool   isRow   = slot >= 0 && slot < shown;
      string tooltip = "";
      if(isRow)
        {
         Hit hit = g_hits[g_slotHit[slot]];
         tooltip = "Click to open " + hit.symbol + " " + TfName(hit.tf) + " | " + PatternDetail(hit);
        }
      else if(names[i] == PREFIX + "hdr")
         tooltip = (g_tab == 0) ? "Signals on each timeframe's latest closed candle, the ones that can alert. Older ones are in the timeframe tabs."
                                : StringFormat("The newest %d %s signals. Dim once a newer candle has closed.", InpMaxSignals, TfName(g_tfs[g_tab - 1]));
      CreateLabel(names[i], InpX + pad, y, lines[i], colors[i], tooltip);
      y += lineH;
     }

   // tabs: ALL, then each timeframe scanned, with the time left on its candle under it
   for(int t = 0; t <= ArraySize(g_tfs); t++)
     {
      string tab  = PREFIX + "tab_" + IntegerToString(t);
      int    tabX = InpX + pad + (t == 0 ? 0 : allW + 2 + (t - 1) * (tabW + 2));
      int    btnW = (t == 0) ? allW : tabW;
      CreateButton(tab, tabX, InpY + pad + tabLine * lineH, btnW, lineH - 2, t == 0 ? "ALL" : TfName(g_tfs[t - 1]));
      ObjectSetInteger(0, tab, OBJPROP_BGCOLOR, t == g_tab ? InpTabOnColor : InpTabColor);
      ObjectSetInteger(0, tab, OBJPROP_COLOR, t == g_tab ? clrWhite : InpInfoColor);

      string text = "", tip = "";
      color  clr  = clrNONE;
      TimerInfo(t, text, clr, tip);
      CreateLabel(TimerName(t), tabX + btnW / 2, InpY + pad + timerLine * lineH, text, clr, tip, ANCHOR_UPPER);
     }

   // scrollbar: up button, track with thumb, down button
   if(scroll)
     {
      int sbX    = InpX + width - pad - sbW;
      int listY  = InpY + pad + listStart * lineH;
      int listH  = shown * lineH;
      int trackY = listY + sbW;
      int trackH = listH - 2 * sbW;
      int thumbH = MathMax(10, trackH * visible / total);
      g_thumbY   = trackY + (trackH - thumbH) * first / (total - visible);

      CreateRect(PREFIX + "track", sbX, trackY, sbW, trackH, InpTrackColor, InpTrackColor, 1);
      CreateRect(PREFIX + "thumb", sbX + 2, g_thumbY, sbW - 4, thumbH, InpThumbColor, InpThumbColor, 2);
      CreateButton(PREFIX + "up",   sbX, listY, sbW, sbW, ShortToString(0x25B2));
      CreateButton(PREFIX + "down", sbX, listY + listH - sbW, sbW, sbW, ShortToString(0x25BC));
     }

   // remove objects not used in this layout (e.g. scrollbar when the list got short)
   for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
     {
      string name = ObjectName(0, i, -1, -1);
      if(StringFind(name, PREFIX) == 0 && !IsUsed(name))
         ObjectDelete(0, name);
     }

   ChartRedraw();
  }

//+------------------------------------------------------------------+
// create the object only if missing and mark it as part of the current layout
void EnsureObject(const string name, const ENUM_OBJECT type)
  {
   if(ObjectFind(0, name) < 0)
      ObjectCreate(0, name, type, 0, 0, 0);

   int n = ArraySize(g_used);
   ArrayResize(g_used, n + 1);
   g_used[n] = name;
  }

//+------------------------------------------------------------------+
bool IsUsed(const string name)
  {
   for(int i = 0; i < ArraySize(g_used); i++)
      if(g_used[i] == name)
         return(true);
   return(false);
  }

//+------------------------------------------------------------------+
void PushLine(string &lines[], color &colors[], string &names[], const string text, const color clr, const string name)
  {
   int n = ArraySize(lines);
   ArrayResize(lines, n + 1);
   ArrayResize(colors, n + 1);
   ArrayResize(names, n + 1);
   lines[n]  = text;
   colors[n] = clr;
   names[n]  = name;
  }

//+------------------------------------------------------------------+
void CreateRect(const string name, int x, int y, int w, int h, const color bg, const color border, const int zorder)
  {
   EnsureObject(name, OBJ_RECTANGLE_LABEL);
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
   ObjectSetInteger(0, name, OBJPROP_COLOR, border);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, zorder);
  }

//+------------------------------------------------------------------+
void CreateButton(const string name, int x, int y, int w, int h, const string text)
  {
   EnsureObject(name, OBJ_BUTTON);
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetString(0, name, OBJPROP_FONT, "Arial");
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, MathMax(6, InpFontSize - 2));
   ObjectSetInteger(0, name, OBJPROP_COLOR, InpInfoColor);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, InpTrackColor);
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, InpBorderColor);
   ObjectSetInteger(0, name, OBJPROP_STATE, false);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, 2);
  }

//+------------------------------------------------------------------+
void CreateLabel(const string name, int x, int y, const string text, const color clr, const string tooltip,
                 const ENUM_ANCHOR_POINT anchor = ANCHOR_LEFT_UPPER)
  {
   EnsureObject(name, OBJ_LABEL);
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR, anchor);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetString(0, name, OBJPROP_FONT, FONT_NAME);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, InpFontSize);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, 1);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, tooltip == "" ? "\n" : tooltip);
  }

//+------------------------------------------------------------------+
//| Helpers                                                          |
//+------------------------------------------------------------------+
void AddTf(const bool on, const ENUM_TIMEFRAMES tf)
  {
   if(!on)
      return;
   int n = ArraySize(g_tfs);
   ArrayResize(g_tfs, n + 1);
   g_tfs[n] = tf;
  }

//+------------------------------------------------------------------+
int VisibleRows()
  {
   return(MathMax(5, InpVisibleRows));
  }

//+------------------------------------------------------------------+
void ScrollBy(const int delta)
  {
   int maxScroll = MathMax(0, ArraySize(g_hits) - VisibleRows());
   int s = MathMax(0, MathMin(maxScroll, g_scroll + delta));
   if(s == g_scroll)
      return;
   g_scroll = s;
   SaveGv(ScrollGv(), g_scroll);

   DrawPanel();
  }

//+------------------------------------------------------------------+
// show another tab, from the top; its rows are already in g_lists, so no rescan and no alerts
void SetTab(const int tab)
  {
   if(tab < 0 || tab > ArraySize(g_tfs) || tab == g_tab)
      return;
   g_tab    = tab;
   g_scroll = 0;
   SaveGv(TabGv(), g_tab);
   SaveGv(ScrollGv(), g_scroll);

   BuildList(g_hits, g_tab);
   DrawPanel();
  }

//+------------------------------------------------------------------+
void SaveGv(const string gv, const int value)
  {
   if(!GlobalVariableCheck(gv))
      GlobalVariableTemp(gv);
   GlobalVariableSet(gv, value);
  }

//+------------------------------------------------------------------+
bool InPanel(const int x, const int y)
  {
   return(x >= g_px1 && x <= g_px2 && y >= g_py1 && y <= g_py2);
  }

//+------------------------------------------------------------------+
string ScrollGv()
  {
   return(GV_SCROLL + IntegerToString(ChartID()));
  }

//+------------------------------------------------------------------+
string TabGv()
  {
   return(GV_TAB + IntegerToString(ChartID()));
  }

//+------------------------------------------------------------------+
//| Countdowns (2.98)                                                |
//+------------------------------------------------------------------+
// server time the candle running at `now` closes. MT5 starts H2 to D1 candles at
// midnight and W1 candles on Sunday, server time; 1 Jan 1970 was a Thursday
datetime CandleEnd(const ENUM_TIMEFRAMES tf, const datetime now)
  {
   long p     = PeriodSeconds(tf);
   long shift = (tf == PERIOD_W1) ? 3 * 86400 : 0;   // the first Sunday, 4 Jan 1970
   return((datetime)(((long)now - shift) / p * p + shift + p));
  }

//+------------------------------------------------------------------+
// the newest price over the symbols scanned and this chart's. Forex prices come all
// week, so it is old only while the market is closed
datetime LastTick()
  {
   datetime last = (datetime)SymbolInfoInteger(_Symbol, SYMBOL_TIME);
   for(int i = 0; i < ArraySize(g_prevSyms); i++)
     {
      datetime t = (datetime)SymbolInfoInteger(g_prevSyms[i], SYMBOL_TIME);
      if(t > last)
         last = t;
     }
   return(last);
  }

//+------------------------------------------------------------------+
// false while the market is closed: no price yet in this candle, and none for
// MARKET_IDLE_SECS (so a first price that comes late, or the midnight pause, still counts)
bool CandleRunning(const ENUM_TIMEFRAMES tf, const datetime now, const datetime end)
  {
   datetime start = end - PeriodSeconds(tf);
   return(g_lastTick >= start || (long)(now - g_lastTick) < MARKET_IDLE_SECS);
  }

//+------------------------------------------------------------------+
// the countdown under tab t: its text, colour and tooltip. ALL (0) has the caption
void TimerInfo(const int t, string &text, color &clr, string &tip)
  {
   clr = (t == g_tab) ? clrWhite : InpInfoColor;
   if(t == 0)
     {
      text = TIMER_CAPTION;
      tip  = "Time left on each timeframe's candle. When it closes, that timeframe's rows leave ALL "
             "and its new signals come a few seconds later.";
      return;
     }

   ENUM_TIMEFRAMES tf  = g_tfs[t - 1];
   datetime        now = TimeTradeServer();
   datetime        end = CandleEnd(tf, now);
   if(!CandleRunning(tf, now, end))
     {
      text = "closed";
      tip  = "Market closed: no " + TfName(tf) + " candle is running.";
      return;
     }

   long left = (long)(end - now);
   text = LeftText(left);
   if(left < CLOSE_SOON_SECS)
      clr = InpHeaderColor;

   MqlDateTime dt;
   TimeToStruct(end, dt);
   tip = StringFormat("The %s candle closes %s %02d:%02d server time", TfName(tf), DayName(end), dt.hour, dt.min);
   if(tf == PERIOD_W1 || (dt.day_of_week == 6 && dt.hour == 0 && dt.min == 0))   // the week's last candle
      tip += ". MT5 counts it closed at Monday's first price";
  }

//+------------------------------------------------------------------+
// "42m05s" under an hour, "5h42m" under a day, else "4d21h"
string LeftText(const long secs)
  {
   int s = (secs > 0) ? (int)secs : 0;
   if(s < 3600)
      return(StringFormat("%dm%02ds", s / 60, s % 60));
   if(s < 86400)
      return(StringFormat("%dh%02dm", s / 3600, s % 3600 / 60));
   return(StringFormat("%dd%02dh", s / 86400, s % 86400 / 3600));
  }

//+------------------------------------------------------------------+
string TimerName(const int t)
  {
   return(PREFIX + "left_" + IntegerToString(t));
  }

//+------------------------------------------------------------------+
// once a second between scans: only the countdowns change, so only they are set
void UpdateTimers()
  {
   bool changed = false;
   for(int t = 0; t <= ArraySize(g_tfs); t++)
     {
      string name = TimerName(t);
      string text = "", tip = "";
      color  clr  = clrNONE;
      TimerInfo(t, text, clr, tip);
      if(ObjectFind(0, name) < 0 || ObjectGetString(0, name, OBJPROP_TEXT) == text)
         continue;
      ObjectSetString(0, name, OBJPROP_TEXT, text);
      ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
      ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
      changed = true;
     }
   if(changed)
      ChartRedraw();
  }

//+------------------------------------------------------------------+
// into a list, newest first (HitLess); only the InpMaxSignals newest stay
void AddHit(Hit &list[], const Hit &h)
  {
   int n = ArraySize(list);
   if(n >= InpMaxSignals && !HitLess(h, list[n - 1]))
      return;
   if(n < InpMaxSignals)
      n = ArrayResize(list, n + 1);

   int j = n - 1;
   while(j > 0 && HitLess(h, list[j - 1]))
     {
      list[j] = list[j - 1];
      j--;
     }
   list[j] = h;
  }

//+------------------------------------------------------------------+
// the rows of a tab: a timeframe's newest signals, or for ALL (0) the ones on each
// timeframe's latest closed candle (IsFresh, the rows that can alert), H2 first.
// The lists are already newest first, so one candle's rows come out A to Z
void BuildList(Hit &out[], const int tab)
  {
   ArrayResize(out, 0);
   for(int t = 0; t < ArraySize(g_lists); t++)
     {
      if(tab != 0 && tab != t + 1)
         continue;
      for(int i = 0; i < ArraySize(g_lists[t].hits); i++)
        {
         if(tab == 0 && !IsFresh(g_lists[t].hits[i]))
            continue;
         int n = ArraySize(out);
         ArrayResize(out, n + 1);
         out[n] = g_lists[t].hits[i];
        }
     }
  }

//+------------------------------------------------------------------+
// newest pattern first (by candle close time), then lower timeframe, then symbol A-Z
bool HitLess(const Hit &a, const Hit &b)
  {
   int      pa = PeriodSeconds(a.tf), pb = PeriodSeconds(b.tf);
   datetime ca = a.barTime + pa,      cb = b.barTime + pb;
   if(ca != cb)
      return(ca > cb);
   if(pa != pb)
      return(pa < pb);
   return(StringCompare(a.symbol, b.symbol) < 0);
  }

//+------------------------------------------------------------------+
string RowText(const Hit &h)
  {
   return(RowLine(TfName(h.tf), h.symbol, PatternName(h), StringFormat("%.0f", h.sto), CandleText(h), AgoText(h)));
  }

//+------------------------------------------------------------------+
// the columns, about 60 characters for the 150% display; fixed width keeps the
// panel steady. Only an "Engulf + Outside" row needs the wider Pattern column
string RowLine(const string tf, const string sym, const string pat, const string sto, const string candle, const string ago)
  {
   return(StringFormat(InpOutside ? "%-4s %-11s %-24s %3s %-12s %-8s" : "%-4s %-11s %-17s %3s %-12s %-8s",
                       tf, sym, pat, sto, candle, ago));
  }

//+------------------------------------------------------------------+
// the pattern candle's open time, as on the chart: "29 Oct" on D1 / W1, "Fri 12:00"
// while the weekday is clear (under 6 days old), else "23 Oct 12:00"
string CandleText(const Hit &h)
  {
   static const string months[] = {"Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"};
   MqlDateTime dt;
   TimeToStruct(h.barTime, dt);

   string date = StringFormat("%d %s", dt.day, months[dt.mon - 1]);
   if(h.tf >= PERIOD_D1)
      return(date);
   if((long)(TimeTradeServer() - h.barTime) < 6 * 86400)
      return(StringFormat("%s %02d:%02d", DayName(h.barTime), dt.hour, dt.min));
   return(StringFormat("%s %02d:%02d", date, dt.hour, dt.min));
  }

//+------------------------------------------------------------------+
string DayName(const datetime t)
  {
   static const string days[] = {"Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"};
   MqlDateTime dt;
   TimeToStruct(t, dt);
   return(days[dt.day_of_week]);
  }

//+------------------------------------------------------------------+
// time since the pattern candle closed, in broker server time
string AgoText(const Hit &h)
  {
   long secs = (long)(TimeTradeServer() - (h.barTime + PeriodSeconds(h.tf)));
   if(secs < 60)
      return("just now");

   int mins = (int)(secs / 60);
   if(mins < 60)
      return(StringFormat("%dm", mins));

   int hours = mins / 60;
   if(hours < 24)
      return(StringFormat("%dh %dm", hours, mins % 60));

   return(StringFormat("%dd %dh", hours / 24, hours % 24));
  }

//+------------------------------------------------------------------+
// bright while the candle is its timeframe's latest closed one (the rows that can alert), dim after
color RowColor(const Hit &h)
  {
   if(!IsFresh(h))
      return(h.bullish ? InpBullOldColor : InpBearOldColor);
   bool both = h.pattern == (PAT_ENGULF | PAT_OUTSIDE);
   if(h.bullish)
      return(both ? InpBullBothColor : InpBullColor);
   return(both ? InpBearBothColor : InpBearColor);
  }

//+------------------------------------------------------------------+
// "Bull Engulfing", "Bear Engulfing 3c" (3- / 4-candle), "Bull Outside Bar",
// "Bear Engulf 4c + Outside"
string PatternName(const Hit &h)
  {
   string dir = h.bullish ? "Bull " : "Bear ";
   string len = (h.mid > 0) ? StringFormat(" %dc", h.mid + 2) : "";
   if(h.pattern == (PAT_ENGULF | PAT_OUTSIDE))
      return(dir + "Engulf" + len + " + Outside");
   return(dir + (h.pattern == PAT_ENGULF ? "Engulfing" + len : "Outside Bar"));
  }

//+------------------------------------------------------------------+
// for the row tooltip, as SmaEngulfScanner's TriggerText:
// "engulfing after 1 indecision candle + outside bar, close 86%"
string PatternDetail(const Hit &h)
  {
   string s = "outside bar";
   if((h.pattern & PAT_ENGULF) != 0)
     {
      s = (h.mid > 0) ? StringFormat("engulfing after %d indecision candle%s", h.mid, h.mid == 1 ? "" : "s") : "engulfing";
      if((h.pattern & PAT_OUTSIDE) != 0)
         s += " + outside bar";
     }
   return(s + StringFormat(", close %.0f%%", h.closePct) + StochText(h));
  }

//+------------------------------------------------------------------+
string TfName(const ENUM_TIMEFRAMES tf)
  {
   return(StringSubstr(EnumToString(tf), 7));   // "PERIOD_H4" -> "H4"
  }
//+------------------------------------------------------------------+
