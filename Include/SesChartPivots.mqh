//+------------------------------------------------------------------+
//|                                             SesChart/Pivots.mqh  |
//|  Pooled Daily Pivots (Fib / Classic / Cam), PDH/PDL, Round       |
//|  Numbers (00/50) with cached RN_Step, pooled native right-edge   |
//|  labels (2-point Y interpolation), ONE CCanvas Hybrid-A top-left |
//|  card (native edit/buttons on top), 1-click close, QuickLot      |
//|  toggle, Zen mode and in-card toasts.                            |
//+------------------------------------------------------------------+
#ifndef __SESCHART_PIVOTS_MQH__
#define __SESCHART_PIVOTS_MQH__

#include <SesChartCore.mqh>
#include <RoundNumberStep.mqh>
#include <SesChartQuickLot.mqh>

enum ENUM_SCH_PIVOT_MODE
  {
   SCH_PIVOT_CLASSIC   = 0,
   SCH_PIVOT_FIBONACCI = 1,
   SCH_PIVOT_CAMARILLA = 2
  };

enum ENUM_SCH_PIVOT_VIEW
  {
   SCH_VIEW_TODAY = 0,
   SCH_VIEW_DAYS  = 1
  };

#define SCH_PV_MAX_DAYS  10
#define SCH_PV_MAX_RN    40
#define SCH_PV_MAX_RLBL  52
#define SCH_PV_DIST_FILE "DailyPivots_RoundLines.csv"

#define SCH_PV_FONT_NUM  "Consolas"
#define SCH_PV_FONT_UI   "Segoe UI"
#define SCH_PV_FONT_SEMI "Segoe UI Semibold"

#define SCH_PV_TOAST_MS  2500

struct SchRightLbl
  {
   double price;
   int    y;
   int    prio;
   color  clr;
   string text;
   bool   boldUi;
  };

struct SchRightLblCache
  {
   bool   shown;
   int    y;
   string text;
   color  clr;
   string font;
  };

// Config
ENUM_SCH_PIVOT_MODE g_pvMode        = SCH_PIVOT_FIBONACCI;
ENUM_SCH_PIVOT_VIEW g_pvView        = SCH_VIEW_TODAY;
int                 g_pvDays        = 5;
bool                g_pvShowL3      = true;
bool                g_pvShowLabels  = true;
bool                g_pvShowPrices  = true;
bool                g_pvShowBias    = true;
bool                g_pvShowYest    = true;
bool                g_pvShowPdhPdl  = true;
color               g_pvPdhPdlClr   = C'215,150,255';
int                 g_pvFontSize    = 8;
int                 g_pvY0          = 18;
color               g_pvPPClr       = clrGold;
color               g_pvRClr        = C'240,84,84';
color               g_pvSClr        = C'38,208,124';
int                 g_pvPPWidth     = 2;
int                 g_pvLvlWidth    = 1;
ENUM_LINE_STYLE     g_pvLvlStyle    = STYLE_DASH;
bool                g_pvShowRound   = true;
bool                g_pvShowHalf    = true;
double              g_pvRoundDist   = 0.0;
bool                g_pvShowRnBox   = true;
bool                g_pvShowClose   = true;
bool                g_pvShowQl      = true;
bool                g_pvShowRnLbl   = true;
color               g_pvRn00Clr     = SCH_CLR_RN00;       // right-edge label tint
color               g_pvRn50Clr     = SCH_CLR_RN50;
color               g_pvRn00Line    = SCH_CLR_RN00_LINE;  // grid line tint
color               g_pvRn50Line    = SCH_CLR_RN50_LINE;
ENUM_LINE_STYLE     g_pvRn00Style   = STYLE_DASH;
ENUM_LINE_STYLE     g_pvRn50Style   = STYLE_DOT;

// State & caches
datetime g_pvLastD1      = 0;
datetime g_pvLastBar     = 0;
double   g_pvTodayPP     = 0.0;
double   g_pvTodayLv[7];
double   g_pvYestH       = 0.0;
double   g_pvYestL       = 0.0;
double   g_pvYestC       = 0.0;
int      g_pvBiasDir     = -99;
double   g_pvLastPMin    = 0.0;
double   g_pvLastPMax    = 0.0;
double   g_pvUserDist    = 0.0;
int      g_pvRnCount     = 0;
int      g_pvRnHigh      = 0;     // high-water mark of created RN line slots
int      g_pvDaysHigh    = 0;     // high-water mark of created multi-day pivot slots
long     g_pvLastRnLo    = 0;
long     g_pvLastRnHi    = 0;
double   g_pvLastRnStep  = 0.0;
datetime g_pvLastRnLeft  = 0;
datetime g_pvLastRnRight = 0;
double   g_pvRnPrices[SCH_PV_MAX_RN];
bool     g_pvRnIs00[SCH_PV_MAX_RN];
int      g_pvRlShown     = 0;
int      g_pvRlCreated   = 0;     // high-water mark of created SCH_PV_RL_* labels
bool     g_pvRlDirty     = true;
SchRightLblCache g_pvRlCache[SCH_PV_MAX_RLBL];
bool     g_pvBtnPressed  = false;
int      g_pvLastChartH  = 0;
int      g_pvLastChartW  = 0;

// Cached RN_Step per (symbol, D1)
datetime g_pvAutoStepD1  = 0;
double   g_pvAutoStep    = 0.0;

// Cached QuickLot state & top-left card geometry
int      g_pvQlState          = -1; // -1 = legacy (no standby GV), 0 = sleeping, 1 = active
bool     g_pvQlOn             = false;
datetime g_pvQlCheckedAt      = 0;
datetime g_pvQlEaVerifyAt     = 0;
int      g_pvQlPendingTarget  = -1;
ulong    g_pvQlPendingUntilMs = 0;
bool     g_pvStepSynced       = false;
string   g_pvLastRlSig        = "";
double   g_pvLastRlPMin       = 0.0;
double   g_pvLastRlPMax       = 0.0;
int      g_pvQlX              = 10;
int      g_pvQlY              = 112;
bool     g_pvQlAnchorSet      = false;
int      g_pvCardRight        = 367;
int      g_pvCardBottom       = 106;
int      g_pvCardWidth        = 0;

// UI interaction state
bool     g_pvUiDrawn          = false;
bool     g_pvZen              = false;
bool     g_pvEditingRn        = false;
string   g_pvToastTxt         = "";
color    g_pvToastClr         = SCH_CLR_MUTED;
ulong    g_pvToastUntilMs     = 0;

// Font metric cache for the current draw (set by layout)
int      g_pvFsUi             = 7;
double   g_pvCwN              = 6.0;
int      g_pvLhN              = 12;
int      g_pvLhU              = 12;

// CCanvas surface (top-left card only; right-edge labels use pooled native OBJ_LABELs)
CSchCanvas g_pvCard;

const string SCH_PV_NAMES[7] = {"S3","S2","S1","PP","R1","R2","R3"};
const int    SCH_PV_PRIOS[7] = {60, 70, 80, 100, 80, 70, 60};

//+------------------------------------------------------------------+
int SchPvRight()  { return(g_pvZen ? 0 : g_pvCardRight);  }
int SchPvBottom() { return(g_pvZen ? 0 : g_pvCardBottom); }
int SchPvQlX()    { return(g_pvQlX); }
int SchPvQlY()    { return(g_pvQlY); }
bool SchPvIsZen()        { return(g_pvZen); }
bool SchPvIsEditFocused(){ return(g_pvEditingRn); }

//+------------------------------------------------------------------+
string SchPvQlPosXGv() { return("SCH_QL_POS_X_" + IntegerToString(ChartID())); }
string SchPvQlPosYGv() { return("SCH_QL_POS_Y_" + IntegerToString(ChartID())); }

//+------------------------------------------------------------------+
//| Let SesChart.mq5 re-anchor QuickLot (e.g. SchPnBottom() when the |
//| panel is stacked below the card on narrow charts), and publish   |
//| the anchor via temp GVs so QuickLot pre-warms at the exact spot. |
//+------------------------------------------------------------------+
void SchPvSetQlAnchor(const int x, const int y)
  {
   g_pvQlX         = x;
   g_pvQlY         = y;
   g_pvQlAnchorSet = true;

   if(!g_pvShowQl)
      return;
   string gx = SchPvQlPosXGv();
   string gy = SchPvQlPosYGv();
   double dx = (double)x;
   double dy = (double)y;
   if(!GlobalVariableCheck(gx))
      GlobalVariableTemp(gx);
   if(GlobalVariableGet(gx) != dx)
      GlobalVariableSet(gx, dx);
   if(!GlobalVariableCheck(gy))
      GlobalVariableTemp(gy);
   if(GlobalVariableGet(gy) != dy)
      GlobalVariableSet(gy, dy);
  }

//+------------------------------------------------------------------+
string SchPvZenGv() { return("SCH_ZEN_" + IntegerToString(ChartID())); }

//+------------------------------------------------------------------+
void SchPvSaveZen()
  {
   string n = SchPvZenGv();
   if(!GlobalVariableCheck(n))
      GlobalVariableTemp(n);
   GlobalVariableSet(n, g_pvZen ? 1.0 : 0.0);
  }

