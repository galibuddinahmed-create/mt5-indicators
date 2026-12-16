//+------------------------------------------------------------------+
//|                                              StochDivergence.mq5 |
//|  Stochastic with regular (solid) and hidden (dotted) divergence. |
//|  Detection follows the classic FX5-style divergence rules:       |
//|   - osc trough/peak confirmed by 1 closed bar on the right       |
//|   - compared with the previous main-line trough/peak found       |
//|     behind a signal-line trough/peak at least 5 bars back        |
//|   - price compared on the exact pivot bars' Low/High             |
//|                                                                  |
//|  Built to load fast from a template:                             |
//|   - Stochastic is calculated internally (no iStochastic handle)  |
//|   - only the last MaxBars bars are calculated                    |
//|   - after the first pass only new bars are processed             |
//|   - signals use closed bars only, so they never repaint          |
//+------------------------------------------------------------------+
#property copyright "StochDivergence"
#property version   "2.12"
#property description "Stochastic with regular and hidden divergence (no repaint, light on resources)"

#property indicator_separate_window
#property indicator_buffers 6
#property indicator_plots   4
#property indicator_level1  80
#property indicator_level2  50
#property indicator_level3  20

#property indicator_label1  "Bullish"
#property indicator_type1   DRAW_ARROW
#property indicator_color1  clrCornflowerBlue
#property indicator_width1  1

#property indicator_label2  "Bearish"
#property indicator_type2   DRAW_ARROW
#property indicator_color2  clrRed
#property indicator_width2  1

#property indicator_label3  "Sto Main"
#property indicator_type3   DRAW_LINE
#property indicator_color3  clrCornflowerBlue
#property indicator_style3  STYLE_SOLID
#property indicator_width3  1

#property indicator_label4  "Sto Signal"
#property indicator_type4   DRAW_LINE
#property indicator_color4  clrRed
#property indicator_style4  STYLE_DOT
#property indicator_width4  1

//--- inputs
input int   KPeriod                 = 5;        // %K period
input int   DPeriod                 = 3;        // %D period
input int   Slowing                 = 3;        // Slowing
input bool  drawIndicatorTrendLines = true;     // Draw lines in the indicator window
input bool  drawPriceTrendLines     = true;     // Draw lines on the price chart
input bool  displayAlert            = true;     // Popup alert on new divergence
input bool  emailAlert              = false;    // Email alert
input bool  pushAlert               = false;    // Push notification
input color ColorBearishTrendLines  = clrRed;   // Bearish line color
input color ColorBullishTrendLines  = clrGold;  // Bullish line color
input int   MaxPivotDistance        = 0;        // Max bars between the two pivots (0 = no limit)
input int   MaxBars                 = 2000;     // Bars to calculate (0 = all history)
input int   ArrowShift              = 6;        // Arrow distance from the line (pixels)
input bool  LogRebuilds             = true;     // Log full recalculations to the Experts tab (max once a minute)

//--- buffers
double BullBuf[];
double BearBuf[];
double MainBuf[];
double SignalBuf[];
double HHBuf[];
double LLBuf[];

//--- state
int    g_K, g_D, g_S;
int    g_calcStart, g_hhStart, g_mainStart, g_sigStart;
int    g_lastChecked;
int    g_subwin = -1;
string g_prefix;
datetime g_firstTime = 0;      // time[0] on the last call, to notice the oldest bar being dropped

//--- lines drawn during a full rebuild; anything else with our prefix is stale
bool   g_rebuilding = false;
string g_keep[];
int    g_keepCount = 0;

//--- rebuild log
int      g_rebuildCount = 0;
datetime g_lastLog = 0;

