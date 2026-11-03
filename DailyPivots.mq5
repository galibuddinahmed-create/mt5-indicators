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
//|   visible price range, on every timeframe. The distance between   |
//|   lines can be typed per instrument in the "Round lines every"    |
//|   box (saved in Common\Files\DailyPivots_RoundLines.csv, shared   |
//|   by every chart and terminal); otherwise it is sized to the      |
//|   symbol's daily range (see Include/RoundNumberStep.mqh).         |
//+------------------------------------------------------------------+
#property copyright "Galib"
#property version   "1.43"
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
input double            InpRoundDist   = 0.0;                // Distance between round lines, this chart only (0 = per instrument / auto)
input bool              InpRoundBox    = true;               // Show the "Round lines every" box
input bool              InpCloseButton = true;               // Show the "Close chart" button
input bool              InpRoundLabels = true;               // Price labels on round numbers
input color             InpRound00Clr  = C'0,170,255';       // 00 level colour
input color             InpRound50Clr  = C'0,110,170';       // 50 level colour
input ENUM_LINE_STYLE   InpRound00Style= STYLE_SOLID;        // 00 line style
input ENUM_LINE_STYLE   InpRound50Style= STYLE_DASH;         // 50 line style

#include <RoundNumberStep.mqh>

#define FONT  "Consolas"
#define MAX_ROUND_LINES 200
#define CONTROL_ZORDER  1000   // box and button get clicks before lines (all lines are 0)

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

//--- per-instrument round-line distances, shared by every chart and every terminal
//    (MetaQuotes\Terminal\Common\Files). Lines: symbol,distance
#define USER_FILE  "DailyPivots_RoundLines.csv"
string   g_usrSym[];
double   g_usrDist[];
datetime g_usrModified = 0;    // file's modify time when last read
string   g_boxPrefix   = "DPVB_";   // separate prefix: DrawAll() must not delete the box
string   g_boxValue    = "";   // what the box last showed, so typing isn't overwritten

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
//| Deletes the objects named <start><n>... whose number n is outside |
//| lo..hi (lo > hi deletes them all)                                 |
//+------------------------------------------------------------------+
void DeleteOutside(const string start, const long lo, const long hi)
  {
   int len = StringLen(start);
   for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
     {
      string name = ObjectName(0, i, -1, -1);
      if(StringFind(name, start) != 0)
         continue;
      string id = StringSubstr(name, len);
      int    u  = StringFind(id, "_");
      if(u >= 0)
         id = StringSubstr(id, 0, u);
      long n = StringToInteger(id);
      if(n < lo || n > hi)
         ObjectDelete(0, name);
     }
  }

//+------------------------------------------------------------------+
//| Redraw every day's levels. false = D1 history not ready yet.      |
//| Objects are updated in place, never deleted and recreated, so the |
//| chart doesn't flicker (1.43).                                     |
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

   // days that are no longer drawn
   DeleteOutside(g_prefix + "L", 0, days - 1);
   DeleteOutside(g_prefix + "T", 0, days - 1);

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
   g_rnLo    = 0.0;   // the round lines may have gone with DPV_L0_PP (user or template swap)
   return true;
  }

//+------------------------------------------------------------------+
//| Per-instrument distances file (Common\Files, all terminals)       |
//+------------------------------------------------------------------+
void LoadUserDistances()
  {
   ArrayResize(g_usrSym, 0);
   ArrayResize(g_usrDist, 0);
   g_usrModified = 0;
   if(!FileIsExist(USER_FILE, FILE_COMMON))
      return;
   g_usrModified = (datetime)FileGetInteger(USER_FILE, FILE_MODIFY_DATE, true);
   int fh = FileOpen(USER_FILE, FILE_READ | FILE_CSV | FILE_ANSI | FILE_COMMON | FILE_SHARE_READ | FILE_SHARE_WRITE, ',');
   if(fh == INVALID_HANDLE)
      return;
   while(!FileIsEnding(fh))
     {
      string sym  = FileReadString(fh);
      string dist = FileIsLineEnding(fh) ? "" : FileReadString(fh);
      while(!FileIsLineEnding(fh) && !FileIsEnding(fh))   // ignore extra columns
         FileReadString(fh);
      StringTrimLeft(sym);
      StringTrimRight(sym);
      double d = StringToDouble(dist);
      if(sym == "" || d <= 0.0)                        // header, blank or bad line
         continue;
      int n = ArraySize(g_usrSym);
      ArrayResize(g_usrSym, n + 1);
      ArrayResize(g_usrDist, n + 1);
      g_usrSym[n]  = sym;
      g_usrDist[n] = d;
     }
   FileClose(fh);
  }

