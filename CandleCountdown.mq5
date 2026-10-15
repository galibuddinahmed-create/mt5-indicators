//+------------------------------------------------------------------+
//|                                              CandleCountdown.mq5 |
//|  Shows the time left until the current candle closes.            |
//|  Updates every second from a timer, so it keeps counting even    |
//|  when no ticks arrive.                                           |
//+------------------------------------------------------------------+
#property copyright "Candle Countdown"
#property version   "1.00"
#property description "Countdown to the close of the current candle, drawn next to price and/or in a chart corner."
#property indicator_chart_window
#property indicator_plots 0

enum ENUM_CD_DISPLAY
  {
   CD_NEXT_TO_CANDLE = 0, // Next to the current candle
   CD_CORNER         = 1, // In a chart corner
   CD_BOTH           = 2  // Both
  };

input ENUM_CD_DISPLAY  InpDisplay      = CD_NEXT_TO_CANDLE;   // Where to show the countdown
input ENUM_BASE_CORNER InpCorner       = CORNER_RIGHT_LOWER;  // Corner (corner mode)
input int              InpCornerX      = 10;                  // Corner X offset (px)
input int              InpCornerY      = 20;                  // Corner Y offset (px)
input int              InpCandleOffset = 25;                  // Gap right of the candle (px)
input string           InpFont         = "Consolas";          // Font
input int              InpFontSize     = 10;                  // Font size
input color            InpColor        = clrSilver;           // Normal color
input int              InpWarnSeconds  = 30;                  // Warning when this many seconds left (0 = off)
input color            InpWarnColor    = clrOrangeRed;        // Warning color
input bool             InpShowPrefix   = false;               // Prefix with timeframe (e.g. "H1 ")
input bool             InpSoundAlert   = false;               // Play a sound at the warning time
input string           InpSoundFile    = "alert.wav";         // Sound file

const string PFX        = "CandleCD_";
const string OBJ_CANDLE = "CandleCD_candle";
const string OBJ_CORNER = "CandleCD_corner";

datetime g_alertedBar = 0;

//+------------------------------------------------------------------+
int OnInit()
  {
   IndicatorSetString(INDICATOR_SHORTNAME, "CandleCountdown");
   EventSetTimer(1);
   Update();
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   ObjectsDeleteAll(0, PFX);
   ChartRedraw();
  }

//+------------------------------------------------------------------+
int OnCalculate(const int rates_total, const int prev_calculated,
                const datetime &time[], const double &open[],
                const double &high[], const double &low[],
                const double &close[], const long &tick_volume[],
                const long &volume[], const int &spread[])
  {
   Update();
   return(rates_total);
  }

//+------------------------------------------------------------------+
void OnTimer()
  {
   Update();
  }

//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   // Re-position the label when the chart is scrolled, zoomed or resized
   if(id == CHARTEVENT_CHART_CHANGE)
      Update();
  }

//+------------------------------------------------------------------+
//| Close time of the bar that opened at barOpen                     |
//+------------------------------------------------------------------+
datetime BarCloseTime(const datetime barOpen)
  {
   if(_Period == PERIOD_MN1)
     {
      // Months are not a fixed length: close = first day of next month
      MqlDateTime t;
      TimeToStruct(barOpen, t);
      t.mon++;
      if(t.mon > 12) { t.mon = 1; t.year++; }
      t.day = 1; t.hour = 0; t.min = 0; t.sec = 0;
      return(StructToTime(t));
     }
   return(barOpen + PeriodSeconds(_Period));
  }

//+------------------------------------------------------------------+
string FormatRemaining(long secs)
  {
   long d = secs / 86400; secs %= 86400;
   long h = secs / 3600;  secs %= 3600;
   long m = secs / 60;
   long s = secs % 60;

   if(d > 0)
      return(StringFormat("%dd %02d:%02d:%02d", d, h, m, s));
   if(h > 0)
      return(StringFormat("%d:%02d:%02d", h, m, s));
   return(StringFormat("%02d:%02d", m, s));
  }

