//+------------------------------------------------------------------+
//|                                              SesChart/Panel.mqh  |
//|  Unified top-right dark slate card combining:                    |
//|   - Shaded header: Symbol TF · live Countdown + Mode + Collapse  |
//|   - PANEL_AUTO: Index/Oil -> IMM; FX -> instant 0ms CSM globals  |
//|   - Responsive stacking below top-left card on narrow charts     |
//|   - Diffed rendering + decoupled resize layout (zero extra load) |
//+------------------------------------------------------------------+
#ifndef __SESCHART_PANEL_MQH__
#define __SESCHART_PANEL_MQH__

#include "SesChartCore.mqh"
#include "SesChartCountdown.mqh"
#include "SesChartStopLine.mqh"
#include "SesChartPivots.mqh"
#include <IndexSessions.mqh>
#include <DailyPivotHit.mqh>

// Internal defaults required by IndexMomentumCore.mqh & IndexCashTrend.mqh (aligned with SES/IMM)
enum ENUM_SCH_IMM_TFMODE { IMM_TF_FIXED = 0, IMM_TF_CHART = 1 };
const ENUM_SCH_IMM_TFMODE InpTFMode        = IMM_TF_FIXED;
const ENUM_TIMEFRAMES     InpTimeframe     = PERIOD_M15;
const ENUM_TIMEFRAMES     InpConfirmTF     = PERIOD_H1;
const bool                InpUseMTF        = true;
const int                 InpROCPeriod     = 14;
const int                 InpATRPeriod     = 14;
const int                 InpSmoothPeriod  = 3;
const int                 InpADXPeriod     = 14;
const int                 InpADXSlope      = 3;
const double              InpADXTrend      = 23.0;
const int                 InpExtEMA        = 50;
const double              InpStretchEarly  = 3.0;
const double              InpStretchMax    = 5.5;
const double              InpMinValue      = 0.5;
const double              InpPrimaryWeight = 0.65;
const int                 InpRangeMinutes  = 30;

#include <IndexMomentumCore.mqh>
#include <IndexCashTrend.mqh>

enum ENUM_SCH_PANEL_MODE
  {
   SCH_PANEL_AUTO  = 0,  // Auto (Index/Oil -> IMM, FX -> CSM globals)
   SCH_PANEL_CSM   = 1,  // Currency Strength (instant from SES globals)
   SCH_PANEL_FMM   = 2,  // FX Momentum (single-symbol M15+H1)
   SCH_PANEL_INDEX = 3,  // Index Momentum + Cash Trend
   SCH_PANEL_NONE  = 4   // Off
  };

#define SCH_PN_ROWS 7

// Config
ENUM_SCH_PANEL_MODE g_pnActiveMode  = SCH_PANEL_CSM;
bool                g_pnIsIndex     = false;
bool                g_pnCollapsed   = false;
int                 g_pnMarginX     = 10;
int                 g_pnMarginY     = 18;
int                 g_pnFontSize    = 9;
double              g_pnMinSpread   = 1.0;
int                 g_pnCoilMins    = 120;
int                 g_pnNewsBefore  = 60;
int                 g_pnNewsAfter   = 10;

// Cached momentum & layout state
IMC_State   g_pnImc;
ICT_State   g_pnIct;
IXS_Session g_pnSess;
bool        g_pnImcReady   = false;
datetime    g_pnLastCalc   = 0;
datetime    g_pnLastIctAt  = 0;
datetime    g_pnLastIctM1  = 0;
string      g_pnLastCdTxt  = "";
color       g_pnLastCdClr  = clrSilver;
int         g_pnLastW      = 0;
string      g_pnLastSig    = "";
int         g_pnLastRows   = 0;
string      g_pnKTxt[SCH_PN_ROWS];
color       g_pnKClr[SCH_PN_ROWS];
string      g_pnVTxt[SCH_PN_ROWS];
string      g_pnVTip[SCH_PN_ROWS];
color       g_pnVClr[SCH_PN_ROWS];
bool        g_pnNewsActive = false;
string      g_pnNewsTip    = "\n";
ulong       g_pnNewsEvId   = 0;
string      g_pnNewsTitle  = "";
int         g_pnLastXLeft  = -1;
int         g_pnLastY0     = -1;
int         g_pnLastCardW  = 0;
int         g_pnLastCardH  = 0;
bool        g_pnStacked    = false;

// Parsed base/quote for CSM globals
string      g_pnBase       = "";
string      g_pnQuote      = "";

//+------------------------------------------------------------------+
bool SchPnIsStacked() { return(g_pnStacked && g_pnActiveMode != SCH_PANEL_NONE); }
int  SchPnBottom()    { return(g_pnLastCardH > 0 ? g_pnLastY0 + g_pnLastCardH : 0); }

//+------------------------------------------------------------------+
string SchPnGvCol()  { return("SCH_PN_COL_"  + IntegerToString(ChartID())); }
string SchPnGvMode() { return("SCH_PN_MODE_" + IntegerToString(ChartID())); }
string SchPnGvCls()  { return("SCH_PN_CLS_"  + IntegerToString(ChartID())); }

//+------------------------------------------------------------------+
void SchPnParseCurrencies(const string sym, string &base, string &quote)
  {
   string s = sym;
   StringToUpper(s);
   base  = "";
   quote = "";
   if(StringLen(s) < 6)
      return;
   string known[12] = {"USD","EUR","GBP","JPY","AUD","NZD","CAD","CHF","SGD","MXN","XAU","XAG"};
   string b = StringSubstr(s, 0, 3);
   string q = StringSubstr(s, 3, 3);
   bool bOk = false, qOk = false;
   for(int i = 0; i < 12; i++)
     {
      if(known[i] == b) bOk = true;
      if(known[i] == q) qOk = true;
     }
   if(bOk && qOk)
     {
      base  = b;
      quote = q;
     }
  }

