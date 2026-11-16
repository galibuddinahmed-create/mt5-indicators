//+------------------------------------------------------------------+
//|                                              IndexSessions.mqh    |
//|   Index names, broker aliases, cash sessions and DST, shared by   |
//|   IndexMomentumMatrix and IndexMomentumPanel so both agree on     |
//|   which index a symbol is and when its cash session is open.      |
//|                                                                   |
//|   Sessions are in exchange local time and converted to server     |
//|   time with the DST rules of New York, Europe, Tokyo, Hong Kong   |
//|   and Sydney (UsDst / EuDst / AuDst). The server offset is        |
//|   TimeTradeServer() - TimeGMT(); a New York close server          |
//|   (GMT+2 / GMT+3) follows U.S. DST for past dates.                |
//|   Set g_now (server time) and call UpdateServerOffset() before    |
//|   UpdateSession().                                                |
//+------------------------------------------------------------------+
#define IXS_QUOTE_STALE 900       // s without a quote inside the window = not trading (holiday)

//--- session time zones
#define Z_SRV  0
#define Z_NY   1
#define Z_LON  2
#define Z_EU   3
#define Z_TKY  4
#define Z_HKG  5
#define Z_SYD  6
#define ZONE_COUNT 7
string g_zoneName[ZONE_COUNT] = {"SRV", "NY", "LON", "EU", "TKY", "HKG", "SYD"};

//--- built-in indices: canonical name, other broker names, cash session.
//    A name can be the canonical name or any alias.
//    1.10: also oil (XTIUSD = WTI, XBRUSD = Brent), for SmaEngulfScanner 1.50's oil rows: its
//    "cash session" is oil's active day, 08:00 London (03:00 New York) to the NYMEX settlement
//    (14:30 New York), so TODAY's opening range is 03:00-03:30 New York.
#define KNOWN_COUNT 18
string g_kName[KNOWN_COUNT] =
  {
   "US500", "NAS100", "US30", "US2000", "GER40", "UK100", "EU50", "FRA40",
   "JP225", "AUS200", "HK50", "CHINAH", "CA60", "E35", "NETH25", "SWI20",
   "XTIUSD", "XBRUSD"
  };
string g_kAlias[KNOWN_COUNT] =
  {
   "SPX500,SP500,USA500,SPX",                              // US500
   "US100,USTEC,NDX100,NQ100,NASDAQ100,USTECH,NDX",        // NAS100
   "DJ30,WS30,DJI30,USA30,DOW30,DJI",                      // US30
   "RUSSELL2000,RUS2000,US2K,RTY,USSC2000",                // US2000
   "DE40,DAX40,GER30,DE30,DAX,GERMANY40",                  // GER40
   "FTSE100,GB100,UKX,FTSE",                               // UK100
   "EUSTX50,STOXX50,ESTX50,EUROSTOXX50,STOXX50E,EUR50",    // EU50
   "F40,CAC40,FR40,FRANCE40,CAC",                          // FRA40
   "JPN225,NIKKEI225,JAP225,NIK225,NI225",                 // JP225
   "ASX200,AU200,XJO,AUSTRALIA200",                        // AUS200
   "HK33,HSI,HKG50,HSI50,HONGKONG50",                      // HK50
   "HSCEI,CHINAHSHAR,CHINAHSH",                            // CHINAH
   "CAN60,TSX60,CANADA60",                                 // CA60
   "ESP35,SPA35,IBEX35,ES35",                              // E35
   "NL25,AEX25,AEX,NED25",                                 // NETH25
   "SMI20,CH20,SUI20,SMI,SWISS20",                         // SWI20
   "USOIL,WTI,XTI,USOUSD,WTIUSD",                          // XTIUSD (1.10; FTMO USOIL.cash)
   "UKOIL,BRENT,XBR,UKOUSD,BRENTUSD"                       // XBRUSD (1.10; FTMO UKOIL.cash)
  };
string g_kSess[KNOWN_COUNT] =
  {
   "NY 09:30-16:00",  "NY 09:30-16:00",  "NY 09:30-16:00",  "NY 09:30-16:00",
   "EU 09:00-17:30",  "LON 08:00-16:30", "EU 09:00-17:30",  "EU 09:00-17:30",
   "TKY 09:00-15:30", "SYD 10:00-16:00", "HKG 09:30-16:00", "HKG 09:30-16:00",
   "NY 09:30-16:00",  "EU 09:00-17:30",  "EU 09:00-17:30",  "EU 09:00-17:30",
   "NY 03:00-14:30",  "NY 03:00-14:30"
  };

