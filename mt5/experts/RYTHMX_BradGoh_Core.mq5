//+------------------------------------------------------------------+
//| RYTHMX_BradGoh_Core.mq5                                          |
//| RYTHMX strategy: Brad Goh core (ACTIVE)  -  BACKTEST ONLY         |
//| Rules: RYTHMX Master Handover v1.0 (3 Dec 2026), sections 4 and 5 |
//|                                                                  |
//| This EA refuses to run anywhere except the MT5 Strategy Tester.  |
//| It exists to test the strategy, not to trade.                    |
//+------------------------------------------------------------------+
#property copyright "Gomok Multimedia - RYTHMX"
#property version   "0.10"
#property description "RYTHMX Brad Goh core - Strategy Tester only. Not validated. No profit claim."

#include <Trade/Trade.mqh>

//--- enums ----------------------------------------------------------
enum ENUM_RX_STYLE   { STYLE_INTRADAY=0,      // Intraday: H4 bias, M15 zone, M5 entry
                       STYLE_SCALPER=1 };     // Scalper: H1 bias, M15 zone, M1 entry
enum ENUM_RX_CONFIRM { CONFIRM_SHIFT=0,       // V1 baseline: market shift
                       CONFIRM_IFVG=1,        // V2: IFVG close-through only
                       CONFIRM_EITHER=2 };    // Either (tagged per trade)
enum ENUM_RX_STOP    { STOP_FARTHER=0,        // Default: farther of sweep extreme / zone far edge
                       STOP_NEARER=1 };       // V4: nearer level
enum ENUM_RX_ENTRY   { ENTRY_CONSERVATIVE=0,  // Default: after confirmation
                       ENTRY_AGGRESSIVE=1 };  // V3: limit at zone on first tap
enum ENUM_RX_MODE    { MODE_DEFAULT=0,        // 0.5% risk, 2% daily, 5% weekly, 3 trades/day
                       MODE_COMPETITION=1 };  // 1% risk, 4% daily, 8% overall, 5 trades/day

//--- inputs ---------------------------------------------------------
input group "Style and test version"
input ENUM_RX_STYLE   InpStyle        = STYLE_INTRADAY;
input ENUM_RX_CONFIRM InpConfirm      = CONFIRM_SHIFT;
input ENUM_RX_ENTRY   InpEntryMode    = ENTRY_CONSERVATIVE;
input ENUM_RX_STOP    InpStopVariant  = STOP_FARTHER;
input bool            InpExtremeOnly  = false;   // V5: trade only the extreme zone
input bool            InpUseFVG       = true;    // allow FVG zones left by the displacement

input group "Brad Goh YouTube rules (V6+, all off = V1-V5 unchanged). See docs/strategies/brad-goh-youtube-check.md"
input bool   InpPremDisc     = false; // only buy in discount / sell in premium of the bias-TF swing range
input double InpPDLevel      = 0.5;   // 0.5 = his 50% equilibrium (TEST PARAM: 0.5 / 0.618)
input bool   InpLondonOnly   = false; // his A+ checklist: London kill zone only
input bool   InpBiasAgree    = false; // bias TF and M15 internal structure must agree
input bool   InpFixedTarget  = false; // fixed R target instead of the next swing
input double InpFixedR       = 2.0;   // his beginner target: 2R (net of costs)
input bool   InpBradZones    = false; // V10: supply/demand base zone from the extreme; used only once filled to 50%
input int    InpBaseMaxBars  = 3;     // V10: small candles that can make the base (TEST PARAM)

input group "Owner's trade management (V18+, off = single target as before). Test only."
input bool   InpManage       = false; // TP1 partial, breakeven, layering
input double InpPipSize      = 0.10;  // gold: 1 pip = 0.10 price
input double InpTP1R         = 1.0;   // TP1 at this many R from the first entry
input double InpTP1ClosePct  = 50;    // % of the volume closed at TP1 (rest runs to TP2 = the normal target)
input double InpBEPips       = 50;    // move stop to breakeven after this many pips in favour (0 = off)
input double InpLayerPips    = 40;    // add a layer every N pips against the trade, until the stop (0 = off)
input int    InpMaxLayers    = 5;     // most positions in one trade, first one included
// Risk rule kept: ALL layers together risk no more than the Rulebook's % (the risk is split, never added).

input group "Rulebook (rulebook.json)"
input ENUM_RX_MODE    InpRiskMode         = MODE_DEFAULT;
input double          InpMinRR            = 1.5;   // minimum net reward-to-risk
input double          InpCommissionPerLot = 7.0;   // round-turn commission per lot (account ccy)
input int             InpSlippagePoints   = 10;    // assumed slippage, points
input int             InpMaxSpreadPoints  = 0;     // 0 = off

input group "Test parameters (TEST PARAM - freeze on training data)"
input int    InpSwingBars        = 3;     // D2 swing pivot bars each side
input int    InpInternalBars     = 2;     // D2 internal swing pivot bars each side
input int    InpSweepReactBars   = 3;     // D5 bars allowed for the sharp reaction
input double InpSweepAtrMult     = 0.0;   // D5 sweep size: 0 = 1 tick, else x ATR(14)
input double InpDisplMult        = 1.5;   // D6 displacement body vs 10-bar average
input int    InpZoneMaxAgeBars   = 24;    // D12 zone expiry in zone-TF bars
input int    InpFillBars         = 12;    // cancel unfilled order after N entry bars
input int    InpConfirmMaxBars   = 30;    // give up waiting for confirmation after N bars
input int    InpPullbackLookback = 30;    // entry bars before the tap that count as pullback
input double InpStopAtrMult      = 0.10;  // D14 buffer = max(2 x spread, this x ATR14)

input group "Time (minutes after 00:00 UTC). Verify broker offset!"
input int InpBrokerGMTOffset = 2;
input int InpAsiaStart    = 0;     // 00:00
input int InpAsiaEnd      = 360;   // 06:00
input int InpLondonStart  = 420;   // 07:00
input int InpLondonEnd    = 600;   // 10:00
input int InpNYOpenStart  = 750;   // 12:30
input int InpNYOpenEnd    = 930;   // 15:30
input int InpNYPMStart    = 930;   // 15:30
input int InpNYPMEnd      = 1140;  // 19:00
input int InpRollStart    = 1245;  // 20:45 rollover block start
input int InpRollEnd      = 1335;  // 22:15 rollover block end

input group "Output"
input string InpLogFile = "RYTHMX_BradGoh_log.csv";   // written to MT5 Common\Files
input long   InpMagic   = 2612050;

//--- types ----------------------------------------------------------
struct RxZone
  {
   int      dir;        // +1 demand (buys), -1 supply (sells)
   double   top;
   double   bottom;
   datetime created;
   int      type;       // 0 order block, 1 FVG
   bool     tapped;     // first tap already used
   bool     dead;
  };