//+------------------------------------------------------------------+
string TfName()
  {
   string tf = EnumToString((ENUM_TIMEFRAMES)_Period); // "PERIOD_H1"
   StringReplace(tf, "PERIOD_", "");
   return(tf);
  }

//+------------------------------------------------------------------+
void EnsureLabel(const string name, const ENUM_BASE_CORNER corner, const ENUM_ANCHOR_POINT anchor)
  {
   if(ObjectFind(0, name) < 0)
     {
      ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
     }
   ObjectSetInteger(0, name, OBJPROP_CORNER, corner);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR, anchor);
   ObjectSetString(0, name, OBJPROP_FONT, InpFont);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, InpFontSize);
  }

//+------------------------------------------------------------------+
void Update()
  {
   datetime barOpen = iTime(_Symbol, _Period, 0);
   if(barOpen == 0)
      return; // history not ready yet

   datetime now    = TimeTradeServer();
   long     remain = (long)(BarCloseTime(barOpen) - now);

   string text;
   bool   warn = false;
   if(remain <= 0)
      text = "Waiting for tick"; // bar time is up but the next bar has not started (market closed / no ticks)
   else
     {
      text = FormatRemaining(remain);
      warn = (InpWarnSeconds > 0 && remain <= InpWarnSeconds);
     }
   if(InpShowPrefix)
      text = TfName() + " " + text;

   color clr = warn ? InpWarnColor : InpColor;

   if(warn && InpSoundAlert && g_alertedBar != barOpen)
     {
      g_alertedBar = barOpen;
      PlaySound(InpSoundFile);
     }

   // --- label next to the current candle, at the current bid
   if(InpDisplay == CD_NEXT_TO_CANDLE || InpDisplay == CD_BOTH)
     {
      int    x, y;
      double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      if(bid <= 0)
         bid = iClose(_Symbol, _Period, 0);

      if(ChartTimePriceToXY(0, 0, barOpen, bid, x, y))
        {
         EnsureLabel(OBJ_CANDLE, CORNER_LEFT_UPPER, ANCHOR_LEFT);
         ObjectSetInteger(0, OBJ_CANDLE, OBJPROP_XDISTANCE, x + InpCandleOffset);
         ObjectSetInteger(0, OBJ_CANDLE, OBJPROP_YDISTANCE, y);
         ObjectSetString(0, OBJ_CANDLE, OBJPROP_TEXT, text);
         ObjectSetInteger(0, OBJ_CANDLE, OBJPROP_COLOR, clr);
        }
     }
   else
      ObjectDelete(0, OBJ_CANDLE);

   // --- fixed label in a chart corner
   if(InpDisplay == CD_CORNER || InpDisplay == CD_BOTH)
     {
      ENUM_ANCHOR_POINT anchor = ANCHOR_LEFT_UPPER;
      switch(InpCorner)
        {
         case CORNER_LEFT_UPPER:  anchor = ANCHOR_LEFT_UPPER;  break;
         case CORNER_RIGHT_UPPER: anchor = ANCHOR_RIGHT_UPPER; break;
         case CORNER_LEFT_LOWER:  anchor = ANCHOR_LEFT_LOWER;  break;
         case CORNER_RIGHT_LOWER: anchor = ANCHOR_RIGHT_LOWER; break;
        }
      EnsureLabel(OBJ_CORNER, InpCorner, anchor);
      ObjectSetInteger(0, OBJ_CORNER, OBJPROP_XDISTANCE, InpCornerX);
      ObjectSetInteger(0, OBJ_CORNER, OBJPROP_YDISTANCE, InpCornerY);
      ObjectSetString(0, OBJ_CORNER, OBJPROP_TEXT, text);
      ObjectSetInteger(0, OBJ_CORNER, OBJPROP_COLOR, clr);
     }
   else
      ObjectDelete(0, OBJ_CORNER);

   ChartRedraw();
  }
//+------------------------------------------------------------------+
