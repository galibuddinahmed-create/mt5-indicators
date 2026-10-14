//+------------------------------------------------------------------+
//|                                      EngulfingOutsideScanner.mq5 |
//|  Scans every Market Watch symbol on H2, H3, H4, H6, H8, H12, D1, |
//|  W1                                                              |
//|  for bullish / bearish engulfing and outside bars on the last    |
//|  closed candle and lists the results in a panel on the chart.    |
//+------------------------------------------------------------------+
#property copyright   "EngulfingOutsideScanner"
#property version     "2.72"
#property description "Scans all Market Watch symbols on H2 to W1 for bullish and bearish"
#property description "engulfing and outside bars on the last closed candle."
#property description "Click a row in the panel to open that symbol / timeframe."
#property indicator_chart_window
#property indicator_plots 0

enum ENUM_ENGULF_RULE
  {
   ENGULF_CLOSE = 0,   // Close beyond previous candle's open
   ENGULF_BODY  = 1    // Strict: body engulfs previous body
  };

//--- inputs
input group "Timeframes"
input bool  InpH2  = true;                 // Scan H2
input bool  InpH3  = true;                 // Scan H3
input bool  InpH4 = true;                 // Scan H4
input bool  InpH6  = true;                 // Scan H6
input bool  InpH8  = true;                 // Scan H8
input bool  InpH12 = true;                 // Scan H12
input bool  InpD1  = true;                 // Scan D1
input bool  InpW1  = true;                 // Scan W1

input group "Patterns"
input bool  InpBullish   = true;           // Show bullish patterns
input bool  InpBearish   = true;           // Show bearish patterns
input bool  InpEngulfing = true;           // Engulfing
input ENUM_ENGULF_RULE InpEngulfRule = ENGULF_CLOSE; // Engulfing rule
input bool  InpOutside   = true;           // Outside bar (higher high + lower low)

input group "Scanning & alerts"
input int   InpRescanSeconds   = 60;       // Rescan every N seconds
input bool  InpAlerts          = true;     // Popup alert when a new pattern appears
input bool  InpPush            = false;    // Push notification when a new pattern appears
input bool  InpPrintToLog      = true;     // Print the list to the Experts log when it changes

input group "Panel"
input int   InpX            = 10;          // Panel X offset (pixels)
input int   InpY            = 25;          // Panel Y offset (pixels)
input int   InpFontSize     = 9;           // Font size
input int   InpVisibleRows  = 20;          // Rows visible at once (scroll for more)
input color InpBgColor      = C'22,24,32'; // Background
input color InpBorderColor  = C'70,70,90'; // Border
input color InpHeaderColor  = clrGold;     // Header text
input color InpInfoColor    = clrSilver;   // Info text
input color InpBullColor    = clrMediumSeaGreen; // Bullish row
input color InpBullBothColor= clrLime;     // Bullish engulfing + outside row
input color InpBearColor    = clrSalmon;   // Bearish row
input color InpBearBothColor= clrTomato;   // Bearish engulfing + outside row
input color InpTrackColor   = C'40,42,55'; // Scrollbar track
input color InpThumbColor   = C'110,110,140'; // Scrollbar thumb
input string InpTemplate    = "regular currency pair"; // Template for charts opened from the list ("" = none)

//--- constants
#define PREFIX      "EOS_"
#define GV_PREFIX   "EOS_A_"
#define GV_SCROLL   "EOS_S_"
#define FONT_NAME   "Consolas"
#define PAT_ENGULF  1
#define PAT_OUTSIDE 2

struct Hit
  {
   string            symbol;
   ENUM_TIMEFRAMES   tf;
   int               pattern;   // PAT_ENGULF | PAT_OUTSIDE
   bool              bullish;
   datetime          barTime;
  };

//--- state
ENUM_TIMEFRAMES g_tfs[];
Hit             g_hits[];
int             g_symbolCount  = 0;
int             g_pending      = 0;
int             g_retries      = 0;
int             g_timerSeconds = 0;
datetime        g_lastScan     = 0;
bool            g_firstScan    = true;
string          g_lastLog      = "";
string          g_newMsgs[];
string          g_prevSyms[];            // Market Watch symbols at the previous scan

