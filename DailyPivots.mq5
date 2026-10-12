//+------------------------------------------------------------------+
//|                                                  DailyPivots.mq5  |
//|   Daily pivot points from the previous day's High/Low/Close:      |
//|     PP = (H+L+C)/3                                                |
//|     Standard : R1 = 2PP-L, S1 = 2PP-H, R2/S2 = PP+/-(H-L),        |
//|                R3/S3 = PP+/-2(H-L)                                |
//|     Fibonacci: R/S n = PP +/- (H-L) * 0.382 / 0.618 / 1.000       |
//|   Default view: today's levels only, as full-width lines. Other   |
//|   view: one segment per level per day for the last N days. Plus   |
//|   a corner label with today's bias (price above PP = bullish,     |
//|   below = bearish). Days follow the broker's server-time D1 bars. |
//|   Also draws round-number lines (00 and 50 levels) across the     |
//|   visible price range, on every timeframe; spacing sized to each  |
//|   symbol's daily range (see Include/RoundNumberStep.mqh).       |
//+------------------------------------------------------------------+
#property copyright "Galib"
#property version   "1.32"
#property indicator_chart_window
#property indicator_plots 0

enum ENUM_PIVOT_MODE
  {
   PIVOT_STANDARD  = 0,   // Standard (floor) pivots
   PIVOT_FIBONACCI = 1    // Fibonacci pivots
  };

enum ENUM_PIVOT_VIEW
  {
   VIEW_TODAY   = 0,      // Today only (full-width lines)
   VIEW_HISTORY = 1       // Last N days (one segment per day)
  };

//--- calculation
input ENUM_PIVOT_MODE   InpMode        = PIVOT_FIBONACCI;    // Pivot type
input ENUM_PIVOT_VIEW   InpView        = VIEW_TODAY;         // View
input int               InpDays        = 5;                  // Days to draw (Last N days view)
input bool              InpShowLevel3  = true;               // Show R3 / S3
//--- display
input bool              InpShowLabels  = true;               // Show level labels
input bool              InpShowPrices  = true;               // Add price to labels
input bool              InpShowBias    = true;               // Show bias label
input bool              InpShowYesterday = true;             // Show yesterday's H / L / C under the bias
input ENUM_BASE_CORNER  InpBiasCorner  = CORNER_LEFT_UPPER;  // Bias label corner
input int               InpBiasX       = 10;                 // Bias label X offset (px)
input int               InpBiasY       = 25;                 // Bias label Y offset (px)
input int               InpFontSize    = 8;                  // Font size
input color             InpPPColor     = clrGold;            // Pivot (PP) colour
input color             InpRColor      = C'240,84,84';       // Resistance colour
input color             InpSColor      = C'38,208,124';      // Support colour
input int               InpPPWidth     = 2;                  // Pivot line width
input int               InpLevelWidth  = 1;                  // R/S line width
input ENUM_LINE_STYLE   InpLevelStyle  = STYLE_DASH;         // R/S line style (width 1 only)
//--- round numbers
input bool              InpShowRound   = true;               // Show round numbers (00 / 50)
input bool              InpShowHalf    = true;               // Include the 50 levels
input double            InpRoundStep   = 0.0;                // Spacing of 00 levels in price (0 = auto)
input bool              InpRoundLabels = true;               // Price labels on round numbers
input color             InpRound00Clr  = C'0,170,255';       // 00 level colour
input color             InpRound50Clr  = C'0,110,170';       // 50 level colour
input ENUM_LINE_STYLE   InpRound00Style= STYLE_SOLID;        // 00 line style
input ENUM_LINE_STYLE   InpRound50Style= STYLE_DASH;         // 50 line style

#include <RoundNumberStep.mqh>

#define FONT  "Consolas"
#define MAX_ROUND_LINES 200

string   g_prefix   = "DPV_";
datetime g_lastDay  = 0;       // D1 open time the objects were drawn for
datetime g_lastBar  = 0;       // chart bar the today-labels were placed at
double   g_todayPP  = 0.0;
double   g_yH = 0.0, g_yL = 0.0, g_yC = 0.0;   // yesterday's quotes behind today's levels
double   g_rnLo     = 0.0;     // visible price range the round lines were drawn for
double   g_rnHi     = 0.0;
int      g_rnCount  = -1;      // lines drawn last time (logged when it changes)
double   g_rnStep   = 0.0;     // auto spacing, worked out once per trading day
datetime g_rnDay    = 0;

string   g_names[7] = {"S3", "S2", "S1", "PP", "R1", "R2", "R3"};

