//+------------------------------------------------------------------+
//|                                                OpenAllCharts.mq5 |
//|   Opens one chart for every symbol in Market Watch, on the chosen |
//|   timeframe, and applies the chosen template to each chart.       |
//|   Optionally closes the other charts first (charts running an EA  |
//|   are kept), so you end up with one chart per Market Watch        |
//|   symbol. Can also just close the charts without opening any.     |
//|   No trading.                                                     |
//+------------------------------------------------------------------+
#property copyright   "Galib"
#property description "Opens a chart for every Market Watch symbol on the chosen timeframe and applies a template to each one, or just closes every chart that isn't running an EA."
#property version     "1.20"
#property script_show_inputs

input bool            InpCloseOnly        = false;                            // Only close charts (don't open new ones)
input ENUM_TIMEFRAMES InpTimeframe        = PERIOD_H4;                        // Timeframe
input string          InpTemplate         = "regular currency pair (clean)";  // Template name (as saved in MT5)
input bool            InpCloseOtherCharts = true;                             // Close all other charts first
input bool            InpKeepEACharts     = true;                             // Keep charts that run an Expert Advisor

#define CLOSE_WAIT_MS 10000   // longest wait for MT5 to finish closing charts

//+------------------------------------------------------------------+
//| Turns "name" into "\Profiles\Templates\name.tpl" so MT5 looks in |
//| MQL5\Profiles\Templates, which is where "Save Template" puts it. |
//+------------------------------------------------------------------+
string TemplatePath(string name)
  {
   StringTrimLeft(name);
   StringTrimRight(name);
   string lower = name;
   StringToLower(lower);
   int len = StringLen(lower);
   if(len < 4 || StringSubstr(lower, len - 4) != ".tpl")
      name += ".tpl";
   if(StringFind(name, "\\") < 0)
      name = "\\Profiles\\Templates\\" + name;
   return name;
  }
//+------------------------------------------------------------------+
//| True if an Expert Advisor is attached to the chart. A chart with |
//| no EA returns a NULL string, which is not equal to "" in MQL5,   |
//| so check the length (1.10 compared with "" and kept every chart).|
//+------------------------------------------------------------------+
bool HasEA(const long id)
  {
   return StringLen(ChartGetString(id, CHART_EXPERT_NAME)) > 0;
  }
//+------------------------------------------------------------------+
//| Logs which chart is kept and which EA it runs                    |
//+------------------------------------------------------------------+
void LogKept(const long id)
  {
   PrintFormat("OpenAllCharts: kept %s %s (runs %s)", ChartSymbol(id),
               StringSubstr(EnumToString(ChartPeriod(id)), 7), ChartGetString(id, CHART_EXPERT_NAME));
  }
//+------------------------------------------------------------------+
//| Number of open charts (all of them, including this one)          |
//+------------------------------------------------------------------+
int CountCharts()
  {
   int  n  = 0;
   long id = ChartFirst();
   for(int guard = 0; id >= 0 && guard < CHARTS_MAX * 2; guard++)
     {
      n++;
      id = ChartNext(id);
     }
   return n;
  }
//+------------------------------------------------------------------+
//| How many of the charts in ids[] are still open                   |
//+------------------------------------------------------------------+
int StillOpen(const long &ids[])
  {
   int  n  = 0;
   long id = ChartFirst();
   for(int guard = 0; id >= 0 && guard < CHARTS_MAX * 2; guard++)
     {
      for(int i = 0; i < ArraySize(ids); i++)
         if(ids[i] == id)
           {
            n++;
            break;
           }
      id = ChartNext(id);
     }
   return n;
  }
//+------------------------------------------------------------------+
//| Closes every chart in ids[] and waits until MT5 has really       |
//| closed them. ChartClose only queues the request, so without the  |
//| wait the old charts still count towards the 100-chart limit      |
//| while the new ones are being opened.                             |
//+------------------------------------------------------------------+
void CloseAndWait(const long &ids[])
  {
   for(int i = 0; i < ArraySize(ids); i++)
      ChartClose(ids[i]);

   uint start = GetTickCount();
   int  left  = StillOpen(ids);
   while(left > 0 && GetTickCount() - start < CLOSE_WAIT_MS && !IsStopped())
     {
      Sleep(50);
      left = StillOpen(ids);
     }
   if(left > 0)
      PrintFormat("OpenAllCharts: %d chart(s) still open after waiting %d s", left, CLOSE_WAIT_MS / 1000);
  }
//+------------------------------------------------------------------+
//| Opens sym on tf; returns the chart id, or 0 (and logs) on error  |
//+------------------------------------------------------------------+
long OpenChart(const string sym, const ENUM_TIMEFRAMES tf)
  {
   ResetLastError();
   long id = ChartOpen(sym, tf);
   if(id == 0)
      PrintFormat("OpenAllCharts: could not open a chart for %s (error %d)", sym, GetLastError());
   return id;
  }