//--- scrolling
int             g_scroll       = 0;      // index of the first visible row
int             g_px1 = 0, g_py1 = 0, g_px2 = 0, g_py2 = 0;   // panel bounds
int             g_thumbY       = 0;
int             g_slotHit[];             // visible row slot -> index in g_hits
string          g_used[];                // object names in the current layout
bool            g_hover        = false;
long            g_origMouseScroll, g_origKeyboard, g_origMouseMove, g_origWheel;

//+------------------------------------------------------------------+
int OnInit()
  {
   ArrayResize(g_tfs, 0);
   AddTf(InpH2,  PERIOD_H2);
   AddTf(InpH3,  PERIOD_H3);
   AddTf(InpH4,  PERIOD_H4);
   AddTf(InpH6,  PERIOD_H6);
   AddTf(InpH8,  PERIOD_H8);
   AddTf(InpH12, PERIOD_H12);
   AddTf(InpD1,  PERIOD_D1);
   AddTf(InpW1,  PERIOD_W1);

   if(ArraySize(g_tfs) == 0 || (!InpEngulfing && !InpOutside) || (!InpBullish && !InpBearish))
     {
      Print("EngulfingOutsideScanner: enable at least one timeframe, one pattern and one direction.");
      return(INIT_PARAMETERS_INCORRECT);
     }

   IndicatorSetString(INDICATOR_SHORTNAME, "EngulfingOutsideScanner");

   // mouse events for wheel scrolling; chart scrolling is paused while over the panel
   g_origMouseScroll = ChartGetInteger(0, CHART_MOUSE_SCROLL);
   g_origKeyboard    = ChartGetInteger(0, CHART_KEYBOARD_CONTROL);
   g_origMouseMove   = ChartGetInteger(0, CHART_EVENT_MOUSE_MOVE);
   g_origWheel       = ChartGetInteger(0, CHART_EVENT_MOUSE_WHEEL);
   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, true);
   ChartSetInteger(0, CHART_EVENT_MOUSE_WHEEL, true);

   // keep the scroll position when a row click switches this chart
   string gv = ScrollGv();
   if(GlobalVariableCheck(gv))
      g_scroll = (int)GlobalVariableGet(gv);

   DrawPanel();
   SetTimer(1);              // first scan almost immediately
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   ChartSetInteger(0, CHART_MOUSE_SCROLL, g_origMouseScroll);
   ChartSetInteger(0, CHART_KEYBOARD_CONTROL, g_origKeyboard);
   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, g_origMouseMove);
   ChartSetInteger(0, CHART_EVENT_MOUSE_WHEEL, g_origWheel);
   if(reason == REASON_REMOVE)
      GlobalVariableDel(ScrollGv());
   ObjectsDeleteAll(0, PREFIX);
   ChartRedraw();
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
   return(rates_total);
  }

//+------------------------------------------------------------------+
void OnTimer()
  {
   Scan();
   DrawPanel();

   // retry quickly while history for some symbols is still downloading
   if(g_pending > 0 && g_retries < 12)
     {
      g_retries++;
      SetTimer(5);
     }
   else
     {
      if(g_pending == 0)
         g_retries = 0;
      SetTimer(MathMax(InpRescanSeconds, 5));
     }
  }

//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   if(id == CHARTEVENT_MOUSE_MOVE)
     {
      bool over = InPanel((int)lparam, (int)dparam);
      if(over != g_hover)
        {
         g_hover = over;
         ChartSetInteger(0, CHART_MOUSE_SCROLL, over ? false : (bool)g_origMouseScroll);
         ChartSetInteger(0, CHART_KEYBOARD_CONTROL, over ? false : (bool)g_origKeyboard);
        }
      return;
     }

   if(id == CHARTEVENT_MOUSE_WHEEL)
     {
      int x = (int)(short)lparam;
      int y = (int)(short)(lparam >> 16);
      if(InPanel(x, y))
         ScrollBy(dparam > 0 ? -3 : 3);
      return;
     }

   if(id != CHARTEVENT_OBJECT_CLICK)
      return;

   if(sparam == PREFIX + "up" || sparam == PREFIX + "down")
     {
      ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
      ChartRedraw();
      ScrollBy(sparam == PREFIX + "up" ? -1 : 1);
      return;
     }
   if(sparam == PREFIX + "track")
     {
      int page = VisibleRows() - 1;
      ScrollBy((int)dparam < g_thumbY ? -page : page);
      return;
     }

   string rowPrefix = PREFIX + "row_";
   if(StringFind(sparam, rowPrefix) != 0)
      return;

   int slot = (int)StringToInteger(StringSubstr(sparam, StringLen(rowPrefix)));
   if(slot < 0 || slot >= ArraySize(g_slotHit))
      return;
   int i = g_slotHit[slot];
   if(i < 0 || i >= ArraySize(g_hits))
      return;

   OpenChart(g_hits[i].symbol, g_hits[i].tf);
  }