//--- one index's cash session
struct IXS_Session
  {
   int      zone;          // Z_*
   int      openMin;       // cash session in zone-local minutes after midnight
   int      closeMin;
   bool     hasSess;
   datetime sOpen;         // current or most recent cash session, server time
   datetime sClose;
   bool     isOpen;        // inside the window and quoting
  };

datetime g_now       = 0;       // server time, set by the caller
int      g_srvOff    = 0;       // server minus GMT, seconds
bool     g_srvNyRule = false;   // server follows GMT+2 / GMT+3 with U.S. DST

//+------------------------------------------------------------------+
//| String helpers                                                    |
//+------------------------------------------------------------------+
string Trim(string s)
  {
   StringTrimLeft(s);
   StringTrimRight(s);
   return(s);
  }
//+------------------------------------------------------------------+
string Upper(string s)
  {
   StringToUpper(s);
   return(s);
  }
//+------------------------------------------------------------------+
string HHMM(const int minutes)
  {
   return(StringFormat("%02d:%02d", minutes / 60, minutes % 60));
  }
//+------------------------------------------------------------------+
//| "2h10" / "28m"                                                    |
//+------------------------------------------------------------------+
string MinsText(const int mins)
  {
   if(mins >= 60)
      return(StringFormat("%dh%02d", mins / 60, mins % 60));
   return(StringFormat("%dm", mins));
  }
//+------------------------------------------------------------------+
string DayTime(const datetime t)
  {
   string days[7] = {"Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"};
   MqlDateTime d;
   TimeToStruct(t, d);
   return(days[d.day_of_week] + " " + TimeToString(t, TIME_MINUTES));
  }
//+------------------------------------------------------------------+
string GmtText()
  {
   int m  = g_srvOff / 60;
   int am = (m < 0) ? -m : m;
   string s = StringFormat("GMT%s%d", (m < 0) ? "-" : "+", am / 60);
   if(am % 60 != 0)
      s += StringFormat(":%02d", am % 60);
   return(s);
  }

//+------------------------------------------------------------------+
//| Index names                                                       |
//+------------------------------------------------------------------+
int KnownIndex(const string name)
  {
   string u = Upper(Trim(name));
   for(int k = 0; k < KNOWN_COUNT; k++)
     {
      if(g_kName[k] == u)
         return(k);
      string a[];
      int na = StringSplit(g_kAlias[k], ',', a);
      for(int j = 0; j < na; j++)
         if(a[j] == u)
            return(k);
     }
   return(-1);
  }
//+------------------------------------------------------------------+
string KeyOf(const string name)
  {
   int k = KnownIndex(name);
   return((k >= 0) ? g_kName[k] : Upper(Trim(name)));
  }
//+------------------------------------------------------------------+
//| What may follow a base name: "", ".cash", "-ECN", "_i", "#", "m"  |
//| ... but not more letters or digits ("US30" must not match US3000).|
//+------------------------------------------------------------------+
bool SuffixOk(const string rest)
  {
   if(rest == "")
      return(true);
   ushort ch = StringGetCharacter(rest, 0);
   if(ch == '.' || ch == '-' || ch == '_' || ch == '#')
      return(true);
   return(rest == "CASH" || rest == "M" || rest == "C" || rest == "I" ||
          rest == "R" || rest == "PRO" || rest == "ECN");
  }
//+------------------------------------------------------------------+
//| Which built-in index a broker symbol is: the name or an alias,    |
//| exact first, then followed by a broker suffix (US100.cash ->      |
//| NAS100). -1 when it isn't one.                                    |
//+------------------------------------------------------------------+
int IXS_IndexOfSymbol(const string sym)
  {
   string u = Upper(Trim(sym));
   for(int pass = 0; pass < 2; pass++)
      for(int k = 0; k < KNOWN_COUNT; k++)
        {
         string c[];
         int n = StringSplit(g_kName[k] + "," + g_kAlias[k], ',', c);
         for(int j = 0; j < n; j++)
           {
            if(pass == 0 && u == c[j])
               return(k);
            if(pass == 1 && StringFind(u, c[j]) == 0 && SuffixOk(StringSubstr(u, StringLen(c[j]))))
               return(k);
           }
        }
   return(-1);
  }