//+------------------------------------------------------------------+
//| Pixel width/height of text for any face (DPI-scaled via MT5)     |
//+------------------------------------------------------------------+
int SchPvTW(const string font, const int sz, const string s)
  {
   uint w = 0, h = 0;
   TextSetFont(font, -sz * 10);
   if(TextGetSize(s, w, h) && w > 0)
      return((int)w);
   return((int)MathCeil(StringLen(s) * sz * 0.62 * SchDpiScale()));
  }

//+------------------------------------------------------------------+
int SchPvTH(const string font, const int sz)
  {
   uint w = 0, h = 0;
   TextSetFont(font, -sz * 10);
   if(TextGetSize("Ag", w, h) && h > 0)
      return((int)h);
   return((int)MathCeil(sz * 1.5 * SchDpiScale()));
  }

//+------------------------------------------------------------------+
void SchPvToast(const string txt, const color clr)
  {
   g_pvToastTxt     = txt;
   g_pvToastClr     = clr;
   g_pvToastUntilMs = GetTickCount64() + SCH_PV_TOAST_MS;
  }

//+------------------------------------------------------------------+
//| Free both canvases (call from OnDeinit). The Zen GV survives     |
//| TF/symbol/param changes and is dropped when the indicator is     |
//| really removed / chart closed.                                   |
//+------------------------------------------------------------------+
void SchPvDeinit(const int reason = REASON_REMOVE)
  {
   g_pvCard.Destroy();
   g_pvRlCreated = 0;
   g_pvRlShown   = 0;
   for(int i = 0; i < SCH_PV_MAX_RLBL; i++)
      g_pvRlCache[i].shown = false;
   if(reason == REASON_REMOVE || reason == REASON_CLOSE || reason == REASON_PROGRAM)
     {
      string n = SchPvZenGv();
      if(GlobalVariableCheck(n))
         GlobalVariableDel(n);
      string gx = SchPvQlPosXGv();
      if(GlobalVariableCheck(gx))
         GlobalVariableDel(gx);
      string gy = SchPvQlPosYGv();
      if(GlobalVariableCheck(gy))
         GlobalVariableDel(gy);
     }
  }

//+------------------------------------------------------------------+
void SchPvInit(const ENUM_SCH_PIVOT_MODE mode, const ENUM_SCH_PIVOT_VIEW view,
               const int days, const bool showL3, const bool showLbl,
               const bool showPx, const bool showBias, const bool showYest,
               const int fontSz, const color ppClr, const color rClr,
               const color sClr, const bool showRound, const bool showHalf,
               const double rnDist, const bool showRnBox, const bool showClose,
               const bool showPdhPdl = true, const color pdhPdlClr = C'215,150,255',
               const bool showQl = true, const int topY = 18,
               const bool hotkeysEnabled = false)
  {
   g_pvMode        = mode;
   g_pvView        = view;
   g_pvDays        = MathMax(1, MathMin(SCH_PV_MAX_DAYS, days));
   g_pvShowL3      = showL3;
   g_pvShowLabels  = showLbl;
   g_pvShowPrices  = showPx;
   g_pvShowBias    = showBias;
   g_pvShowYest    = showYest;
   g_pvShowPdhPdl  = showPdhPdl;
   g_pvPdhPdlClr   = pdhPdlClr;
   g_pvFontSize    = fontSz;
   g_pvY0          = MathMax(1, topY);
   g_pvPPClr       = ppClr;
   g_pvRClr        = rClr;
   g_pvSClr        = sClr;
   g_pvShowRound   = showRound;
   g_pvShowHalf    = showHalf;
   g_pvRoundDist   = rnDist;
   g_pvShowRnBox   = showRnBox;
   g_pvShowClose   = showClose;
   g_pvShowQl      = showQl;
   g_pvLastD1      = 0;
   g_pvLastBar     = 0;
   g_pvTodayPP     = 0.0;
   g_pvYestH       = 0.0;
   g_pvYestL       = 0.0;
   g_pvYestC       = 0.0;
   g_pvBiasDir     = -99;
   g_pvLastPMin    = 0.0;
   g_pvLastPMax    = 0.0;
   g_pvUserDist    = 0.0;
   g_pvRnCount     = 0;
   g_pvRnHigh      = 0;
   g_pvDaysHigh    = 0;
   g_pvLastRnLo    = 0;
   g_pvLastRnHi    = 0;
   g_pvLastRnStep  = 0.0;
   g_pvLastRnLeft  = 0;
   g_pvLastRnRight = 0;
   g_pvRlShown     = 0;
   g_pvRlCreated   = 0;
   g_pvRlDirty     = true;
   g_pvBtnPressed  = false;
   for(int i = 0; i < SCH_PV_MAX_RLBL; i++)
     {
      g_pvRlCache[i].shown = false;
      g_pvRlCache[i].y     = -1;
      g_pvRlCache[i].text  = "";
      g_pvRlCache[i].clr   = clrNONE;
      g_pvRlCache[i].font  = "";
     }
   g_pvLastChartH  = 0;
   g_pvLastChartW  = 0;
   g_pvAutoStepD1  = 0;
   g_pvAutoStep    = 0.0;
   g_pvQlState          = showQl ? SchQlState() : -1;
   g_pvQlOn             = showQl ? (g_pvQlState >= 0 ? (g_pvQlState == 1) : SchQlIsAttached()) : false;
   g_pvQlCheckedAt      = TimeLocal();
   g_pvQlEaVerifyAt     = g_pvQlCheckedAt;
   g_pvQlPendingTarget  = -1;
   g_pvQlPendingUntilMs = 0;
   g_pvStepSynced       = false;
   g_pvLastRlSig        = "";
   g_pvLastRlPMin       = 0.0;
   g_pvLastRlPMax       = 0.0;
   g_pvQlAnchorSet      = false;
   g_pvQlX         = SchS(10);
   g_pvQlY         = topY + SchS(94);
   g_pvCardRight   = SchS(248);
   g_pvCardBottom  = topY + SchS(88);
   g_pvCardWidth   = 0;
   g_pvUiDrawn          = false;
   g_pvEditingRn        = false;
   g_pvToastTxt         = "";
   g_pvToastUntilMs     = 0;
   string zn = SchPvZenGv();
   if(!hotkeysEnabled)
     {
      g_pvZen = false;
      if(GlobalVariableCheck(zn))
         GlobalVariableDel(zn);
     }
   else
      g_pvZen = (GlobalVariableCheck(zn) && GlobalVariableGet(zn) >= 0.5);
   ArrayInitialize(g_pvTodayLv,  0.0);
   ArrayInitialize(g_pvRnPrices, 0.0);
   ArrayInitialize(g_pvRnIs00,   false);
   SchPvLoadUserDist();
  }

//+------------------------------------------------------------------+
void SchPvLoadUserDist()
  {
   g_pvUserDist = 0.0;
   if(!FileIsExist(SCH_PV_DIST_FILE, FILE_COMMON))
      return;
   int h = FileOpen(SCH_PV_DIST_FILE, FILE_READ | FILE_CSV | FILE_ANSI | FILE_COMMON | FILE_SHARE_READ | FILE_SHARE_WRITE, ',');
   if(h == INVALID_HANDLE)
      return;
   string myKey = _Symbol;
   StringToUpper(myKey);
   while(!FileIsEnding(h))
     {
      string sym  = FileReadString(h);
      string dist = FileIsLineEnding(h) ? "" : FileReadString(h);
      while(!FileIsLineEnding(h) && !FileIsEnding(h))
         FileReadString(h);
      StringTrimLeft(sym);
      StringTrimRight(sym);
      double v = StringToDouble(dist);
      if(sym == "" || v <= 0.0)
         continue;
      string k = sym;
      StringToUpper(k);
      if(k == myKey)
        {
         g_pvUserDist = v;
         break;
        }
     }
   FileClose(h);
  }