enum ENUM_RX_STATE { ST_IDLE=0, ST_WAIT_SWEEP=1, ST_WAIT_CONFIRM=2, ST_ORDER=3, ST_IN_TRADE=4 };

struct RxSetup
  {
   int      state;
   int      dir;
   double   zTop, zBot;
   datetime zCreated;
   int      zType;
   datetime tapTime;
   bool     sweepPending;
   double   sweepLevel, sweepExt;
   datetime sweepStart;
   int      sweepCount;
   int      confirmBars;
   string   model;
   double   entry, sl, tp, plannedR, lots;
   ulong    ticket;
   int      orderBars;
  };

//--- globals --------------------------------------------------------
CTrade          trade;
ENUM_TIMEFRAMES g_biasTF, g_zoneTF, g_entryTF, g_upTF;
RxZone          g_zones[];
RxSetup         g_s;
int             g_bias = 0;
datetime        g_lastEntryBar = 0, g_lastZoneBar = 0;
int             g_fh = INVALID_HANDLE;

// trade management state (V18+)
double g_mgPnl = 0, g_mgFirst = 0, g_mgLayerLots = 0, g_mgPlannedSL = 0, g_mgTP2 = 0, g_mgRisk = 0, g_mgCost = 0;
int    g_mgDir = 0;
datetime g_mgStart = 0;
int    g_mgLayers = 0, g_mgMaxLayers = 1;
bool   g_mgOpen = false, g_mgTP1 = false, g_mgBE = false;

double g_dayStartEq = 0, g_weekStartEq = 0, g_initBal = 0;
int    g_dayKey = 0, g_weekKey = 0, g_tradesToday = 0, g_consecLoss = 0;
long   g_sessionKey = -1, g_lockSessionKey = -2;
double g_riskMoney = 0, g_entryComm = 0;
int    g_closed = 0, g_wins = 0;
double g_sumR = 0;

//====================================================================
//  Small helpers
//====================================================================
int GetRates(ENUM_TIMEFRAMES tf, int count, MqlRates &r[])
  {
   ArraySetAsSeries(r, false);                 // index 0 = oldest
   int n = CopyRates(_Symbol, tf, 1, count, r); // closed bars only (D1)
   return (n < 0 ? 0 : n);
  }

bool PivotHigh(const MqlRates &r[], int n, int k, int s)
  {
   if(k - s < 0 || k + s >= n) return false;
   for(int j = k - s; j <= k + s; j++)
      if(j != k && r[j].high >= r[k].high) return false;
   return true;
  }

bool PivotLow(const MqlRates &r[], int n, int k, int s)
  {
   if(k - s < 0 || k + s >= n) return false;
   for(int j = k - s; j <= k + s; j++)
      if(j != k && r[j].low <= r[k].low) return false;
   return true;
  }

// most recent confirmed pivot with time in [from, to]
bool LastPivot(const MqlRates &r[], int n, int s, bool high, datetime from, datetime to,
               double &lvl, int &idx)
  {
   for(int k = n - 1 - s; k >= s; k--)
     {
      if(r[k].time < from) break;
      if(r[k].time > to) continue;
      if(high ? PivotHigh(r, n, k, s) : PivotLow(r, n, k, s))
        {
         lvl = (high ? r[k].high : r[k].low);
         idx = k;
         return true;
        }
     }
   return false;
  }

double AtrOf(const MqlRates &r[], int n, int p)
  {
   if(n < p + 1) return 0;
   double sum = 0;
   for(int i = n - p; i < n; i++)
      sum += MathMax(r[i].high, r[i-1].close) - MathMin(r[i].low, r[i-1].close);
   return sum / p;
  }

// bias = direction of the most recent close beyond a confirmed swing
int BiasOf(const MqlRates &r[], int n, int s)
  {
   double lh = 0, ll = 0;
   bool hH = false, hL = false;
   int bias = 0;
   for(int i = 0; i < n; i++)
     {
      if(hH && r[i].close > lh) { bias = 1;  hH = false; }
      if(hL && r[i].close < ll) { bias = -1; hL = false; }
      int k = i - s;
      if(k >= s)
        {
         if(PivotHigh(r, n, k, s)) { lh = r[k].high; hH = true; }
         if(PivotLow(r, n, k, s))  { ll = r[k].low;  hL = true; }
        }
     }
   return bias;
  }

datetime UtcNow() { return TimeCurrent() - InpBrokerGMTOffset * 3600; }

int UtcMinute(datetime u) { MqlDateTime d; TimeToStruct(u, d); return d.hour * 60 + d.min; }

bool InWin(int m, int a, int b) { if(a <= b) return (m >= a && m < b); return (m >= a || m < b); }

int SessionIndex(datetime u)
  {
   int m = UtcMinute(u);
   if(InWin(m, InpAsiaStart,   InpAsiaEnd))   return 0;
   if(InWin(m, InpLondonStart, InpLondonEnd)) return 1;
   if(InWin(m, InpNYOpenStart, InpNYOpenEnd)) return 2;
   if(InWin(m, InpNYPMStart,   InpNYPMEnd))   return 3;
   return -1;
  }

string SessionName(int i)
  {
   switch(i)
     {
      case 0: return "asia";
      case 1: return "london_open";
      case 2: return "new_york_open";
      case 3: return "new_york_afternoon";
     }
   return "none";
  }

bool InRollover(datetime u) { return InWin(UtcMinute(u), InpRollStart, InpRollEnd); }

long SessionKey(datetime u)
  {
   MqlDateTime d; TimeToStruct(u, d);
   return (long)(d.year * 10000 + d.mon * 100 + d.day) * 10 + (SessionIndex(u) + 1);
  }

double RiskPct()      { return (InpRiskMode == MODE_COMPETITION ? 1.0 : 0.5); }
double RiskCapPct()   { return (InpRiskMode == MODE_COMPETITION ? 2.0 : 1.0); }
double DailyStopPct() { return (InpRiskMode == MODE_COMPETITION ? 4.0 : 2.0); }
int    MaxTrades()    { return (InpRiskMode == MODE_COMPETITION ? 5 : 3); }

double ValuePerPrice()   // money per 1.0 price move per 1 lot
  {
   double tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_LOSS);
   if(tv <= 0) tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double ts = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   return (ts > 0 ? tv / ts : 0);
  }