//+------------------------------------------------------------------+
void OnStart()
  {
   ENUM_TIMEFRAMES tf = (InpTimeframe == PERIOD_CURRENT) ? Period() : InpTimeframe;
   string tf_name     = StringSubstr(EnumToString(tf), 7);   // PERIOD_H4 -> H4
   string tpl         = TemplatePath(InpTemplate);
   long   self        = ChartID();
   bool   keep_self   = InpKeepEACharts && HasEA(self);

   //--- Charts to close: every other chart, except ones running an EA if chosen
   long to_close[];
   int  kept_ea = 0;
   if(InpCloseOtherCharts || InpCloseOnly)
     {
      long id = ChartFirst();
      for(int guard = 0; id >= 0 && guard < CHARTS_MAX * 2; guard++)
        {
         if(id != self)
           {
            if(InpKeepEACharts && HasEA(id))
              {
               kept_ea++;
               LogKept(id);
              }
            else
              {
               int n = ArraySize(to_close);
               ArrayResize(to_close, n + 1);
               to_close[n] = id;
              }
           }
         id = ChartNext(id);
        }
     }
   if(keep_self)
     {
      kept_ea++;
      LogKept(self);
     }

   //--- Close-only: close everything (EA charts kept if chosen) and stop
   if(InpCloseOnly)
     {
      if(ArraySize(to_close) > 0)
         CloseAndWait(to_close);
      PrintFormat("OpenAllCharts: close only. Closed: %d. Kept (running an EA): %d.",
                  ArraySize(to_close) + (keep_self ? 0 : 1), kept_ea);
      if(!keep_self)
         ChartClose(self);
      return;
     }

   int total = SymbolsTotal(true);
   if(total == 0)
     {
      Alert("OpenAllCharts: Market Watch is empty - nothing to open.");
      return;
     }

   //--- 1. Open the first symbol and check the template loads before anything
   //---    is closed, so a wrong template name doesn't wipe out your charts.
   //---    (If it can't open because 100 charts are already open, the check
   //---    happens on the first chart opened after closing instead.)
   int  opened = 0;
   int  failed = 0;
   long first  = OpenChart(SymbolName(0, true), tf);
   if(first != 0)
     {
      ResetLastError();
      if(!ChartApplyTemplate(first, tpl))
        {
         int err = GetLastError();
         ChartClose(first);
         Alert("OpenAllCharts: could not load template '", InpTemplate, "' (error ", err, ").\n",
               "Nothing was closed. Check the name matches a template in File > Open Data Folder > MQL5 > Profiles > Templates.");
         return;
        }
      opened++;
     }

   //--- 2. Close the old charts and wait until they are gone
   if(ArraySize(to_close) > 0)
      CloseAndWait(to_close);

   //--- 3. Open the rest, as many as the 100-chart limit leaves room for
   int start   = (first != 0) ? 1 : 0;
   int room    = CHARTS_MAX - CountCharts();
   int limit   = start + MathMax(0, MathMin(total - start, room));
   int skipped = total - limit;

   for(int i = start; i < limit; i++)
     {
      string sym = SymbolName(i, true);
      long   id  = OpenChart(sym, tf);
      if(id == 0)
        {
         failed++;
         continue;
        }

      ResetLastError();
      if(!ChartApplyTemplate(id, tpl))
        {
         int err = GetLastError();
         if(opened == 0)
           {
            ChartClose(id);
            Alert("OpenAllCharts: could not load template '", InpTemplate, "' (error ", err, ").\n",
                  "Check the name matches a template in File > Open Data Folder > MQL5 > Profiles > Templates.");
            return;
           }
         PrintFormat("OpenAllCharts: template failed on %s (error %d)", sym, err);
        }
      opened++;
     }

   PrintFormat("OpenAllCharts: opened %d chart(s) on %s with template '%s'. Closed: %d. Kept (running an EA): %d. Failed: %d. Over the %d-chart limit: %d.",
               opened, tf_name, InpTemplate, ArraySize(to_close), kept_ea, failed, CHARTS_MAX, skipped);

   if(skipped > 0)
      Alert("OpenAllCharts: MT5 allows only ", CHARTS_MAX, " charts, so the last ", skipped,
            " of your ", total, " Market Watch symbol(s) were not opened.");

   //--- Finally close the chart this script was started from (unless it runs
   //--- an EA you chose to keep), leaving one chart per Market Watch symbol.
   if(InpCloseOtherCharts && opened > 0 && !keep_self)
      ChartClose(self);
  }
//+------------------------------------------------------------------+