//+------------------------------------------------------------------+
bool SchPvSaveUserDist(const double dist)
  {
   string keys[];
   double vals[];
   int n = 0;

   if(FileIsExist(SCH_PV_DIST_FILE, FILE_COMMON))
     {
      int h = FileOpen(SCH_PV_DIST_FILE, FILE_READ | FILE_CSV | FILE_ANSI | FILE_COMMON | FILE_SHARE_READ | FILE_SHARE_WRITE, ',');
      if(h != INVALID_HANDLE)
        {
         while(!FileIsEnding(h))
           {
            string sym = FileReadString(h);
            string ds  = FileIsLineEnding(h) ? "" : FileReadString(h);
            while(!FileIsLineEnding(h) && !FileIsEnding(h))
               FileReadString(h);
            StringTrimLeft(sym);
            StringTrimRight(sym);
            double v = StringToDouble(ds);
            if(sym == "" || v <= 0.0)
               continue;
            ArrayResize(keys, n + 1, 32);
            ArrayResize(vals, n + 1, 32);
            keys[n] = sym;
            vals[n] = v;
            n++;
           }
         FileClose(h);
        }
     }

   string myKey = _Symbol;
   StringToUpper(myKey);
   bool found = false;
   for(int i = 0; i < n; i++)
     {
      string k = keys[i];
      StringToUpper(k);
      if(k == myKey)
        {
         vals[i] = dist;
         found = true;
         break;
        }
     }
   if(!found && dist > 0.0)
     {
      ArrayResize(keys, n + 1, 32);
      ArrayResize(vals, n + 1, 32);
      keys[n] = _Symbol;
      vals[n] = dist;
      n++;
     }

   string tmpFile = SCH_PV_DIST_FILE + "." + IntegerToString(ChartID()) + ".tmp";
   int hw = FileOpen(tmpFile, FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_COMMON, ',');
   if(hw == INVALID_HANDLE)
      return(false);
   FileWrite(hw, "symbol", "distance between round lines");
   for(int i = 0; i < n; i++)
     {
      if(vals[i] > 0.0)
         FileWrite(hw, keys[i], DoubleToString(vals[i], 6));
     }
   ResetLastError();
   FileFlush(hw);
   int err = GetLastError();
   FileClose(hw);
   if(err != 0 || !FileMove(tmpFile, FILE_COMMON, SCH_PV_DIST_FILE, FILE_COMMON | FILE_REWRITE))
     {
      PrintFormat("SesChart: failed saving %s (error %d)", SCH_PV_DIST_FILE, GetLastError());
      FileDelete(tmpFile, FILE_COMMON);
      return(false);
     }
   g_pvUserDist   = dist;
   g_pvAutoStepD1 = 0;
   return(true);
  }

//+------------------------------------------------------------------+
//| Cached per (symbol, D1 bar): eliminates 60-bar CopyRates churn.  |
//+------------------------------------------------------------------+
double SchPvRoundStep(const datetime curD1 = 0)
  {
   double d = (g_pvRoundDist > 0.0) ? g_pvRoundDist : g_pvUserDist;
   if(d > 0.0)
      return(g_pvShowHalf ? d * 2.0 : d);
   datetime d1Now = (curD1 > 0) ? curD1 : iTime(_Symbol, PERIOD_D1, 0);
   if(g_pvAutoStep > 0.0 && d1Now > 0 && d1Now == g_pvAutoStepD1)
      return(g_pvAutoStep);
   double adr = 0.0;
   ENUM_RN_CLASS cls = RN_OTHER;
   double step = RN_Step(_Symbol, true, adr, cls);
   if(step > 0.0)
     {
      g_pvAutoStep   = step;
      g_pvAutoStepD1 = d1Now;
     }
   return(step);
  }

//+------------------------------------------------------------------+
void SchPvCalcLevels(const double h, const double l, const double c, double &lv[])
  {
   ArrayResize(lv, 7);
   double pp  = (h + l + c) / 3.0;
   double rng = h - l;
   lv[3] = pp;
   if(g_pvMode == SCH_PIVOT_FIBONACCI)
     {
      lv[4] = pp + 0.382 * rng;
      lv[5] = pp + 0.618 * rng;
      lv[6] = pp + 1.000 * rng;
      lv[2] = pp - 0.382 * rng;
      lv[1] = pp - 0.618 * rng;
      lv[0] = pp - 1.000 * rng;
     }
   else if(g_pvMode == SCH_PIVOT_CLASSIC)
     {
      lv[4] = 2.0 * pp - l;
      lv[5] = pp + rng;
      lv[6] = h + 2.0 * (pp - l);
      lv[2] = 2.0 * pp - h;
      lv[1] = pp - rng;
      lv[0] = l - 2.0 * (h - pp);
     }
   else // Camarilla
     {
      lv[4] = c + rng * 1.1 / 12.0;
      lv[5] = c + rng * 1.1 / 6.0;
      lv[6] = c + rng * 1.1 / 4.0;
      lv[2] = c - rng * 1.1 / 12.0;
      lv[1] = c - rng * 1.1 / 6.0;
      lv[0] = c - rng * 1.1 / 4.0;
     }
  }

//+------------------------------------------------------------------+
color SchPvColor(const int k)
  {
   if(k == 3) return(g_pvPPClr);
   return(k > 3 ? g_pvRClr : g_pvSClr);
  }

//+------------------------------------------------------------------+
//| Canvas text helper (always re-selects the font: TextSetFont is   |
//| global state shared with measuring calls).                       |
//+------------------------------------------------------------------+
void SchPvTxt(CSchCanvas &cv, const string font, const int fs, const int x, const int y,
              const string s, const color clr, const uint align = TA_LEFT | TA_TOP,
              const uchar alpha = 255)
  {
   cv.SetFont(font, fs);
   cv.Text(x, y, s, cv.Argb(clr, alpha), align);
  }

//+------------------------------------------------------------------+
//| Caption (Segoe UI) + value (Consolas) pair; returns advanced X.  |
//+------------------------------------------------------------------+
int SchPvKV(const bool draw, const int x, const int rowTop, const int rowH,
            const string cap, const string val, const color capClr, const color valClr)
  {
   int cx = x;
   int capW = SchPvTW(SCH_PV_FONT_UI, g_pvFsUi, cap);
   if(draw)
      SchPvTxt(g_pvCard, SCH_PV_FONT_UI, g_pvFsUi, cx, rowTop + (rowH - g_pvLhU) / 2, cap, capClr);
   cx += capW;
   if(val != "")
     {
      cx += SchS(3);
      if(draw)
         SchPvTxt(g_pvCard, SCH_PV_FONT_NUM, g_pvFsUi, cx, rowTop + (rowH - g_pvLhN) / 2, val, valClr);
      cx += (int)MathCeil(StringLen(val) * g_pvCwN);
     }
   return(cx);
  }

//+------------------------------------------------------------------+
//| "C <v>"  or  "D1 H <v> L <v> C <v>". Returns width.              |
//| When not live, reserves width from a same-format sample.         |
//+------------------------------------------------------------------+
int SchPvYestRow(const bool draw, const int x, const int rowTop, const int rowH, const bool live)
  {
   string sample = DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_BID), _Digits);
   string vH = live ? DoubleToString(g_pvYestH, _Digits) : sample;
   string vL = live ? DoubleToString(g_pvYestL, _Digits) : sample;
   string vC = live ? DoubleToString(g_pvYestC, _Digits) : sample;
   int cx = x;
   if(g_pvShowPdhPdl)
      cx = SchPvKV(draw, cx, rowTop, rowH, "C", vC, SCH_CLR_DIM, SCH_CLR_MUTED);
   else
     {
      cx = SchPvKV(draw, cx, rowTop, rowH, "D1", "", SCH_CLR_MUTED, SCH_CLR_MUTED) + SchS(4);
      cx = SchPvKV(draw, cx, rowTop, rowH, "H", vH, SCH_CLR_DIM, SCH_CLR_MUTED) + SchS(5);
      cx = SchPvKV(draw, cx, rowTop, rowH, "L", vL, SCH_CLR_DIM, SCH_CLR_MUTED) + SchS(5);
      cx = SchPvKV(draw, cx, rowTop, rowH, "C", vC, SCH_CLR_DIM, SCH_CLR_MUTED);
     }
   return(cx - x);
  }

//+------------------------------------------------------------------+
void SchPvHideRightLabels()
  {
   for(int i = 0; i < g_pvRlCreated; i++)
     {
      if(g_pvRlCache[i].shown)
        {
         SchHideObj("SCH_PV_RL_" + IntegerToString(i));
         g_pvRlCache[i].shown = false;
        }
     }
   g_pvRlShown   = 0;
   g_pvLastRlSig = "";
  }

//+------------------------------------------------------------------+
void SchPvHideChrome()
  {
   g_pvEditingRn = false;
   if(ObjectFind(0, "SCH_PV_CANVAS") >= 0)
      g_pvCard.Hide();
   SchPvHideRightLabels();
   SchHideObj("SCH_PV_RN_ED");
   SchHideObj("SCH_PV_CLOSE");
   SchHideObj("SCH_PV_QL");
  }

