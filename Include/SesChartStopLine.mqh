//+------------------------------------------------------------------+
//|                                           SesChart/StopLine.mqh  |
//|  Pooled 2-candle swing stop line on the latest SES alert candle  |
//|  only (2-bar high on SELL, 2-bar low on BUY; M5/M6/M10 default). |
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
bool            g_slAllTf    = false;
int             g_slLookback = 2;
int             g_slBuffer   = 0;
int             g_slSpan     = 1;
color           g_slSellClr  = clrOrangeRed;
color           g_slBuyClr   = clrDodgerBlue;
ENUM_LINE_STYLE g_slStyle    = STYLE_SOLID;
int             g_slWidth    = 2;

datetime g_slDrawnTime  = 0;
int      g_slDrawnDir   = 0;
double   g_slDrawnPrice = 0.0;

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
bool SchSlUpdate()
  {
   if(!SchSlTfEnabled(_Period))
     {
      if(g_slDrawnTime != 0)
        {
         SchHideObj(SCH_SL_OBJ);
         g_slDrawnTime = 0;
         return(true);
        }
      return(false);
     }

   string key    = _Symbol + "_" + IntegerToString((int)_Period);
   string gvTime = SCH_GV_TIME + key;
   string gvDir  = SCH_GV_DIR  + key;

   if(!GlobalVariableCheck(gvTime) || !GlobalVariableCheck(gvDir))
     {
      if(g_slDrawnTime != 0)
        {
         SchHideObj(SCH_SL_OBJ);
         g_slDrawnTime = 0;
         return(true);
        }
      return(false);
     }

   datetime alertTime = (datetime)GlobalVariableGet(gvTime);
   int      alertDir  = (int)MathRound(GlobalVariableGet(gvDir));
   if(alertTime <= 0 || (alertDir != 1 && alertDir != -1))
     {
      if(g_slDrawnTime != 0)
        {
         SchHideObj(SCH_SL_OBJ);
         g_slDrawnTime = 0;
         return(true);
        }
      return(false);
     }

   int idx = iBarShift(_Symbol, _Period, alertTime, true);
   int totalBars = iBars(_Symbol, _Period);
   // Expire stale stop lines once the alert candle is older than 12 bars of the chart TF
   if(idx < 0 || idx > 12 || idx + g_slLookback - 1 >= totalBars)
     {
      if(g_slDrawnTime != 0)
        {
         SchHideObj(SCH_SL_OBJ);
         g_slDrawnTime = 0;
         return(true);
        }
      return(false);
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

   if(alertTime == g_slDrawnTime && alertDir == g_slDrawnDir &&
      MathAbs(price - g_slDrawnPrice) < _Point * 0.1 &&
      ObjectFind(0, SCH_SL_OBJ) >= 0)
      return(false);

   datetime endTm = alertTime + (datetime)(PeriodSeconds(_Period) * g_slSpan);
   string   tip   = StringFormat("SES %d-bar %s stop: %s",
                                 g_slLookback, alertDir < 0 ? "SELL" : "BUY",
                                 DoubleToString(price, _Digits));

   SchSetTrend(SCH_SL_OBJ, alertTime, price, endTm, price,
               alertDir < 0 ? g_slSellClr : g_slBuyClr,
               g_slStyle, g_slWidth, false, SchTfFlag(_Period), tip);
   ObjectSetInteger(0, SCH_SL_OBJ, OBJPROP_BACK, false);

   g_slDrawnTime  = alertTime;
   g_slDrawnDir   = alertDir;
   g_slDrawnPrice = price;
   return(true);
  }

#endif // __SESCHART_STOPLINE_MQH__
