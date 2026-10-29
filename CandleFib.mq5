//+------------------------------------------------------------------+
//|                                                    CandleFib.mq5 |
//|  Fibonacci levels on one candle, wick to wick, with one key:     |
//|  hover the mouse over a candle and press F. F on the same candle |
//|  removes them, F on another candle moves them there, Shift+F     |
//|  removes them from anywhere.                                     |
//+------------------------------------------------------------------+
#property copyright "CandleFib"
#property version   "1.00"
#property description "Hover the mouse over a candle and press F: Fibonacci levels from its high to its low. F on it again removes them, Shift+F removes them from anywhere."
#property indicator_chart_window
#property indicator_plots 0

input string          InpKey        = "F";         // Key (Shift + key removes the fib)
input string          InpLevels     = "0,23.6,38.2,50,61.8,78.6,100,138.2,161.8"; // Levels (%)
input int             InpBarsRight  = 10;          // Level lines run this many bars right of the candle
input bool            InpRayRight   = false;       // Run the level lines to the chart's right edge instead
input color           InpLevelColor = clrYellow;   // Level color
input ENUM_LINE_STYLE InpLevelStyle = STYLE_SOLID; // Level style
input int             InpLevelWidth = 1;           // Level width
input color           InpLineColor  = clrRed;      // Line between the high and the low
input bool            InpLowerTfToo = true;        // Also show it on lower timeframes
input bool            InpReverse    = false;       // Reverse: 0 at the close end

// Object name: PREFIX + timeframe + "_" + candle open time
const string PREFIX = "CFIB_";

// OBJ_PERIOD_* flag of each timeframe
const ENUM_TIMEFRAMES TFS[21] =
  {
   PERIOD_M1, PERIOD_M2, PERIOD_M3, PERIOD_M4, PERIOD_M5, PERIOD_M6, PERIOD_M10,
   PERIOD_M12, PERIOD_M15, PERIOD_M20, PERIOD_M30, PERIOD_H1, PERIOD_H2, PERIOD_H3,
   PERIOD_H4, PERIOD_H6, PERIOD_H8, PERIOD_H12, PERIOD_D1, PERIOD_W1, PERIOD_MN1
  };
const int TF_FLAGS[21] =
  {
   OBJ_PERIOD_M1, OBJ_PERIOD_M2, OBJ_PERIOD_M3, OBJ_PERIOD_M4, OBJ_PERIOD_M5, OBJ_PERIOD_M6, OBJ_PERIOD_M10,
   OBJ_PERIOD_M12, OBJ_PERIOD_M15, OBJ_PERIOD_M20, OBJ_PERIOD_M30, OBJ_PERIOD_H1, OBJ_PERIOD_H2, OBJ_PERIOD_H3,
   OBJ_PERIOD_H4, OBJ_PERIOD_H6, OBJ_PERIOD_H8, OBJ_PERIOD_H12, OBJ_PERIOD_D1, OBJ_PERIOD_W1, OBJ_PERIOD_MN1
  };

double g_levels[];
string g_key     = "F";
int    g_keyCode = 'F';
long   g_origMouseMove;
int    g_mouseX  = -1;
int    g_mouseY  = -1;
bool   g_editing = false;   // an edit box is being typed in

//+------------------------------------------------------------------+
int OnInit()
  {
   IndicatorSetString(INDICATOR_SHORTNAME, "CandleFib");

   g_key = InpKey;
   StringTrimLeft(g_key);
   StringTrimRight(g_key);
   StringToUpper(g_key);
   g_keyCode = (StringLen(g_key) == 1) ? StringGetCharacter(g_key, 0) : 0;
   if(!((g_keyCode >= 'A' && g_keyCode <= 'Z') || (g_keyCode >= '0' && g_keyCode <= '9')))
     {
      Print("CandleFib: the key must be one letter or digit");
      return(INIT_PARAMETERS_INCORRECT);
     }

   string parts[];
   int    n = StringSplit(InpLevels, ',', parts);
   ArrayResize(g_levels, 0);
   for(int i = 0; i < n; i++)
     {
      string s = parts[i];
      StringTrimLeft(s);
      StringTrimRight(s);
      if(s == "")
         continue;
      int k = ArraySize(g_levels);
      ArrayResize(g_levels, k + 1);
      g_levels[k] = StringToDouble(s);
     }
   if(ArraySize(g_levels) == 0)
     {
      Print("CandleFib: no levels given");
      return(INIT_PARAMETERS_INCORRECT);
     }

   // mouse position for the key press
   g_origMouseMove = ChartGetInteger(0, CHART_EVENT_MOUSE_MOVE);
   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, true);

   // a fib from before (timeframe change, new inputs) takes the current style;
   // its anchors stay where they are
   ENUM_TIMEFRAMES tf = PERIOD_CURRENT;
   datetime        t  = 0;
   string          name = FindFib(tf, t);
   if(name != "")
     {
      StyleFib(name, tf, t);
      ChartRedraw();
     }
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, g_origMouseMove);
   // the fib goes with the indicator; a timeframe change or new inputs keep it
   if(reason == REASON_REMOVE)
     {
      ObjectsDeleteAll(0, PREFIX);
      ChartRedraw();
     }
  }