double UserDistance(const string sym)
  {
   for(int i = 0; i < ArraySize(g_usrSym); i++)
      if(g_usrSym[i] == sym)
         return g_usrDist[i];
   return 0.0;
  }

//--- set (d > 0) or clear (d = 0) this symbol's distance; re-reads first so
//    values saved meanwhile from other charts / terminals are kept
bool SaveUserDistance(const string sym, const double d)
  {
   LoadUserDistances();
   int idx = -1;
   for(int i = 0; i < ArraySize(g_usrSym); i++)
      if(g_usrSym[i] == sym)
         idx = i;
   if(d > 0.0)
     {
      if(idx < 0)
        {
         idx = ArraySize(g_usrSym);
         ArrayResize(g_usrSym, idx + 1);
         ArrayResize(g_usrDist, idx + 1);
         g_usrSym[idx] = sym;
        }
      g_usrDist[idx] = d;
     }
   else if(idx >= 0)
     {
      int last = ArraySize(g_usrSym) - 1;
      g_usrSym[idx]  = g_usrSym[last];
      g_usrDist[idx] = g_usrDist[last];
      ArrayResize(g_usrSym, last);
      ArrayResize(g_usrDist, last);
     }

   int fh = FileOpen(USER_FILE, FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_COMMON, ',');
   if(fh == INVALID_HANDLE)
     {
      PrintFormat("DailyPivots: cannot save %s (error %d)", USER_FILE, GetLastError());
      return false;
     }
   FileWrite(fh, "symbol", "distance between round lines");
   // alphabetical, so the file is easy to edit by hand
   int n = ArraySize(g_usrSym);
   for(int i = 0; i < n; i++)
     {
      int best = -1;
      for(int j = 0; j < n; j++)
        {
         if(g_usrSym[j] == "")
            continue;
         if(best < 0 || StringCompare(g_usrSym[j], g_usrSym[best], false) < 0)
            best = j;
        }
      FileWrite(fh, g_usrSym[best], FormatDist(g_usrDist[best]));
      g_usrSym[best] = "";   // mark written (reloaded below)
     }
   FileClose(fh);
   LoadUserDistances();
   return true;
  }

//--- price without trailing zeros: 500, 0.005, 1.5
string FormatDist(const double d)
  {
   string s = DoubleToString(d, 8);
   if(StringFind(s, ".") >= 0)
     {
      while(StringLen(s) > 0 && StringGetCharacter(s, StringLen(s) - 1) == '0')
         s = StringSubstr(s, 0, StringLen(s) - 1);
      if(StringLen(s) > 0 && StringGetCharacter(s, StringLen(s) - 1) == '.')
         s = StringSubstr(s, 0, StringLen(s) - 1);
     }
   return s;
  }

//--- lines are drawn every `distance`; with 50s on, every other one is a 00
double DistToStep(const double d) { return InpShowHalf ? 2.0 * d : d; }
double StepToDist(const double s) { return InpShowHalf ? s / 2.0 : s; }

//+------------------------------------------------------------------+
//| Spacing between 00 levels, first that applies:                    |
//|   1. this chart's input  2. the instrument's saved distance       |
//|   3. RN_Step, sized to the daily range (RoundNumberStep.mqh)      |
//+------------------------------------------------------------------+
double RoundStep()
  {
   if(InpRoundDist > 0.0)
      return DistToStep(InpRoundDist);
   double user = UserDistance(_Symbol);
   if(user > 0.0)
      return DistToStep(user);
   return AutoStep();
  }