//+------------------------------------------------------------------+
// open the symbol/TF in its own chart window; reuse one if it's already open
void OpenChart(const string sym, const ENUM_TIMEFRAMES tf)
  {
   for(long id = ChartFirst(); id >= 0; id = ChartNext(id))
     {
      if(id != ChartID() && ChartSymbol(id) == sym && ChartPeriod(id) == tf)
        {
         ChartSetInteger(id, CHART_BRING_TO_TOP, true);
         return;
        }
     }

   long chart = ChartOpen(sym, tf);
   if(chart == 0)
     {
      PrintFormat("EngulfingOutsideScanner: could not open %s %s chart (error %d)", sym, TfName(tf), GetLastError());
      return;
     }

   // new charts only: an already open chart keeps whatever is drawn on it
   string tpl = TemplatePath();
   if(tpl != "" && !ChartApplyTemplate(chart, tpl))
      PrintFormat("EngulfingOutsideScanner: could not apply template %s to %s %s (error %d)", tpl, sym, TfName(tf), GetLastError());
  }

//+------------------------------------------------------------------+
// template for charts opened from the list, relative to the terminal's
// MQL5 folder (where MT5 keeps Profiles\Templates); "" when none is set
string TemplatePath()
  {
   string name = InpTemplate;
   StringTrimLeft(name);
   StringTrimRight(name);
   if(name == "")
      return("");
   int n = StringLen(name);
   if(n > 4 && StringCompare(StringSubstr(name, n - 4), ".tpl", false) == 0)
      name = StringSubstr(name, 0, n - 4);
   return("\\Profiles\\Templates\\" + name + ".tpl");
  }

//+------------------------------------------------------------------+
//| Scanning                                                         |
//+------------------------------------------------------------------+
void Scan()
  {
   ArrayResize(g_hits, 0);
   ArrayResize(g_newMsgs, 0);
   g_pending     = 0;
   g_symbolCount = SymbolsTotal(true);

   MqlRates r[];
   ArraySetAsSeries(r, false);
   string   syms[];

   for(int s = 0; s < g_symbolCount; s++)
     {
      string sym = SymbolName(s, true);
      if(sym == "")
         continue;

      int k = ArraySize(syms);
      ArrayResize(syms, k + 1);
      syms[k] = sym;

      // only symbols that were in Market Watch at the previous scan too: scripts
      // that add every broker symbol for a moment (e.g. RoundNumberAudit) are ignored
      if(g_lastScan != 0 && !InList(g_prevSyms, sym))
         continue;

      for(int t = 0; t < ArraySize(g_tfs); t++)
        {
         ENUM_TIMEFRAMES tf = g_tfs[t];

         // bars 1 and 2: r[0] = candle before, r[1] = last closed candle
         if(CopyRates(sym, tf, 1, 2, r) != 2)
           {
            g_pending++;     // history not ready yet, retried on next timer
            continue;
           }

         bool bullish = false;
         int  pat     = DetectPattern(r[0], r[1], bullish);
         if(pat == 0)
            continue;

         int n = ArraySize(g_hits);
         ArrayResize(g_hits, n + 1);
         g_hits[n].symbol  = sym;
         g_hits[n].tf      = tf;
         g_hits[n].pattern = pat;
         g_hits[n].bullish = bullish;
         g_hits[n].barTime = r[1].time;

         CheckNew(g_hits[n]);
        }
     }

   SortHits();
   ArrayFree(g_prevSyms);
   ArrayCopy(g_prevSyms, syms);
   g_lastScan  = TimeLocal();
   g_firstScan = false;

   SendAlerts();
   if(InpPrintToLog)
      PrintHits();
  }

