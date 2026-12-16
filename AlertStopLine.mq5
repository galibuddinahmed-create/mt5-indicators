//+------------------------------------------------------------------+
//|                                                AlertStopLine.mq5 |
//|  Draws a small horizontal stop line on the latest SES alert      |
//|  candle only: 2-candle high on SELL alerts, 2-candle low on BUY  |
//|  alerts. Active on M5, M6, and M10 by default.                   |
//+------------------------------------------------------------------+
#property copyright "AlertStopLine"
#property version   "1.00"
#property description "Marks the 2-candle swing stop (high for SELL, low for BUY) on the latest SES alert candle only."
#property indicator_chart_window
#property indicator_plots 0

input bool            InpM5            = true;          // Show on M5
input bool            InpM6            = true;          // Show on M6
input bool            InpM10           = true;          // Show on M10
input bool            InpAllTimeframes = false;         // Show on all timeframes
input int             InpLookbackBars  = 2;             // Candles included in swing stop (2 = alert + previous)
input int             InpBufferPoints  = 0;             // Extra buffer in points (0 = exact wick)
input int             InpBarsSpan      = 1;             // Line width in bars across the alert candle
input color           InpSellColor     = clrOrangeRed;  // SELL stop line color (2-candle high)
input color           InpBuyColor      = clrDodgerBlue; // BUY stop line color (2-candle low)
input ENUM_LINE_STYLE InpLineStyle     = STYLE_SOLID;   // Line style
input int             InpLineWidth     = 2;             // Line width

const string OBJ_LINE = "ASL_LINE";
const string GV_TIME  = "SES_LT_";
const string GV_DIR   = "SES_LD_";

datetime g_drawnTime  = 0;
int      g_drawnDir   = 0;
double   g_drawnPrice = 0.0;

//+------------------------------------------------------------------+
bool IsTfEnabled(const ENUM_TIMEFRAMES tf)
  {
   if(InpAllTimeframes)
      return(true);
   if(tf == PERIOD_M5  && InpM5)  return(true);
   if(tf == PERIOD_M6  && InpM6)  return(true);
   if(tf == PERIOD_M10 && InpM10) return(true);
   return(false);
  }

//+------------------------------------------------------------------+
int TfFlag(const ENUM_TIMEFRAMES tf)
  {
   switch(tf)
     {
      case PERIOD_M1:  return(OBJ_PERIOD_M1);
      case PERIOD_M2:  return(OBJ_PERIOD_M2);
      case PERIOD_M3:  return(OBJ_PERIOD_M3);
      case PERIOD_M4:  return(OBJ_PERIOD_M4);
      case PERIOD_M5:  return(OBJ_PERIOD_M5);
      case PERIOD_M6:  return(OBJ_PERIOD_M6);
      case PERIOD_M10: return(OBJ_PERIOD_M10);
      case PERIOD_M12: return(OBJ_PERIOD_M12);
      case PERIOD_M15: return(OBJ_PERIOD_M15);
      case PERIOD_M20: return(OBJ_PERIOD_M20);
      case PERIOD_M30: return(OBJ_PERIOD_M30);
      case PERIOD_H1:  return(OBJ_PERIOD_H1);
      case PERIOD_H2:  return(OBJ_PERIOD_H2);
      case PERIOD_H3:  return(OBJ_PERIOD_H3);
      case PERIOD_H4:  return(OBJ_PERIOD_H4);
      case PERIOD_H6:  return(OBJ_PERIOD_H6);
      case PERIOD_H8:  return(OBJ_PERIOD_H8);
      case PERIOD_H12: return(OBJ_PERIOD_H12);
      case PERIOD_D1:  return(OBJ_PERIOD_D1);
      case PERIOD_W1:  return(OBJ_PERIOD_W1);
      case PERIOD_MN1: return(OBJ_PERIOD_MN1);
      default:         return(OBJ_ALL_PERIODS);
     }
  }

//+------------------------------------------------------------------+
void ClearLine()
  {
   if(ObjectFind(0, OBJ_LINE) >= 0)
     {
      ObjectDelete(0, OBJ_LINE);
      ChartRedraw(0);
     }
   g_drawnTime  = 0;
   g_drawnDir   = 0;
   g_drawnPrice = 0.0;
  }