double AutoStep()
  {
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
//| Horizontal lines on every 00 (and 50) level in the visible range. |
//| Runs on every scroll / zoom step, so lines are moved in place and |
//| only the ones that left the range are deleted (1.43: deleting and |
//| recreating them all made the chart flicker).                      |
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

   double step  = RoundStep();
   bool   half  = false;
   double s     = step;
   long   first = 1, last = 0;   // none: no spacing, or zoomed out too far
   if(step > 0.0)
     {
      // zoomed far out: drop the 50s first, then everything, to avoid clutter
      half = InpShowHalf && (hi - lo) / (step / 2.0) <= MAX_ROUND_LINES;
      s    = half ? step / 2.0 : step;
      if((hi - lo) / s <= MAX_ROUND_LINES)
        {
         first = (long)MathCeil(lo / s - 1e-9);
         last  = (long)MathFloor(hi / s + 1e-9);
        }
     }
   DeleteOutside(g_prefix + "RN_", first, last);
   if(step <= 0.0)
      return;

   int count = 0;
   if(first <= last)
     {
      datetime tLabel = iTime(_Symbol, _Period, 0) + PeriodSeconds() * 2;
      for(long n = first; n <= last; n++)
        {
         double price = NormalizeDouble(n * s, _Digits);
         bool   major = !half || n % 2 == 0;
         color  clr   = major ? InpRound00Clr : InpRound50Clr;
         string name  = g_prefix + "RN_" + IntegerToString(n);
         if(ObjectFind(0, name) < 0)
            ObjectCreate(0, name, OBJ_HLINE, 0, 0, price);
         ObjectSetDouble(0, name, OBJPROP_PRICE, 0, price);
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
            if(ObjectFind(0, lbl) < 0)
               ObjectCreate(0, lbl, OBJ_TEXT, 0, tLabel, price);
            ObjectSetInteger(0, lbl, OBJPROP_TIME, 0, tLabel);
            ObjectSetDouble(0, lbl, OBJPROP_PRICE, 0, price);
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
   int  rows  = InfoRows() + BoxRows() + ButtonRows();   // box, then the button, at the bottom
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

//--- bias / yesterday rows shown above the box (none on D1+, where pivots are off)
int InfoRows()
  {
   if(PeriodSeconds() >= PeriodSeconds(PERIOD_D1))
      return 0;
   return (InpShowBias ? 1 : 0) + (InpShowYesterday ? 1 : 0);
  }

int BoxRows()    { return InpRoundBox && InpShowRound ? 1 : 0; }
int ButtonRows() { return InpCloseButton ? 1 : 0; }

//+------------------------------------------------------------------+
//| Small "Close chart" button, the row under the distance box        |
//+------------------------------------------------------------------+
void DrawCloseButton()
  {
   string name = g_boxPrefix + "Close";
   if(!InpCloseButton || ObjectFind(0, name) >= 0)
      return;

   int  fs = InpFontSize + 1;
   uint tw = 0, th = 0;
   TextSetFont(FONT, -fs * 10);
   if(!TextGetSize("Close chart", tw, th) || tw == 0) { tw = fs * 11; th = fs * 2; }
   int btnW = (int)tw + 14, btnH = (int)th + 6;

   bool lower = InpBiasCorner == CORNER_LEFT_LOWER || InpBiasCorner == CORNER_RIGHT_LOWER;
   bool right = InpBiasCorner == CORNER_RIGHT_UPPER || InpBiasCorner == CORNER_RIGHT_LOWER;
   int  lineH = (int)MathRound((InpFontSize + 2) * 2.0);
   int  row   = lower ? 0 : InfoRows() + BoxRows();
   int  y     = InpBiasY + row * lineH;

   // a button is placed by its top-left corner in every chart corner
   ObjectCreate(0, name, OBJ_BUTTON, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_CORNER, InpBiasCorner);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, right ? InpBiasX + btnW : InpBiasX);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, lower ? y + btnH - 3 : y - 3);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, btnW);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, btnH);
   ObjectSetString(0, name, OBJPROP_TEXT, "Close chart");
   ObjectSetString(0, name, OBJPROP_FONT, FONT);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, fs);
   ObjectSetInteger(0, name, OBJPROP_COLOR, C'226,229,237');
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, C'110,40,40');
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, C'170,70,70');
   ObjectSetInteger(0, name, OBJPROP_STATE, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, CONTROL_ZORDER);   // clicks win over lines behind it
   ObjectSetString(0, name, OBJPROP_TOOLTIP, "Close this chart window");
  }

