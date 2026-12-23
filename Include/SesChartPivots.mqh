//+------------------------------------------------------------------+
//|                                             SesChart/Pivots.mqh  |
//|  Pooled Daily Pivots (Fib / Classic / Cam), PDH/PDL, Round       |
//|  Numbers (00/50) with cached RN_Step, collision-free right-edge |
//|  priority labels, compact top-left card matching QuickLot width, |
//|  Close chart button, and QuickLot EA loader button.              |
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

struct SchRightLbl
  {
   double price;
   int    y;
   int    prio;
   color  clr;
   string text;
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
color               g_pvRn00LineClr = SCH_CLR_RN00_LINE;
color               g_pvRn50LineClr = SCH_CLR_RN50_LINE;
color               g_pvRn00Clr     = SCH_CLR_RN00;
color               g_pvRn50Clr     = SCH_CLR_RN50;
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
long     g_pvLastRnLo    = 0;
long     g_pvLastRnHi    = 0;
double   g_pvLastRnStep  = 0.0;
datetime g_pvLastRnLeft  = 0;
datetime g_pvLastRnRight = 0;
double   g_pvRnPrices[SCH_PV_MAX_RN];
bool     g_pvRnIs00[SCH_PV_MAX_RN];
int      g_pvRlShown     = 0;
int      g_pvRlCreated   = 0;
bool     g_pvRlDirty     = true;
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
int      g_pvQlY              = 82;
int      g_pvCardRight        = 190;
int      g_pvCardBottom       = 78;

const string SCH_PV_NAMES[7] = {"S3","S2","S1","PP","R1","R2","R3"};
const int    SCH_PV_PRIOS[7] = {60, 70, 80, 100, 80, 70, 60};

//+------------------------------------------------------------------+
int SchPvRight()  { return(g_pvCardRight);  }
int SchPvBottom() { return(g_pvCardBottom); }

//+------------------------------------------------------------------+
string SchPvQlPosXName() { return("SCH_QL_POS_X_" + IntegerToString(ChartID())); }
string SchPvQlPosYName() { return("SCH_QL_POS_Y_" + IntegerToString(ChartID())); }

//+------------------------------------------------------------------+
void SchPvSetQlAnchor(const int x, const int y)
  {
   g_pvQlX = MathMax(0, x);
   g_pvQlY = MathMax(0, y);
   if(g_pvShowQl)
     {
      GlobalVariableTemp(SchPvQlPosXName());
      GlobalVariableSet(SchPvQlPosXName(), (double)g_pvQlX);
      GlobalVariableTemp(SchPvQlPosYName());
      GlobalVariableSet(SchPvQlPosYName(), (double)g_pvQlY);
     }
  }

//+------------------------------------------------------------------+
void SchPvDeinit(const int reason)
  {
   if(reason == REASON_REMOVE || reason == REASON_CLOSE || reason == REASON_PROGRAM)
     {
      string gx = SchPvQlPosXName();
      string gy = SchPvQlPosYName();
      if(GlobalVariableCheck(gx)) GlobalVariableDel(gx);
      if(GlobalVariableCheck(gy)) GlobalVariableDel(gy);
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
               const bool showQl = true, const int topY = 18)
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
   g_pvY0          = topY;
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
   g_pvLastRnLo    = 0;
   g_pvLastRnHi    = 0;
   g_pvLastRnStep  = 0.0;
   g_pvLastRnLeft  = 0;
   g_pvLastRnRight = 0;
   g_pvRlShown     = 0;
   g_pvRlCreated   = 0;
   g_pvRlDirty     = true;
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
   g_pvQlX              = SchS(10);
   g_pvQlY              = topY + SchS(64);
   g_pvCardRight        = SchS(190);
   g_pvCardBottom       = topY + SchS(59);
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
//| Compact native top-left card (~180x60 px @ 100% DPI):            |
//|   Row 1: BULL · PP                         [×] (1-click muted)   |
//|   Row 2: C <px> (when PDH/PDL on) / H L C                        |
//|   Row 3: RN: [0.00500]                     [QuickLot]            |
//+------------------------------------------------------------------+
void SchPvDrawTopLeftUI(const bool syncRoundBox = false)
  {
   bool hasBias  = g_pvShowBias;
   bool biasLive = (hasBias && g_pvTodayPP > 0.0);
   bool hasYest  = (hasBias && g_pvShowYest && g_pvYestH > 0.0);
   bool hasRound = (g_pvShowRound && g_pvShowRnBox);
   bool hasClose = g_pvShowClose;
   bool hasQl    = g_pvShowQl;
   bool qlOn     = g_pvQlOn;

   if(!hasBias && !hasRound && !hasClose && !hasQl)
     {
      SchHideObj("SCH_PV_BG");
      SchHideObj("SCH_PV_ACC");
      SchHideObj("SCH_PV_BIAS");
      SchHideObj("SCH_PV_YEST");
      SchHideObj("SCH_PV_RN_CAP");
      SchHideObj("SCH_PV_RN_ED");
      SchHideObj("SCH_PV_CLOSE");
      SchHideObj("SCH_PV_QL");
      g_pvCardRight  = 0;
      g_pvCardBottom = 0;
      return;
     }

   int    fs = MathMax(6, g_pvFontSize - 1);
   double cw = 6.5;
   int    lh = 12;
   SchMeasureFont(fs, cw, lh);

   int x0   = SchS(10);
   int y0   = g_pvY0;
   int padX = SchS(7);
   int padY = SchS(4);
   int rowH = lh + SchS(2);
   int btnH = lh + SchS(4);
   int accW = MathMax(2, SchS(2));
   int gap  = SchS(8);

   string bTxt = "D1...";
   color  bClr = SCH_CLR_ACCENT;
   if(biasLive)
     {
      double px = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      if(px <= 0.0) px = iClose(_Symbol, _Period, 0);
      int dir = (px > g_pvTodayPP) ? 1 : (px < g_pvTodayPP ? -1 : 0);
      g_pvBiasDir = dir;
      bTxt = (dir > 0) ? "BULL \x00B7 PP" :
             (dir < 0) ? "BEAR \x00B7 PP" : "FLAT \x00B7 PP";
      bClr = (dir > 0) ? g_pvSClr : (dir < 0 ? g_pvRClr : g_pvPPClr);
     }
   else
      g_pvBiasDir = -99;

   string yTxt = "";
   if(hasYest)
     {
      if(g_pvShowPdhPdl)
         yTxt = "C " + DoubleToString(g_pvYestC, _Digits);
      else
         yTxt = StringFormat("H %s  L %s  C %s",
                             DoubleToString(g_pvYestH, _Digits),
                             DoubleToString(g_pvYestL, _Digits),
                             DoubleToString(g_pvYestC, _Digits));
     }

   string rnCap = "RN:";
   string rnFmt = "";
   if(hasRound)
     {
      double step  = SchPvRoundStep();
      double shown = g_pvShowHalf ? step * 0.5 : step;
      rnFmt = DoubleToString(shown, _Digits);
     }

   string closeTxt = "\x00D7";
   string qlTxt    = qlOn ? "QuickLot \x25CF" : "QuickLot";
   int closeW = MathMax(btnH, (int)MathCeil(2.2 * cw) + SchS(4));
   int qlW    = (int)MathCeil((StringLen(qlTxt) + 1.5) * cw) + SchS(8);
   int rnCapW = (int)MathCeil((StringLen(rnCap) + 0.5) * cw);
   int rnEdW  = (int)MathCeil((MathMax(StringLen(rnFmt), 7) + 1.5) * cw) + SchS(6);

   int wRow1 = (hasBias ? (int)MathCeil((MathMax(StringLen(bTxt), 9) + 0.5) * cw) : 0) + (hasClose ? closeW + gap : 0);
   int wRow2 = hasYest ? (int)MathCeil((StringLen(yTxt) + 0.5) * cw) : 0;
   int wRow3 = (hasRound ? (rnCapW + SchS(4) + rnEdW) : 0) + (hasQl ? qlW + gap : 0);

   int innerW = MathMax(wRow1, MathMax(wRow2, wRow3));
   int cardW  = innerW + padX * 2 + accW;

   int yCur = y0 + padY;
   int yBias = yCur;
   bool row2Shown = (hasYest || (g_pvShowBias && g_pvShowYest));
   if(hasBias || hasClose)
      yCur += MathMax(rowH, btnH) + (row2Shown ? SchS(1) : SchS(4));
   int yYest = yCur;
   if(row2Shown)
      yCur += rowH + SchS(2);
   int yRound = yCur;
   if(hasRound || hasQl)
      yCur += btnH;

   int cardH = (yCur - y0) + padY;
   g_pvCardRight  = x0 + cardW;
   g_pvCardBottom = y0 + cardH;
   SchPvSetQlAnchor(x0, y0 + cardH + SchS(5));

   // Strict back-to-front creation order: BG -> accent -> labels -> buttons/edit
   SchSetRect("SCH_PV_BG",  CORNER_LEFT_UPPER, x0, y0, cardW, cardH, SCH_CLR_BG, SCH_CLR_CARD_BD, 1);
   SchSetRect("SCH_PV_ACC", CORNER_LEFT_UPPER, x0, y0 + 1, accW, cardH - 2, bClr, bClr, 0);

   int ix = x0 + padX + accW;

   if(hasBias)
      SchSetLabel("SCH_PV_BIAS", CORNER_LEFT_UPPER, ANCHOR_LEFT_UPPER, ix, yBias + (MathMax(rowH, btnH) - lh) / 2,
                  bTxt, biasLive ? bClr : SCH_CLR_MUTED, fs, "Consolas Bold");
   else
      SchHideObj("SCH_PV_BIAS");

   if(hasYest)
      SchSetLabel("SCH_PV_YEST", CORNER_LEFT_UPPER, ANCHOR_LEFT_UPPER, ix, yYest + (rowH - lh) / 2,
                  yTxt, SCH_CLR_MUTED, fs, "Consolas");
   else
      SchHideObj("SCH_PV_YEST");

   if(hasRound)
      SchSetLabel("SCH_PV_RN_CAP", CORNER_LEFT_UPPER, ANCHOR_LEFT_UPPER, ix, yRound + (btnH - lh) / 2,
                  rnCap, SCH_CLR_MUTED, fs, "Consolas");
   else
      SchHideObj("SCH_PV_RN_CAP");

   if(hasClose)
      SchSetButton("SCH_PV_CLOSE", CORNER_LEFT_UPPER, x0 + cardW - padX - closeW, yBias,
                   closeW, btnH, closeTxt, SCH_CLR_MUTED, SCH_CLR_CLOSE_BG, SCH_CLR_CLOSE_BD,
                   fs + 1, "Consolas Bold", "Close this chart");
   else
      SchHideObj("SCH_PV_CLOSE");

   if(hasQl)
     {
      bool qlStandbyOn  = (g_pvQlState == 1);
      bool qlStandbyOff = (g_pvQlState == 0);
      bool qlLegacyOn   = (g_pvQlState < 0 && qlOn);
      color qlTxtClr = qlLegacyOn ? SCH_CLR_MUTED : SCH_CLR_TEXT;
      color qlBgClr  = qlStandbyOn ? SCH_CLR_QL_BG : SCH_CLR_BTN_BG;
      color qlBdClr  = qlStandbyOn ? SCH_CLR_ACCENT : (qlStandbyOff ? SCH_CLR_QL_BD : SCH_CLR_BTN_BD);
      string qlTip   = qlStandbyOn  ? "Hide QuickLot Panel (instant)" :
                       qlStandbyOff ? "Show QuickLot Panel (instant)" :
                       qlLegacyOn   ? "QuickLot Panel is already attached to this chart"
                                    : "Load QuickLot Panel EA on this chart (keeps drawings & indicators)";
      SchSetButton("SCH_PV_QL", CORNER_LEFT_UPPER, x0 + cardW - padX - qlW, yRound,
                   qlW, btnH, qlTxt, qlTxtClr, qlBgClr, qlBdClr,
                   fs, "Consolas", qlTip);
     }
   else
      SchHideObj("SCH_PV_QL");

   if(hasRound)
     {
      bool rnLocked = (g_pvRoundDist > 0.0);
      string edName = "SCH_PV_RN_ED";
      bool edCreated = false;
      if(ObjectFind(0, edName) < 0)
        {
         ObjectCreate(0, edName, OBJ_EDIT, 0, 0, 0);
         ObjectSetInteger(0, edName, OBJPROP_CORNER,       CORNER_LEFT_UPPER);
         ObjectSetInteger(0, edName, OBJPROP_ALIGN,        ALIGN_CENTER);
         ObjectSetInteger(0, edName, OBJPROP_FONTSIZE,     fs);
         ObjectSetString(0,  edName, OBJPROP_FONT,         "Consolas");
         ObjectSetInteger(0, edName, OBJPROP_BGCOLOR,      SCH_CLR_EDIT_BG);
         ObjectSetInteger(0, edName, OBJPROP_BORDER_COLOR, SCH_CLR_BTN_BD);
         ObjectSetInteger(0, edName, OBJPROP_SELECTABLE,   false);
         ObjectSetInteger(0, edName, OBJPROP_HIDDEN,       true);
         ObjectSetInteger(0, edName, OBJPROP_BACK,         false);
         ObjectSetInteger(0, edName, OBJPROP_ZORDER,       10);
         edCreated = true;
        }
      else
        {
         if(ObjectGetInteger(0, edName, OBJPROP_TIMEFRAMES) != OBJ_ALL_PERIODS)
            ObjectSetInteger(0, edName, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
         if(ObjectGetInteger(0, edName, OBJPROP_FONTSIZE) != fs)
            ObjectSetInteger(0, edName, OBJPROP_FONTSIZE, fs);
         if(ObjectGetInteger(0, edName, OBJPROP_BGCOLOR) != SCH_CLR_EDIT_BG)
            ObjectSetInteger(0, edName, OBJPROP_BGCOLOR, SCH_CLR_EDIT_BG);
        }

      if(edCreated || ObjectGetInteger(0, edName, OBJPROP_READONLY) != rnLocked)
         ObjectSetInteger(0, edName, OBJPROP_READONLY, rnLocked);
      color edClr = rnLocked ? SCH_CLR_MUTED : SCH_CLR_TEXT;
      if(edCreated || ObjectGetInteger(0, edName, OBJPROP_COLOR) != edClr)
         ObjectSetInteger(0, edName, OBJPROP_COLOR, edClr);

      int edX = ix + rnCapW + SchS(4);
      if(edCreated || ObjectGetInteger(0, edName, OBJPROP_XDISTANCE) != edX)
         ObjectSetInteger(0, edName, OBJPROP_XDISTANCE, edX);
      if(edCreated || ObjectGetInteger(0, edName, OBJPROP_YDISTANCE) != yRound)
         ObjectSetInteger(0, edName, OBJPROP_YDISTANCE, yRound);
      if(edCreated || ObjectGetInteger(0, edName, OBJPROP_XSIZE) != rnEdW)
         ObjectSetInteger(0, edName, OBJPROP_XSIZE, rnEdW);
      if(edCreated || ObjectGetInteger(0, edName, OBJPROP_YSIZE) != btnH)
         ObjectSetInteger(0, edName, OBJPROP_YSIZE, btnH);
      string edTip = g_pvRoundDist > 0.0
                     ? "Overridden by input InpRoundDist (set InpRoundDist = 0 to edit here)"
                     : "Distance between round-number lines (0 = auto)";
      if(edCreated || ObjectGetString(0, edName, OBJPROP_TOOLTIP) != edTip)
         ObjectSetString(0, edName, OBJPROP_TOOLTIP, edTip);
      if((edCreated || syncRoundBox) && ObjectGetString(0, edName, OBJPROP_TEXT) != rnFmt)
         ObjectSetString(0, edName, OBJPROP_TEXT, rnFmt);
     }
   else
      SchHideObj("SCH_PV_RN_ED");
  }

//+------------------------------------------------------------------+
//| Draw round-number horizontal rays (early-returns if unchanged).  |
//+------------------------------------------------------------------+
bool SchPvDrawRoundNumbers(const bool force, const datetime curD1 = 0)
  {
   if(!g_pvShowRound)
     {
      if(g_pvRnCount > 0)
        {
         for(int i = 0; i < SCH_PV_MAX_RN; i++)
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
      color clr = is00 ? g_pvRn00LineClr : g_pvRn50LineClr;
      ENUM_LINE_STYLE sty = is00 ? g_pvRn00Style : g_pvRn50Style;

      SchSetTrend("SCH_PV_RNL_" + IntegerToString(slot), tLeft, price, tRight, price, clr, sty, 1, true);
      g_pvRnPrices[slot] = price;
      g_pvRnIs00[slot]   = is00;
      slot++;
     }

   for(int i = slot; i < SCH_PV_MAX_RN; i++)
      SchHideObj("SCH_PV_RNL_" + IntegerToString(i));
   g_pvRnCount = slot;
   g_pvRlDirty = true;
   return(true);
  }

//+------------------------------------------------------------------+
//| Collision-free right-edge pixel labels for PP/R/S, PDH/PDL & RN. |
//| Priority: PP > PDH/PDL > R1/S1 > R2/S2 > R3/S3 > RN00 > RN50.    |
//+------------------------------------------------------------------+
bool SchPvDrawRightLabels(const datetime curBar, const int chartW, const int chartH)
  {
   if((!g_pvShowLabels && !g_pvShowRnLbl) || curBar <= 0 || chartH <= 40)
     {
      bool hid = (g_pvRlShown > 0);
      for(int i = 0; i < g_pvRlCreated; i++)
         SchHideObj("SCH_PV_RL_" + IntegerToString(i));
      g_pvRlShown = 0;
      return(hid);
     }

   double pMin = ChartGetDouble(0, CHART_PRICE_MIN, 0);
   double pMax = ChartGetDouble(0, CHART_PRICE_MAX, 0);
   if(pMax <= pMin)
      return(false);

   int dummyX = 0, yTop = 0, yBot = 0;
   if(!ChartTimePriceToXY(0, 0, curBar, pMax, dummyX, yTop) ||
      !ChartTimePriceToXY(0, 0, curBar, pMin, dummyX, yBot) ||
      yBot == yTop)
      return(false);

   double pSpan = pMax - pMin;
   double yScale = (double)(yBot - yTop) / pSpan;

   double cw = 7.0;
   int    lh = 14;
   SchMeasureFont(g_pvFontSize, cw, lh);

   SchRightLbl items[];
   int cnt = 0;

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
         int y = (int)MathRound(yTop + (pMax - px) * yScale);
         if(y < lh || y > chartH - lh)
            continue;
         ArrayResize(items, cnt + 1, 64);
         items[cnt].price = px;
         items[cnt].y     = y;
         items[cnt].prio  = SCH_PV_PRIOS[k];
         items[cnt].clr   = SchPvColor(k);
         items[cnt].text  = g_pvShowPrices
                            ? StringFormat("%s %s", SCH_PV_NAMES[k], DoubleToString(px, _Digits))
                            : SCH_PV_NAMES[k];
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
         int y = (int)MathRound(yTop + (pMax - pdPx[k]) * yScale);
         if(y < lh || y > chartH - lh)
            continue;
         ArrayResize(items, cnt + 1, 64);
         items[cnt].price = pdPx[k];
         items[cnt].y     = y;
         items[cnt].prio  = 90;
         items[cnt].clr   = g_pvPdhPdlClr;
         items[cnt].text  = g_pvShowPrices
                            ? StringFormat("%s %s", pdLb[k], DoubleToString(pdPx[k], _Digits))
                            : pdLb[k];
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
         int y = (int)MathRound(yTop + (pMax - px) * yScale);
         if(y < lh || y > chartH - lh)
            continue;
         ArrayResize(items, cnt + 1, 64);
         items[cnt].price = px;
         items[cnt].y     = y;
         items[cnt].prio  = g_pvRnIs00[i] ? 40 : 20;
         items[cnt].clr   = g_pvRnIs00[i] ? g_pvRn00Clr : g_pvRn50Clr;
         items[cnt].text  = DoubleToString(px, _Digits);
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
   int slot    = 0;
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

      rlSig += IntegerToString(items[i].y) + ":" + items[i].text + ":" + IntegerToString((int)items[i].clr) + "|";
      SchSetLabel("SCH_PV_RL_" + IntegerToString(slot), CORNER_RIGHT_UPPER, ANCHOR_RIGHT,
                  4, items[i].y, items[i].text, items[i].clr, g_pvFontSize, "Consolas", "\n", true);
      slot++;
     }

   if(slot > g_pvRlCreated)
      g_pvRlCreated = slot;
   for(int i = slot; i < g_pvRlCreated; i++)
      SchHideObj("SCH_PV_RL_" + IntegerToString(i));
   bool changed = (slot != g_pvRlShown || rlSig != g_pvLastRlSig);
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

         // Yesterday's High (PDH) & Low (PDL) horizontal rays for today
         if(g_pvShowPdhPdl && g_pvYestH > 0.0 && g_pvYestL > 0.0)
           {
            datetime t1 = d1[0].time;
            datetime anchor = (curBar > 0) ? curBar : d1[0].time;
            datetime t2 = anchor + (datetime)(PeriodSeconds(_Period) * 3);
            SchSetTrend("SCH_PV_PDH_L", t1, NormalizeDouble(g_pvYestH, _Digits), t2, NormalizeDouble(g_pvYestH, _Digits), g_pvPdhPdlClr, STYLE_DASHDOT, 1, true);
            SchSetTrend("SCH_PV_PDL_L", t1, NormalizeDouble(g_pvYestL, _Digits), t2, NormalizeDouble(g_pvYestL, _Digits), g_pvPdhPdlClr, STYLE_DASHDOT, 1, true);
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
   bool needUi = (force || didD1 || ObjectFind(0, "SCH_PV_BG") < 0);
   bool syncRn = force;
   if(didD1 && !g_pvStepSynced && g_pvAutoStep > 0.0)
     {
      g_pvStepSynced = true;
      syncRn         = true;
     }
   if(!needUi && g_pvShowQl && !SchQlIsReloading() &&
      ObjectFind(0, "SCH_PV_QL") >= 0 && ObjectGetString(0, "SCH_PV_QL", OBJPROP_TEXT) == "Loading...")
      needUi = true;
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
      ulong nowMs = GetTickCount64();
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
      SchPvDrawTopLeftUI(syncRn);
      dirty = true;
     }

   return(dirty);
  }

//+------------------------------------------------------------------+
bool SchPvOnEvent(const int id, const string &sparam, const datetime curBar = 0,
                  const int chartW = 0, const int chartH = 0)
  {
   if(id == CHARTEVENT_OBJECT_CLICK && sparam == "SCH_PV_CLOSE")
     {
      ObjectSetInteger(0, "SCH_PV_CLOSE", OBJPROP_STATE, false);
      ChartClose(0);
      return(true);
     }
   if(id == CHARTEVENT_OBJECT_CLICK && sparam == "SCH_PV_QL")
     {
      ObjectSetInteger(0, "SCH_PV_QL", OBJPROP_STATE, false);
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
            SchPvDrawTopLeftUI(false);
           }
         else
            return(false); // SchQlAttach already flushed "Loading..." / reloaded
        }
      else
         SchPvDrawTopLeftUI(false);
      return(true);
     }
   if(id == CHARTEVENT_OBJECT_ENDEDIT && sparam == "SCH_PV_RN_ED")
     {
      if(g_pvRoundDist > 0.0)
        {
         Print("SesChart: InpRoundDist override is active; set InpRoundDist = 0 to save a custom round step.");
         SchPvDrawTopLeftUI(true);
         return(true);
        }
      string txt = ObjectGetString(0, "SCH_PV_RN_ED", OBJPROP_TEXT);
      StringTrimLeft(txt);
      StringTrimRight(txt);
      bool isNum = (StringLen(txt) > 0);
      int dots = 0, digits = 0;
      for(int i = 0; i < StringLen(txt) && isNum; i++)
        {
         ushort ch = StringGetCharacter(txt, i);
         if(ch == '.') { dots++; if(dots > 1) isNum = false; }
         else if(ch >= '0' && ch <= '9') digits++;
         else isNum = false;
        }
      double v = (isNum && digits > 0) ? StringToDouble(txt) : -1.0;
      if(!isNum || digits == 0 || v < 0.0 || (v > 0.0 && v < _Point))
        {
         SchPvDrawTopLeftUI(true);
         return(true);
        }
      SchPvSaveUserDist(v);
      SchPvDrawTopLeftUI(true);
      SchPvDrawRoundNumbers(true);
      SchPvDrawRightLabels(curBar > 0 ? curBar : iTime(_Symbol, _Period, 0),
                           chartW > 0 ? chartW : (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0),
                           chartH > 0 ? chartH : (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0));
      return(true);
     }
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      bool chg = SchPvDrawRoundNumbers(false);
      // Reset sticky button state if user pressed down and dragged off a button
      if(ObjectFind(0, "SCH_PV_CLOSE") >= 0 && ObjectGetInteger(0, "SCH_PV_CLOSE", OBJPROP_STATE) != 0)
         ObjectSetInteger(0, "SCH_PV_CLOSE", OBJPROP_STATE, false);
      if(ObjectFind(0, "SCH_PV_QL") >= 0 && ObjectGetInteger(0, "SCH_PV_QL", OBJPROP_STATE) != 0)
         ObjectSetInteger(0, "SCH_PV_QL", OBJPROP_STATE, false);

      double pMin = ChartGetDouble(0, CHART_PRICE_MIN, 0);
      double pMax = ChartGetDouble(0, CHART_PRICE_MAX, 0);
      int cwNow = (chartW > 0) ? chartW : (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
      int chNow = (chartH > 0) ? chartH : (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
      datetime cbNow = (curBar > 0) ? curBar : iTime(_Symbol, _Period, 0);
      double yTol = MathMax(_Point, (pMax - pMin) / MathMax(1, chNow) * 0.5);
      bool viewChanged = (chg || cwNow != g_pvLastChartW || chNow != g_pvLastChartH ||
                          cbNow != g_pvLastBar ||
                          MathAbs(pMin - g_pvLastRlPMin) > yTol ||
                          MathAbs(pMax - g_pvLastRlPMax) > yTol);
      if(viewChanged)
        {
         g_pvLastChartW     = cwNow;
         g_pvLastChartH     = chNow;
         g_pvLastRlPMin     = pMin;
         g_pvLastRlPMax     = pMax;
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
         bool curQl = (curSt >= 0) ? (curSt == 1) : SchQlIsAttached();
         g_pvQlCheckedAt = TimeLocal();
         if(curSt != g_pvQlState || curQl != g_pvQlOn)
           {
            g_pvQlState = curSt;
            g_pvQlOn    = curQl;
            SchPvDrawTopLeftUI(false);
            chg = true;
           }
        }
      return(chg);
     }
   return(false);
  }

#endif // __SESCHART_PIVOTS_MQH__