//+------------------------------------------------------------------+
//| Levels for one day from the prior day's H/L/C, ordered S3..R3     |
//+------------------------------------------------------------------+
void CalcLevels(const double h, const double l, const double c, double &lv[])
  {
   double pp = (h + l + c) / 3.0;
   double r  = h - l;
   if(InpMode == PIVOT_FIBONACCI)
     {
      lv[0] = pp - 1.000 * r;
      lv[1] = pp - 0.618 * r;
      lv[2] = pp - 0.382 * r;
      lv[4] = pp + 0.382 * r;
      lv[5] = pp + 0.618 * r;
      lv[6] = pp + 1.000 * r;
     }
   else
     {
      lv[2] = 2.0 * pp - h;            // S1
      lv[4] = 2.0 * pp - l;            // R1
      lv[1] = pp - r;                  // S2
      lv[5] = pp + r;                  // R2
      lv[0] = pp - 2.0 * r;            // S3
      lv[6] = pp + 2.0 * r;            // R3
     }
   lv[3] = pp;
  }

color LevelColor(const int k) { return k == 3 ? InpPPColor : (k > 3 ? InpRColor : InpSColor); }

void DrawSegment(const string name, const datetime t1, const datetime t2,
                 const double price, const int k)
  {
   bool full = InpView == VIEW_TODAY;   // full width: horizontal line with a price-axis tag
   if(ObjectFind(0, name) < 0)
     {
      if(full)
         ObjectCreate(0, name, OBJ_HLINE, 0, 0, price);
      else
         ObjectCreate(0, name, OBJ_TREND, 0, t1, price, t2, price);
     }
   ObjectSetDouble(0, name, OBJPROP_PRICE, 0, price);
   if(!full)
     {
      ObjectSetInteger(0, name, OBJPROP_TIME, 0, t1);
      ObjectSetInteger(0, name, OBJPROP_TIME, 1, t2);
      ObjectSetDouble(0, name, OBJPROP_PRICE, 1, price);
      ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT, false);
      ObjectSetInteger(0, name, OBJPROP_RAY_LEFT, false);
     }
   ObjectSetInteger(0, name, OBJPROP_COLOR, LevelColor(k));
   ObjectSetInteger(0, name, OBJPROP_WIDTH, k == 3 ? InpPPWidth : InpLevelWidth);
   ObjectSetInteger(0, name, OBJPROP_STYLE, k == 3 ? STYLE_SOLID : InpLevelStyle);
   ObjectSetInteger(0, name, OBJPROP_BACK, true);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetString(0, name, OBJPROP_TOOLTIP,
                   g_names[k] + " " + DoubleToString(price, _Digits));
  }

void DrawLabel(const string name, const datetime t, const double price, const int k)
  {
   string txt = g_names[k];
   if(InpShowPrices)
      txt += " " + DoubleToString(price, _Digits);
   if(ObjectFind(0, name) < 0)
      ObjectCreate(0, name, OBJ_TEXT, 0, t, price);
   ObjectSetInteger(0, name, OBJPROP_TIME, 0, t);
   ObjectSetDouble(0, name, OBJPROP_PRICE, 0, price);
   ObjectSetString(0, name, OBJPROP_TEXT, txt);
   ObjectSetString(0, name, OBJPROP_FONT, FONT);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, InpFontSize);
   ObjectSetInteger(0, name, OBJPROP_COLOR, LevelColor(k));
   ObjectSetInteger(0, name, OBJPROP_ANCHOR, ANCHOR_LEFT_LOWER);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
  }

//+------------------------------------------------------------------+
//| Redraw every day's levels. false = D1 history not ready yet       |
//+------------------------------------------------------------------+
bool DrawAll()
  {
   int days = InpView == VIEW_TODAY ? 1 : MathMax(1, InpDays);
   if(iBars(_Symbol, PERIOD_D1) < days + 1)
      days = iBars(_Symbol, PERIOD_D1) - 1;
   if(days < 1)
      return false;

   MqlRates d1[];
   ArraySetAsSeries(d1, true);
   if(CopyRates(_Symbol, PERIOD_D1, 0, days + 1, d1) < days + 1)
      return false;

   ObjectsDeleteAll(0, g_prefix);

   double lv[7];
   for(int d = 0; d < days; d++)
     {
      CalcLevels(d1[d + 1].high, d1[d + 1].low, d1[d + 1].close, lv);
      datetime t1 = d1[d].time;
      datetime t2 = t1 + PeriodSeconds(PERIOD_D1);
      if(d == 0)
        {
         g_todayPP = lv[3];
         g_yH = d1[1].high;
         g_yL = d1[1].low;
         g_yC = d1[1].close;
        }

      for(int k = 0; k < 7; k++)
        {
         if(!InpShowLevel3 && (k == 0 || k == 6))
            continue;
         DrawSegment(g_prefix + "L" + IntegerToString(d) + "_" + g_names[k], t1, t2, lv[k], k);
         // past days: label at the day's start; today: label tracks the live bar
         if(InpShowLabels && d > 0)
            DrawLabel(g_prefix + "T" + IntegerToString(d) + "_" + g_names[k], t1, lv[k], k);
        }
     }

   g_lastDay = d1[0].time;
   g_lastBar = 0;
   g_rnLo    = 0.0;   // the delete above also removed the round number lines
   return true;
  }