//--- chart pixel (x, y from the top-left) inside the Close chart button?
bool InCloseButton(const int x, const int y)
  {
   string name = g_boxPrefix + "Close";
   if(ObjectFind(0, name) < 0)
      return false;
   ENUM_BASE_CORNER c = (ENUM_BASE_CORNER)ObjectGetInteger(0, name, OBJPROP_CORNER);
   int xd = (int)ObjectGetInteger(0, name, OBJPROP_XDISTANCE);
   int yd = (int)ObjectGetInteger(0, name, OBJPROP_YDISTANCE);
   int w  = (int)ObjectGetInteger(0, name, OBJPROP_XSIZE);
   int h  = (int)ObjectGetInteger(0, name, OBJPROP_YSIZE);
   int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   int ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   int x0 = (c == CORNER_RIGHT_UPPER || c == CORNER_RIGHT_LOWER) ? cw - xd : xd;
   int y0 = (c == CORNER_LEFT_LOWER || c == CORNER_RIGHT_LOWER) ? ch - yd : yd;
   return x >= x0 && x < x0 + w && y >= y0 && y < y0 + h;
  }

bool g_closing = false;   // one close request is enough (object click + chart click both fire)

void OnCloseClicked()
  {
   if(g_closing)
      return;
   g_closing = true;
   string name = g_boxPrefix + "Close";
   if(!ChartClose(0))
     {
      PrintFormat("DailyPivots: couldn't close the chart (error %d)", GetLastError());
      g_closing = false;
      ObjectSetInteger(0, name, OBJPROP_STATE, false);
      ChartRedraw();
     }
  }