//+------------------------------------------------------------------+
int DetectPattern(const MqlRates &prev, const MqlRates &cur, bool &bullish)
  {
   if(cur.close == cur.open)                 // doji: neither direction
      return(0);

   bullish = cur.close > cur.open;
   if(bullish && !InpBullish)
      return(0);
   if(!bullish && !InpBearish)
      return(0);

   int pat = 0;

   if(InpEngulfing && InpEngulfRule == ENGULF_CLOSE)
     {
      // opposite-colour previous candle, current close beyond its open (the open may gap inside its body)
      if(bullish && prev.close < prev.open && cur.close > prev.open)
         pat |= PAT_ENGULF;

      if(!bullish && prev.close > prev.open && cur.close < prev.open)
         pat |= PAT_ENGULF;
     }

   if(InpEngulfing && InpEngulfRule == ENGULF_BODY)
     {
      if(bullish
         && prev.close < prev.open             // previous candle bearish
         && cur.open  <= prev.close
         && cur.close >= prev.open
         && (cur.open < prev.close || cur.close > prev.open))
         pat |= PAT_ENGULF;

      if(!bullish
         && prev.close > prev.open             // previous candle bullish
         && cur.open  >= prev.close
         && cur.close <= prev.open
         && (cur.open > prev.close || cur.close < prev.open))
         pat |= PAT_ENGULF;
     }

   if(InpOutside
      && cur.high > prev.high
      && cur.low  < prev.low)
      pat |= PAT_OUTSIDE;

   return(pat);
  }

//+------------------------------------------------------------------+
//| Alerts: a terminal global variable per symbol/TF remembers the    |
//| last bar alerted, so reloading or switching charts never repeats. |
//+------------------------------------------------------------------+
void CheckNew(const Hit &h)
  {
   if(!InpAlerts && !InpPush)
      return;
   if(!IsFresh(h))
      return;

   string gv     = GV_PREFIX + h.symbol + "_" + IntegerToString((int)h.tf);
   bool   exists = GlobalVariableCheck(gv);
   if(exists && (datetime)GlobalVariableGet(gv) >= h.barTime)
      return;

   GlobalVariableSet(gv, (double)h.barTime);

   // very first run on this terminal: remember silently, don't flood alerts
   if(g_firstScan && !exists)
      return;

   int n = ArraySize(g_newMsgs);
   ArrayResize(g_newMsgs, n + 1);
   g_newMsgs[n] = TfName(h.tf) + " " + h.symbol + " " + PatternName(h);
  }

//+------------------------------------------------------------------+
// the pattern candle is still the latest closed candle in real time; older
// patterns (market closed, history that loaded late) are listed but never alerted
bool IsFresh(const Hit &h)
  {
   long age = (long)(TimeTradeServer() - (h.barTime + PeriodSeconds(h.tf)));
   return(age < PeriodSeconds(h.tf));
  }

//+------------------------------------------------------------------+
bool InList(const string &list[], const string s)
  {
   for(int i = 0; i < ArraySize(list); i++)
      if(list[i] == s)
         return(true);
   return(false);
  }

//+------------------------------------------------------------------+
void SendAlerts()
  {
   int n = ArraySize(g_newMsgs);
   if(n == 0)
      return;

   if(InpAlerts)
      for(int i = 0; i < n; i++)
         Alert("Pattern scanner: ", g_newMsgs[i]);

   if(InpPush)
     {
      // one combined push (MT5 limits push rate; max 255 chars)
      string msg = "Pattern scanner: ";
      for(int i = 0; i < n; i++)
         msg += (i > 0 ? ", " : "") + g_newMsgs[i];
      if(StringLen(msg) > 255)
         msg = StringSubstr(msg, 0, 252) + "...";
      SendNotification(msg);
     }
  }

