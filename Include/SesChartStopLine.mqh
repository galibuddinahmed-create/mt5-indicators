//+------------------------------------------------------------------+
//|                                           SesChart/StopLine.mqh  |
//|  Pooled 2-candle swing stop line on the latest SES alert candle  |
//|  only (2-bar high on SELL, 2-bar low on BUY; all TFs default).   |
//+------------------------------------------------------------------+
#ifndef __SESCHART_STOPLINE_MQH__
#define __SESCHART_STOPLINE_MQH__

#include <SesChartCore.mqh>

#define SCH_SL_OBJ   "SCH_SL_LINE"
#define SCH_GV_TIME  "SES_LT_"
#define SCH_GV_DIR   "SES_LD_"

bool            g_slM5       = true;
bool            g_slM6       = true;
bool            g_slM10      = true;
bool            g_slAllTf    = true;
int             g_slLookback = 2;
int             g_slBuffer   = 0;
int             g_slSpan     = 2;
color           g_slSellClr  = SCH_CLR_BEAR;
color           g_slBuyClr   = SCH_CLR_ACCENT;
ENUM_LINE_STYLE g_slStyle    = STYLE_SOLID;
int             g_slWidth    = 2;

datetime g_slDrawnTime  = 0;
int      g_slDrawnDir   = 0;
double   g_slDrawnPrice = 0.0;
double   g_slEntryRef   = 0.0;
datetime g_slLastBar0   = 0;
datetime g_slLastGvT    = 0;
int      g_slLastGvD    = 0;

//+------------------------------------------------------------------+
bool   SchSlActive() { return(g_slDrawnTime > 0 && g_slDrawnPrice > 0.0); }
int    SchSlDir()    { return(g_slDrawnDir);   }
double SchSlPrice()  { return(g_slDrawnPrice); }
double SchSlDist()   { return(g_slEntryRef > 0.0 ? MathAbs(g_slEntryRef - g_slDrawnPrice) : 0.0); }

//+------------------------------------------------------------------+
void SchSlInit(const bool m5, const bool m6, const bool m10, const bool allTf,
               const int lookback, const int bufPts, const int span,
               const color sellClr, const color buyClr,
               const ENUM_LINE_STYLE style, const int width)
  {
   g_slM5         = m5;
   g_slM6         = m6;
   g_slM10        = m10;
   g_slAllTf      = allTf;
   g_slLookback   = MathMax(1, lookback);
   g_slBuffer     = bufPts;
   g_slSpan       = MathMax(1, span);
   g_slSellClr    = sellClr;
   g_slBuyClr     = buyClr;
   g_slStyle      = style;
   g_slWidth      = MathMax(1, width);
   g_slDrawnTime  = 0;
   g_slDrawnDir   = 0;
   g_slDrawnPrice = 0.0;
   g_slEntryRef   = 0.0;
   g_slLastBar0   = 0;
   g_slLastGvT    = 0;
   g_slLastGvD    = 0;
  }

//+------------------------------------------------------------------+
bool SchSlTfEnabled(const ENUM_TIMEFRAMES tf)
  {
   if(g_slAllTf) return(true);
   if(tf == PERIOD_M5  && g_slM5)  return(true);
   if(tf == PERIOD_M6  && g_slM6)  return(true);
   if(tf == PERIOD_M10 && g_slM10) return(true);
   return(false);
  }

//+------------------------------------------------------------------+
bool SchSlClear()
  {
   bool wasActive = (g_slDrawnTime != 0);
   if(wasActive)
      SchHideObj(SCH_SL_OBJ);
   g_slDrawnTime  = 0;
   g_slDrawnDir   = 0;
   g_slDrawnPrice = 0.0;
   g_slEntryRef   = 0.0;
   g_slLastGvT    = 0;
   g_slLastGvD    = 0;
   g_slLastBar0   = 0;
   return(wasActive);
  }

//+------------------------------------------------------------------+
bool SchSlUpdate(const datetime curBar0In = 0)
  {
   if(!SchSlTfEnabled(_Period))
      return(SchSlClear());

   string key    = _Symbol + "_" + IntegerToString((int)_Period);
   string gvTime = SCH_GV_TIME + key;
   string gvDir  = SCH_GV_DIR  + key;

   if(!GlobalVariableCheck(gvTime) || !GlobalVariableCheck(gvDir))
      return(SchSlClear());

   datetime alertTime = (datetime)GlobalVariableGet(gvTime);
   int      alertDir  = (int)MathRound(GlobalVariableGet(gvDir));
   if(alertTime <= 0 || (alertDir != 1 && alertDir != -1))
      return(SchSlClear());

   // Fast idle skip: if neither the alert global nor the current chart bar changed, do zero bar lookups
   datetime curBar0 = (curBar0In > 0) ? curBar0In : iTime(_Symbol, _Period, 0);
   if(alertTime == g_slLastGvT && alertDir == g_slLastGvD && curBar0 == g_slLastBar0)
      return(false);

   int idx = iBarShift(_Symbol, _Period, alertTime, true);
   int totalBars = iBars(_Symbol, _Period);
   if(totalBars <= 0)
      return(false);
   // Expire stale stop lines once the alert candle is older than 12 bars of the chart TF
   if(idx < 0 || idx > 12 || idx + g_slLookback - 1 >= totalBars)
     {
      g_slLastGvT  = alertTime;
      g_slLastGvD  = alertDir;
      g_slLastBar0 = curBar0;
      bool chg = (g_slDrawnTime != 0);
      if(chg)
         SchHideObj(SCH_SL_OBJ);
      g_slDrawnTime  = 0;
      g_slDrawnDir   = 0;
      g_slDrawnPrice = 0.0;
      g_slEntryRef   = 0.0;
      return(chg);
     }

   double price = 0.0;
   if(alertDir < 0)
     {
      int hiIdx = iHighest(_Symbol, _Period, MODE_HIGH, g_slLookback, idx);
      if(hiIdx < 0) return(false);
      price = iHigh(_Symbol, _Period, hiIdx) + g_slBuffer * _Point;
     }
   else
     {
      int loIdx = iLowest(_Symbol, _Period, MODE_LOW, g_slLookback, idx);
      if(loIdx < 0) return(false);
      price = iLow(_Symbol, _Period, loIdx) - g_slBuffer * _Point;
     }

   g_slLastGvT  = alertTime;
   g_slLastGvD  = alertDir;
   g_slLastBar0 = curBar0;
   g_slEntryRef = iClose(_Symbol, _Period, idx);

   if(alertTime == g_slDrawnTime && alertDir == g_slDrawnDir &&
      MathAbs(price - g_slDrawnPrice) < _Point * 0.1 &&
      ObjectFind(0, SCH_SL_OBJ) >= 0 &&
      ObjectGetInteger(0, SCH_SL_OBJ, OBJPROP_TIMEFRAMES) != OBJ_NO_PERIODS)
      return(false);

   datetime endTm = alertTime + (datetime)(PeriodSeconds(_Period) * g_slSpan);
   string   tip   = StringFormat("SES %d-bar %s stop: %s",
                                 g_slLookback, alertDir < 0 ? "SELL" : "BUY",
                                 DoubleToString(price, _Digits));

   SchSetTrend(SCH_SL_OBJ, alertTime, price, endTm, price,
               alertDir < 0 ? g_slSellClr : g_slBuyClr,
               g_slStyle, g_slWidth, false, SchTfFlag(_Period), tip, false);

   g_slDrawnTime  = alertTime;
   g_slDrawnDir   = alertDir;
   g_slDrawnPrice = price;
   return(true);
  }

#endif // __SESCHART_STOPLINE_MQH__