//+------------------------------------------------------------------+
//| "Round lines every [ 500 ] saved" row: type a distance for this   |
//| instrument, blank / auto / 0 to go back to the automatic spacing  |
//+------------------------------------------------------------------+
void DrawRoundBox(const bool force)
  {
   if(!InpRoundBox || !InpShowRound)
      return;
   string lblName = g_boxPrefix + "Label", boxName = g_boxPrefix + "Edit", srcName = g_boxPrefix + "Source";

   // value and where it comes from
   string value, source;
   color  srcClr = C'128,134,152';
   if(InpRoundDist > 0.0)
     { value = FormatDist(InpRoundDist); source = "chart input"; }
   else if(UserDistance(_Symbol) > 0.0)
     { value = FormatDist(UserDistance(_Symbol)); source = "saved"; srcClr = InpRound00Clr; }
   else
     {
      double s = AutoStep();
      value  = s > 0.0 ? FormatDist(NormalizeDouble(StepToDist(s), _Digits)) : "-";
      source = "auto";
     }
   if(!force && value == g_boxValue && ObjectFind(0, boxName) >= 0)
      return;   // unchanged: don't touch the box (the user may be typing)
   g_boxValue = value;

   // geometry, measured so it fits any font size / display scaling
   int  fs = InpFontSize + 2;
   uint lw = 0, lh = 0, bw = 0, bh = 0, sw = 0, sh = 0;
   TextSetFont(FONT, -fs * 10);
   if(!TextGetSize("Round lines every", lw, lh) || lw == 0) { lw = fs * 17; lh = fs * 2; }
   TextGetSize("000000.000", bw, bh);
   TextGetSize("chart input", sw, sh);
   int boxW = (int)bw + 10, boxH = (int)lh + 6, gap = 8;

   bool lower = InpBiasCorner == CORNER_LEFT_LOWER || InpBiasCorner == CORNER_RIGHT_LOWER;
   bool right = InpBiasCorner == CORNER_RIGHT_UPPER || InpBiasCorner == CORNER_RIGHT_LOWER;
   int  lineH = (int)MathRound(fs * 2.0);
   int  row   = lower ? ButtonRows() : InfoRows();
   int  y     = InpBiasY + row * lineH;
   ENUM_ANCHOR_POINT anchor = lower ? (right ? ANCHOR_RIGHT_LOWER : ANCHOR_LEFT_LOWER)
                                    : (right ? ANCHOR_RIGHT_UPPER : ANCHOR_LEFT_UPPER);

   // left to right: label, box, source. In right corners x counts from the right edge,
   // and an edit box is always placed by its top-left corner.
   int xLbl, xBox, xSrc;
   if(right)
     {
      xSrc = InpBiasX;
      xBox = InpBiasX + (int)sw + gap + boxW;
      xLbl = InpBiasX + (int)sw + gap + boxW + gap;
     }
   else
     {
      xLbl = InpBiasX;
      xBox = InpBiasX + (int)lw + gap;
      xSrc = xBox + boxW + gap;
     }
   int yBox = lower ? y + boxH - 3 : y - 3;

   string names[2];
   names[0] = lblName;
   names[1] = srcName;
   for(int i = 0; i < 2; i++)
     {
      if(ObjectFind(0, names[i]) < 0)
         ObjectCreate(0, names[i], OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, names[i], OBJPROP_CORNER, InpBiasCorner);
      ObjectSetInteger(0, names[i], OBJPROP_ANCHOR, anchor);
      ObjectSetInteger(0, names[i], OBJPROP_YDISTANCE, y);
      ObjectSetString(0, names[i], OBJPROP_FONT, FONT);
      ObjectSetInteger(0, names[i], OBJPROP_FONTSIZE, fs);
      ObjectSetInteger(0, names[i], OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, names[i], OBJPROP_HIDDEN, true);
     }
   ObjectSetInteger(0, lblName, OBJPROP_XDISTANCE, xLbl);
   ObjectSetString(0, lblName, OBJPROP_TEXT, "Round lines every");
   ObjectSetInteger(0, lblName, OBJPROP_COLOR, C'190,195,208');
   ObjectSetInteger(0, srcName, OBJPROP_XDISTANCE, xSrc);
   ObjectSetString(0, srcName, OBJPROP_TEXT, source);
   ObjectSetInteger(0, srcName, OBJPROP_COLOR, srcClr);

   if(ObjectFind(0, boxName) < 0)
      ObjectCreate(0, boxName, OBJ_EDIT, 0, 0, 0);
   ObjectSetInteger(0, boxName, OBJPROP_CORNER, InpBiasCorner);
   ObjectSetInteger(0, boxName, OBJPROP_XDISTANCE, xBox);
   ObjectSetInteger(0, boxName, OBJPROP_YDISTANCE, yBox);
   ObjectSetInteger(0, boxName, OBJPROP_XSIZE, boxW);
   ObjectSetInteger(0, boxName, OBJPROP_YSIZE, boxH);
   ObjectSetString(0, boxName, OBJPROP_FONT, FONT);
   ObjectSetInteger(0, boxName, OBJPROP_FONTSIZE, fs);
   ObjectSetInteger(0, boxName, OBJPROP_ALIGN, ALIGN_RIGHT);
   ObjectSetInteger(0, boxName, OBJPROP_COLOR, clrWhite);
   ObjectSetInteger(0, boxName, OBJPROP_BGCOLOR, C'30,33,44');
   ObjectSetInteger(0, boxName, OBJPROP_BORDER_COLOR, InpRound00Clr);
   ObjectSetInteger(0, boxName, OBJPROP_READONLY, InpRoundDist > 0.0);   // chart input wins
   ObjectSetInteger(0, boxName, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, boxName, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, boxName, OBJPROP_ZORDER, CONTROL_ZORDER);   // clicks win over lines behind it
   ObjectSetString(0, boxName, OBJPROP_TOOLTIP,
                   InpRoundDist > 0.0 ? "Set in this chart's inputs (Distance between round lines)" :
                   "Distance between round lines for " + _Symbol +
                   ", in price (e.g. 500 on US30, 0.005 on EURUSD). Saved for every chart and terminal. Blank or auto = automatic.");
   ObjectSetString(0, boxName, OBJPROP_TEXT, value);
  }