//+------------------------------------------------------------------+
void PrintHits()
  {
   string text = "";
   for(int i = 0; i < ArraySize(g_hits); i++)
      text += RowText(g_hits[i], false) + "\n";   // "ago" excluded so the log only prints on real changes

   if(text == g_lastLog)
      return;
   g_lastLog = text;

   PrintFormat("EngulfingOutsideScanner: %d pattern(s) found on last closed candle", ArraySize(g_hits));
   for(int i = 0; i < ArraySize(g_hits); i++)
      Print("  ", RowText(g_hits[i]));
  }

//+------------------------------------------------------------------+
//| Panel                                                            |
//+------------------------------------------------------------------+
// objects are updated in place (never deleted and recreated) so scrolling doesn't flicker
void DrawPanel()
  {
   ArrayResize(g_used, 0);

   int  total  = ArraySize(g_hits);
   int  visible = VisibleRows();
   bool scroll  = total > visible;
   int  shown   = scroll ? visible : total;
   int  first   = scroll ? MathMax(0, MathMin(g_scroll, total - visible)) : 0;
   if(g_lastScan != 0)        // keep a restored position until the first scan has run
      g_scroll = first;

   int bulls = 0;
   for(int i = 0; i < total; i++)
      if(g_hits[i].bullish)
         bulls++;

   string lines[];
   color  colors[];
   string names[];

   string header = StringFormat("PATTERN SCANNER  |  %d symbols x %d TF  |  %d bull  %d bear",
                                g_symbolCount, ArraySize(g_tfs), bulls, total - bulls);
   string info;
   if(g_lastScan == 0)
      info = "Scanning...";
   else
      info = "Last scan " + TimeToString(g_lastScan, TIME_MINUTES | TIME_SECONDS)
             + (g_pending > 0 ? StringFormat("  |  loading history: %d", g_pending) : "")
             + "  |  click a row to open";

   PushLine(lines, colors, names, header, InpHeaderColor, PREFIX + "hdr");
   PushLine(lines, colors, names, info, InpInfoColor, PREFIX + "info");
   PushLine(lines, colors, names, StringFormat("%-4s %-12s %-22s %-16s %s", "TF", "Symbol", "Pattern", "Candle", "Ago"),
            InpInfoColor, PREFIX + "cols");

   if(g_lastScan != 0 && total == 0)
      PushLine(lines, colors, names, "No engulfing / outside bars right now.", InpInfoColor, PREFIX + "none");

   // rows are named by screen slot, so scrolling only changes their text and colour
   int listStart = ArraySize(lines);
   ArrayResize(g_slotHit, shown);
   for(int k = 0; k < shown; k++)
     {
      g_slotHit[k] = first + k;
      PushLine(lines, colors, names, RowText(g_hits[first + k]), RowColor(g_hits[first + k]), PREFIX + "row_" + IntegerToString(k));
     }

   if(scroll)
      PushLine(lines, colors, names,
               StringFormat("Rows %d-%d of %d  |  mouse wheel or arrows to scroll", first + 1, first + shown, total),
               InpInfoColor, PREFIX + "foot");

   // measure text to size the panel (all rows, so the width doesn't jump while scrolling)
   TextSetFont(FONT_NAME, -InpFontSize * 10);
   int  maxW = 0, lineH = 0;
   uint w, h;
   for(int i = 0; i < ArraySize(lines); i++)
     {
      TextGetSize(lines[i], w, h);
      maxW  = MathMax(maxW, (int)w);
      lineH = MathMax(lineH, (int)h);
     }
   for(int i = 0; i < total; i++)
     {
      TextGetSize(RowText(g_hits[i]), w, h);
      maxW = MathMax(maxW, (int)w);
     }
   if(lineH <= 0)
      lineH = InpFontSize * 2;
   lineH += 4;

   int pad    = 8;
   int sbW    = scroll ? lineH : 0;
   int width  = maxW + pad * 2 + 10 + (scroll ? sbW + 6 : 0);
   int height = ArraySize(lines) * lineH + pad * 2;

   g_px1 = InpX;
   g_py1 = InpY;
   g_px2 = InpX + width;
   g_py2 = InpY + height;
   CreateRect(PREFIX + "bg", InpX, InpY, width, height, InpBgColor, InpBorderColor, 0);

   int y = InpY + pad;
   for(int i = 0; i < ArraySize(lines); i++)
     {
      int    slot    = i - listStart;
      bool   isRow   = slot >= 0 && slot < shown;
      string tooltip = isRow ? "Click to open " + g_hits[g_slotHit[slot]].symbol + " " + TfName(g_hits[g_slotHit[slot]].tf) : "";
      CreateLabel(names[i], InpX + pad, y, lines[i], colors[i], tooltip);
      y += lineH;
     }

   // scrollbar: up button, track with thumb, down button
   if(scroll)
     {
      int sbX    = InpX + width - pad - sbW;
      int listY  = InpY + pad + listStart * lineH;
      int listH  = shown * lineH;
      int trackY = listY + sbW;
      int trackH = listH - 2 * sbW;
      int thumbH = MathMax(10, trackH * visible / total);
      g_thumbY   = trackY + (trackH - thumbH) * first / (total - visible);

      CreateRect(PREFIX + "track", sbX, trackY, sbW, trackH, InpTrackColor, InpTrackColor, 1);
      CreateRect(PREFIX + "thumb", sbX + 2, g_thumbY, sbW - 4, thumbH, InpThumbColor, InpThumbColor, 2);
      CreateButton(PREFIX + "up",   sbX, listY, sbW, sbW, ShortToString(0x25B2));
      CreateButton(PREFIX + "down", sbX, listY + listH - sbW, sbW, sbW, ShortToString(0x25BC));
     }

   // remove objects not used in this layout (e.g. scrollbar when the list got short)
   for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
     {
      string name = ObjectName(0, i, -1, -1);
      if(StringFind(name, PREFIX) == 0 && !IsUsed(name))
         ObjectDelete(0, name);
     }

   ChartRedraw();
  }

