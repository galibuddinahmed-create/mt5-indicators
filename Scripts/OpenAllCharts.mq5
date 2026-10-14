//+------------------------------------------------------------------+
//|                                                OpenAllCharts.mq5 |
//|   Opens one chart for every symbol in Market Watch, on the chosen |
//|   timeframe, and applies the chosen template to each chart.       |
//|   Optionally closes every other chart first, so you end up with   |
//|   exactly one chart per Market Watch symbol. No trading.          |
//+------------------------------------------------------------------+
#property copyright   "Galib"
#property description "Opens a chart for every Market Watch symbol on the chosen timeframe and applies a template to each one."
#property version     "1.00"
#property script_show_inputs

input ENUM_TIMEFRAMES InpTimeframe        = PERIOD_H4;                        // Timeframe
input string          InpTemplate         = "regular currency pair (clean)";  // Template name (as saved in MT5)
input bool            InpCloseOtherCharts = true;                             // Close all other charts first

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
//| Closes every chart in ids[]                                      |
//+------------------------------------------------------------------+
void CloseCharts(const long &ids[])
  {
   for(int i = 0; i < ArraySize(ids); i++)
      ChartClose(ids[i]);
  }
//+------------------------------------------------------------------+
void OnStart()
  {
   ENUM_TIMEFRAMES tf = (InpTimeframe == PERIOD_CURRENT) ? Period() : InpTimeframe;
   string tf_name     = StringSubstr(EnumToString(tf), 7);   // PERIOD_H4 -> H4
   string tpl         = TemplatePath(InpTemplate);
   long   self        = ChartID();

   int total = SymbolsTotal(true);
   if(total == 0)
     {
      Alert("OpenAllCharts: Market Watch is empty - nothing to open.");
      return;
     }

   //--- Remember the charts that are open now (except this one) so they can
   //--- be closed once we know the template works.
   long old_charts[];
   if(InpCloseOtherCharts)
     {
      long id = ChartFirst();
      for(int guard = 0; id >= 0 && guard < CHARTS_MAX; guard++)
        {
         if(id != self)
           {
            int n = ArraySize(old_charts);
            ArrayResize(old_charts, n + 1);
            old_charts[n] = id;
           }
         id = ChartNext(id);
        }
     }

   //--- MT5 allows at most CHARTS_MAX open charts; keep one slot for this chart
   int limit   = MathMin(total, CHARTS_MAX - 1);
   int skipped = total - limit;
   int opened  = 0;
   int failed  = 0;

   for(int i = 0; i < limit; i++)
     {
      string sym = SymbolName(i, true);

      ResetLastError();
      long id = ChartOpen(sym, tf);
      if(id == 0)
        {
         PrintFormat("OpenAllCharts: could not open a chart for %s (error %d)", sym, GetLastError());
         failed++;
         continue;
        }

      ResetLastError();
      if(!ChartApplyTemplate(id, tpl))
        {
         int err = GetLastError();
         if(opened == 0)
           {
            //--- First chart already failed: the template is missing or broken.
            //--- Stop here and leave the old charts alone.
            ChartClose(id);
            Alert("OpenAllCharts: could not load template '", InpTemplate, "' (error ", err, ").\n",
                  "Check the name matches a template in File > Open Data Folder > MQL5 > Profiles > Templates.");
            return;
           }
         PrintFormat("OpenAllCharts: template failed on %s (error %d)", sym, err);
        }

      //--- The first chart worked, so it is now safe to clear out the old charts
      if(opened == 0 && InpCloseOtherCharts)
         CloseCharts(old_charts);

      opened++;
     }

   PrintFormat("OpenAllCharts: opened %d chart(s) on %s with template '%s'. Failed: %d. Over the %d-chart limit: %d.",
               opened, tf_name, InpTemplate, failed, CHARTS_MAX, skipped);

   if(skipped > 0)
      Alert("OpenAllCharts: Market Watch has ", total, " symbols but MT5 allows only ", CHARTS_MAX,
            " charts. The last ", skipped, " symbol(s) were not opened.");

   //--- Finally close the chart this script was started from, leaving
   //--- exactly one chart per Market Watch symbol.
   if(InpCloseOtherCharts && opened > 0)
      ChartClose(self);
  }
//+------------------------------------------------------------------+