//====================================================================
//  Logging (journal-style CSV)
//====================================================================
void OpenLog()
  {
   g_fh = FileOpen(InpLogFile, FILE_WRITE | FILE_CSV | FILE_COMMON | FILE_SHARE_READ, ',');
   if(g_fh == INVALID_HANDLE) { Print("RYTHMX: cannot open log ", InpLogFile); return; }
   FileWrite(g_fh, "time_broker", "time_utc", "session", "event", "dir", "model", "entry_mode",
             "stop_variant", "zone_type", "zone_top", "zone_bottom", "sweep_level", "sweep_extreme",
             "entry", "sl", "tp", "planned_net_R", "lots", "result_money", "result_R", "reason");
  }

void Log(string ev, string reason, double money = 0, double r = 0)
  {
   if(g_fh == INVALID_HANDLE) return;
   datetime u = UtcNow();
   FileWrite(g_fh, TimeToString(TimeCurrent(), TIME_DATE | TIME_MINUTES),
             TimeToString(u, TIME_DATE | TIME_MINUTES), SessionName(SessionIndex(u)), ev,
             (g_s.dir > 0 ? "buy" : (g_s.dir < 0 ? "sell" : "")), g_s.model,
             (InpEntryMode == ENTRY_AGGRESSIVE ? "aggressive" : "conservative"),
             (InpStopVariant == STOP_NEARER ? "nearer" : "farther"),
             (g_s.zType == 1 ? "fvg" : "order_block"),
             DoubleToString(g_s.zTop, _Digits), DoubleToString(g_s.zBot, _Digits),
             DoubleToString(g_s.sweepLevel, _Digits), DoubleToString(g_s.sweepExt, _Digits),
             DoubleToString(g_s.entry, _Digits), DoubleToString(g_s.sl, _Digits),
             DoubleToString(g_s.tp, _Digits), DoubleToString(g_s.plannedR, 2),
             DoubleToString(g_s.lots, 2), DoubleToString(money, 2), DoubleToString(r, 2), reason);
   FileFlush(g_fh);
  }

//====================================================================
//  Setup state
//====================================================================
void ResetSetup()
  {
   g_s.state = ST_IDLE; g_s.dir = 0;
   g_s.zTop = 0; g_s.zBot = 0; g_s.zCreated = 0; g_s.zType = 0; g_s.tapTime = 0;
   g_s.sweepPending = false; g_s.sweepLevel = 0; g_s.sweepExt = 0; g_s.sweepStart = 0;
   g_s.sweepCount = 0; g_s.confirmBars = 0; g_s.model = "";
   g_s.entry = 0; g_s.sl = 0; g_s.tp = 0; g_s.plannedR = 0; g_s.lots = 0;
   g_s.ticket = 0; g_s.orderBars = 0;
  }

void CancelSetup(string ev, string reason)
  {
   if(g_s.state == ST_ORDER && g_s.ticket > 0 && OrderSelect(g_s.ticket))
      trade.OrderDelete(g_s.ticket);
   Log(ev, reason);
   ResetSetup();
  }

bool PendingExists(ulong ticket) { return (ticket > 0 && OrderSelect(ticket)); }

bool PositionOpen()
  {
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong t = PositionGetTicket(i);
      if(t > 0 && PositionGetString(POSITION_SYMBOL) == _Symbol &&
         PositionGetInteger(POSITION_MAGIC) == InpMagic) return true;
     }
   return false;
  }

int ZoneAgeBars(datetime created)
  {
   int sh = iBarShift(_Symbol, g_zoneTF, created, false);
   return (sh < 0 ? 0 : sh - 1);
  }

//====================================================================
//  Rulebook locks and timing (shared gates)
//====================================================================
void UpdatePeriods()
  {
   datetime u = UtcNow();
   double eq = AccountInfoDouble(ACCOUNT_EQUITY);
   MqlDateTime d; TimeToStruct(u, d);
   int dayKey = d.year * 10000 + d.mon * 100 + d.day;
   if(dayKey != g_dayKey) { g_dayKey = dayKey; g_dayStartEq = eq; g_tradesToday = 0; }
   int wk = (int)(((long)u + 3 * 86400) / 604800);       // Monday-based week
   if(wk != g_weekKey) { g_weekKey = wk; g_weekStartEq = eq; }
   long sk = SessionKey(u);
   if(sk != g_sessionKey) { g_sessionKey = sk; g_consecLoss = 0; }
  }

bool TimingOK(string &why)
  {
   datetime u = UtcNow();
   if(InRollover(u))          { why = "timing: daily rollover window"; return false; }
   if(SessionIndex(u) < 0)    { why = "timing: outside the four sessions"; return false; }
   if(InpLondonOnly && SessionIndex(u) != 1) { why = "timing: London kill zone only (V6)"; return false; }
   return true;
  }

// Premium/discount: is the zone in the right half of the latest bias-TF swing range?
bool InRightHalf(int d, double zTop, double zBot)
  {
   if(!InpPremDisc) return true;
   MqlRates r[];
   int n = GetRates(g_biasTF, 300, r);
   int s = InpSwingBars;
   double hi = 0, lo = 0; bool fh = false, fl = false;
   for(int k = n - 1 - s; k >= s && !(fh && fl); k--)
     {
      if(!fh && PivotHigh(r, n, k, s)) { hi = r[k].high; fh = true; }
      if(!fl && PivotLow(r, n, k, s))  { lo = r[k].low;  fl = true; }
     }
   if(!fh || !fl || hi <= lo) return false;
   double mid = (zTop + zBot) / 2.0, range = hi - lo;
   return (d > 0 ? mid <= lo + InpPDLevel * range : mid >= hi - InpPDLevel * range);
  }

bool RulebookOK(string &why)
  {
   double eq = AccountInfoDouble(ACCOUNT_EQUITY);
   if(g_dayStartEq > 0 && (g_dayStartEq - eq) / g_dayStartEq * 100.0 >= DailyStopPct())
     { why = "rulebook: daily loss stop"; return false; }
   if(InpRiskMode == MODE_DEFAULT)
     {
      if(g_weekStartEq > 0 && (g_weekStartEq - eq) / g_weekStartEq * 100.0 >= 5.0)
        { why = "rulebook: weekly loss stop"; return false; }
     }
   else
     {
      if(g_initBal > 0 && (g_initBal - eq) / g_initBal * 100.0 >= 8.0)
        { why = "rulebook: overall loss stop (competition)"; return false; }
     }
   if(g_tradesToday >= MaxTrades())            { why = "rulebook: max trades per day"; return false; }
   if(g_lockSessionKey == SessionKey(UtcNow())) { why = "rulebook: two-loss session lock"; return false; }
   if(PositionOpen())                           { why = "rulebook: a position is already open"; return false; }
   if(InpMaxSpreadPoints > 0 && SymbolInfoInteger(_Symbol, SYMBOL_SPREAD) > InpMaxSpreadPoints)
     { why = "rulebook: spread above maximum"; return false; }
   return TimingOK(why);
  }