//+------------------------------------------------------------------+
//| Session specs                                                     |
//+------------------------------------------------------------------+
void IXS_ResetSession(IXS_Session &ss)
  {
   ss.zone = Z_SRV; ss.openMin = 0; ss.closeMin = 1440; ss.hasSess = false;
   ss.sOpen = 0; ss.sClose = 0; ss.isOpen = false;
  }
//+------------------------------------------------------------------+
int ZoneFromName(const string z)
  {
   string u = Upper(Trim(z));
   for(int k = 0; k < ZONE_COUNT; k++)
      if(g_zoneName[k] == u)
         return(k);
   return(-1);
  }
//+------------------------------------------------------------------+
int ParseHHMM(const string text)
  {
   string s = Trim(text);
   int colon = StringFind(s, ":");
   if(colon <= 0)
      return(-1);
   int h = (int)StringToInteger(StringSubstr(s, 0, colon));
   int m = (int)StringToInteger(StringSubstr(s, colon + 1));
   if(h < 0 || h > 24 || m < 0 || m > 59 || (h == 24 && m > 0))
      return(-1);
   return(h * 60 + m);
  }
//+------------------------------------------------------------------+
//| "EU 09:00-17:30", "SRV 10:00-18:30" or "10:00-18:30" (= server).  |
//+------------------------------------------------------------------+
bool ParseSessSpec(const string spec, IXS_Session &ss)
  {
   string s = Trim(spec);
   int zone = Z_SRV;
   int sp = StringFind(s, " ");
   if(sp > 0)
     {
      zone = ZoneFromName(StringSubstr(s, 0, sp));
      if(zone < 0)
         return(false);
      s = Trim(StringSubstr(s, sp + 1));
     }
   int dash = StringFind(s, "-");
   if(dash <= 0)
      return(false);
   int o = ParseHHMM(StringSubstr(s, 0, dash));
   int c = ParseHHMM(StringSubstr(s, dash + 1));
   if(o < 0 || c < 0 || o == c || o >= 1440)
      return(false);
   ss.zone    = zone;
   ss.openMin = o;
   ss.closeMin = c;
   ss.hasSess = true;
   return(true);
  }
//+------------------------------------------------------------------+
string SessText(const IXS_Session &ss)
  {
   return(StringFormat("%s %s-%s", g_zoneName[ss.zone], HHMM(ss.openMin), HHMM(ss.closeMin)));
  }

//+------------------------------------------------------------------+
//| Time zones. DST changes happen at weekends, so they are decided   |
//| by date alone; sessions only run on weekdays.                     |
//+------------------------------------------------------------------+
datetime DayStart(const datetime t)
  {
   return((datetime)(((long)t / 86400) * 86400));
  }
//+------------------------------------------------------------------+
int DayOfWeek(const datetime t)
  {
   MqlDateTime d;
   TimeToStruct(t, d);
   return(d.day_of_week);
  }
//+------------------------------------------------------------------+
bool IsWeekday(const datetime t)
  {
   int dow = DayOfWeek(t);
   return(dow >= 1 && dow <= 5);
  }
//+------------------------------------------------------------------+
datetime MakeDate(const int y, const int m, const int d)
  {
   MqlDateTime s;
   ZeroMemory(s);
   s.year = y;
   s.mon  = m;
   s.day  = d;
   return(StructToTime(s));
  }
//+------------------------------------------------------------------+
datetime NthSunday(const int y, const int m, const int nth)
  {
   datetime first = MakeDate(y, m, 1);
   int add = (7 - DayOfWeek(first)) % 7 + 7 * (nth - 1);
   return(first + add * 86400);
  }
//+------------------------------------------------------------------+
datetime LastSunday(const int y, const int m)
  {
   datetime last = ((m == 12) ? MakeDate(y + 1, 1, 1) : MakeDate(y, m + 1, 1)) - 86400;
   return(last - DayOfWeek(last) * 86400);
  }
//+------------------------------------------------------------------+
int YearOf(const datetime t)
  {
   MqlDateTime d;
   TimeToStruct(t, d);
   return(d.year);
  }
//+------------------------------------------------------------------+
bool UsDst(const datetime day)      // 2nd Sunday of March to 1st Sunday of November
  {
   int y = YearOf(day);
   return(day >= NthSunday(y, 3, 2) && day < NthSunday(y, 11, 1));
  }