//+------------------------------------------------------------------+
int OnInit()
  {
   g_K = MathMax(1, KPeriod);
   g_D = MathMax(1, DPeriod);
   g_S = MathMax(1, Slowing);

   SetIndexBuffer(0, BullBuf,   INDICATOR_DATA);
   SetIndexBuffer(1, BearBuf,   INDICATOR_DATA);
   SetIndexBuffer(2, MainBuf,   INDICATOR_DATA);
   SetIndexBuffer(3, SignalBuf, INDICATOR_DATA);
   SetIndexBuffer(4, HHBuf,     INDICATOR_CALCULATIONS);
   SetIndexBuffer(5, LLBuf,     INDICATOR_CALCULATIONS);

   for(int i = 0; i < 4; i++)
      PlotIndexSetDouble(i, PLOT_EMPTY_VALUE, EMPTY_VALUE);

   //--- force draw types so a template saved from an older version can't remap them
   PlotIndexSetInteger(0, PLOT_DRAW_TYPE, DRAW_ARROW);
   PlotIndexSetInteger(1, PLOT_DRAW_TYPE, DRAW_ARROW);
   PlotIndexSetInteger(2, PLOT_DRAW_TYPE, DRAW_LINE);
   PlotIndexSetInteger(3, PLOT_DRAW_TYPE, DRAW_LINE);
   PlotIndexSetInteger(4, PLOT_DRAW_TYPE, DRAW_NONE);
   PlotIndexSetInteger(5, PLOT_DRAW_TYPE, DRAW_NONE);

   PlotIndexSetInteger(0, PLOT_ARROW, 233);
   PlotIndexSetInteger(1, PLOT_ARROW, 234);
   PlotIndexSetInteger(0, PLOT_ARROW_SHIFT,  ArrowShift);
   PlotIndexSetInteger(1, PLOT_ARROW_SHIFT, -ArrowShift);

   IndicatorSetInteger(INDICATOR_DIGITS, 2);
   IndicatorSetString(INDICATOR_SHORTNAME, StringFormat("StochDiv(%d,%d,%d)", g_K, g_D, g_S));
   g_prefix = StringFormat("SDiv_%d_%d_%d_", g_K, g_D, g_S);

   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   ObjectsDeleteAll(0, g_prefix);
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
   if(rates_total < g_K + g_S + g_D + 20)
      return(0);

   //--- full rebuild on first run, history reload, gap of more than one bar,
   //--- or when the oldest bar was dropped ("Max bars in chart" reached)
   static datetime s_prevBarTime = 0;
   string why = "";
   bool   rolledOne = false;
   if(prev_calculated <= 0)
      why = "history reset (prev_calculated = 0)";
   else if(prev_calculated > rates_total)
      why = "fewer bars than last time";
   else if(rates_total - prev_calculated > 1)
      why = StringFormat("%d bars arrived at once", rates_total - prev_calculated);
   else if(time[0] != g_firstTime)
     {
      // Normal 1-bar roll-off at "Max bars in chart" cap: MT5 shifted buffers left by 1
      if(rates_total == prev_calculated && s_prevBarTime > 0 && time[rates_total - 2] == s_prevBarTime)
         rolledOne = true;
      else
         why = "oldest bar dropped (Max bars in chart reached)";
     }
   bool full = (why != "");
   g_firstTime   = time[0];
   s_prevBarTime = time[rates_total - 1];

   int start;
   if(full)
     {
      LogRebuild(why);
      ResetState(rates_total, prev_calculated <= 0);
      start = g_calcStart;
     }
   else if(rolledOne)
     {
      if(g_lastChecked > g_mainStart + 1)
         g_lastChecked--;
      start = MathMax(g_calcStart, rates_total - 2);
      BullBuf[rates_total - 1] = EMPTY_VALUE;
      BearBuf[rates_total - 1] = EMPTY_VALUE;
     }
   else
      start = prev_calculated - 1;

   //--- stochastic (same formula as the built-in MT5 Stochastic, Low/High, SMA signal)
   for(int i = start; i < rates_total; i++)
     {
      if(!full && i >= prev_calculated)
        {
         BullBuf[i] = EMPTY_VALUE;
         BearBuf[i] = EMPTY_VALUE;
        }

      if(i < g_hhStart)
        {
         HHBuf[i]     = 0.0;
         LLBuf[i]     = 0.0;
         MainBuf[i]   = EMPTY_VALUE;
         SignalBuf[i] = EMPTY_VALUE;
         continue;
        }

      double hh = -DBL_MAX, ll = DBL_MAX;
      for(int k = i - g_K + 1; k <= i; k++)
        {
         if(high[k] > hh) hh = high[k];
         if(low[k]  < ll) ll = low[k];
        }
      HHBuf[i] = hh;
      LLBuf[i] = ll;

      if(i < g_mainStart)
        {
         MainBuf[i]   = EMPTY_VALUE;
         SignalBuf[i] = EMPTY_VALUE;
         continue;
        }

      double sumLow = 0.0, sumHigh = 0.0;
      for(int k = i - g_S + 1; k <= i; k++)
        {
         sumLow  += close[k] - LLBuf[k];
         sumHigh += HHBuf[k] - LLBuf[k];
        }
      MainBuf[i] = (sumHigh == 0.0) ? 100.0 : 100.0 * sumLow / sumHigh;

      if(i < g_sigStart)
        {
         SignalBuf[i] = EMPTY_VALUE;
         continue;
        }

      double sum = 0.0;
      for(int k = i - g_D + 1; k <= i; k++)
         sum += MainBuf[k];
      SignalBuf[i] = sum / g_D;
     }

   //--- divergences: pivot bar p is confirmed by closed bar p+1
   if(g_subwin < 0)
      g_subwin = ChartWindowFind();

   int  lastP   = rates_total - 3;
   bool changed = false;
   for(int p = g_lastChecked + 1; p <= lastP; p++)
     {
      if(IsTrough(p) && CatchBullish(p, time, low, !full))
         changed = true;
      if(IsPeak(p) && CatchBearish(p, time, high, !full))
         changed = true;
      g_lastChecked = p;
     }

   if(full && DeleteStaleLines())
      changed = true;
   else if(rolledOne && g_calcStart < rates_total && PruneOldLines(time[g_calcStart]))
      changed = true;

   if(changed)
      ChartRedraw();

   return(rates_total);
  }