//+------------------------------------------------------------------+
//| Hybrid-A top-left card: ONE CCanvas (shadow, rounded body,       |
//| header strip, divider, inset bias bar, hybrid typography, toast) |
//| + native OBJ_EDIT / OBJ_BUTTON (zorder 11) for IME + tooltips.   |
//+------------------------------------------------------------------+
void SchPvDrawTopLeftUI(const bool syncRoundBox = false, const datetime curD1 = 0)
  {
   g_pvUiDrawn = true;
   if(g_pvZen)
     {
      SchPvHideChrome();
      return;
     }

   bool hasBias  = g_pvShowBias;
   bool biasLive = (hasBias && g_pvTodayPP > 0.0);
   bool hasYest  = (hasBias && g_pvShowYest && g_pvYestH > 0.0);
   bool row2     = (hasBias && g_pvShowYest);
   bool hasRound = (g_pvShowRound && g_pvShowRnBox);
   bool hasClose = g_pvShowClose;
   bool hasQl    = g_pvShowQl;
   bool qlOn     = g_pvQlOn;

   if(!hasBias && !hasRound && !hasClose && !hasQl)
     {
      if(ObjectFind(0, "SCH_PV_CANVAS") >= 0)
         g_pvCard.Hide();
      SchHideObj("SCH_PV_RN_ED");
      SchHideObj("SCH_PV_CLOSE");
      SchHideObj("SCH_PV_QL");
      g_pvCardRight  = 0;
      g_pvCardBottom = 0;
      return;
     }

   int fs  = MathMax(6, g_pvFontSize - 1);
   int fsB = fs;
   g_pvFsUi = fs;
   SchMeasureFontFace(SCH_PV_FONT_NUM, fs, g_pvCwN, g_pvLhN);
   g_pvLhU = SchPvTH(SCH_PV_FONT_UI, fs);
   int lhB = SchPvTH(SCH_PV_FONT_SEMI, fsB);
   int lh  = MathMax(g_pvLhN, MathMax(g_pvLhU, lhB));

   int x0     = SchS(10);
   int y0     = MathMax(1, g_pvY0);
   int padX   = SchS(7);
   int padY   = SchS(4);
   int rowH   = lh + SchS(2);
   int btnH   = lh + SchS(4);
   int closeH = lh + SchS(2);
   int closeW = closeH + SchS(2);
   int cvPadL = 2, cvPadT = 1, cvPadR = 2, cvPadB = 4;

   // ---- bias state ----
   string bP1 = "D1...";
   string bP2 = "";
   color  bClr = SCH_CLR_ACCENT;
   if(biasLive)
     {
      double px = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      if(px <= 0.0) px = iClose(_Symbol, _Period, 0);
      int dir = (px > g_pvTodayPP) ? 1 : (px < g_pvTodayPP ? -1 : 0);
      g_pvBiasDir = dir;
      if(dir > 0)      { bP1 = "\x25B2 BULL"; bP2 = " \x00B7 PP"; bClr = g_pvSClr; }
      else if(dir < 0) { bP1 = "\x25BC BEAR"; bP2 = " \x00B7 PP"; bClr = g_pvRClr; }
      else             { bP1 = "\x2014 FLAT"; bP2 = " \x00B7 PP"; bClr = g_pvPPClr; }
     }
   else
      g_pvBiasDir = -99;

   // Reserve width for the widest compact bias caption so the card never jumps
   int biasW = 0;
   if(hasBias)
     {
      biasW = MathMax(SchPvTW(SCH_PV_FONT_SEMI, fsB, "D1..."),
              MathMax(SchPvTW(SCH_PV_FONT_SEMI, fsB, "\x25B2 BULL") + SchPvTW(SCH_PV_FONT_UI, fs, " \x00B7 PP"),
              MathMax(SchPvTW(SCH_PV_FONT_SEMI, fsB, "\x25BC BEAR") + SchPvTW(SCH_PV_FONT_UI, fs, " \x00B7 PP"),
                      SchPvTW(SCH_PV_FONT_SEMI, fsB, "\x2014 FLAT") + SchPvTW(SCH_PV_FONT_UI, fs, " \x00B7 PP"))));
     }

   // ---- round box ----
   string rnCap = "RN:";
   string rnFmt = "";
   if(hasRound)
     {
      double step  = SchPvRoundStep(curD1 > 0 ? curD1 : g_pvLastD1);
      double shown = g_pvShowHalf ? step * 0.5 : step;
      rnFmt = DoubleToString(shown, _Digits);
     }

   // ---- buttons ----
   string closeTxt   = "\x00D7";
   string qlTxt      = "QuickLot";
   int    qlW        = SchPvTW(SCH_PV_FONT_SEMI, fs, "QuickLot \x25CF") + SchS(12);
   int    rnCapW     = SchPvTW(SCH_PV_FONT_UI, fs, rnCap);
   int    rnEdW      = (int)MathCeil((MathMax(StringLen(rnFmt), 7) + 1) * g_pvCwN) + SchS(8);

   // ---- widths (tightly hugs compact content) ----
   int accExtra = hasBias ? SchS(6) : 0;
   int wHdr  = (hasBias ? biasW : 0) + (hasClose ? SchS(8) + closeW : 0);
   int wRow2 = row2 ? SchPvYestRow(false, 0, 0, rowH, hasYest) : 0;
   int wRow3 = (hasRound ? (rnCapW + SchS(4) + rnEdW) : 0) + (hasQl ? SchS(8) + qlW : 0);
   int innerW = MathMax(wHdr, MathMax(wRow2, wRow3));
   int cardW  = accExtra + innerW + padX * 2;
   g_pvCardWidth = cardW;

   // ---- heights ----
   bool hasHdr   = (hasBias || hasClose);
   bool hasLower = (row2 || hasRound || hasQl);
   int hdrH = hasHdr ? (closeH + SchS(5)) : 0;
   int yCur = hasHdr ? (hdrH + 1 + SchS(3)) : padY;
   int yRow2 = yCur;
   if(row2)
      yCur += rowH + SchS(2);
   int yRow3 = yCur;
   if(hasRound || hasQl)
      yCur += btnH;
   int cardH = hasLower ? (yCur + padY) : hdrH;

   g_pvCardRight  = x0 + cardW;
   g_pvCardBottom = y0 + cardH;
   if(!g_pvQlAnchorSet)
     {
      g_pvQlX = x0;
      g_pvQlY = y0 + cardH + SchS(5);
     }

   // ---- canvas ----
   int cX = cvPadL, cY = cvPadT;
   int cvW = cardW + cvPadL + cvPadR;
   int cvH = cardH + cvPadT + cvPadB;
   int ix  = cX + padX + accExtra;
   if(g_pvCard.Init("SCH_PV_CANVAS", "pv_card", CORNER_LEFT_UPPER,
                    MathMax(0, x0 - cvPadL), MathMax(0, y0 - cvPadT), cvW, cvH, 5, false))
     {
      g_pvCard.ClearTransparent();
      g_pvCard.DrawRoundedCard(cX, cY, cardW, cardH, SchS(4),
                               g_pvCard.Argb(SCH_CLR_BG, 255), g_pvCard.Argb(SCH_CLR_CARD_BD, 255),
                               g_pvCard.Argb(clrBlack, 90),
                               hasHdr ? hdrH : 0,
                               hasHdr ? g_pvCard.Argb(SCH_CLR_HEADER, 255) : 0,
                               (hasHdr && hasLower) ? g_pvCard.Argb(SCH_CLR_DIV, 255) : 0,
                               0, 0);
      if(hasBias)
         g_pvCard.FillRect(cX + SchS(3), cY + SchS(4), SchS(2), MathMax(2, cardH - SchS(8)),
                           g_pvCard.Argb(bClr, 255));

      if(hasBias)
        {
         int byy = cY + (hdrH - lhB) / 2;
         SchPvTxt(g_pvCard, SCH_PV_FONT_SEMI, fsB, ix, byy, bP1, biasLive ? bClr : SCH_CLR_MUTED);
         if(bP2 != "")
            SchPvTxt(g_pvCard, SCH_PV_FONT_UI, fs, ix + SchPvTW(SCH_PV_FONT_SEMI, fsB, bP1),
                     cY + (hdrH - g_pvLhU) / 2, bP2, SCH_CLR_MUTED);
        }

      if(row2)
         SchPvYestRow(true, ix, cY + yRow2, rowH, hasYest);

      if(hasRound)
         SchPvTxt(g_pvCard, SCH_PV_FONT_UI, fs, ix, cY + yRow3 + (btnH - g_pvLhU) / 2, rnCap, SCH_CLR_MUTED);

      // in-card toast with opaque pill backdrop so it never overlaps underlying glyphs
      bool toastOn = (g_pvToastTxt != "" && GetTickCount64() < g_pvToastUntilMs);
      if(!toastOn)
        {
         g_pvToastTxt     = "";
         g_pvToastUntilMs = 0;
        }
      else
        {
         int tRight, tY;
         if(row2)
           {
            tRight = cX + cardW - padX;
            tY     = cY + yRow2 + (rowH - g_pvLhU) / 2;
           }
         else if(hasHdr)
           {
            tRight = cX + cardW - SchS(4) - closeW - SchS(5);
            tY     = cY + (hdrH - g_pvLhU) / 2;
           }
         else
           {
            tRight = cX + cardW - padX - (hasQl ? qlW + SchS(6) : 0);
            tY     = cY + yRow3 + (btnH - g_pvLhU) / 2;
           }
         int tPadX = SchS(5);
         int tw = SchPvTW(SCH_PV_FONT_SEMI, fs, g_pvToastTxt);
         int pillH = g_pvLhU + SchS(2);
         int pillW = tw + tPadX * 2;
         int pillX = MathMax(cX + (hasBias ? SchS(6) : SchS(4)), tRight - pillW);
         int pillY = MathMax(cY + 1, tY - SchS(1));
         g_pvCard.DrawRoundedPill(pillX, pillY, pillW, pillH, pillH / 2,
                                  g_pvCard.Argb(SCH_CLR_BG, 255),
                                  g_pvCard.Argb(g_pvToastClr, 150));
         SchPvTxt(g_pvCard, SCH_PV_FONT_SEMI, fs, pillX + tPadX,
                  pillY + (pillH - g_pvLhU) / 2, g_pvToastTxt, g_pvToastClr);
        }
      g_pvCard.Flush();
     }

   // ---- native 1-click close button (muted x, top-right header corner) ----
   int closeX = x0 + cardW - SchS(4) - closeW;
   int closeY = y0 + (hdrH - closeH) / 2;
   if(hasClose)
      SchSetButton("SCH_PV_CLOSE", CORNER_LEFT_UPPER, closeX, closeY, closeW, closeH,
                   closeTxt, SCH_CLR_MUTED, SCH_CLR_CLOSE_BG, SCH_CLR_CLOSE_BD,
                   fs + 1, SCH_PV_FONT_SEMI, "Close this chart", 12);
   else
      SchHideObj("SCH_PV_CLOSE");

   // ---- native QuickLot button ----
   int absRow3 = y0 + yRow3;
   if(hasQl)
     {
      bool qlStandbyOn  = (g_pvQlState == 1);
      bool qlStandbyOff = (g_pvQlState == 0);
      bool qlLegacyOn   = (g_pvQlState < 0 && qlOn);
      qlTxt = (qlStandbyOn || qlLegacyOn) ? "QuickLot \x25CF" : "QuickLot";
      color qlTxtClr = qlLegacyOn ? SCH_CLR_MUTED : SCH_CLR_TEXT;
      color qlBgClr  = qlStandbyOn ? SCH_CLR_QL_BG : SCH_CLR_BTN_BG;
      color qlBdClr  = qlStandbyOn ? SCH_CLR_ACCENT : (qlStandbyOff ? SCH_CLR_QL_BD : SCH_CLR_BTN_BD);
      string qlTip   = qlStandbyOn  ? "Hide QuickLot Panel (instant)" :
                       qlStandbyOff ? "Show QuickLot Panel (instant)" :
                       qlLegacyOn   ? "QuickLot Panel is already attached to this chart"
                                    : "Load QuickLot Panel EA on this chart (keeps drawings & indicators)";
      SchSetButton("SCH_PV_QL", CORNER_LEFT_UPPER, x0 + cardW - padX - qlW, absRow3,
                   qlW, btnH, qlTxt, qlTxtClr, qlBgClr, qlBdClr,
                   fs, SCH_PV_FONT_SEMI, qlTip, 12);
     }
   else
      SchHideObj("SCH_PV_QL");

   // ---- native round-step editor ----
   if(hasRound)
     {
      bool rnLocked = (g_pvRoundDist > 0.0);
      bool rnSaved  = (!rnLocked && g_pvUserDist > 0.0);
      string edName = "SCH_PV_RN_ED";
      bool edCreated = false;
      if(ObjectFind(0, edName) < 0)
        {
         ObjectCreate(0, edName, OBJ_EDIT, 0, 0, 0);
         ObjectSetInteger(0, edName, OBJPROP_CORNER,       CORNER_LEFT_UPPER);
         ObjectSetInteger(0, edName, OBJPROP_ALIGN,        ALIGN_CENTER);
         ObjectSetString(0,  edName, OBJPROP_FONT,         SCH_PV_FONT_NUM);
         ObjectSetInteger(0, edName, OBJPROP_BGCOLOR,      SCH_CLR_EDIT_BG);
         ObjectSetInteger(0, edName, OBJPROP_BORDER_COLOR, SCH_CLR_BTN_BD);
         ObjectSetInteger(0, edName, OBJPROP_SELECTABLE,   false);
         ObjectSetInteger(0, edName, OBJPROP_HIDDEN,       true);
         ObjectSetInteger(0, edName, OBJPROP_BACK,         false);
         ObjectSetInteger(0, edName, OBJPROP_ZORDER,       12);
         edCreated = true;
        }
      else if(ObjectGetInteger(0, edName, OBJPROP_TIMEFRAMES) != OBJ_ALL_PERIODS)
         ObjectSetInteger(0, edName, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);

      if(edCreated || ObjectGetInteger(0, edName, OBJPROP_ZORDER) != 12)
         ObjectSetInteger(0, edName, OBJPROP_ZORDER, 12);
      if(edCreated || ObjectGetInteger(0, edName, OBJPROP_FONTSIZE) != fs)
         ObjectSetInteger(0, edName, OBJPROP_FONTSIZE, fs);
      if(edCreated || ObjectGetInteger(0, edName, OBJPROP_READONLY) != rnLocked)
         ObjectSetInteger(0, edName, OBJPROP_READONLY, rnLocked);
      color edClr = rnLocked ? SCH_CLR_DIM : (rnSaved ? SCH_CLR_TEXT : SCH_CLR_MUTED);
      if(edCreated || ObjectGetInteger(0, edName, OBJPROP_COLOR) != edClr)
         ObjectSetInteger(0, edName, OBJPROP_COLOR, edClr);

      int edX = x0 + padX + accExtra + rnCapW + SchS(4);
      if(edCreated || ObjectGetInteger(0, edName, OBJPROP_XDISTANCE) != edX)
         ObjectSetInteger(0, edName, OBJPROP_XDISTANCE, edX);
      if(edCreated || ObjectGetInteger(0, edName, OBJPROP_YDISTANCE) != absRow3)
         ObjectSetInteger(0, edName, OBJPROP_YDISTANCE, absRow3);
      if(edCreated || ObjectGetInteger(0, edName, OBJPROP_XSIZE) != rnEdW)
         ObjectSetInteger(0, edName, OBJPROP_XSIZE, rnEdW);
      if(edCreated || ObjectGetInteger(0, edName, OBJPROP_YSIZE) != btnH)
         ObjectSetInteger(0, edName, OBJPROP_YSIZE, btnH);

      string src = rnLocked ? "locked by input InpRoundDist"
                            : (rnSaved ? "saved for " + _Symbol : "auto (ADR-based)");
      string gapTxt = g_pvShowHalf
                      ? "Gap between neighbouring lines (00->50, 50->00); the 00->00 gap is 2x this."
                      : "Gap between neighbouring 00 lines (00->00).";
      string edTip = gapTxt + "\nSource: " + src + "\n" +
                     (rnLocked ? "Set InpRoundDist = 0 to edit here."
                               : "Type a value and press Enter to save; 0 = auto.");
      if(edCreated || ObjectGetString(0, edName, OBJPROP_TOOLTIP) != edTip)
         ObjectSetString(0, edName, OBJPROP_TOOLTIP, edTip);
      if((edCreated || (syncRoundBox && !g_pvEditingRn)) && ObjectGetString(0, edName, OBJPROP_TEXT) != rnFmt)
         ObjectSetString(0, edName, OBJPROP_TEXT, rnFmt);
     }
   else
      SchHideObj("SCH_PV_RN_ED");

   if(SchQlShowedLoading() && !SchQlIsReloading())
      SchQlClearLoadingFlag();
  }