//====================================================================
//  Zones (gate 2, M15): order blocks and FVGs from a displacement
//====================================================================
// V10: a zone counts as used once price has filled it to its 50% level (Brad Goh, Ep 7)
bool ZoneMitigated(int dir, double top, double bottom, double lo, double hi)
  {
   double mid = (top + bottom) / 2.0;
   return (dir > 0 ? lo <= mid : hi >= mid);
  }

// V10: supply/demand base = the small candles right before the displacement (or the last opposing
// candle if none are small), drawn from the extreme (wicks included)
bool BaseZone(const MqlRates &z[], int i, double avg, int dir, double &top, double &bottom)
  {
   int cnt = 0; top = -DBL_MAX; bottom = DBL_MAX;
   for(int j = i - 1; j >= MathMax(0, i - InpBaseMaxBars); j--)
     {
      if(MathAbs(z[j].close - z[j].open) >= avg) break;
      top = MathMax(top, z[j].high); bottom = MathMin(bottom, z[j].low); cnt++;
     }
   if(cnt > 0) return true;
   for(int j = i - 1; j >= MathMax(0, i - 10); j--)
      if((dir > 0 && z[j].close < z[j].open) || (dir < 0 && z[j].close > z[j].open))
        { top = z[j].high; bottom = z[j].low; return true; }
   return false;
  }

void AddZone(int dir, double top, double bottom, datetime created, int type,
             const MqlRates &z[], int n, int afterIdx)
  {
   for(int i = 0; i < ArraySize(g_zones); i++)
      if(g_zones[i].dir == dir && g_zones[i].type == type && g_zones[i].created == created) return;
   if(top <= bottom) return;

   RxZone nz;
   nz.dir = dir; nz.top = top; nz.bottom = bottom; nz.created = created; nz.type = type;
   nz.tapped = false; nz.dead = false;
   // replay bars after creation: first tap already used? closed through?
   for(int j = afterIdx + 1; j < n; j++)
     {
      if((dir > 0 && z[j].close < bottom) || (dir < 0 && z[j].close > top)) { nz.dead = true; break; }
      if(InpBradZones) { if(ZoneMitigated(dir, top, bottom, z[j].low, z[j].high)) nz.tapped = true; }
      else if(z[j].low <= top && z[j].high >= bottom) nz.tapped = true;
     }
   int sz = ArraySize(g_zones);
   ArrayResize(g_zones, sz + 1);
   g_zones[sz] = nz;
  }

void ScanZones()
  {
   MqlRates z[];
   int n = GetRates(g_zoneTF, 200, z);
   if(n < 30) return;
   int s = InpSwingBars;
   double lh = 0, ll = 0;
   bool hH = false, hL = false;

   for(int i = 0; i < n; i++)
     {
      if(i >= 11)
        {
         double avg = 0;
         for(int j = i - 10; j < i; j++) avg += MathAbs(z[j].close - z[j].open);
         avg /= 10.0;
         double body = z[i].close - z[i].open;

         // bullish displacement closing beyond the prior swing high
         if(body > 0 && hH && body >= InpDisplMult * avg && z[i].close > lh)
           {
            double bt, bb;
            if(InpBradZones && BaseZone(z, i, avg, +1, bt, bb)) AddZone(+1, bt, bb, z[i].time, 2, z, n, i);
            else
            for(int j = i - 1; j >= MathMax(0, i - 10); j--)
               if(z[j].close < z[j].open) { AddZone(+1, z[j].high, z[j].low, z[i].time, 0, z, n, i); break; }
            if(InpUseFVG && i + 1 < n && z[i+1].low > z[i-1].high)
               AddZone(+1, z[i+1].low, z[i-1].high, z[i+1].time, 1, z, n, i + 1);
           }
         // bearish displacement closing beyond the prior swing low
         if(body < 0 && hL && -body >= InpDisplMult * avg && z[i].close < ll)
           {
            double bt, bb;
            if(InpBradZones && BaseZone(z, i, avg, -1, bt, bb)) AddZone(-1, bt, bb, z[i].time, 2, z, n, i);
            else
            for(int j = i - 1; j >= MathMax(0, i - 10); j--)
               if(z[j].close > z[j].open) { AddZone(-1, z[j].high, z[j].low, z[i].time, 0, z, n, i); break; }
            if(InpUseFVG && i + 1 < n && z[i+1].high < z[i-1].low)
               AddZone(-1, z[i-1].low, z[i+1].high, z[i+1].time, 1, z, n, i + 1);
           }
        }
      int k = i - s;
      if(k >= s)
        {
         if(PivotHigh(z, n, k, s)) { lh = z[k].high; hH = true; }
         if(PivotLow(z, n, k, s))  { ll = z[k].low;  hL = true; }
        }
     }
  }

void UpdateZones()
  {
   double lastClose = iClose(_Symbol, g_zoneTF, 1);
   int keep = 0;
   for(int i = 0; i < ArraySize(g_zones); i++)
     {
      if(!g_zones[i].dead)
        {
         if(InpZoneMaxAgeBars > 0 && ZoneAgeBars(g_zones[i].created) > InpZoneMaxAgeBars) g_zones[i].dead = true;
         else if(g_zones[i].dir > 0 && lastClose < g_zones[i].bottom) g_zones[i].dead = true;
         else if(g_zones[i].dir < 0 && lastClose > g_zones[i].top)    g_zones[i].dead = true;
        }
      if(!g_zones[i].dead) g_zones[keep++] = g_zones[i];
     }
   ArrayResize(g_zones, keep);
  }

//====================================================================
//  Target (D15): next opposing swing on entry TF or one above
//====================================================================
bool FindTarget(int d, double entry, double &tp)
  {
   ENUM_TIMEFRAMES tfs[2];
   tfs[0] = g_entryTF; tfs[1] = g_upTF;
   bool found = false;
   double best = 0;
   int s = InpSwingBars;
   for(int t = 0; t < 2; t++)
     {
      MqlRates r[];
      int n = GetRates(tfs[t], 300, r);
      for(int k = n - 1 - s; k >= s; k--)
        {
         bool piv = (d > 0 ? PivotHigh(r, n, k, s) : PivotLow(r, n, k, s));
         if(!piv) continue;
         double lvl = (d > 0 ? r[k].high : r[k].low);
         if((d > 0 && lvl <= entry) || (d < 0 && lvl >= entry)) continue;
         bool through = false;
         for(int j = k + 1; j < n; j++)
            if((d > 0 && r[j].high >= lvl) || (d < 0 && r[j].low <= lvl)) { through = true; break; }
         if(through) continue;
         if(!found || (d > 0 ? lvl < best : lvl > best)) { best = lvl; found = true; }
        }
     }
   tp = best;
   return found;
  }