//+------------------------------------------------------------------+
//| After a full rebuild: remove our lines that weren't drawn again. |
//| Lines that are still valid are never deleted, so nothing flickers |
//+------------------------------------------------------------------+
bool DeleteStaleLines()
  {
   bool deleted = false;
   for(int i = ObjectsTotal(0, -1, OBJ_TREND) - 1; i >= 0; i--)
     {
      string name = ObjectName(0, i, -1, OBJ_TREND);
      if(StringFind(name, g_prefix) != 0)
         continue;

      bool keep = false;
      for(int k = 0; k < g_keepCount && !keep; k++)
         keep = (g_keep[k] == name);
      if(!keep)
        {
         ObjectDelete(0, name);
         deleted = true;
        }
     }

   g_rebuilding = false;
   g_keepCount  = 0;
   ArrayResize(g_keep, 0);
   return(deleted);
  }

//+------------------------------------------------------------------+
void LogRebuild(const string why)
  {
   if(!LogRebuilds)
      return;

   g_rebuildCount++;
   datetime now = TimeLocal();
   if(now - g_lastLog < 60)
      return;

   PrintFormat("StochDiv %s %s: %d full recalculation(s) since last log, latest: %s",
               _Symbol, StringSubstr(EnumToString((ENUM_TIMEFRAMES)_Period), 7), g_rebuildCount, why);
   g_rebuildCount = 0;
   g_lastLog      = now;
  }

//+------------------------------------------------------------------+
//| On 1-bar roll-off at MaxBars cap: prune lines older than window  |
//+------------------------------------------------------------------+
bool PruneOldLines(const datetime cutoff)
  {
   bool deleted = false;
   for(int i = ObjectsTotal(0, -1, OBJ_TREND) - 1; i >= 0; i--)
     {
      string name = ObjectName(0, i, -1, OBJ_TREND);
      if(StringFind(name, g_prefix) != 0)
         continue;
      if((datetime)ObjectGetInteger(0, name, OBJPROP_TIME, 0) < cutoff)
        {
         ObjectDelete(0, name);
         deleted = true;
        }
     }
   return(deleted);
  }