//+------------------------------------------------------------------+
//| Self-heal top-left card if externally deleted (template/script). |
//+------------------------------------------------------------------+
void SchPvEnsureCanvas()
  {
   if(g_pvZen)
      return;
   if(!g_pvShowBias && !(g_pvShowRound && g_pvShowRnBox) && !g_pvShowClose && !g_pvShowQl)
      return;
   if(ObjectFind(0, "SCH_PV_CANVAS") < 0)
     {
      g_pvCard.Destroy();
      SchPvDrawTopLeftUI(!g_pvEditingRn, g_pvLastD1);
     }
  }

//+------------------------------------------------------------------+
//| Recreate top-left card & native controls so they sit physically  |
//| ON TOP of QuickLot's draggable OBJPROP_BACK=false lines.         |
//| Returns true iff anything was actually rebuilt.                  |
//+------------------------------------------------------------------+
bool SchPvBringToFront()
  {
   if(g_pvZen)
      return(false);
   if(!g_pvShowBias && !(g_pvShowRound && g_pvShowRnBox) && !g_pvShowClose && !g_pvShowQl)
      return(false);
   bool keepEdit = (g_pvEditingRn && ObjectFind(0, "SCH_PV_RN_ED") >= 0);
   string savedTxt = keepEdit ? ObjectGetString(0, "SCH_PV_RN_ED", OBJPROP_TEXT) : "";
   g_pvCard.Destroy();
   ObjectDelete(0, "SCH_PV_CLOSE");
   ObjectDelete(0, "SCH_PV_QL");
   ObjectDelete(0, "SCH_PV_RN_ED");
   SchPvDrawTopLeftUI(!keepEdit, g_pvLastD1);
   if(keepEdit && ObjectFind(0, "SCH_PV_RN_ED") >= 0)
      ObjectSetString(0, "SCH_PV_RN_ED", OBJPROP_TEXT, savedTxt);
   g_pvEditingRn = keepEdit;
   return(true);
  }

//+------------------------------------------------------------------+
//| Zen mode: hide card chrome + right-edge pills (lines stay).      |
//+------------------------------------------------------------------+
void SchPvHideAll(const bool hide)
  {
   g_pvZen = hide;
   SchPvSaveZen();
   if(hide)
     {
      SchPvHideChrome();
      return;
     }
   g_pvLastRlSig = "";
   g_pvRlDirty   = true;
   SchPvDrawTopLeftUI(true, g_pvLastD1);
   datetime cb = iTime(_Symbol, _Period, 0);
   if(cb > 0 && g_pvLastChartH > 40)
     {
      g_pvRlDirty = false;
      SchPvDrawRightLabels(cb, g_pvLastChartW, g_pvLastChartH);
     }
  }