//+------------------------------------------------------------------+
// create the object only if missing and mark it as part of the current layout
void EnsureObject(const string name, const ENUM_OBJECT type)
  {
   if(ObjectFind(0, name) < 0)
      ObjectCreate(0, name, type, 0, 0, 0);

   int n = ArraySize(g_used);
   ArrayResize(g_used, n + 1);
   g_used[n] = name;
  }

//+------------------------------------------------------------------+
bool IsUsed(const string name)
  {
   for(int i = 0; i < ArraySize(g_used); i++)
      if(g_used[i] == name)
         return(true);
   return(false);
  }

//+------------------------------------------------------------------+
void PushLine(string &lines[], color &colors[], string &names[], const string text, const color clr, const string name)
  {
   int n = ArraySize(lines);
   ArrayResize(lines, n + 1);
   ArrayResize(colors, n + 1);
   ArrayResize(names, n + 1);
   lines[n]  = text;
   colors[n] = clr;
   names[n]  = name;
  }

//+------------------------------------------------------------------+
void CreateRect(const string name, int x, int y, int w, int h, const color bg, const color border, const int zorder)
  {
   EnsureObject(name, OBJ_RECTANGLE_LABEL);
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
   ObjectSetInteger(0, name, OBJPROP_COLOR, border);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, zorder);
  }

//+------------------------------------------------------------------+
void CreateButton(const string name, int x, int y, int w, int h, const string text)
  {
   EnsureObject(name, OBJ_BUTTON);
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetString(0, name, OBJPROP_FONT, "Arial");
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, MathMax(6, InpFontSize - 2));
   ObjectSetInteger(0, name, OBJPROP_COLOR, InpInfoColor);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, InpTrackColor);
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, InpBorderColor);
   ObjectSetInteger(0, name, OBJPROP_STATE, false);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, 2);
  }

//+------------------------------------------------------------------+
void CreateLabel(const string name, int x, int y, const string text, const color clr, const string tooltip)
  {
   EnsureObject(name, OBJ_LABEL);
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR, ANCHOR_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetString(0, name, OBJPROP_FONT, FONT_NAME);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, InpFontSize);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, 1);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, tooltip == "" ? "\n" : tooltip);
  }

//+------------------------------------------------------------------+
//| Helpers                                                          |
//+------------------------------------------------------------------+
void AddTf(const bool on, const ENUM_TIMEFRAMES tf)
  {
   if(!on)
      return;
   int n = ArraySize(g_tfs);
   ArrayResize(g_tfs, n + 1);
   g_tfs[n] = tf;
  }