//+------------------------------------------------------------------+
//| Creates only ATR handles (needMoveState=false skips iADX & iMA). |
//+------------------------------------------------------------------+
void SchPnEnsureImc()
  {
   if(g_pnImcReady)
      return;
   g_useMTF   = true;
   g_chartTF  = false;
   g_roc      = 14;
   g_atrN     = 14;
   g_smooth   = 3;
   g_adxSlope = 3;
   g_w        = 0.65;
   IMC_Setup();
   IMC_Reset(g_pnImc);
   if(!IMC_CreateHandles(g_pnImc, _Symbol, false))
     {
      IMC_Release(g_pnImc);
      g_pnImcReady = false;
      return;
     }
   ICT_Reset(g_pnIct);
   int ki = IXS_IndexOfSymbol(_Symbol);
   IXS_ResetSession(g_pnSess);
   if(ki >= 0)
      ParseSessSpec(g_kSess[ki], g_pnSess);
   g_pnLastIctAt = 0;
   g_pnLastIctM1 = 0;
   g_pnImcReady  = true;
  }

//+------------------------------------------------------------------+
void SchPnDeinit(const int reason)
  {
   if(g_pnImcReady)
     {
      IMC_Release(g_pnImc);
      g_pnImcReady = false;
     }
   if(reason == REASON_PARAMETERS)
     {
      if(GlobalVariableCheck(SchPnGvMode())) GlobalVariableDel(SchPnGvMode());
      if(GlobalVariableCheck(SchPnGvCls()))  GlobalVariableDel(SchPnGvCls());
     }
   else if(reason == REASON_REMOVE || reason == REASON_CLOSE || reason == REASON_PROGRAM)
     {
      if(GlobalVariableCheck(SchPnGvCol()))  GlobalVariableDel(SchPnGvCol());
      if(GlobalVariableCheck(SchPnGvMode())) GlobalVariableDel(SchPnGvMode());
      if(GlobalVariableCheck(SchPnGvCls()))  GlobalVariableDel(SchPnGvCls());
     }
  }