//+------------------------------------------------------------------+
//| Spacing between 00 levels: the input if set, else RN_Step (sized  |
//| to the symbol's daily range, see RoundNumberStep.mqh)             |
//+------------------------------------------------------------------+
double RoundStep()
  {
   if(InpRoundStep > 0.0)
      return InpRoundStep;
   datetime day = iTime(_Symbol, PERIOD_D1, 0);
   if(g_rnStep > 0.0 && day == g_rnDay)
      return g_rnStep;

   double        adr = 0.0;
   ENUM_RN_CLASS cls = RN_OTHER;
   double step = RN_Step(_Symbol, true, adr, cls);
   if(adr > 0.0)            // daily history missing -> provisional, try again next time
     {
      g_rnStep = step;
      g_rnDay  = day;
      PrintFormat("DailyPivots round numbers: %s, %s, avg daily range %s -> 00 every %s, 50 halfway",
                  _Symbol, RN_ClassName(cls), DoubleToString(adr, _Digits),
                  DoubleToString(step, _Digits));
     }
   return step;
  }

//+------------------------------------------------------------------+
//| Horizontal lines on every 00 (and 50) level in the visible range  |
//+------------------------------------------------------------------+
void DrawRoundNumbers()
  {
   if(!InpShowRound)
      return;
   double lo = ChartGetDouble(0, CHART_PRICE_MIN);
   double hi = ChartGetDouble(0, CHART_PRICE_MAX);
   if(hi <= lo || (lo == g_rnLo && hi == g_rnHi))
      return;
   g_rnLo = lo;
   g_rnHi = hi;

   ObjectsDeleteAll(0, g_prefix + "RN_");
   double step = RoundStep();
   if(step <= 0.0)
      return;
   // zoomed far out: drop the 50s first, then everything, to avoid clutter
   bool   half = InpShowHalf && (hi - lo) / (step / 2.0) <= MAX_ROUND_LINES;
   double s    = half ? step / 2.0 : step;
   int    count = 0;
   if((hi - lo) / s <= MAX_ROUND_LINES)
     {
      datetime tLabel = iTime(_Symbol, _Period, 0) + PeriodSeconds() * 2;
      long first = (long)MathCeil(lo / s - 1e-9);
      long last  = (long)MathFloor(hi / s + 1e-9);
      for(long n = first; n <= last; n++)
        {
         double price = NormalizeDouble(n * s, _Digits);
         bool   major = !half || n % 2 == 0;
         color  clr   = major ? InpRound00Clr : InpRound50Clr;
         string name  = g_prefix + "RN_" + IntegerToString(n);
         ObjectCreate(0, name, OBJ_HLINE, 0, 0, price);
         ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
         ObjectSetInteger(0, name, OBJPROP_STYLE, major ? InpRound00Style : InpRound50Style);
         ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
         ObjectSetInteger(0, name, OBJPROP_BACK, false);
         ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
         ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
         ObjectSetString(0, name, OBJPROP_TOOLTIP,
                         (major ? "Round 00  " : "Round 50  ") + DoubleToString(price, _Digits));
         if(InpRoundLabels)
           {
            string lbl = name + "_T";
            ObjectCreate(0, lbl, OBJ_TEXT, 0, tLabel, price);
            ObjectSetString(0, lbl, OBJPROP_TEXT, DoubleToString(price, _Digits));
            ObjectSetString(0, lbl, OBJPROP_FONT, FONT);
            ObjectSetInteger(0, lbl, OBJPROP_FONTSIZE, InpFontSize);
            ObjectSetInteger(0, lbl, OBJPROP_COLOR, clr);
            ObjectSetInteger(0, lbl, OBJPROP_ANCHOR, ANCHOR_LEFT_UPPER);
            ObjectSetInteger(0, lbl, OBJPROP_SELECTABLE, false);
            ObjectSetInteger(0, lbl, OBJPROP_HIDDEN, true);
           }
         count++;
        }
     }
   if(count != g_rnCount)
     {
      PrintFormat("DailyPivots round numbers: step %s, visible %s - %s, %d line(s)",
                  DoubleToString(step, _Digits), DoubleToString(lo, _Digits),
                  DoubleToString(hi, _Digits), count);
      g_rnCount = count;
     }
  }