//====================================================================
//  Order plan (fixed code decides size, stop, target, R)
//====================================================================
void TryPlace(string model, double entry, double atr)
  {
   int d = g_s.dir;
   g_s.model = model;
   string why;
   if(!RulebookOK(why)) { CancelSetup("BLOCK", why); return; }

   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double stopsLvl = (double)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * _Point;
   bool market = false;
   if(d > 0 && entry >= ask - stopsLvl) { entry = ask; market = true; }
   if(d < 0 && entry <= bid + stopsLvl) { entry = bid; market = true; }

   // stop: farther (default) or nearer of sweep extreme and zone far edge, plus buffer
   double zoneFar = (d > 0 ? g_s.zBot : g_s.zTop);
   double farther = (d > 0 ? MathMin(zoneFar, g_s.sweepExt) : MathMax(zoneFar, g_s.sweepExt));
   double nearer  = (d > 0 ? MathMax(zoneFar, g_s.sweepExt) : MathMin(zoneFar, g_s.sweepExt));
   double lvl = (InpStopVariant == STOP_FARTHER ? farther : nearer);
   if((d > 0 && lvl >= entry) || (d < 0 && lvl <= entry)) lvl = farther;
   double spread = ask - bid;
   double buffer = MathMax(2.0 * spread, InpStopAtrMult * atr);
   double sl = lvl - d * buffer;
   g_s.entry = entry; g_s.sl = sl;
   if((d > 0 && sl >= entry) || (d < 0 && sl <= entry)) { CancelSetup("BLOCK", "no valid stop"); return; }

   double vpp  = ValuePerPrice();
   double cost = spread + InpSlippagePoints * _Point + (vpp > 0 ? InpCommissionPerLot / vpp : 0);
   double tp;
   if(InpFixedTarget)
      tp = entry + d * (InpFixedR * (MathAbs(entry - sl) + cost) + cost);   // exactly InpFixedR net of costs
   else if(!FindTarget(d, entry, tp)) { CancelSetup("BLOCK", "no clear target"); return; }
   g_s.tp = tp;

   double risk = MathAbs(entry - sl), reward = MathAbs(tp - entry);
   double netR = (reward - cost) / (risk + cost);
   g_s.plannedR = netR;
   if(netR < InpMinRR)
     { CancelSetup("BLOCK", StringFormat("net R %.2f below minimum %.2f", netR, InpMinRR)); return; }

   // sizing from the Rulebook only
   double eq       = AccountInfoDouble(ACCOUNT_EQUITY);
   double riskMon  = eq * RiskPct() / 100.0;
   double lossLot  = risk * vpp + InpCommissionPerLot;
   double step     = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double minLot   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   if(lossLot <= 0 || step <= 0) { CancelSetup("BLOCK", "symbol specs unavailable"); return; }
   // Owner's layering (V18+): plan N equal positions (first + layers every InpLayerPips against the trade).
   // The Rulebook risk is SPLIT across all of them: if every layer fills and the stop is hit, the total
   // loss is still the Rulebook % (never more). Fewer layers if the minimum lot does not allow N.
   int    nPlan = 1;
   double sumLoss = lossLot;               // loss per 1 lot of EACH position, summed over the planned positions
   double layerDist = InpLayerPips * InpPipSize;
   if(InpManage && layerDist > 0)
     {
      nPlan = MathMax(1, MathMin(InpMaxLayers, 1 + (int)MathFloor((risk - 1e-9) / layerDist)));
      while(nPlan > 1)
        {
         sumLoss = 0;
         for(int k = 0; k < nPlan; k++) sumLoss += (risk - k * layerDist) * vpp + InpCommissionPerLot;
         if(MathFloor(riskMon / sumLoss / step) * step >= minLot) break;
         nPlan--;
        }
      if(nPlan == 1) sumLoss = lossLot;
     }
   double lots = MathFloor(riskMon / sumLoss / step) * step;
   if(lots < minLot) { CancelSetup("BLOCK", "stop too wide for the minimum lot"); return; }
   if(lots > maxLot) lots = maxLot;
   if(lots * sumLoss > eq * RiskCapPct() / 100.0) { CancelSetup("BLOCK", "risk above hard cap"); return; }
   g_s.lots = lots;
   g_riskMoney = lots * sumLoss;          // 1R = the whole planned risk of the trade, all layers together
   g_mgMaxLayers = nPlan; g_mgLayerLots = lots; g_mgRisk = risk; g_mgCost = cost;
   g_mgPlannedSL = sl; g_mgTP2 = tp; g_mgDir = d;

   entry = NormalizeDouble(entry, _Digits);
   sl    = NormalizeDouble(sl, _Digits);
   tp    = NormalizeDouble(tp, _Digits);
   string cmt = "RX " + model;
   bool ok;
   if(market)
      ok = (d > 0 ? trade.Buy(lots, _Symbol, 0, sl, tp, cmt) : trade.Sell(lots, _Symbol, 0, sl, tp, cmt));
   else
      ok = (d > 0 ? trade.BuyLimit(lots, entry, _Symbol, sl, tp, ORDER_TIME_GTC, 0, cmt)
                  : trade.SellLimit(lots, entry, _Symbol, sl, tp, ORDER_TIME_GTC, 0, cmt));
   if(!ok) { CancelSetup("ERROR", "order rejected: " + trade.ResultRetcodeDescription()); return; }

   if(market) { g_s.state = ST_IN_TRADE; Log("GO_MARKET", "at level and confirmed"); }
   else       { g_s.ticket = trade.ResultOrder(); g_s.state = ST_ORDER; g_s.orderBars = 0; Log("GO_LIMIT", "limit at zone near edge"); }
  }

//====================================================================
//  Gate 3: sweep with sharp reaction, then confirmation
//====================================================================
void StepWaitSweep(const MqlRates &e[], int n, double atr)
  {
   MqlRates b = e[n-1];
   int d = g_s.dir;
   double thr = (InpSweepAtrMult > 0 ? InpSweepAtrMult * atr : SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE));

   if(!g_s.sweepPending)
     {
      datetime from = g_s.tapTime - InpPullbackLookback * PeriodSeconds(g_entryTF);
      double lvl; int k;
      if(!LastPivot(e, n, InpInternalBars, (d < 0), from, b.time, lvl, k)) return;
      for(int j = k + 1; j < n - 1; j++)        // this swing must still be unswept
         if((d > 0 && e[j].low <= lvl - thr) || (d < 0 && e[j].high >= lvl + thr)) return;
      bool pierced = (d > 0 ? b.low <= lvl - thr : b.high >= lvl + thr);
      if(!pierced) return;
      g_s.sweepPending = true; g_s.sweepLevel = lvl;
      g_s.sweepExt = (d > 0 ? b.low : b.high);
      g_s.sweepStart = b.time; g_s.sweepCount = 1;
     }
   else
     {
      g_s.sweepCount++;
      g_s.sweepExt = (d > 0 ? MathMin(g_s.sweepExt, b.low) : MathMax(g_s.sweepExt, b.high));
     }

   bool back = (d > 0 ? b.close > g_s.sweepLevel : b.close < g_s.sweepLevel);
   if(back)
     {
      g_s.state = ST_WAIT_CONFIRM; g_s.confirmBars = 0;
      Log("SWEEP", "liquidity swept with sharp reaction");
      return;
     }
   if(g_s.sweepCount >= InpSweepReactBars)
     {
      g_s.sweepPending = false;
      Log("WAIT", "sweep without sharp reaction");
     }
  }