//+------------------------------------------------------------------+
int OnCalculate(const int rates_total, const int prev_calculated,
                const datetime &time[], const double &open[],
                const double &high[], const double &low[],
                const double &close[], const long &tick_volume[],
                const long &volume[], const int &spread[])
  {
   FollowLiveCandle();
   return(rates_total);
  }

//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   if(id == CHARTEVENT_MOUSE_MOVE)
     {
      g_mouseX = (int)lparam;
      g_mouseY = (int)dparam;
     }
   // typing in an edit box (DailyPivots' box, QuickLot Panel's fields) must not draw fibs
   else if(id == CHARTEVENT_OBJECT_CLICK)
      g_editing = (ObjectGetInteger(0, sparam, OBJPROP_TYPE) == OBJ_EDIT && !ObjectGetInteger(0, sparam, OBJPROP_READONLY));
   else if(id == CHARTEVENT_OBJECT_ENDEDIT)
      g_editing = false;
   else if(id == CHARTEVENT_KEYDOWN && lparam == g_keyCode && !g_editing)
      OnKey();
  }

//+------------------------------------------------------------------+
//| F: fib on the hovered candle, or off if it already has it.       |
//| Shift+F: fib off.                                                |
//+------------------------------------------------------------------+
void OnKey()
  {
   if(TerminalInfoInteger(TERMINAL_KEYSTATE_SHIFT) < 0)
      ObjectsDeleteAll(0, PREFIX);
   else
     {
      datetime t = 0;
      if(!HoveredCandle(t))
         return;
      string name = FibName(_Period, t);
      if(ObjectFind(0, name) >= 0)
         ObjectDelete(0, name);
      else
         DrawFib(_Period, t);
     }
   ChartRedraw();
  }

//+------------------------------------------------------------------+
//| Open time of the candle under the mouse: the bar whose centre is |
//| nearest the mouse's x, at any height. False off the main window  |
//| or out past the last candle.                                     |
//+------------------------------------------------------------------+
bool HoveredCandle(datetime &t)
  {
   int      sub;
   datetime mouseTime;
   double   price;
   if(g_mouseX < 0 || !ChartXYToTimePrice(0, g_mouseX, g_mouseY, sub, mouseTime, price) || sub != 0)
      return(false);
   int shift = iBarShift(_Symbol, _Period, mouseTime, false);
   if(shift < 0)
      return(false);

   // the bar MT5 gives may be the neighbour when the mouse is near a candle's edge
   int best = -1, bestDist = 0, gap = 0, prevX = INT_MIN;
   for(int s = MathMax(shift - 1, 0); s <= shift + 1; s++)
     {
      datetime barTime = iTime(_Symbol, _Period, s);
      int      x, y;
      if(barTime == 0 || !ChartTimePriceToXY(0, 0, barTime, price, x, y))
         continue;
      if(prevX != INT_MIN)
         gap = MathAbs(prevX - x);
      prevX = x;
      int d = MathAbs(x - g_mouseX);
      if(best < 0 || d < bestDist)
        {
         best     = s;
         bestDist = d;
        }
     }
   if(best < 0 || (gap > 0 && bestDist > gap))
      return(false);
   t = iTime(_Symbol, _Period, best);
   return(t > 0);
  }

//+------------------------------------------------------------------+
//| Prices of the 0 and 100 levels: the candle's high and low, 0 at  |
//| the open end so the extensions run the way the candle closed     |
//| (bearish: 0 at the high, 161.8 below the low). False if the      |
//| candle isn't loaded or has no range.                             |
//+------------------------------------------------------------------+
bool FibPrices(const ENUM_TIMEFRAMES tf, const datetime t, double &p100, double &p0)
  {
   int shift = iBarShift(_Symbol, tf, t, true);
   if(shift < 0)
      return(false);
   double hi = iHigh(_Symbol, tf, shift);
   double lo = iLow(_Symbol, tf, shift);
   if(hi <= lo)
      return(false);
   bool bear = (iClose(_Symbol, tf, shift) < iOpen(_Symbol, tf, shift));
   if(InpReverse)
      bear = !bear;
   p0   = bear ? hi : lo;
   p100 = bear ? lo : hi;
   return(true);
  }

//+------------------------------------------------------------------+
//| Draws the fib on candle t of timeframe tf, replacing any other.  |
//| MT5 puts level 100 at the first anchor and 0 at the second.      |
//+------------------------------------------------------------------+
bool DrawFib(const ENUM_TIMEFRAMES tf, const datetime t)
  {
   double p100, p0;
   if(!FibPrices(tf, t, p100, p0))
      return(false);
   ObjectsDeleteAll(0, PREFIX);   // one fib at a time
   string name = FibName(tf, t);
   if(!ObjectCreate(0, name, OBJ_FIBO, 0, t, p100, EndTime(tf, t), p0))
      return(false);
   StyleFib(name, tf, t);
   return(true);
  }