//--- the user finished typing in the box
void OnBoxEdited()
  {
   string boxName = g_boxPrefix + "Edit";
   string txt = ObjectGetString(0, boxName, OBJPROP_TEXT);
   StringTrimLeft(txt);
   StringTrimRight(txt);
   StringToLower(txt);
   StringReplace(txt, ",", ".");

   double d = 0.0;
   if(txt != "" && txt != "auto" && txt != "-")
     {
      d = StringToDouble(txt);
      double price = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      if(d < 0.0 || (d > 0.0 && (d < _Point || (price > 0.0 && d > price))))
        {
         PrintFormat("DailyPivots: \"%s\" isn't a usable distance for %s (price %s). Type e.g. 500, 0.005, or auto.",
                     txt, _Symbol, DoubleToString(price, _Digits));
         DrawRoundBox(true);   // put the current value back
         return;
        }
     }
   if(d > 0.0 && MathAbs(d - UserDistance(_Symbol)) < _Point / 2.0)
     {
      DrawRoundBox(true);
      return;
     }
   if(SaveUserDistance(_Symbol, d))
      PrintFormat("DailyPivots: %s round lines %s", _Symbol,
                  d > 0.0 ? "every " + FormatDist(d) + " (saved for all charts)" : "back to automatic");
   g_rnLo = 0.0;   // force the lines to redraw
   DrawRoundBox(true);
   DrawRoundNumbers();
   ChartRedraw();
  }

//+------------------------------------------------------------------+
int OnInit()
  {
   IndicatorSetString(INDICATOR_SHORTNAME,
                      InpMode == PIVOT_FIBONACCI ? "Daily Pivots (Fib)" : "Daily Pivots");
   g_lastDay = 0;
   // templates save chart objects: drop any stale copy that came with the
   // template, now that DrawAll() updates objects instead of deleting them
   ObjectsDeleteAll(0, g_prefix);
   LoadUserDistances();
   EventSetTimer(2);   // pick up distances saved from other charts / terminals
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   ObjectsDeleteAll(0, g_prefix);
   ObjectsDeleteAll(0, g_boxPrefix);
   ChartRedraw();
  }

//--- the distances file changed (another chart, terminal or a hand edit): reload
void OnTimer()
  {
   datetime m = FileIsExist(USER_FILE, FILE_COMMON) ?
                (datetime)FileGetInteger(USER_FILE, FILE_MODIFY_DATE, true) : 0;
   if(m == g_usrModified)
      return;
   double before = UserDistance(_Symbol);
   LoadUserDistances();
   if(UserDistance(_Symbol) != before)
     {
      g_rnLo = 0.0;
      DrawRoundBox(true);
      DrawRoundNumbers();
      ChartRedraw();
     }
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
   DrawRoundBox(false);
   DrawCloseButton();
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

//--- scrolling / zooming changes the visible price range; the box was edited
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      DrawRoundNumbers();
      ChartRedraw();
     }
   else if(id == CHARTEVENT_OBJECT_ENDEDIT && sparam == g_boxPrefix + "Edit")
      OnBoxEdited();
   else if(id == CHARTEVENT_OBJECT_CLICK && sparam == g_boxPrefix + "Close")
      OnCloseClicked();
   // backup: a click inside the button's area closes even if MT5 gave the click
   // to a pivot / round-number line or a drawing behind it
   else if((id == CHARTEVENT_CLICK || id == CHARTEVENT_OBJECT_CLICK) && InCloseButton((int)lparam, (int)dparam))
      OnCloseClicked();
  }
//+------------------------------------------------------------------+