//+------------------------------------------------------------------+
//| Today's labels sit just right of the newest bar                   |
//+------------------------------------------------------------------+
void PlaceTodayLabels(const datetime barTime)
  {
   if(!InpShowLabels)
      return;
   for(int k = 0; k < 7; k++)
     {
      if(!InpShowLevel3 && (k == 0 || k == 6))
         continue;
      string seg = g_prefix + "L0_" + g_names[k];
      if(ObjectFind(0, seg) < 0)
         continue;
      double price = ObjectGetDouble(0, seg, OBJPROP_PRICE, 0);
      DrawLabel(g_prefix + "T0_" + g_names[k], barTime + PeriodSeconds() * 2, price, k);
     }
  }

//+------------------------------------------------------------------+
//| One row of the corner block; rows stack away from the corner      |
//+------------------------------------------------------------------+
void InfoLine(const int row, const string txt, const color clr)
  {
   string name  = g_prefix + "Info" + IntegerToString(row);
   int    lineH = (int)MathRound((InpFontSize + 2) * 2.0);
   if(ObjectFind(0, name) < 0)
      ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_CORNER, InpBiasCorner);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR,
                    InpBiasCorner == CORNER_LEFT_UPPER  ? ANCHOR_LEFT_UPPER  :
                    InpBiasCorner == CORNER_RIGHT_UPPER ? ANCHOR_RIGHT_UPPER :
                    InpBiasCorner == CORNER_LEFT_LOWER  ? ANCHOR_LEFT_LOWER  : ANCHOR_RIGHT_LOWER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, InpBiasX);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, InpBiasY + row * lineH);
   ObjectSetString(0, name, OBJPROP_TEXT, txt);
   ObjectSetString(0, name, OBJPROP_FONT, FONT);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, InpFontSize + 2);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
  }

//+------------------------------------------------------------------+
//| Corner block: today's bias, then yesterday's H / L / C. In the    |
//| bottom corners the order flips so the bias stays on top.          |
//+------------------------------------------------------------------+
void UpdateInfo(const double price)
  {
   if(g_todayPP <= 0.0)
      return;
   bool lower = InpBiasCorner == CORNER_LEFT_LOWER || InpBiasCorner == CORNER_RIGHT_LOWER;
   int  rows  = (InpShowBias ? 1 : 0) + (InpShowYesterday ? 1 : 0);
   int  row   = 0;
   if(InpShowBias)
     {
      bool bull = price > g_todayPP;
      bool flat = price == g_todayPP;
      InfoLine(lower ? rows - 1 - row : row,
               StringFormat("Daily bias: %s  (%s PP %s)",
                            flat ? "NEUTRAL" : (bull ? "BULLISH" : "BEARISH"),
                            flat ? "at" : (bull ? "above" : "below"),
                            DoubleToString(g_todayPP, _Digits)),
               flat ? InpPPColor : (bull ? InpSColor : InpRColor));
      row++;
     }
   if(InpShowYesterday)
      InfoLine(lower ? rows - 1 - row : row,
               StringFormat("Yesterday  H %s  L %s  C %s",
                            DoubleToString(g_yH, _Digits), DoubleToString(g_yL, _Digits),
                            DoubleToString(g_yC, _Digits)),
               C'190,195,208');
  }

//+------------------------------------------------------------------+
int OnInit()
  {
   IndicatorSetString(INDICATOR_SHORTNAME,
                      InpMode == PIVOT_FIBONACCI ? "Daily Pivots (Fib)" : "Daily Pivots");
   g_lastDay = 0;
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason)
  {
   ObjectsDeleteAll(0, g_prefix);
   ChartRedraw();
  }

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
   if(rates_total < 1)
      return rates_total;
   if(PeriodSeconds() >= PeriodSeconds(PERIOD_D1))
     {
      DrawRoundNumbers();   // pivots are only meaningful intraday; round numbers everywhere
      ChartRedraw();
      return rates_total;
     }

   // new trading day, first run, or objects removed by the user -> full redraw
   if(iTime(_Symbol, PERIOD_D1, 0) != g_lastDay || prev_calculated == 0 ||
      ObjectFind(0, g_prefix + "L0_PP") < 0)
     {
      if(!DrawAll())
         return 0;          // D1 history still loading; retry on the next tick
     }

   datetime lastBar = time[rates_total - 1];
   if(lastBar != g_lastBar)
     {
      PlaceTodayLabels(lastBar);
      g_lastBar = lastBar;
      g_rnLo    = 0.0;      // move round number labels along with the new bar
     }

   UpdateInfo(close[rates_total - 1]);
   DrawRoundNumbers();
   ChartRedraw();
   return rates_total;
  }

//--- scrolling / zooming changes the visible price range
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      DrawRoundNumbers();
      ChartRedraw();
     }
  }
//+------------------------------------------------------------------+