//+------------------------------------------------------------------+
void SchPnInit(const ENUM_SCH_PANEL_MODE mode, const int mx, const int my,
               const int fontSz, const double minSpread, const int chartWInit = 0,
               const int coilMins = 120, const int newsBefore = 60, const int newsAfter = 10)
  {
   g_pnMarginX    = mx;
   g_pnMarginY    = my;
   g_pnFontSize   = fontSz;
   g_pnMinSpread  = minSpread;
   g_pnCoilMins   = MathMax(0, coilMins);
   g_pnNewsBefore = MathMax(0, newsBefore);
   g_pnNewsAfter  = MathMax(0, newsAfter);
   g_pnNewsActive = false;
   g_pnNewsTip    = "\n";
   g_pnNewsEvId   = 0;
   g_pnNewsTitle  = "";
   g_pnLastCalc  = 0;
   g_pnLastIctAt = 0;
   g_pnLastIctM1 = 0;
   g_pnImcReady  = false;
   g_pnLastW     = (chartWInit > 0) ? chartWInit : (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   g_pnLastSig   = "";
   g_pnLastRows  = 0;
   g_pnLastXLeft = -1;
   g_pnLastY0    = -1;
   g_pnLastCardW = 0;
   g_pnLastCardH = 0;
   g_pnStacked   = false;
   g_pnLastCdTxt = "";
   g_pnLastCdClr = clrSilver;
   for(int i = 0; i < SCH_PN_ROWS; i++)
     {
      g_pnKClr[i] = SCH_CLR_MUTED;
      g_pnVTip[i] = "\n";
     }

   g_pnIsIndex = (IXS_IndexOfSymbol(_Symbol) >= 0);
   SchPnParseCurrencies(_Symbol, g_pnBase, g_pnQuote);

   int curCls = g_pnIsIndex ? 1 : 0;
   g_pnCollapsed = GlobalVariableCheck(SchPnGvCol()) && (GlobalVariableGet(SchPnGvCol()) >= 0.5);

   if(GlobalVariableCheck(SchPnGvMode()) && GlobalVariableCheck(SchPnGvCls()) &&
      (int)MathRound(GlobalVariableGet(SchPnGvCls())) == curCls)
     {
      int saved = (int)MathRound(GlobalVariableGet(SchPnGvMode()));
      if(saved >= SCH_PANEL_CSM && saved <= SCH_PANEL_INDEX &&
         (g_pnIsIndex || saved != SCH_PANEL_INDEX))
         g_pnActiveMode = (ENUM_SCH_PANEL_MODE)saved;
      else
         g_pnActiveMode = (mode == SCH_PANEL_AUTO) ? (g_pnIsIndex ? SCH_PANEL_INDEX : SCH_PANEL_CSM) : mode;
     }
   else
     {
      if(GlobalVariableCheck(SchPnGvMode())) GlobalVariableDel(SchPnGvMode());
      if(GlobalVariableCheck(SchPnGvCls()))  GlobalVariableDel(SchPnGvCls());
      if(mode == SCH_PANEL_AUTO)
         g_pnActiveMode = g_pnIsIndex ? SCH_PANEL_INDEX : SCH_PANEL_CSM;
      else
         g_pnActiveMode = mode;
     }
  }

//+------------------------------------------------------------------+
string SchPnModeTag()
  {
   switch(g_pnActiveMode)
     {
      case SCH_PANEL_CSM:   return("CSM");
      case SCH_PANEL_FMM:   return("FMM");
      case SCH_PANEL_INDEX: return("IMM");
      default:              return("OFF");
     }
  }

//+------------------------------------------------------------------+
void SchPnHideBody()
  {
   for(int i = 0; i < SCH_PN_ROWS; i++)
     {
      SchHideObj("SCH_PN_K" + IntegerToString(i));
      SchHideObj("SCH_PN_V" + IntegerToString(i));
     }
  }

//+------------------------------------------------------------------+
void SchPnHideAll()
  {
   SchHideObj("SCH_PN_BG");
   SchHideObj("SCH_PN_HD_BG");
   SchHideObj("SCH_PN_ACC");
   SchHideObj("SCH_PN_DIV");
   SchHideObj("SCH_PN_HD");
   SchHideObj("SCH_PN_CD");
   SchHideObj("SCH_PN_MODE");
   SchHideObj("SCH_PN_MIN");
   SchPnHideBody();
  }

//+------------------------------------------------------------------+
string SchPnFmtAge(const long ageSec)
  {
   long mins = MathMax(0, ageSec) / 60;
   if(mins <= 0) return("now");
   if(mins < 60) return(StringFormat("%dm", (int)mins));
   int h = (int)(mins / 60);
   int m = (int)(mins % 60);
   return(m > 0 ? StringFormat("%dh%02dm", h, m) : StringFormat("%dh", h));
  }

//+------------------------------------------------------------------+
//| Check SES COIL 3+ GVs for either currency of _Symbol within      |
//| g_pnCoilMins minutes. Uses SES_CLG_* (GMT) when present, falling |
//| back to legacy SES_CL_* (server time).                           |
//+------------------------------------------------------------------+
bool SchPnCheckCoil(const int refDir, string &outVal, string &outTip, color &outClr)
  {
   if(g_pnCoilMins <= 0 || g_pnBase == "" || g_pnQuote == "")
      return(false);

   long maxAge = (long)g_pnCoilMins * 60;
   datetime nowGmt = TimeGMT();
   datetime nowSrv = TimeTradeServer();

   string ccys[4]  = {g_pnBase, g_pnBase, g_pnQuote, g_pnQuote};
   int    sides[4] = {1, -1, 1, -1};
   int    pDirs[4] = {1, -1, -1, 1}; // implied pair direction (+1 BUY, -1 SELL)

   long   bestAge     = maxAge + 1;
   string bestTag     = "";
   int    bestCnt     = 0;
   int    bestPairDir = 0;
   string tipParts    = "";

   for(int i = 0; i < 4; i++)
     {
      string suf = ccys[i] + (sides[i] > 0 ? "_P" : "_N");
      string gGmt = "SES_CLG_" + suf;
      string gSrv = "SES_CL_"  + suf;
      long age = -1;
      bool found = false;
      if(GlobalVariableCheck(gGmt))
        {
         long at = (long)GlobalVariableGet(gGmt);
         if(at > 0) { age = (long)nowGmt - at; found = true; }
        }
      else if(GlobalVariableCheck(gSrv))
        {
         long at = (long)GlobalVariableGet(gSrv);
         if(at > 0) { age = (long)nowSrv - at; found = true; }
        }
      if(!found || age < -60 || age > maxAge)
         continue;
      if(age < 0) age = 0;

      int cnt = GlobalVariableCheck("SES_CLN_" + suf) ? (int)MathRound(GlobalVariableGet("SES_CLN_" + suf)) : 0;
      string tag = ccys[i] + (sides[i] > 0 ? "+" : "-");
      string item = (cnt >= 3)
                    ? StringFormat("%s (%d) %s", tag, cnt, SchPnFmtAge(age))
                    : StringFormat("%s %s", tag, SchPnFmtAge(age));
      tipParts += (tipParts == "" ? "COIL " : " | ") + item + (pDirs[i] > 0 ? " [BUY]" : " [SELL]");

      if(age < bestAge)
        {
         bestAge     = age;
         bestTag     = tag;
         bestCnt     = cnt;
         bestPairDir = pDirs[i];
        }
     }

   if(bestTag == "")
      return(false);

   bool directMember = false;
   string gMem = "SES_CLM_" + g_pnBase + g_pnQuote;
   if(GlobalVariableCheck(gMem))
     {
      long mAt = (long)GlobalVariableGet(gMem);
      long mAge = (long)nowGmt - mAt;
      if(mAt > 0 && mAge >= -60 && mAge <= maxAge)
         directMember = true;
     }

   outVal = (bestCnt >= 3)
            ? StringFormat("%s (%d) %s", bestTag, bestCnt, SchPnFmtAge(bestAge))
            : StringFormat("%s %s", bestTag, SchPnFmtAge(bestAge));

   bool opposite = (refDir != 0 && bestPairDir != refDir);
   outClr = opposite ? SCH_CLR_MUTED : SCH_CLR_WARN;
   outTip = tipParts + (directMember ? (" (" + g_pnBase + g_pnQuote + " in coil)") : "")
            + (opposite ? " (opposite to current bias)" : "");
   return(true);
  }

//+------------------------------------------------------------------+
//| Calendar currencies relevant to _Symbol (FX, Metals, Indices/Oil)|
//+------------------------------------------------------------------+
int SchPnNewsCurrencies(string &out[])
  {
   ArrayResize(out, 0);
   if(g_pnBase != "" && g_pnQuote != "")
     {
      if(g_pnBase != "XAU" && g_pnBase != "XAG")
        { int n = ArraySize(out); ArrayResize(out, n + 1); out[n] = g_pnBase; }
      if(g_pnQuote != "XAU" && g_pnQuote != "XAG")
        { int n = ArraySize(out); ArrayResize(out, n + 1); out[n] = g_pnQuote; }
      if((g_pnBase == "XAU" || g_pnBase == "XAG") && g_pnQuote != "USD")
        { int n = ArraySize(out); ArrayResize(out, n + 1); out[n] = "USD"; }
      return(ArraySize(out));
     }
   int ki = IXS_IndexOfSymbol(_Symbol);
   string ccy = "";
   if(ki >= 0)
     {
      string kn = g_kName[ki];
      if(kn == "US500" || kn == "NAS100" || kn == "US30" || kn == "US2000" || kn == "XTIUSD" || kn == "XBRUSD")
         ccy = "USD";
      else if(kn == "GER40" || kn == "EU50" || kn == "FRA40" || kn == "E35" || kn == "NETH25")
         ccy = "EUR";
      else if(kn == "UK100")  ccy = "GBP";
      else if(kn == "JP225")  ccy = "JPY";
      else if(kn == "AUS200") ccy = "AUD";
      else if(kn == "CA60")   ccy = "CAD";
      else if(kn == "SWI20")  ccy = "CHF";
     }
   if(ccy == "")
     {
      string pc = SymbolInfoString(_Symbol, SYMBOL_CURRENCY_PROFIT);
      StringToUpper(pc);
      if(StringLen(pc) == 3)
         ccy = pc;
     }
   if(ccy != "")
     {
      ArrayResize(out, 1);
      out[0] = ccy;
     }
   return(ArraySize(out));
  }

//+------------------------------------------------------------------+
//| Format countdown for red news: "in 42m", "in <1m", "NOW", "+4m"  |
//+------------------------------------------------------------------+
string SchPnFmtNewsLeft(const long leftSec)
  {
   if(leftSec > 0)
     {
      if(leftSec < 60) return("in <1m");
      int m = (int)((leftSec + 59) / 60);
      if(m >= 60)
        {
         int h = m / 60, r = m % 60;
         return(r > 0 ? StringFormat("in %dh%02dm", h, r) : StringFormat("in %dh", h));
        }
      return(StringFormat("in %dm", m));
     }
   long past = -leftSec;
   if(past < 60) return("NOW");
   return(StringFormat("+%dm", (int)(past / 60)));
  }

//+------------------------------------------------------------------+
//| Check SesCompanion RED news GVs within [-after, +before] mins.   |
//+------------------------------------------------------------------+
bool SchPnCheckNews(string &outVal, string &outTitle, string &outTip)
  {
   outVal = ""; outTitle = ""; outTip = "\n";
   if(g_pnNewsBefore <= 0 && g_pnNewsAfter <= 0)
      return(false);
   if(!GlobalVariableCheck("SCP_RN_HB"))
      return(false);
   datetime nowGmt = TimeGMT();
   long hb = (long)GlobalVariableGet("SCP_RN_HB");
   if(hb <= 0 || MathAbs((long)nowGmt - hb) > 300)
      return(false);

   string ccys[];
   int nC = SchPnNewsCurrencies(ccys);
   if(nC <= 0)
      return(false);

   long beforeSec = (long)g_pnNewsBefore * 60;
   long afterSec  = (long)g_pnNewsAfter  * 60;

   string bestCcy  = "";
   long   bestLeft = 0;
   long   bestAbs  = beforeSec + afterSec + 1;
   ulong  bestEv   = 0;
   int    bestCnt  = 0;
   string tipAll   = "";

   for(int i = 0; i < nC; i++)
     {
      string ccy = ccys[i];
      string gT  = "SCP_RN_T_" + ccy;
      if(!GlobalVariableCheck(gT))
         continue;
      long evUtc = (long)GlobalVariableGet(gT);
      if(evUtc <= 0)
         continue;
      long left = evUtc - (long)nowGmt;
      if(left > beforeSec || left < -afterSec)
         continue;
      ulong evId = GlobalVariableCheck("SCP_RN_E_" + ccy) ? (ulong)MathRound(GlobalVariableGet("SCP_RN_E_" + ccy)) : 0;
      int   cnt  = GlobalVariableCheck("SCP_RN_N_" + ccy) ? (int)MathRound(GlobalVariableGet("SCP_RN_N_" + ccy)) : 1;
      if(cnt < 1) cnt = 1;

      string evName = "";
      if(evId > 0)
        {
         if(evId == g_pnNewsEvId)
            evName = g_pnNewsTitle;
         else
           {
            MqlCalendarEvent ev;
            if(CalendarEventById(evId, ev))
               evName = ev.name;
           }
        }
      string piece = ccy + (evName != "" ? (" " + evName) : " High-Impact")
                     + (cnt > 1 ? StringFormat(" (+%d)", cnt - 1) : "")
                     + " " + SchPnFmtNewsLeft(left);
      tipAll += (tipAll == "" ? "RED NEWS: " : " | ") + piece;

      long a = MathAbs(left);
      if(bestCcy == "" || a < bestAbs)
        {
         bestCcy  = ccy;
         bestLeft = left;
         bestAbs  = a;
         bestEv   = evId;
         bestCnt  = cnt;
        }
     }

   if(bestCcy == "")
      return(false);

   if(bestEv > 0 && bestEv != g_pnNewsEvId)
     {
      MqlCalendarEvent ev;
      g_pnNewsEvId  = bestEv;
      g_pnNewsTitle = CalendarEventById(bestEv, ev) ? ev.name : "";
     }
   else if(bestEv == 0)
     {
      g_pnNewsEvId  = 0;
      g_pnNewsTitle = "";
     }

   outVal = bestCcy + (bestCnt > 1 ? StringFormat(" x%d ", bestCnt) : " ") + SchPnFmtNewsLeft(bestLeft);
   if(g_pnNewsTitle != "")
     {
      outTitle = g_pnNewsTitle;
      if(StringLen(outTitle) > 19)
         outTitle = StringSubstr(outTitle, 0, 18) + ".";
     }
   outTip = tipAll;
   return(true);
  }

//+------------------------------------------------------------------+
string SchPnPivotText(const int dir, color &outClr)
  {
   int level = 0;
   double pp = 0.0, ext = 0.0, lv[3];
   if(!PivotHit(_Symbol, dir >= 0 ? 1 : -1, level, pp, lv, ext))
     {
      outClr = SCH_CLR_DIM;
      return("load...");
     }
   if(level == 0)
     {
      outClr = SCH_CLR_BULL;
      return("clear");
     }
   string tag = (dir >= 0) ? ("R" + IntegerToString(level)) : ("S" + IntegerToString(level));
   outClr = (level >= 3) ? SCH_CLR_BEAR : (level == 2 ? SCH_CLR_WARN : SCH_CLR_MUTED);
   return(level >= 3 ? (tag + " HIT") : (tag + " near"));
  }

//+------------------------------------------------------------------+
//| Compact native top-right card (~170x70 px @ 100% DPI)            |
//+------------------------------------------------------------------+
bool SchPnDraw(const int chartWIn, const string cdTxt, const color cdClr, const bool force)
  {
   int    fs = MathMax(6, g_pnFontSize - 2);
   double cw = 6.5;
   int    lh = 12;
   SchMeasureFont(fs, cw, lh);

   int chartW = (chartWIn > 0) ? chartWIn : (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   if(chartW < 200) chartW = 800;

   int padX = SchS(6);
   int padY = SchS(4);
   int btnH = lh + SchS(3);
   int hdH  = btnH + SchS(5);
   int rowH = lh + SchS(2);
   int accW = MathMax(2, SchS(2));

   int modeW  = (int)MathCeil(3.8 * cw) + SchS(8);
   int minW   = MathMax(btnH, (int)MathCeil(2.0 * cw) + SchS(4));
   string hd  = _Symbol + " " + SchTfName(_Period);
   int hdTxtW = (int)MathCeil((StringLen(hd) + 0.5) * cw);
   int cdTxtW = (int)MathCeil((MathMax(StringLen(cdTxt), 5) + 0.5) * cw);

   int minHeadW = hdTxtW + SchS(8) + cdTxtW + SchS(8) + modeW + SchS(4) + minW;
   int maxBodyW = 0;
   int nRows    = g_pnCollapsed ? 0 : g_pnLastRows;
   for(int i = 0; i < nRows; i++)
     {
      int rw = (int)MathCeil((StringLen(g_pnKTxt[i]) + StringLen(g_pnVTxt[i]) + 2.5) * cw);
      if(rw > maxBodyW) maxBodyW = rw;
     }
   int cardW = MathMax(minHeadW, maxBodyW) + padX * 2 + accW;
   int cardH = g_pnCollapsed ? hdH : (hdH + SchS(3) + nRows * rowH + padY);
   int xLeft = MathMax(SchS(10), chartW - g_pnMarginX - cardW);
   int y0    = g_pnMarginY;

   // Responsive narrow-chart stacking: avoid painting over top-left card
   int pvR = SchPvRight();
   int pvB = SchPvBottom();
   g_pnStacked = false;
   if(pvR > 0 && xLeft < pvR + SchS(8))
     {
      xLeft = SchS(10);
      y0    = pvB + SchS(5);
      g_pnStacked = true;
     }

   string sig = StringFormat("%d|%d|%d|%d|%d|%d|%s|%d|", xLeft, y0, cardW, cardH, g_pnCollapsed ? 1 : 0, g_pnNewsActive ? 1 : 0, cdTxt, (int)cdClr);
   for(int i = 0; i < nRows; i++)
      sig += g_pnKTxt[i] + ":" + IntegerToString((int)g_pnKClr[i]) + "=" + g_pnVTxt[i] + ":" + IntegerToString((int)g_pnVClr[i]) + ":" + g_pnVTip[i] + "|";

   if(!force && sig == g_pnLastSig && xLeft == g_pnLastXLeft && y0 == g_pnLastY0 &&
      cardW == g_pnLastCardW && cardH == g_pnLastCardH)
      return(false);

   g_pnLastSig   = sig;
   g_pnLastXLeft = xLeft;
   g_pnLastY0    = y0;
   g_pnLastCardW = cardW;
   g_pnLastCardH = cardH;

   color bdClr  = g_pnNewsActive ? SCH_CLR_BEAR : SCH_CLR_CARD_BD;
   color accClr = g_pnNewsActive ? SCH_CLR_BEAR : SCH_CLR_ACCENT;

   // Strict back-to-front creation order: BG -> header strip -> accent -> divider -> labels -> buttons
   SchSetRect("SCH_PN_BG",    CORNER_LEFT_UPPER, xLeft, y0, cardW, cardH, SCH_CLR_BG, bdClr, 1);
   SchSetRect("SCH_PN_HD_BG", CORNER_LEFT_UPPER, xLeft + 1, y0 + 1, cardW - 2, g_pnCollapsed ? (hdH - 2) : (hdH - 1), SCH_CLR_HEADER, SCH_CLR_HEADER, 0);
   SchSetRect("SCH_PN_ACC",   CORNER_LEFT_UPPER, xLeft, y0 + 1, accW, cardH - 2, accClr, accClr, 0);
   if(!g_pnCollapsed)
      SchSetRect("SCH_PN_DIV", CORNER_LEFT_UPPER, xLeft + accW, y0 + hdH, cardW - accW - 1, 1, SCH_CLR_DIV, SCH_CLR_DIV, 0);
   else
      SchHideObj("SCH_PN_DIV");

   int btnY  = y0 + (hdH - btnH) / 2;
   int txtY  = y0 + (hdH - lh) / 2;
   int xMin  = xLeft + cardW - padX - minW;
   int xMode = xMin - SchS(4) - modeW;
   int xCd   = xMode - SchS(8);

   SchSetLabel("SCH_PN_HD", CORNER_LEFT_UPPER, ANCHOR_LEFT_UPPER,
               xLeft + padX + accW, txtY, hd, g_pnNewsActive ? SCH_CLR_BEAR : SCH_CLR_TEXT, fs, "Consolas Bold", g_pnNewsActive ? g_pnNewsTip : "\n");
   SchSetLabel("SCH_PN_CD", CORNER_LEFT_UPPER, ANCHOR_RIGHT_UPPER,
               xCd, txtY, cdTxt, cdClr, fs, "Consolas Bold");

   for(int i = 0; i < SCH_PN_ROWS; i++)
     {
      string kn = "SCH_PN_K" + IntegerToString(i);
      string vn = "SCH_PN_V" + IntegerToString(i);
      if(g_pnCollapsed || i >= nRows)
        {
         SchHideObj(kn);
         SchHideObj(vn);
         continue;
        }
      int ry = y0 + hdH + SchS(3) + i * rowH + (rowH - lh) / 2;
      SchSetLabel(kn, CORNER_LEFT_UPPER, ANCHOR_LEFT_UPPER,
                  xLeft + padX + accW, ry, g_pnKTxt[i], g_pnKClr[i], fs, g_pnKClr[i] == SCH_CLR_BEAR ? "Consolas Bold" : "Consolas", g_pnVTip[i]);
      SchSetLabel(vn, CORNER_LEFT_UPPER, ANCHOR_RIGHT_UPPER,
                  xLeft + cardW - padX, ry, g_pnVTxt[i], g_pnVClr[i], fs, "Consolas Bold", g_pnVTip[i]);
     }

   SchSetButton("SCH_PN_MODE", CORNER_LEFT_UPPER, xMode, btnY, modeW, btnH,
                SchPnModeTag(), SCH_CLR_ACCENT, SCH_CLR_BTN_BG, SCH_CLR_BTN_BD,
                fs, "Consolas", "Switch panel mode");
   SchSetButton("SCH_PN_MIN", CORNER_LEFT_UPPER, xMin, btnY, minW, btnH,
                g_pnCollapsed ? "+" : "\x2212", SCH_CLR_TEXT, SCH_CLR_BTN_BG, SCH_CLR_BTN_BD,
                fs, "Consolas Bold", g_pnCollapsed ? "Expand panel" : "Collapse panel");

   return(true);
  }

//+------------------------------------------------------------------+
bool SchPnLayout(const int chartWIn = 0)
  {
   if(g_pnActiveMode == SCH_PANEL_NONE)
      return(false);
   return(SchPnDraw(chartWIn, SchCdText(), SchCdColor(), false));
  }

//+------------------------------------------------------------------+
bool SchPnUpdate(const bool force = false, const int chartWIn = 0)
  {
   if(g_pnActiveMode == SCH_PANEL_NONE)
     {
      if(force)
        {
         SchPnHideAll();
         return(true);
        }
      return(false);
     }

   datetime now   = TimeLocal();
   string   cdTxt = SchCdText();
   color    cdClr = SchCdColor();
   bool     cdChg = (cdTxt != g_pnLastCdTxt || cdClr != g_pnLastCdClr);
   bool     needBody = force || (now - g_pnLastCalc >= 5);

   if(!cdChg && !needBody)
      return(false);

   // Fast path: only countdown text changed (no font measure, no data recalc)
   if(!needBody && StringLen(cdTxt) == StringLen(g_pnLastCdTxt) && ObjectFind(0, "SCH_PN_CD") >= 0)
     {
      g_pnLastCdTxt = cdTxt;
      g_pnLastCdClr = cdClr;
      if(ObjectGetInteger(0, "SCH_PN_CD", OBJPROP_TIMEFRAMES) != OBJ_ALL_PERIODS)
         ObjectSetInteger(0, "SCH_PN_CD", OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
      if(ObjectGetInteger(0, "SCH_PN_CD", OBJPROP_COLOR) != cdClr)
         ObjectSetInteger(0, "SCH_PN_CD", OBJPROP_COLOR, cdClr);
      if(ObjectGetString(0, "SCH_PN_CD", OBJPROP_TEXT) != cdTxt)
         ObjectSetString(0, "SCH_PN_CD", OBJPROP_TEXT, cdTxt);
      return(true);
     }

   g_pnLastCalc  = now;
   g_pnLastCdTxt = cdTxt;
   g_pnLastCdClr = cdClr;

   int nRows = 0;
   int panelDir = 0;
   for(int i = 0; i < SCH_PN_ROWS; i++)
     {
      g_pnKClr[i] = SCH_CLR_MUTED;
      g_pnVTip[i] = "\n";
     }

   string newsVal = "", newsTitle = "", newsTip = "\n";
   g_pnNewsActive = SchPnCheckNews(newsVal, newsTitle, newsTip);
   g_pnNewsTip    = newsTip;

   if(!g_pnCollapsed)
     {
      if(g_pnActiveMode == SCH_PANEL_CSM)
        {
         double gvTime = GlobalVariableCheck("CSM_SC_TIME") ? GlobalVariableGet("CSM_SC_TIME") : 0.0;
         bool fresh = (gvTime > 0.0 && MathAbs((double)now - gvTime) <= 180.0);
         string gvB = "CSM_SC_" + g_pnBase;
         string gvQ = "CSM_SC_" + g_pnQuote;

         if(g_pnBase == "" || g_pnQuote == "")
           {
            g_pnKTxt[0] = "CSM"; g_pnVTxt[0] = "non-FX"; g_pnVClr[0] = SCH_CLR_MUTED;
            nRows = 1;
           }
         else if(!fresh || !GlobalVariableCheck(gvB) || !GlobalVariableCheck(gvQ))
           {
            g_pnKTxt[0] = "CSM"; g_pnVTxt[0] = "no SES"; g_pnVClr[0] = SCH_CLR_WARN;
            nRows = 1;
           }
         else
           {
            double sb  = GlobalVariableGet(gvB);
            double sq  = GlobalVariableGet(gvQ);
            double gap = sb - sq;
            int dir = (gap >= g_pnMinSpread) ? 1 : (gap <= -g_pnMinSpread ? -1 : 0);
            panelDir = dir;

            g_pnKTxt[0] = g_pnBase + "/" + g_pnQuote;
            g_pnVTxt[0] = StringFormat("%+.2f/%+.2f", sb, sq);
            g_pnVClr[0] = SCH_CLR_TEXT;

            g_pnKTxt[1] = "Spr";
            g_pnVTxt[1] = StringFormat("%+.2f %s", gap,
                                       dir > 0 ? "BUY" : (dir < 0 ? "SELL" : "FLAT"));
            g_pnVClr[1] = (dir > 0) ? SCH_CLR_BULL : (dir < 0 ? SCH_CLR_BEAR : SCH_CLR_MUTED);

            color pClr = SCH_CLR_MUTED;
            g_pnKTxt[2] = "Piv";
            g_pnVTxt[2] = (dir == 0) ? "flat" : SchPnPivotText(dir, pClr);
            g_pnVClr[2] = pClr;
            nRows = 3;
           }
        }
      else if(g_pnActiveMode == SCH_PANEL_FMM || g_pnActiveMode == SCH_PANEL_INDEX)
        {
         SchPnEnsureImc();
         if(g_pnImcReady)
            IMC_CalcMomentum(g_pnImc, _Symbol);
         if(!g_pnImcReady || !g_pnImc.primOk)
           {
            g_pnKTxt[0] = SchPnModeTag(); g_pnVTxt[0] = "load..."; g_pnVClr[0] = SCH_CLR_WARN;
            nRows = 1;
           }
         else
           {
            double sc = g_pnImc.value;
            int dir = (sc > 0.25) ? 1 : (sc < -0.25 ? -1 : 0);
            panelDir = dir;
            g_pnKTxt[0] = "Scr";
            g_pnVTxt[0] = StringFormat("%+.2f %s", sc,
                                       dir > 0 ? "BULL" : (dir < 0 ? "BEAR" : "FLAT"));
            g_pnVClr[0] = (dir > 0) ? SCH_CLR_BULL : (dir < 0 ? SCH_CLR_BEAR : SCH_CLR_MUTED);

            g_pnKTxt[1] = "M15/H1";
            g_pnVTxt[1] = StringFormat("%+.2f/%s", g_pnImc.vPrim,
                                       g_pnImc.confOk ? StringFormat("%+.2f", g_pnImc.vConf) : "--");
            g_pnVClr[1] = SCH_CLR_TEXT;

            color pClr = SCH_CLR_MUTED;
            g_pnKTxt[2] = "Piv";
            g_pnVTxt[2] = (dir == 0) ? "flat" : SchPnPivotText(dir, pClr);
            g_pnVClr[2] = pClr;
            nRows = 3;

            if(g_pnActiveMode == SCH_PANEL_INDEX && g_pnSess.hasSess)
              {
               datetime srvNow = TimeTradeServer();
               datetime curM1  = (datetime)(((long)srvNow / 60) * 60);
               if(force || curM1 != g_pnLastIctM1 || now - g_pnLastIctAt >= 15)
                 {
                  g_now = srvNow;
                  UpdateServerOffset();
                  UpdateSession(g_pnSess, _Symbol);
                  ICT_Update(g_pnIct, _Symbol, g_pnSess);
                  g_pnLastIctM1 = curM1;
                  g_pnLastIctAt = now;
                 }
               g_pnKTxt[3] = "Day";
               g_pnVTip[3] = ICT_Tip(g_pnIct, _Symbol, _Symbol);
               if(g_pnIct.state == ICT_OK)
                 {
                  string ft = ICT_ForText(g_pnIct);
                  g_pnVTxt[3] = (ft != "") ? (ICT_Text(g_pnIct) + " " + ft) : ICT_Text(g_pnIct);
                  g_pnVClr[3] = (g_pnIct.dir > 0) ? SCH_CLR_BULL : (g_pnIct.dir < 0 ? SCH_CLR_BEAR : SCH_CLR_MUTED);
                 }
               else if(g_pnIct.state == ICT_SHUT)
                 {
                  g_pnVTxt[3] = "cls";
                  g_pnVClr[3] = SCH_CLR_DIM;
                 }
               else if(g_pnIct.state == ICT_WAIT)
                 {
                  g_pnVTxt[3] = "wait";
                  g_pnVClr[3] = SCH_CLR_WARN;
                 }
               else
                 {
                  g_pnVTxt[3] = "\x2014";
                  g_pnVClr[3] = SCH_CLR_MUTED;
                 }
               nRows = 4;
              }
           }
        }

      if(SchSlActive() && nRows < SCH_PN_ROWS)
        {
         double dist = SchSlDist();
         string distTxt = "";
         if(dist > 0.0 && _Point > 0.0)
           {
            bool isMetal = (g_pnBase == "XAU" || g_pnBase == "XAG");
            bool isFx    = (!g_pnIsIndex && !isMetal && RN_IsForex(_Symbol));
            if(isFx)
              {
               double pip = (_Digits == 5 || _Digits == 3) ? (_Point * 10.0) : _Point;
               distTxt = StringFormat(" (%.1fp)", dist / pip);
              }
            else
               distTxt = StringFormat(" (%dpt)", (int)MathRound(dist / _Point));
           }
         g_pnKTxt[nRows] = (SchSlDir() < 0) ? "SL S" : "SL B";
         g_pnVTxt[nRows] = DoubleToString(SchSlPrice(), _Digits) + distTxt;
         g_pnVClr[nRows] = (SchSlDir() < 0) ? SCH_CLR_BEAR : SCH_CLR_ACCENT;
         nRows++;
        }

      if(nRows < SCH_PN_ROWS)
        {
         string cVal = "", cTip = "\n";
         color  cClr = SCH_CLR_WARN;
         int refDir = SchSlActive() ? SchSlDir() : panelDir;
         if(SchPnCheckCoil(refDir, cVal, cTip, cClr))
           {
            g_pnKTxt[nRows] = "Coil";
            g_pnVTxt[nRows] = cVal;
            g_pnVTip[nRows] = cTip;
            g_pnVClr[nRows] = cClr;
            nRows++;
           }
        }

      if(g_pnNewsActive && nRows < SCH_PN_ROWS)
        {
         g_pnKTxt[nRows] = "NEWS";
         g_pnKClr[nRows] = SCH_CLR_BEAR;
         g_pnVTxt[nRows] = newsVal;
         g_pnVTip[nRows] = newsTip;
         g_pnVClr[nRows] = SCH_CLR_BEAR;
         nRows++;
         if(newsTitle != "" && nRows < SCH_PN_ROWS)
           {
            g_pnKTxt[nRows] = "!";
            g_pnKClr[nRows] = SCH_CLR_BEAR;
            g_pnVTxt[nRows] = newsTitle;
            g_pnVTip[nRows] = newsTip;
            g_pnVClr[nRows] = SCH_CLR_TEXT;
            nRows++;
           }
        }
     }

   g_pnLastRows = nRows;
   return(SchPnDraw(chartWIn, cdTxt, cdClr, force));
  }

//+------------------------------------------------------------------+
bool SchPnOnEvent(const int id, const string &sparam, const int chartWIn = 0)
  {
   if(id == CHARTEVENT_CLICK)
     {
      bool chg = false;
      if(ObjectFind(0, "SCH_PN_MODE") >= 0 && ObjectGetInteger(0, "SCH_PN_MODE", OBJPROP_STATE) != 0)
        { ObjectSetInteger(0, "SCH_PN_MODE", OBJPROP_STATE, false); chg = true; }
      if(ObjectFind(0, "SCH_PN_MIN") >= 0 && ObjectGetInteger(0, "SCH_PN_MIN", OBJPROP_STATE) != 0)
        { ObjectSetInteger(0, "SCH_PN_MIN", OBJPROP_STATE, false); chg = true; }
      return(chg);
     }
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      if(ObjectFind(0, "SCH_PN_MODE") >= 0 && ObjectGetInteger(0, "SCH_PN_MODE", OBJPROP_STATE) != 0)
         ObjectSetInteger(0, "SCH_PN_MODE", OBJPROP_STATE, false);
      if(ObjectFind(0, "SCH_PN_MIN") >= 0 && ObjectGetInteger(0, "SCH_PN_MIN", OBJPROP_STATE) != 0)
         ObjectSetInteger(0, "SCH_PN_MIN", OBJPROP_STATE, false);
      int w = (chartWIn > 0) ? chartWIn : (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
      if(w > 0 && w != g_pnLastW)
        {
         g_pnLastW = w;
         // Layout-only redraw on resize: never re-run ICT_Update or IMC_CalcMomentum
         return(SchPnDraw(w, SchCdText(), SchCdColor(), false));
        }
      return(false);
     }
   if(id != CHARTEVENT_OBJECT_CLICK)
      return(false);

   if(sparam == "SCH_PN_MIN")
     {
      ObjectSetInteger(0, "SCH_PN_MIN", OBJPROP_STATE, false);
      g_pnCollapsed = !g_pnCollapsed;
      GlobalVariableTemp(SchPnGvCol());
      GlobalVariableSet(SchPnGvCol(), g_pnCollapsed ? 1.0 : 0.0);
      g_pnLastCalc  = 0;
      SchPnUpdate(true, chartWIn);
      return(true);
     }
   if(sparam == "SCH_PN_MODE")
     {
      ObjectSetInteger(0, "SCH_PN_MODE", OBJPROP_STATE, false);
      if(g_pnIsIndex)
         g_pnActiveMode = (g_pnActiveMode == SCH_PANEL_INDEX) ? SCH_PANEL_FMM : SCH_PANEL_INDEX;
      else if(g_pnActiveMode == SCH_PANEL_INDEX)
         g_pnActiveMode = SCH_PANEL_CSM;
      else
         g_pnActiveMode = (g_pnActiveMode == SCH_PANEL_CSM) ? SCH_PANEL_FMM : SCH_PANEL_CSM;
      GlobalVariableTemp(SchPnGvMode());
      GlobalVariableSet(SchPnGvMode(), (double)g_pnActiveMode);
      GlobalVariableTemp(SchPnGvCls());
      GlobalVariableSet(SchPnGvCls(), g_pnIsIndex ? 1.0 : 0.0);
      g_pnLastCalc  = 0;
      g_pnLastIctAt = 0;
      SchPnUpdate(true, chartWIn);
      return(true);
     }
   return(false);
  }

#endif // __SESCHART_PANEL_MQH__