// entry-TF zone that caused the shift: last opposing candle before the leg
double ShiftZoneEdge(const MqlRates &e[], int n)
  {
   int d = g_s.dir;
   int ext = n - 1;
   for(int j = n - 1; j >= 0 && e[j].time >= g_s.sweepStart; j--)
      if((d > 0 && e[j].low <= e[ext].low) || (d < 0 && e[j].high >= e[ext].high)) ext = j;
   int ob = ext;
   for(int j = n - 2; j >= ext; j--)
      if((d > 0 && e[j].close < e[j].open) || (d < 0 && e[j].close > e[j].open)) { ob = j; break; }
   return (d > 0 ? e[ob].high : e[ob].low);
  }

// IFVG: an opposing FVG from the pullback leg closed through by a body
bool FindIFVG(const MqlRates &e[], int n, datetime from, double &entry)
  {
   int d = g_s.dir;
   MqlRates b = e[n-1];
   for(int i = n - 2; i >= 2 && e[i].time >= from; i--)
     {
      double top, bot;
      if(d > 0) { if(!(e[i].high < e[i-2].low)) continue; top = e[i-2].low; bot = e[i].high; }
      else      { if(!(e[i].low > e[i-2].high)) continue; top = e[i].low;   bot = e[i-2].high; }
      bool already = false;
      for(int j = i + 1; j < n - 1; j++)
         if((d > 0 && e[j].close > top) || (d < 0 && e[j].close < bot)) { already = true; break; }
      if(already) continue;
      if(d > 0 && b.close > top && b.close > b.open) { entry = top; return true; }
      if(d < 0 && b.close < bot && b.close < b.open) { entry = bot; return true; }
     }
   return false;
  }

void StepWaitConfirm(const MqlRates &e[], int n, double atr)
  {
   MqlRates b = e[n-1];
   int d = g_s.dir;
   g_s.confirmBars++;
   if((d > 0 && b.close < g_s.sweepExt) || (d < 0 && b.close > g_s.sweepExt))
     { CancelSetup("CANCEL", "body closed beyond the sweep extreme"); return; }
   g_s.sweepExt = (d > 0 ? MathMin(g_s.sweepExt, b.low) : MathMax(g_s.sweepExt, b.high));
   if(g_s.confirmBars > InpConfirmMaxBars) { CancelSetup("CANCEL", "no confirmation in time"); return; }

   datetime from = g_s.tapTime - InpPullbackLookback * PeriodSeconds(g_entryTF);
   double entry = 0;
   string model = "";

   if(InpConfirm != CONFIRM_IFVG)
     {
      double lvl; int k;
      if(LastPivot(e, n, InpInternalBars, (d > 0), from, g_s.sweepStart, lvl, k))
         if((d > 0 && b.close > lvl) || (d < 0 && b.close < lvl)) { entry = ShiftZoneEdge(e, n); model = "shift"; }
     }
   if(model == "" && InpConfirm != CONFIRM_SHIFT)
     {
      double ie;
      if(FindIFVG(e, n, from, ie)) { entry = ie; model = "ifvg"; }
     }
   if(model == "") return;
   Log("CONFIRM", model);
   TryPlace(model, entry, atr);
  }