//+------------------------------------------------------------------+
void ResetState(const int rates_total, const bool clearAll = true)
  {
   ArrayInitialize(BullBuf,   EMPTY_VALUE);
   ArrayInitialize(BearBuf,   EMPTY_VALUE);
   ArrayInitialize(MainBuf,   EMPTY_VALUE);
   ArrayInitialize(SignalBuf, EMPTY_VALUE);
   ArrayInitialize(HHBuf,     0.0);
   ArrayInitialize(LLBuf,     0.0);

   g_calcStart   = (MaxBars > 0) ? MathMax(0, rates_total - MaxBars) : 0;
   g_hhStart     = MathMax(g_calcStart, g_K - 1);
   g_mainStart   = g_hhStart + g_S - 1;
   g_sigStart    = g_mainStart + g_D - 1;
   g_lastChecked = g_mainStart + 1;   // first candidate needs two valid bars on its left

   //--- lines are not deleted here: the rebuild redraws them in place and
   //--- DeleteStaleLines() removes only the ones that no longer apply
   g_rebuilding = true;
   g_keepCount  = 0;
   ArrayResize(g_keep, 0, 512);
   g_subwin = ChartWindowFind();
  }

//+------------------------------------------------------------------+
//| Pivot tests on the main line (p-1, p-2 older; p+1 newer)         |
//+------------------------------------------------------------------+
bool IsTrough(const int p)
  {
   double m = MainBuf[p];
   return(m <= MainBuf[p - 1] && m < MainBuf[p - 2] && m < MainBuf[p + 1]);
  }

bool IsPeak(const int p)
  {
   double m = MainBuf[p];
   return(m >= MainBuf[p - 1] && m > MainBuf[p - 2] && m > MainBuf[p + 1]);
  }

//+------------------------------------------------------------------+
//| Previous trough: first signal-line trough at least 5 bars back,  |
//| then the first main-line trough at or before it                  |
//+------------------------------------------------------------------+
int LastTrough(const int p)
  {
   for(int i = p - 5; i >= g_sigStart + 2; i--)
     {
      double s = SignalBuf[i];
      if(s <= SignalBuf[i + 1] && s <= SignalBuf[i + 2] && s <= SignalBuf[i - 1] && s <= SignalBuf[i - 2])
        {
         for(int j = i; j >= g_mainStart + 2; j--)
           {
            double m = MainBuf[j];
            if(m <= MainBuf[j + 1] && m < MainBuf[j + 2] && m <= MainBuf[j - 1] && m < MainBuf[j - 2])
               return(j);
           }
         return(-1);
        }
     }
   return(-1);
  }

int LastPeak(const int p)
  {
   for(int i = p - 5; i >= g_sigStart + 2; i--)
     {
      double s = SignalBuf[i];
      if(s >= SignalBuf[i + 1] && s >= SignalBuf[i + 2] && s >= SignalBuf[i - 1] && s >= SignalBuf[i - 2])
        {
         for(int j = i; j >= g_mainStart + 2; j--)
           {
            double m = MainBuf[j];
            if(m >= MainBuf[j + 1] && m > MainBuf[j + 2] && m >= MainBuf[j - 1] && m > MainBuf[j - 2])
               return(j);
           }
         return(-1);
        }
     }
   return(-1);
  }

//+------------------------------------------------------------------+
bool CatchBullish(const int p, const datetime &time[], const double &low[], const bool live)
  {
   int q = LastTrough(p);
   if(q < 0 || (MaxPivotDistance > 0 && p - q > MaxPivotDistance))
      return(false);

   double mCur = MainBuf[p], mLast = MainBuf[q];
   bool regular = (mCur > mLast && low[p] < low[q]);   // lower low in price, higher low in osc
   bool hidden  = (mCur < mLast && low[p] > low[q]);   // higher low in price, lower low in osc
   if(!regular && !hidden)
      return(false);

   BullBuf[p] = mCur;
   DrawLines(regular ? "RB" : "HB", time[q], time[p], low[q], low[p], mLast, mCur,
             ColorBullishTrendLines, regular ? STYLE_SOLID : STYLE_DOT);
   if(live)
      SendAlert(regular ? "Regular bullish" : "Hidden bullish", time[p]);
   return(true);
  }