//+------------------------------------------------------------------+
//| Moves the fib with its candle while that candle is still forming |
//+------------------------------------------------------------------+
void FollowLiveCandle()
  {
   ENUM_TIMEFRAMES tf = PERIOD_CURRENT;
   datetime        t  = 0;
   string          name = FindFib(tf, t);
   if(name == "" || iTime(_Symbol, tf, 0) != t)
      return;
   double p100, p0;
   if(!FibPrices(tf, t, p100, p0))
      return;
   if(p100 == ObjectGetDouble(0, name, OBJPROP_PRICE, 0) && p0 == ObjectGetDouble(0, name, OBJPROP_PRICE, 1))
      return;
   ObjectMove(0, name, 0, t, p100);
   ObjectMove(0, name, 1, EndTime(tf, t), p0);
   ChartRedraw();
  }

//+------------------------------------------------------------------+
void StyleFib(const string name, const ENUM_TIMEFRAMES tf, const datetime t)
  {
   ObjectSetInteger(0, name, OBJPROP_COLOR, InpLineColor);
   ObjectSetInteger(0, name, OBJPROP_STYLE, STYLE_DASH);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
   ObjectSetInteger(0, name, OBJPROP_RAY_LEFT, false);
   ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT, InpRayRight);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, true);
   ObjectSetInteger(0, name, OBJPROP_SELECTED, false);
   ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, TfFlags(tf));
   ObjectSetString(0, name, OBJPROP_TOOLTIP,
                   "CandleFib: " + TfName(tf) + " " + TimeToString(t, TIME_DATE | TIME_MINUTES) +
                   ". " + g_key + " on the candle or Shift+" + g_key + " removes it.");

   int n = ArraySize(g_levels);
   ObjectSetInteger(0, name, OBJPROP_LEVELS, n);
   for(int i = 0; i < n; i++)
     {
      ObjectSetDouble(0, name, OBJPROP_LEVELVALUE, i, g_levels[i] / 100.0);
      ObjectSetString(0, name, OBJPROP_LEVELTEXT, i, "%$ " + DoubleToString(g_levels[i], 1));   // "0.83008 23.6"
      ObjectSetInteger(0, name, OBJPROP_LEVELCOLOR, i, InpLevelColor);
      ObjectSetInteger(0, name, OBJPROP_LEVELSTYLE, i, InpLevelStyle);
      ObjectSetInteger(0, name, OBJPROP_LEVELWIDTH, i, InpLevelWidth);
     }
  }

//+------------------------------------------------------------------+
//| The fib on the chart and its candle; "" if there is none         |
//+------------------------------------------------------------------+
string FindFib(ENUM_TIMEFRAMES &tf, datetime &t)
  {
   for(int i = ObjectsTotal(0, 0, OBJ_FIBO) - 1; i >= 0; i--)
     {
      string name = ObjectName(0, i, 0, OBJ_FIBO);
      string parts[];
      if(StringFind(name, PREFIX) != 0 || StringSplit(name, '_', parts) != 3)
         continue;
      tf = (ENUM_TIMEFRAMES)StringToInteger(parts[1]);
      t  = (datetime)StringToInteger(parts[2]);
      return(name);
     }
   return("");
  }

//+------------------------------------------------------------------+
string FibName(const ENUM_TIMEFRAMES tf, const datetime t)
  {
   return(PREFIX + IntegerToString((int)tf) + "_" + IntegerToString((long)t));
  }

//+------------------------------------------------------------------+
//| Where the level lines end: InpBarsRight bars after the candle    |
//+------------------------------------------------------------------+
datetime EndTime(const ENUM_TIMEFRAMES tf, const datetime t)
  {
   int bars = (InpBarsRight < 1) ? 1 : InpBarsRight;
   return(t + bars * PeriodSeconds(tf));
  }

//+------------------------------------------------------------------+
//| The candle's timeframe, and the lower ones if InpLowerTfToo      |
//+------------------------------------------------------------------+
int TfFlags(const ENUM_TIMEFRAMES tf)
  {
   int flags = 0;
   int secs  = PeriodSeconds(tf);
   for(int i = 0; i < ArraySize(TFS); i++)
      if(TFS[i] == tf || (InpLowerTfToo && PeriodSeconds(TFS[i]) < secs))
         flags |= TF_FLAGS[i];
   return(flags);
  }

//+------------------------------------------------------------------+
string TfName(const ENUM_TIMEFRAMES tf)
  {
   string s = EnumToString(tf);   // "PERIOD_H1"
   StringReplace(s, "PERIOD_", "");
   return(s);
  }
//+------------------------------------------------------------------+