//====================================================================
//  Main loop on each closed entry-TF bar
//====================================================================
void OnNewEntryBar()
  {
   UpdatePeriods();

   MqlRates bR[];
   int bn = GetRates(g_biasTF, 300, bR);
   if(bn > 20) g_bias = BiasOf(bR, bn, InpSwingBars);   // gate 1 (shared)

   MqlRates e[];
   int n = GetRates(g_entryTF, 300, e);
   if(n < 50) return;
   MqlRates b = e[n-1];
   double atr = AtrOf(e, n, 14);

   // first tap of any live zone is consumed, whatever the state (D12)
   int pick = -1;
   for(int i = 0; i < ArraySize(g_zones); i++)
     {
      if(g_zones[i].dead || g_zones[i].tapped) continue;
      if(b.low <= g_zones[i].top && b.high >= g_zones[i].bottom)
        {
         // V10: only a 50% fill uses the zone up; a lighter touch can still start a setup
         if(!InpBradZones || ZoneMitigated(g_zones[i].dir, g_zones[i].top, g_zones[i].bottom, b.low, b.high))
            g_zones[i].tapped = true;
         if(g_zones[i].dir != g_bias || g_bias == 0) continue;
         if(pick < 0 ||
            (g_bias > 0 && g_zones[i].bottom < g_zones[pick].bottom) ||
            (g_bias < 0 && g_zones[i].top > g_zones[pick].top)) pick = i;   // prefer extreme (D11)
        }
     }

   // bias change kills an open setup (gate 1 is BLOCK)
   if(g_s.state != ST_IDLE && g_s.state != ST_IN_TRADE && g_s.dir != g_bias)
     { CancelSetup("BLOCK", "bias no longer aligned"); }

   switch(g_s.state)
     {
      case ST_IDLE:
        {
         if(pick < 0) return;
         if(!InRightHalf(g_bias, g_zones[pick].top, g_zones[pick].bottom)) return;            // V6: premium/discount
         if(InpBiasAgree)
           {
            MqlRates zr[];
            int zn = GetRates(g_zoneTF, 300, zr);
            if(zn < 50 || BiasOf(zr, zn, InpInternalBars) != g_bias) return;                  // V6: HTF + internal agree
           }
         if(InpExtremeOnly)
            for(int i = 0; i < ArraySize(g_zones); i++)
               if(i != pick && !g_zones[i].dead && g_zones[i].dir == g_bias &&
                  ((g_bias > 0 && g_zones[i].bottom < g_zones[pick].bottom) ||
                   (g_bias < 0 && g_zones[i].top > g_zones[pick].top))) return;   // V5: not the extreme zone
         ResetSetup();
         g_s.dir = g_bias; g_s.zTop = g_zones[pick].top; g_s.zBot = g_zones[pick].bottom;
         g_s.zCreated = g_zones[pick].created; g_s.zType = g_zones[pick].type; g_s.tapTime = b.time;
         g_s.state = ST_WAIT_SWEEP;
         Log("TAP", "first tap of M15 zone");

         if(InpEntryMode == ENTRY_AGGRESSIVE && BiasOf(e, n, InpInternalBars) == g_s.dir)
           {
            g_s.sweepExt = (g_s.dir > 0 ? g_s.zBot : g_s.zTop);
            TryPlace("aggressive", (g_s.dir > 0 ? g_s.zTop : g_s.zBot), atr);
           }
         return;
        }

      case ST_WAIT_SWEEP:
      case ST_WAIT_CONFIRM:
        {
         double zoneFar = (g_s.dir > 0 ? g_s.zBot : g_s.zTop);
         if((g_s.dir > 0 && b.close < zoneFar) || (g_s.dir < 0 && b.close > zoneFar))
           { CancelSetup("CANCEL", "body closed through the zone far edge"); return; }
         if(InpZoneMaxAgeBars > 0 && ZoneAgeBars(g_s.zCreated) > InpZoneMaxAgeBars) { CancelSetup("CANCEL", "zone expired"); return; }
         if(g_s.state == ST_WAIT_SWEEP) StepWaitSweep(e, n, atr);
         else                           StepWaitConfirm(e, n, atr);
         return;
        }

      case ST_ORDER:
        {
         if(!PendingExists(g_s.ticket))
           {
            if(PositionOpen()) g_s.state = ST_IN_TRADE; else ResetSetup();
            return;
           }
         g_s.orderBars++;
         double zoneFar = (g_s.dir > 0 ? g_s.zBot : g_s.zTop);
         string why = "";
         if(g_s.orderBars > InpFillBars) why = "unfilled after the fill window";
         else if((g_s.dir > 0 && b.close < zoneFar) || (g_s.dir < 0 && b.close > zoneFar)) why = "body closed through the zone far edge";
         else if((g_s.dir > 0 && b.close < g_s.sweepExt) || (g_s.dir < 0 && b.close > g_s.sweepExt)) why = "body closed beyond the sweep extreme";
         else if(InpZoneMaxAgeBars > 0 && ZoneAgeBars(g_s.zCreated) > InpZoneMaxAgeBars) why = "zone expired";
         else { string tw; if(!TimingOK(tw)) why = tw; }
         if(why != "") CancelSetup("CANCEL", why);
         return;
        }

      case ST_IN_TRADE:
         if(!PositionOpen()) ResetSetup();
         return;
     }
  }

//====================================================================
//  Event handlers
//====================================================================
int OnInit()
  {
   if(!MQLInfoInteger(MQL_TESTER))
     {
      Alert("RYTHMX Brad Goh core is for the Strategy Tester only. It will not run on a live or demo chart.");
      return INIT_FAILED;
     }
   if(InpStyle == STYLE_SCALPER) { g_biasTF = PERIOD_H1; g_zoneTF = PERIOD_M15; g_entryTF = PERIOD_M1; g_upTF = PERIOD_M5; }
   else                          { g_biasTF = PERIOD_H4; g_zoneTF = PERIOD_M15; g_entryTF = PERIOD_M5; g_upTF = PERIOD_M15; }

   trade.SetExpertMagicNumber(InpMagic);
   trade.SetDeviationInPoints(InpSlippagePoints);
   ResetSetup();
   ArrayResize(g_zones, 0);
   g_initBal = AccountInfoDouble(ACCOUNT_BALANCE);
   OpenLog();
   UpdatePeriods();
   PrintFormat("RYTHMX Brad Goh core v0.12 | style=%s confirm=%d entry=%d stop=%d mode=%d | log: Common\\Files\\%s",
               (InpStyle == STYLE_SCALPER ? "scalper" : "intraday"), InpConfirm, InpEntryMode, InpStopVariant,
               InpRiskMode, InpLogFile);
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason)
  {
   PrintFormat("RYTHMX summary: closed trades=%d wins=%d avg net R=%.3f",
               g_closed, g_wins, (g_closed > 0 ? g_sumR / g_closed : 0.0));
   if(g_fh != INVALID_HANDLE) FileClose(g_fh);
  }

// One finished trade (all its positions together): counts, wins, two-loss lock.
void FinishTrade(double p)
  {
   double r = (g_riskMoney > 0 ? p / g_riskMoney : 0);
   g_closed++; g_sumR += r;
   if(p > 0) { g_wins++; g_consecLoss = 0; }
   else
     {
      g_consecLoss++;
      if(g_consecLoss >= 2) { g_lockSessionKey = SessionKey(UtcNow()); Log("LOCK", "two losses in a row: session locked"); }
     }
   Log("CLOSED", (p > 0 ? "win" : "loss"), p, r);
   g_entryComm = 0;
   ResetSetup();
  }