//+------------------------------------------------------------------+
int VisibleRows()
  {
   return(MathMax(5, InpVisibleRows));
  }

//+------------------------------------------------------------------+
void ScrollBy(const int delta)
  {
   int maxScroll = MathMax(0, ArraySize(g_hits) - VisibleRows());
   int s = MathMax(0, MathMin(maxScroll, g_scroll + delta));
   if(s == g_scroll)
      return;
   g_scroll = s;

   string gv = ScrollGv();
   if(!GlobalVariableCheck(gv))
      GlobalVariableTemp(gv);
   GlobalVariableSet(gv, g_scroll);

   DrawPanel();
  }

//+------------------------------------------------------------------+
bool InPanel(const int x, const int y)
  {
   return(x >= g_px1 && x <= g_px2 && y >= g_py1 && y <= g_py2);
  }

//+------------------------------------------------------------------+
string ScrollGv()
  {
   return(GV_SCROLL + IntegerToString(ChartID()));
  }

//+------------------------------------------------------------------+
void SetTimer(const int seconds)
  {
   if(seconds == g_timerSeconds)
      return;
   EventKillTimer();
   EventSetTimer(seconds);
   g_timerSeconds = seconds;
  }

//+------------------------------------------------------------------+
// newest pattern first (by candle close time), then lower timeframe, then symbol A-Z
void SortHits()
  {
   int n = ArraySize(g_hits);
   for(int i = 1; i < n; i++)
     {
      Hit key = g_hits[i];
      int j = i - 1;
      while(j >= 0 && HitLess(key, g_hits[j]))
        {
         g_hits[j + 1] = g_hits[j];
         j--;
        }
      g_hits[j + 1] = key;
     }
  }

//+------------------------------------------------------------------+
bool HitLess(const Hit &a, const Hit &b)
  {
   int      pa = PeriodSeconds(a.tf), pb = PeriodSeconds(b.tf);
   datetime ca = a.barTime + pa,      cb = b.barTime + pb;
   if(ca != cb)
      return(ca > cb);
   if(pa != pb)
      return(pa < pb);
   return(StringCompare(a.symbol, b.symbol) < 0);
  }

//+------------------------------------------------------------------+
string RowText(const Hit &h, const bool withAgo = true)
  {
   int    flags = (h.tf >= PERIOD_D1) ? TIME_DATE : TIME_DATE | TIME_MINUTES;
   string row   = StringFormat("%-4s %-12s %-22s %-16s", TfName(h.tf), h.symbol, PatternName(h), TimeToString(h.barTime, flags));
   return(withAgo ? row + " " + StringFormat("%-8s", AgoText(h)) : row);   // fixed width keeps the panel steady
  }

//+------------------------------------------------------------------+
// time since the pattern candle closed, in broker server time
string AgoText(const Hit &h)
  {
   long secs = (long)(TimeTradeServer() - (h.barTime + PeriodSeconds(h.tf)));
   if(secs < 60)
      return("just now");

   int mins = (int)(secs / 60);
   if(mins < 60)
      return(StringFormat("%dm", mins));

   int hours = mins / 60;
   if(hours < 24)
      return(StringFormat("%dh %dm", hours, mins % 60));

   return(StringFormat("%dd %dh", hours / 24, hours % 24));
  }

//+------------------------------------------------------------------+
color RowColor(const Hit &h)
  {
   bool both = h.pattern == (PAT_ENGULF | PAT_OUTSIDE);
   if(h.bullish)
      return(both ? InpBullBothColor : InpBullColor);
   return(both ? InpBearBothColor : InpBearColor);
  }

//+------------------------------------------------------------------+
string PatternName(const Hit &h)
  {
   string dir = h.bullish ? "Bull " : "Bear ";
   if(h.pattern == (PAT_ENGULF | PAT_OUTSIDE))
      return(dir + "Engulf + Outside");
   return(dir + (h.pattern == PAT_ENGULF ? "Engulfing" : "Outside Bar"));
  }

//+------------------------------------------------------------------+
string TfName(const ENUM_TIMEFRAMES tf)
  {
   return(StringSubstr(EnumToString(tf), 7));   // "PERIOD_H4" -> "H4"
  }
//+------------------------------------------------------------------+