//+------------------------------------------------------------------+
bool SchPvToggleZen()
  {
   SchPvHideAll(!g_pvZen);
   return(g_pvZen);
  }

//+------------------------------------------------------------------+
void SchPvToggleCollapse() { SchPvToggleZen(); }

//+------------------------------------------------------------------+
//| Draw round-number horizontal rays (early-returns if unchanged).  |
//+------------------------------------------------------------------+
bool SchPvDrawRoundNumbers(const bool force, const datetime curD1 = 0)
  {
   if(!g_pvShowRound)
     {
      if(g_pvRnCount > 0)
        {
         for(int i = 0; i < g_pvRnHigh; i++)
            SchHideObj("SCH_PV_RNL_" + IntegerToString(i));
         g_pvRnCount = 0;
         g_pvRlDirty = true;
         return(true);
        }
      return(false);
     }

   double pMin = ChartGetDouble(0, CHART_PRICE_MIN, 0);
   double pMax = ChartGetDouble(0, CHART_PRICE_MAX, 0);
   if(pMax <= pMin)
      return(false);

   if(!force && MathAbs(pMin - g_pvLastPMin) < _Point * 2.0 &&
      MathAbs(pMax - g_pvLastPMax) < _Point * 2.0)
      return(false);

   g_pvLastPMin = pMin;
   g_pvLastPMax = pMax;

   double fullStep = SchPvRoundStep(curD1);
   if(fullStep <= 0.0)
      return(false);
   double step = g_pvShowHalf ? fullStep * 0.5 : fullStep;

   long lo = (long)MathFloor(pMin / step);
   long hi = (long)MathCeil(pMax / step);
   if(hi - lo > SCH_PV_MAX_RN)
     {
      long mid = (lo + hi) / 2;
      lo = mid - SCH_PV_MAX_RN / 2;
      hi = lo + SCH_PV_MAX_RN - 1;
     }

   int bars = iBars(_Symbol, _Period);
   if(bars <= 0)
      return(false);
   datetime tLeft  = iTime(_Symbol, _Period, MathMin(bars - 1, 200));
   datetime tRight = iTime(_Symbol, _Period, 0) + (datetime)(PeriodSeconds(_Period) * 4);
   if(tLeft <= 0)
      return(false);

   // Skip rewriting ~40 trendlines on minor autoscale nudges that keep the exact same band
   if(!force && lo == g_pvLastRnLo && hi == g_pvLastRnHi &&
      MathAbs(step - g_pvLastRnStep) < _Point * 0.01 &&
      tLeft == g_pvLastRnLeft && tRight == g_pvLastRnRight)
     {
      g_pvRlDirty = true;   // price range moved, so pixel Y coordinates of labels must refresh
      return(false);
     }

   g_pvLastRnLo    = lo;
   g_pvLastRnHi    = hi;
   g_pvLastRnStep  = step;
   g_pvLastRnLeft  = tLeft;
   g_pvLastRnRight = tRight;

   int slot = 0;
   for(long idx = lo; idx <= hi && slot < SCH_PV_MAX_RN; idx++)
     {
      double price = NormalizeDouble(idx * step, _Digits);
      bool is00 = (!g_pvShowHalf || (idx % 2 == 0));
      color clr = is00 ? g_pvRn00Line : g_pvRn50Line;
      ENUM_LINE_STYLE sty = is00 ? g_pvRn00Style : g_pvRn50Style;

      SchSetTrend("SCH_PV_RNL_" + IntegerToString(slot), tLeft, price, tRight, price, clr, sty, 1, true);
      g_pvRnPrices[slot] = price;
      g_pvRnIs00[slot]   = is00;
      slot++;
     }

   if(slot > g_pvRnHigh)
      g_pvRnHigh = slot;
   for(int i = slot; i < g_pvRnHigh; i++)
      SchHideObj("SCH_PV_RNL_" + IntegerToString(i));
   g_pvRnCount = slot;
   g_pvRlDirty = true;
   return(true);
  }

//+------------------------------------------------------------------+
//| Linear price -> pixel Y using the two projected anchors.         |
//+------------------------------------------------------------------+
int SchPvPriceToY(const double px, const double pMax, const double pMin,
                  const int yTop, const int yBot)
  {
   return((int)MathRound(yTop + (pMax - px) / (pMax - pMin) * (double)(yBot - yTop)));
  }

//+------------------------------------------------------------------+
//| Collision-free right-edge pooled native OBJ_LABELs (0 bitmap     |
//| overhead during drag/scroll). Only TWO ChartTimePriceToXY calls  |
//| (pMax / pMin); all other Y by linear interpolation.              |
//| Priority: PP > PDH/PDL > R1/S1 > R2/S2 > R3/S3 > RN00 > RN50.    |
//+------------------------------------------------------------------+
bool SchPvDrawRightLabels(const datetime curBar, const int chartW, const int chartH)
  {
   if(g_pvZen || (!g_pvShowLabels && !g_pvShowRnLbl) || curBar <= 0 || chartH <= 40)
     {
      bool hid = (g_pvRlShown > 0);
      SchPvHideRightLabels();
      return(hid && !g_pvZen);
     }

   int fs = g_pvFontSize;
   double cwN = 7.0;
   int lh = 14;
   SchMeasureFontFace(SCH_PV_FONT_NUM, fs, cwN, lh);

   // --- the only two coordinate projections ---
   double pMax = ChartGetDouble(0, CHART_PRICE_MAX, 0);
   double pMin = ChartGetDouble(0, CHART_PRICE_MIN, 0);
   if(pMax <= pMin)
      return(false);
   int dummyX = 0, yTop = 0, yBot = 0;
   if(!ChartTimePriceToXY(0, 0, curBar, pMax, dummyX, yTop) ||
      !ChartTimePriceToXY(0, 0, curBar, pMin, dummyX, yBot) || yBot <= yTop)
     {
      yTop = 0;
      yBot = chartH - 1;
     }

   SchRightLbl items[];
   int cnt = 0;
   int y = 0;

   // 1. Today's Pivot levels
   if(g_pvShowLabels && g_pvTodayPP > 0.0)
     {
      for(int k = 0; k < 7; k++)
        {
         if(!g_pvShowL3 && (k == 0 || k == 6))
            continue;
         double px = g_pvTodayLv[k];
         if(px <= 0.0)
            continue;
         y = SchPvPriceToY(px, pMax, pMin, yTop, yBot);
         if(y < lh || y > chartH - lh)
            continue;
         ArrayResize(items, cnt + 1, 64);
         items[cnt].price  = px;
         items[cnt].y      = y;
         items[cnt].prio   = SCH_PV_PRIOS[k];
         items[cnt].clr    = SchPvColor(k);
         items[cnt].text   = g_pvShowPrices
                             ? StringFormat("%s %s", SCH_PV_NAMES[k], DoubleToString(px, _Digits))
                             : SCH_PV_NAMES[k];
         items[cnt].boldUi = (SCH_PV_PRIOS[k] >= 80);
         cnt++;
        }
     }

   // 2. PDH / PDL
   if(g_pvShowLabels && g_pvShowPdhPdl && g_pvYestH > 0.0 && g_pvYestL > 0.0)
     {
      double pdPx[2] = {NormalizeDouble(g_pvYestH, _Digits), NormalizeDouble(g_pvYestL, _Digits)};
      string pdLb[2] = {"PDH", "PDL"};
      for(int k = 0; k < 2; k++)
        {
         y = SchPvPriceToY(pdPx[k], pMax, pMin, yTop, yBot);
         if(y < lh || y > chartH - lh)
            continue;
         ArrayResize(items, cnt + 1, 64);
         items[cnt].price  = pdPx[k];
         items[cnt].y      = y;
         items[cnt].prio   = 90;
         items[cnt].clr    = g_pvPdhPdlClr;
         items[cnt].text   = g_pvShowPrices
                             ? StringFormat("%s %s", pdLb[k], DoubleToString(pdPx[k], _Digits))
                             : pdLb[k];
         items[cnt].boldUi = true;
         cnt++;
        }
     }

   // 3. Round-number levels (skip half-levels when tightly packed to keep chart airy)
   if(g_pvShowRound && g_pvShowRnLbl && g_pvRnCount > 0)
     {
      bool showHalfLbl = (g_pvRnCount <= 22);
      for(int i = 0; i < g_pvRnCount; i++)
        {
         if(!g_pvRnIs00[i] && !showHalfLbl)
            continue;
         double px = g_pvRnPrices[i];
         y = SchPvPriceToY(px, pMax, pMin, yTop, yBot);
         if(y < lh || y > chartH - lh)
            continue;
         ArrayResize(items, cnt + 1, 64);
         items[cnt].price  = px;
         items[cnt].y      = y;
         items[cnt].prio   = g_pvRnIs00[i] ? 40 : 20;
         items[cnt].clr    = g_pvRnIs00[i] ? g_pvRn00Clr : g_pvRn50Clr;
         items[cnt].text   = DoubleToString(px, _Digits);
         items[cnt].boldUi = false;
         cnt++;
        }
     }

   // Sort descending by priority (insertion sort; cnt <= ~50)
   for(int i = 1; i < cnt; i++)
     {
      SchRightLbl cur = items[i];
      int j = i - 1;
      while(j >= 0 && items[j].prio < cur.prio)
        {
         items[j + 1] = items[j];
         j--;
        }
      items[j + 1] = cur;
     }

   int placedY[];
   int placedN = 0;
   int minGap  = lh + 1;
   int rEdge   = SchS(4);
   int slot    = 0;
   bool anyChanged = false;
   string rlSig = IntegerToString(cnt) + "|";

   for(int i = 0; i < cnt && slot < SCH_PV_MAX_RLBL; i++)
     {
      bool clash = false;
      for(int k = 0; k < placedN; k++)
        {
         if(MathAbs(items[i].y - placedY[k]) < minGap)
           {
            clash = true;
            break;
           }
        }
      if(clash)
         continue;
      ArrayResize(placedY, placedN + 1, 64);
      placedY[placedN++] = items[i].y;

      string font = items[i].boldUi ? SCH_PV_FONT_SEMI : SCH_PV_FONT_NUM;
      rlSig += IntegerToString(items[i].y) + ":" + items[i].text + ":" + IntegerToString((int)items[i].clr) + "|";
      bool hit = (g_pvRlCache[slot].shown &&
                  g_pvRlCache[slot].y    == items[i].y &&
                  g_pvRlCache[slot].text == items[i].text &&
                  g_pvRlCache[slot].clr  == items[i].clr &&
                  g_pvRlCache[slot].font == font);
      if(!hit)
        {
         if(SchSetLabelDiff("SCH_PV_RL_" + IntegerToString(slot), CORNER_RIGHT_UPPER, ANCHOR_RIGHT,
                            rEdge, items[i].y, items[i].text, items[i].clr, fs, font, "\n", true, 3))
            anyChanged = true;
         g_pvRlCache[slot].shown = true;
         g_pvRlCache[slot].y     = items[i].y;
         g_pvRlCache[slot].text  = items[i].text;
         g_pvRlCache[slot].clr   = items[i].clr;
         g_pvRlCache[slot].font  = font;
        }
      slot++;
     }

   if(slot > g_pvRlCreated)
      g_pvRlCreated = slot;
   for(int i = slot; i < g_pvRlCreated; i++)
     {
      if(g_pvRlCache[i].shown)
        {
         SchHideObj("SCH_PV_RL_" + IntegerToString(i));
         g_pvRlCache[i].shown = false;
         anyChanged = true;
        }
     }

   bool changed = (anyChanged || slot != g_pvRlShown || rlSig != g_pvLastRlSig);
   g_pvRlShown   = slot;
   g_pvLastRlSig = rlSig;
   return(changed);
  }