//+------------------------------------------------------------------+
bool CatchBearish(const int p, const datetime &time[], const double &high[], const bool live)
  {
   int q = LastPeak(p);
   if(q < 0 || (MaxPivotDistance > 0 && p - q > MaxPivotDistance))
      return(false);

   double mCur = MainBuf[p], mLast = MainBuf[q];
   bool regular = (mCur < mLast && high[p] > high[q]);   // higher high in price, lower high in osc
   bool hidden  = (mCur > mLast && high[p] < high[q]);   // lower high in price, higher high in osc
   if(!regular && !hidden)
      return(false);

   BearBuf[p] = mCur;
   DrawLines(regular ? "RS" : "HS", time[q], time[p], high[q], high[p], mLast, mCur,
             ColorBearishTrendLines, regular ? STYLE_SOLID : STYLE_DOT);
   if(live)
      SendAlert(regular ? "Regular bearish" : "Hidden bearish", time[p]);
   return(true);
  }

//+------------------------------------------------------------------+
void DrawLines(const string tag, const datetime t1, const datetime t2,
               const double price1, const double price2, const double osc1, const double osc2,
               const color clr, const ENUM_LINE_STYLE style)
  {
   string base = g_prefix + tag + "_" + IntegerToString((long)t2);
   if(drawPriceTrendLines)
      MakeLine(base + "_P", 0, t1, price1, t2, price2, clr, style);
   if(drawIndicatorTrendLines && g_subwin > 0)
      MakeLine(base + "_O", g_subwin, t1, osc1, t2, osc2, clr, style);
  }

//+------------------------------------------------------------------+
void MakeLine(const string name, const int win,
              const datetime t1, const double v1, const datetime t2, const double v2,
              const color clr, const ENUM_LINE_STYLE style)
  {
   if(g_rebuilding)
     {
      if(g_keepCount >= ArraySize(g_keep))
         ArrayResize(g_keep, g_keepCount + 1, 512);
      g_keep[g_keepCount++] = name;
     }

   //--- a line saved in a template can sit in a different subwindow; recreate it there
   int found = ObjectFind(0, name);
   if(found >= 0 && found != win)
     {
      ObjectDelete(0, name);
      found = -1;
     }

   if(found < 0)
     {
      if(!ObjectCreate(0, name, OBJ_TREND, win, t1, v1, t2, v2))
         return;
     }
   else
     {
      ObjectMove(0, name, 0, t1, v1);
      ObjectMove(0, name, 1, t2, v2);
     }
   ObjectSetInteger(0, name, OBJPROP_COLOR,      clr);
   ObjectSetInteger(0, name, OBJPROP_STYLE,      style);
   ObjectSetInteger(0, name, OBJPROP_WIDTH,      1);
   ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT,  false);
   ObjectSetInteger(0, name, OBJPROP_RAY_LEFT,   false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
   ObjectSetInteger(0, name, OBJPROP_BACK,       false);
  }

//+------------------------------------------------------------------+
void SendAlert(const string what, const datetime t)
  {
   if(!displayAlert && !emailAlert && !pushAlert)
      return;

   string tf  = StringSubstr(EnumToString((ENUM_TIMEFRAMES)_Period), 7);
   string msg = StringFormat("%s %s: %s stochastic divergence at %s",
                             _Symbol, tf, what, TimeToString(t, TIME_DATE | TIME_MINUTES));
   if(displayAlert)
      Alert(msg);
   if(emailAlert)
      SendMail("Stochastic divergence", msg);
   if(pushAlert)
      SendNotification(msg);
  }
//+------------------------------------------------------------------+