//+------------------------------------------------------------------+
void UpdateLine()
  {
   if(!IsTfEnabled(_Period))
     {
      ClearLine();
      return;
     }

   string key    = _Symbol + "_" + IntegerToString((int)_Period);
   string gvTime = GV_TIME + key;
   string gvDir  = GV_DIR  + key;

   if(!GlobalVariableCheck(gvTime) || !GlobalVariableCheck(gvDir))
     {
      ClearLine();
      return;
     }

   datetime alertTime = (datetime)GlobalVariableGet(gvTime);
   int      alertDir  = (int)MathRound(GlobalVariableGet(gvDir));
   if(alertTime <= 0 || (alertDir != 1 && alertDir != -1))
     {
      ClearLine();
      return;
     }

   int idx = iBarShift(_Symbol, _Period, alertTime, true);
   int lookback = MathMax(1, InpLookbackBars);
   int totalBars = iBars(_Symbol, _Period);
   if(idx < 0 || idx > 12 || idx + lookback - 1 >= totalBars)
     {
      ClearLine();
      return;
     }

   double price = 0.0;
   if(alertDir < 0)
     {
      int hiIdx = iHighest(_Symbol, _Period, MODE_HIGH, lookback, idx);
      if(hiIdx < 0)
         return;
      price = iHigh(_Symbol, _Period, hiIdx) + InpBufferPoints * _Point;
     }
   else
     {
      int loIdx = iLowest(_Symbol, _Period, MODE_LOW, lookback, idx);
      if(loIdx < 0)
         return;
      price = iLow(_Symbol, _Period, loIdx) - InpBufferPoints * _Point;
     }

   if(alertTime == g_drawnTime && alertDir == g_drawnDir &&
      MathAbs(price - g_drawnPrice) < _Point * 0.1 &&
      ObjectFind(0, OBJ_LINE) >= 0)
      return;

   int      span  = MathMax(1, InpBarsSpan);
   datetime endTm = alertTime + (datetime)(PeriodSeconds(_Period) * span);

   if(ObjectFind(0, OBJ_LINE) < 0)
     {
      if(!ObjectCreate(0, OBJ_LINE, OBJ_TREND, 0, alertTime, price, endTm, price))
         return;
     }
   else
     {
      ObjectMove(0, OBJ_LINE, 0, alertTime, price);
      ObjectMove(0, OBJ_LINE, 1, endTm, price);
     }

   ObjectSetInteger(0, OBJ_LINE, OBJPROP_COLOR,      alertDir < 0 ? InpSellColor : InpBuyColor);
   ObjectSetInteger(0, OBJ_LINE, OBJPROP_STYLE,      InpLineStyle);
   ObjectSetInteger(0, OBJ_LINE, OBJPROP_WIDTH,      MathMax(1, InpLineWidth));
   ObjectSetInteger(0, OBJ_LINE, OBJPROP_RAY_LEFT,   false);
   ObjectSetInteger(0, OBJ_LINE, OBJPROP_RAY_RIGHT,  false);
   ObjectSetInteger(0, OBJ_LINE, OBJPROP_BACK,       false);
   ObjectSetInteger(0, OBJ_LINE, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, OBJ_LINE, OBJPROP_SELECTED,   false);
   ObjectSetInteger(0, OBJ_LINE, OBJPROP_HIDDEN,     true);
   ObjectSetInteger(0, OBJ_LINE, OBJPROP_TIMEFRAMES, TfFlag(_Period));
   ObjectSetString(0,  OBJ_LINE, OBJPROP_TOOLTIP,
                   StringFormat("SES %d-bar %s stop: %s",
                                lookback, alertDir < 0 ? "SELL" : "BUY",
                                DoubleToString(price, _Digits)));

   g_drawnTime  = alertTime;
   g_drawnDir   = alertDir;
   g_drawnPrice = price;
   ChartRedraw(0);
  }

//+------------------------------------------------------------------+
int OnInit()
  {
   IndicatorSetString(INDICATOR_SHORTNAME, "AlertStopLine");
   ClearLine();
   EventSetTimer(1);
   UpdateLine();
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   ClearLine();
  }

//+------------------------------------------------------------------+
void OnTimer()
  {
   UpdateLine();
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
   UpdateLine();
   return(rates_total);
  }
//+------------------------------------------------------------------+