// Owner's trade management (V18+), every tick while a trade is on
void ManageTrade()
  {
   if(!g_mgOpen) return;
   if(!PositionOpen())                       // everything closed: total the whole trade once
     {
      g_mgOpen = false;
      // total every deal of this trade from the account history (deal events can arrive after this tick)
      double pnl = 0;
      if(HistorySelect(g_mgStart, TimeCurrent() + 1))
         for(int i = HistoryDealsTotal() - 1; i >= 0; i--)
           {
            ulong dl = HistoryDealGetTicket(i);
            if(dl == 0 || HistoryDealGetInteger(dl, DEAL_MAGIC) != InpMagic || HistoryDealGetString(dl, DEAL_SYMBOL) != _Symbol) continue;
            if((datetime)HistoryDealGetInteger(dl, DEAL_TIME) < g_mgStart) continue;
            pnl += HistoryDealGetDouble(dl, DEAL_PROFIT) + HistoryDealGetDouble(dl, DEAL_COMMISSION) + HistoryDealGetDouble(dl, DEAL_SWAP);
           }
      FinishTrade(pnl);
      return;
     }
   int    d    = g_mgDir;
   double bid  = SymbolInfoDouble(_Symbol, SYMBOL_BID), ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double px   = (d > 0 ? bid : ask);        // price the position would close at
   double fav  = d * (px - g_mgFirst);       // move in favour of the first entry
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP), minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);

   // TP1: close part of every open position once
   if(!g_mgTP1 && InpTP1R > 0 && fav >= InpTP1R * g_mgRisk)
     {
      g_mgTP1 = true;
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         ulong t = PositionGetTicket(i);
         if(t == 0 || PositionGetString(POSITION_SYMBOL) != _Symbol || PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;
         double vol = PositionGetDouble(POSITION_VOLUME);
         double cut = MathFloor(vol * InpTP1ClosePct / 100.0 / step) * step;
         if(cut >= minLot && vol - cut >= minLot - 1e-9) trade.PositionClosePartial(t, cut);
         else if(cut >= minLot) trade.PositionClose(t);
        }
      Log("TP1", StringFormat("TP1 hit: %.0f%% closed", InpTP1ClosePct));
     }

   // Breakeven: after InpBEPips in favour, stop to the average entry (+ costs) on every position
   if(!g_mgBE && InpBEPips > 0 && fav >= InpBEPips * InpPipSize)
     {
      double vSum = 0, pSum = 0;
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         ulong t = PositionGetTicket(i);
         if(t == 0 || PositionGetString(POSITION_SYMBOL) != _Symbol || PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;
         vSum += PositionGetDouble(POSITION_VOLUME); pSum += PositionGetDouble(POSITION_VOLUME) * PositionGetDouble(POSITION_PRICE_OPEN);
        }
      if(vSum > 0)
        {
         double be = NormalizeDouble(pSum / vSum + d * g_mgCost, _Digits);
         if((d > 0 && be < bid) || (d < 0 && be > ask))
           {
            g_mgBE = true;
            for(int i = PositionsTotal() - 1; i >= 0; i--)
              {
               ulong t = PositionGetTicket(i);
               if(t == 0 || PositionGetString(POSITION_SYMBOL) != _Symbol || PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;
               trade.PositionModify(t, be, PositionGetDouble(POSITION_TP));
              }
            Log("BE", "stop moved to breakeven");
           }
        }
     }

   // Layers: one more position each InpLayerPips against the first entry, same stop and target, until the stop
   double layerDist = InpLayerPips * InpPipSize;
   if(!g_mgBE && layerDist > 0 && g_mgLayers < g_mgMaxLayers)
     {
      double entryPx = (d > 0 ? ask : bid);
      if(-d * (entryPx - g_mgFirst) >= g_mgLayers * layerDist && d * (entryPx - g_mgPlannedSL) > 0)
        {
         string cmt = "RX L" + IntegerToString(g_mgLayers + 1);
         bool ok = (d > 0 ? trade.Buy(g_mgLayerLots, _Symbol, 0, g_mgPlannedSL, g_mgTP2, cmt)
                          : trade.Sell(g_mgLayerLots, _Symbol, 0, g_mgPlannedSL, g_mgTP2, cmt));
         if(ok) { g_mgLayers++; Log("LAYER", StringFormat("layer %d added", g_mgLayers)); }
         else   { g_mgLayers = g_mgMaxLayers; Log("ERROR", "layer rejected: " + trade.ResultRetcodeDescription()); }
        }
     }
  }

void OnTick()
  {
   if(InpManage) ManageTrade();
   datetime zb = iTime(_Symbol, g_zoneTF, 0);
   if(zb != g_lastZoneBar) { g_lastZoneBar = zb; ScanZones(); UpdateZones(); }
   datetime eb = iTime(_Symbol, g_entryTF, 0);
   if(eb != g_lastEntryBar) { g_lastEntryBar = eb; OnNewEntryBar(); }
  }

void OnTradeTransaction(const MqlTradeTransaction &trans, const MqlTradeRequest &req, const MqlTradeResult &res)
  {
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD) return;
   if(!HistoryDealSelect(trans.deal)) return;
   if(HistoryDealGetInteger(trans.deal, DEAL_MAGIC) != InpMagic) return;
   long entryType = HistoryDealGetInteger(trans.deal, DEAL_ENTRY);

   if(InpManage)   // many deals per trade: add them all up; ManageTrade() totals once everything is closed
     {
      g_mgPnl += HistoryDealGetDouble(trans.deal, DEAL_PROFIT) + HistoryDealGetDouble(trans.deal, DEAL_COMMISSION)
               + HistoryDealGetDouble(trans.deal, DEAL_SWAP);
      if(entryType == DEAL_ENTRY_IN && !g_mgOpen)
        {
         g_tradesToday++;
         g_mgOpen = true; g_mgTP1 = false; g_mgBE = false; g_mgLayers = 1;
         g_mgPnl = HistoryDealGetDouble(trans.deal, DEAL_COMMISSION);
         g_mgFirst = HistoryDealGetDouble(trans.deal, DEAL_PRICE);
         g_mgStart = (datetime)HistoryDealGetInteger(trans.deal, DEAL_TIME);
         if(g_s.state == ST_ORDER) g_s.state = ST_IN_TRADE;
         Log("FILLED", "order filled");
        }
      return;
     }

   if(entryType == DEAL_ENTRY_IN)
     {
      g_tradesToday++;
      g_entryComm = HistoryDealGetDouble(trans.deal, DEAL_COMMISSION);
      if(g_s.state == ST_ORDER) g_s.state = ST_IN_TRADE;
      Log("FILLED", "order filled");
     }
   else if(entryType == DEAL_ENTRY_OUT || entryType == DEAL_ENTRY_OUT_BY)
     {
      double p = HistoryDealGetDouble(trans.deal, DEAL_PROFIT) + HistoryDealGetDouble(trans.deal, DEAL_COMMISSION)
               + HistoryDealGetDouble(trans.deal, DEAL_SWAP) + g_entryComm;
      double r = (g_riskMoney > 0 ? p / g_riskMoney : 0);
      g_closed++; g_sumR += r;
      if(p > 0) { g_wins++; g_consecLoss = 0; }
      else
        {
         g_consecLoss++;
         if(g_consecLoss >= 2) { g_lockSessionKey = SessionKey(UtcNow()); Log("LOCK", "two losses in a row: session locked"); }
        }
      Log("CLOSED", (p > 0 ? "win" : "loss"), p, r);
      g_entryComm = 0;
      ResetSetup();
     }
  }

// Custom criterion = average net R per trade; pass check per handover section 5.8
double OnTester()
  {
   double pf   = TesterStatistics(STAT_PROFIT_FACTOR);
   double dd   = TesterStatistics(STAT_EQUITY_DDREL_PERCENT);
   double avgR = (g_closed > 0 ? g_sumR / g_closed : 0);
   bool pass = (pf >= 1.3 && avgR >= 0.15 && g_closed >= 60 && dd < 6.0);
   PrintFormat("RYTHMX 5.8 check: PF=%.2f (>=1.3) avgR=%.3f (>=0.15) trades=%d (>=60) DD=%.2f%% (<6) => %s",
               pf, avgR, g_closed, dd, (pass ? "PASS" : "FAIL"));
   return avgR;
  }
//+------------------------------------------------------------------+