//+------------------------------------------------------------------+
bool EuDst(const datetime day)      // last Sunday of March to last Sunday of October
  {
   int y = YearOf(day);
   return(day >= LastSunday(y, 3) && day < LastSunday(y, 10));
  }
//+------------------------------------------------------------------+
bool AuDst(const datetime day)      // 1st Sunday of October to 1st Sunday of April
  {
   int y = YearOf(day);
   return(day < NthSunday(y, 4, 1) || day >= NthSunday(y, 10, 1));
  }
//+------------------------------------------------------------------+
//| Server minus GMT. The live value is exact; for past dates a       |
//| New York close server (GMT+2 / GMT+3) follows U.S. DST.           |
//+------------------------------------------------------------------+
void UpdateServerOffset()
  {
   long off = (long)TimeTradeServer() - (long)TimeGMT();
   g_srvOff = (int)(MathRound(off / 1800.0) * 1800);
   g_srvNyRule = (g_srvOff == (UsDst(DayStart(TimeGMT())) ? 3 : 2) * 3600);
  }
//+------------------------------------------------------------------+
int ServerOffsetAt(const datetime day)
  {
   if(g_srvNyRule)
      return((UsDst(day) ? 3 : 2) * 3600);
   return(g_srvOff);
  }
//+------------------------------------------------------------------+
//| Exchange-local time minus GMT on that local date.                 |
//+------------------------------------------------------------------+
int ZoneOffsetSec(const int zone, const datetime day)
  {
   switch(zone)
     {
      case Z_NY:  return((UsDst(day) ? -4 : -5) * 3600);
      case Z_LON: return((EuDst(day) ? 1 : 0) * 3600);
      case Z_EU:  return((EuDst(day) ? 2 : 1) * 3600);
      case Z_TKY: return(9 * 3600);
      case Z_HKG: return(8 * 3600);
      case Z_SYD: return((AuDst(day) ? 11 : 10) * 3600);
     }
   return(ServerOffsetAt(day));               // SRV: already server time
  }
//+------------------------------------------------------------------+
//| Cash session held on exchange-local date `day`, in server time.   |
//+------------------------------------------------------------------+
void SessionOn(const IXS_Session &ss, const datetime day, datetime &o, datetime &c)
  {
   long shift = (long)ServerOffsetAt(day) - (long)ZoneOffsetSec(ss.zone, day);
   int closeMin = (ss.closeMin <= ss.openMin) ? ss.closeMin + 1440 : ss.closeMin;
   o = (datetime)((long)day + ss.openMin * 60 + shift);
   c = (datetime)((long)day + closeMin * 60 + shift);
  }
//+------------------------------------------------------------------+
//| The most recent session that opened at or before T. Weekdays only.|
//+------------------------------------------------------------------+
bool LastSession(const IXS_Session &ss, const datetime T, datetime &o, datetime &c)
  {
   datetime day = DayStart(T) + 86400;       // the exchange date can run a day ahead
   for(int k = 0; k < 14; k++, day -= 86400)
     {
      if(!IsWeekday(day))
         continue;
      SessionOn(ss, day, o, c);
      if(o <= T)
         return(true);
     }
   return(false);
  }
//+------------------------------------------------------------------+
bool NextSession(const IXS_Session &ss, const datetime T, datetime &o, datetime &c)
  {
   datetime day = DayStart(T) - 86400;
   for(int k = 0; k < 14; k++, day += 86400)
     {
      if(!IsWeekday(day))
         continue;
      SessionOn(ss, day, o, c);
      if(o > T)
         return(true);
     }
   return(false);
  }
//+------------------------------------------------------------------+
//| Open = inside the window on an exchange weekday and quoting.      |
//+------------------------------------------------------------------+
void UpdateSession(IXS_Session &ss, const string sym)
  {
   ss.isOpen = false;
   datetime o, c;
   if(!LastSession(ss, g_now, o, c))
      return;
   ss.sOpen  = o;
   ss.sClose = c;
   long lastQuote = SymbolInfoInteger(sym, SYMBOL_TIME);
   ss.isOpen = (g_now >= o && g_now < c) &&
               (lastQuote <= 0 || (long)g_now - lastQuote < IXS_QUOTE_STALE);
  }
//+------------------------------------------------------------------+