//+------------------------------------------------------------------+
bool SchPvUpdate(const bool force = false, const datetime curBarIn = 0, const datetime curD1In = 0,
                 const int chartWIn = 0, const int chartHIn = 0)
  {
   datetime curD1  = (curD1In > 0) ? curD1In : iTime(_Symbol, PERIOD_D1, 0);
   datetime curBar = (curBarIn > 0) ? curBarIn : iTime(_Symbol, _Period, 0);
   int chartW = (chartWIn > 0) ? chartWIn : (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   int chartH = (chartHIn > 0) ? chartHIn : (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   bool dirty = false;
   bool didD1 = false;

   if(curD1 > 0 && (force || curD1 != g_pvLastD1))
     {
      MqlRates d1[];
      ArraySetAsSeries(d1, true);
      int days = (g_pvView == SCH_VIEW_TODAY) ? 1 : g_pvDays;
      if(CopyRates(_Symbol, PERIOD_D1, 0, days + 1, d1) >= days + 1)
        {
         didD1      = true;
         g_pvLastD1 = d1[0].time;
         g_pvYestH  = d1[1].high;
         g_pvYestL  = d1[1].low;
         g_pvYestC  = d1[1].close;

         for(int d = 0; d < SCH_PV_MAX_DAYS; d++)
           {
            if(d >= days)
              {
               if(d < g_pvDaysHigh)
                  for(int k = 0; k < 7; k++)
                     SchHideObj(StringFormat("SCH_PV_D%d_L%d", d, k));
               continue;
              }

            double lv[];
            SchPvCalcLevels(d1[d + 1].high, d1[d + 1].low, d1[d + 1].close, lv);
            if(d == 0)
              {
               g_pvTodayPP = lv[3];
               for(int k = 0; k < 7; k++)
                  g_pvTodayLv[k] = NormalizeDouble(lv[k], _Digits);
              }

            datetime t1 = d1[d].time;
            datetime anchor = (curBar > 0) ? curBar : d1[0].time;
            datetime t2 = (d == 0) ? (anchor + (datetime)(PeriodSeconds(_Period) * 3)) : d1[d - 1].time;
            bool ray    = (d == 0);

            for(int k = 0; k < 7; k++)
              {
               string lName = StringFormat("SCH_PV_D%d_L%d", d, k);
               if(!g_pvShowL3 && (k == 0 || k == 6))
                 {
                  SchHideObj(lName);
                  continue;
                 }
               int w = (k == 3) ? g_pvPPWidth : g_pvLvlWidth;
               ENUM_LINE_STYLE s = (k == 3) ? STYLE_SOLID : g_pvLvlStyle;
               color c = SchPvColor(k);
               double px = NormalizeDouble(lv[k], _Digits);
               SchSetTrend(lName, t1, px, t2, px, c, s, w, ray);
              }
           }
         if(days > g_pvDaysHigh)
            g_pvDaysHigh = days;

         // Yesterday's High (PDH) & Low (PDL) horizontal rays for today
         if(g_pvShowPdhPdl && g_pvYestH > 0.0 && g_pvYestL > 0.0)
           {
            datetime t1 = d1[0].time;
            datetime anchor = (curBar > 0) ? curBar : d1[0].time;
            datetime t2 = anchor + (datetime)(PeriodSeconds(_Period) * 3);
            SchSetTrend("SCH_PV_PDH_L", t1, NormalizeDouble(g_pvYestH, _Digits), t2, NormalizeDouble(g_pvYestH, _Digits), g_pvPdhPdlClr, STYLE_DASH, 1, true);
            SchSetTrend("SCH_PV_PDL_L", t1, NormalizeDouble(g_pvYestL, _Digits), t2, NormalizeDouble(g_pvYestL, _Digits), g_pvPdhPdlClr, STYLE_DASH, 1, true);
           }
         else
           {
            SchHideObj("SCH_PV_PDH_L");
            SchHideObj("SCH_PV_PDL_L");
           }

         g_pvLastBar = curBar;
         g_pvRlDirty = true;
         dirty = true;
        }
     }
   else if(curBar != g_pvLastBar && curBar > 0)
     {
      g_pvLastBar = curBar;
      g_pvRlDirty = true;
     }

   if(SchPvDrawRoundNumbers(force, curD1))
      dirty = true;

   if(force || chartH != g_pvLastChartH || chartW != g_pvLastChartW)
     {
      g_pvLastChartH = chartH;
      g_pvLastChartW = chartW;
      g_pvRlDirty    = true;
     }

   if(g_pvRlDirty && curBar > 0)
     {
      g_pvRlDirty = false;
      if(SchPvDrawRightLabels(curBar, chartW, chartH))
         dirty = true;
     }

   // Poll bias & QuickLot state: O(1) GV check every tick when standby-capable, 5 s EA verification + fallback
   bool needUi = (force || didD1 || !g_pvUiDrawn);
   bool syncRn = force;
   if(didD1 && !g_pvStepSynced && g_pvAutoStep > 0.0)
     {
      g_pvStepSynced = true;
      syncRn         = true;
     }

   // Expire toast cleanly on the timer
   ulong nowMs = GetTickCount64();
   if(g_pvToastUntilMs > 0 && nowMs >= g_pvToastUntilMs)
     {
      g_pvToastTxt     = "";
      g_pvToastUntilMs = 0;
      needUi = true;
     }

   // "Loading..." restore only when SchQlAttach actually painted it
   if(g_pvShowQl && SchQlShowedLoading() && !SchQlIsReloading())
     {
      if(g_pvZen)
         SchQlClearLoadingFlag();
      else if(!needUi)
         needUi = true;
     }

   if(!needUi && g_pvShowBias && g_pvTodayPP > 0.0)
     {
      double px = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      if(px <= 0.0) px = iClose(_Symbol, _Period, 0);
      int dir = (px > g_pvTodayPP) ? 1 : (px < g_pvTodayPP ? -1 : 0);
      if(dir != g_pvBiasDir)
         needUi = true;
     }
   if(!needUi && g_pvShowQl)
     {
      datetime nowLoc = TimeLocal();
      int curSt = SchQlState();
      if(curSt >= 0)
        {
         // Periodically verify EA wasn't removed leaving an orphaned GV
         if(nowLoc - g_pvQlEaVerifyAt >= 5)
           {
            g_pvQlEaVerifyAt = nowLoc;
            if(!SchQlIsAttached())
              {
               GlobalVariableDel(SchQlGvName());
               curSt = -1;
              }
           }
        }
      if(curSt >= 0)
        {
         if(g_pvQlPendingTarget >= 0)
           {
            if(curSt == g_pvQlPendingTarget)
               g_pvQlPendingTarget = -1;
            else if(nowMs < g_pvQlPendingUntilMs)
               curSt = g_pvQlPendingTarget; // Hold optimistic state until EA acknowledges
            else
               g_pvQlPendingTarget = -1;
           }
         bool curQl = (curSt == 1);
         if(curSt != g_pvQlState || curQl != g_pvQlOn)
           {
            g_pvQlState     = curSt;
            g_pvQlOn        = curQl;
            g_pvQlCheckedAt = nowLoc;
            needUi          = true;
           }
        }
      else if(force || g_pvQlState >= 0 || nowLoc - g_pvQlCheckedAt >= 5)
        {
         g_pvQlCheckedAt     = nowLoc;
         g_pvQlPendingTarget = -1;
         bool curQl = SchQlIsAttached();
         if(g_pvQlState != -1 || curQl != g_pvQlOn)
           {
            g_pvQlState = -1;
            g_pvQlOn    = curQl;
            needUi      = true;
           }
        }
     }

   if(needUi)
     {
      SchPvDrawTopLeftUI(syncRn, curD1);
      dirty = true;
     }

   return(dirty);
  }

//+------------------------------------------------------------------+
//| Hotkey entry point (call from CHARTEVENT_KEYDOWN with lparam).   |
//| 'Z' toggles Zen; ignored while typing in the round-step editor.  |
//+------------------------------------------------------------------+
bool SchPvOnKey(const long keyCode)
  {
   if(keyCode == 27) // Esc cancels edit focus even while typing
     {
      g_pvEditingRn = false;
      return(false);
     }
   if(g_pvEditingRn)
      return(false);
   if(keyCode == 'Z')
     {
      SchPvToggleZen();
      return(true);
     }
   return(false);
  }

//+------------------------------------------------------------------+
bool SchPvOnEvent(const int id, const string &sparam, const datetime curBar = 0,
                  const int chartW = 0, const int chartH = 0, const long lparam = 0)
  {
   if(id == CHARTEVENT_KEYDOWN)
     {
      if(lparam == 27)
         g_pvEditingRn = false;
      return(false);
     }
   if(id == CHARTEVENT_CLICK)
     {
      g_pvEditingRn = false;
      return(false);
     }

   if(id == CHARTEVENT_OBJECT_CLICK && sparam != "SCH_PV_RN_ED")
      g_pvEditingRn = false;

   if(id == CHARTEVENT_OBJECT_CLICK && sparam == "SCH_PV_CLOSE")
     {
      g_pvBtnPressed = true;
      SchResetButtonState("SCH_PV_CLOSE");
      ChartClose(0);
      return(true);
     }
   if(id == CHARTEVENT_OBJECT_CLICK && sparam == "SCH_PV_RN_ED")
     {
      if(g_pvRoundDist <= 0.0)
         g_pvEditingRn = true;
      return(false);
     }
   if(id == CHARTEVENT_OBJECT_CLICK && sparam == "SCH_PV_QL")
     {
      g_pvBtnPressed = true;
      SchResetButtonState("SCH_PV_QL");
      int st = -1;
      int curUi = (g_pvQlPendingTarget >= 0) ? g_pvQlPendingTarget : g_pvQlState;
      if(SchQlToggleOrAttach(g_pvQlX, g_pvQlY, curUi, st))
        {
         if(st >= 0)
           {
            g_pvQlState          = st;
            g_pvQlOn             = (st == 1);
            g_pvQlPendingTarget  = st;
            g_pvQlPendingUntilMs = GetTickCount64() + 1500;
            g_pvQlCheckedAt      = TimeLocal();
            SchPvDrawTopLeftUI(false, g_pvLastD1);
           }
         else
            return(false); // SchQlAttach already flushed "Loading..." / reloaded
        }
      else
         SchPvDrawTopLeftUI(false, g_pvLastD1);
      return(true);
     }
   if(id == CHARTEVENT_OBJECT_ENDEDIT && sparam == "SCH_PV_RN_ED")
     {
      g_pvEditingRn = false;
      if(g_pvRoundDist > 0.0)
        {
         Print("SesChart: InpRoundDist override is active; set InpRoundDist = 0 to save a custom round step.");
         SchPvToast("InpRoundDist", SCH_CLR_WARN);
         SchPvDrawTopLeftUI(true, g_pvLastD1);
         return(true);
        }
      string txt = ObjectGetString(0, "SCH_PV_RN_ED", OBJPROP_TEXT);
      StringTrimLeft(txt);
      StringTrimRight(txt);
      bool isNum = (StringLen(txt) > 0);
      int dots = 0;
      int digits = 0;
      for(int i = 0; i < StringLen(txt) && isNum; i++)
        {
         ushort ch = StringGetCharacter(txt, i);
         if(ch == '.') { dots++; if(dots > 1) isNum = false; }
         else if(ch >= '0' && ch <= '9') digits++;
         else isNum = false;
        }
      if(digits <= 0)
         isNum = false;
      double v = isNum ? StringToDouble(txt) : -1.0;
      if(!isNum || v < 0.0 || (v > 0.0 && v < _Point))
        {
         SchPvToast("Invalid", SCH_CLR_BEAR);
         SchPvDrawTopLeftUI(true, g_pvLastD1);
         return(true);
        }
      if(SchPvSaveUserDist(v))
         SchPvToast(v > 0.0 ? "Saved" : "Auto", v > 0.0 ? SCH_CLR_BULL : SCH_CLR_ACCENT);
      else
         SchPvToast("Save err", SCH_CLR_BEAR);
      SchPvDrawTopLeftUI(true, g_pvLastD1);
      SchPvDrawRoundNumbers(true, g_pvLastD1);
      SchPvDrawRightLabels(curBar > 0 ? curBar : iTime(_Symbol, _Period, 0),
                           chartW > 0 ? chartW : (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0),
                           chartH > 0 ? chartH : (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0));
      return(true);
     }
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      if(!ChartGetInteger(0, CHART_BRING_TO_TOP))
         g_pvEditingRn = false;
      bool chg = SchPvDrawRoundNumbers(false, g_pvLastD1);
      // Reset sticky button state only when a button was interacted with
      if(g_pvBtnPressed)
        {
         SchResetButtonState("SCH_PV_CLOSE");
         SchResetButtonState("SCH_PV_QL");
         g_pvBtnPressed = false;
        }

      // Horizontal pan never moves Y coordinates: only price range / size / bar changes matter
      double pMin = ChartGetDouble(0, CHART_PRICE_MIN, 0);
      double pMax = ChartGetDouble(0, CHART_PRICE_MAX, 0);
      int cwNow = (chartW > 0) ? chartW : (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
      int chNow = (chartH > 0) ? chartH : (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
      datetime cbNow = (curBar > 0) ? curBar : iTime(_Symbol, _Period, 0);
      double pxTol = (pMax > pMin) ? MathMax(_Point, (pMax - pMin) / (double)MathMax(1, chNow) * 0.5) : _Point;
      bool viewChanged = (chg || cwNow != g_pvLastChartW || chNow != g_pvLastChartH ||
                          cbNow != g_pvLastBar ||
                          MathAbs(pMin - g_pvLastRlPMin) > pxTol ||
                          MathAbs(pMax - g_pvLastRlPMax) > pxTol);
      if(viewChanged)
        {
         g_pvLastChartW = cwNow;
         g_pvLastChartH = chNow;
         g_pvLastRlPMin = pMin;
         g_pvLastRlPMax = pMax;
         if(SchPvDrawRightLabels(cbNow, cwNow, chNow))
            chg = true;
        }
      if(g_pvShowQl)
        {
         int curSt = SchQlState();
         if(curSt >= 0 && g_pvQlPendingTarget >= 0)
           {
            if(curSt == g_pvQlPendingTarget)
               g_pvQlPendingTarget = -1;
            else if(GetTickCount64() < g_pvQlPendingUntilMs)
               curSt = g_pvQlPendingTarget;
            else
               g_pvQlPendingTarget = -1;
           }
         bool curQl = g_pvQlOn;
         if(curSt >= 0)
            curQl = (curSt == 1);
         else
           {
            // EA-name probe is expensive: throttle to once per 5 s
            datetime nowLoc = TimeLocal();
            if(nowLoc - g_pvQlCheckedAt >= 5)
              {
               g_pvQlCheckedAt = nowLoc;
               curQl = SchQlIsAttached();
              }
           }
         if(curSt != g_pvQlState || curQl != g_pvQlOn)
           {
            g_pvQlState = curSt;
            g_pvQlOn    = curQl;
            SchPvDrawTopLeftUI(false, g_pvLastD1);
            chg = true;
           }
        }
      return(chg);
     }
   return(false);
  }

#endif // __SESCHART_PIVOTS_MQH__
