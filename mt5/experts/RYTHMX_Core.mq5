//+------------------------------------------------------------------+
//| RYTHMX_Core.mq5                                                  |
//| RYTHMX multi-strategy pattern engine  -  BACKTEST ONLY           |
//|                                                                  |
//| One shared Rulebook gate (rulebook.json) + one detector per      |
//| strategy in the Master Handover list (section 5):                |
//|   BG   Brad Goh A+ (Market Mechanics Ep 15/18/20/21/25/31)        |
//|   CAL  Callisto M15 FVG tap -> M1 CHOCH -> retest                 |
//|   MTCE Madam TCE proxy: H1 flipped S/R + trendline retest         |
//|   V61  TCE Scalper V6.1: M5 broken-level POI + M1 confirmation    |
//|   ORB  Opening range breakout + retest (London / New York)       |
//|   ASW  Asian range sweep -> M5 break of structure (ICT version)   |
//|   SB   Silver Bullet stand-in for "Intraday" (NY 10-11 FVG)      |
//| Strategies are never blended: each signal is tagged with its id. |
//| Refuses to run outside the MT5 Strategy Tester.                  |
//+------------------------------------------------------------------+
#property copyright "Gomok Multimedia - RYTHMX"
#property version   "1.00"
#property description "RYTHMX core - multi-strategy, Strategy Tester only. Not validated. No profit claim."

#include <Trade/Trade.mqh>

enum ENUM_RX_MODE { MODE_DEFAULT=0,      // 0.5% risk, 2% daily, 5% weekly, 3 trades/day
                    MODE_COMPETITION=1 };// 1% risk, 4% daily, 8% overall, 5 trades/day

input group "Strategies to run (each tagged; one position at a time across all)"
input bool InpBG   = true;   // Brad Goh A+
input bool InpCAL  = false;  // Callisto M15 -> M1
input bool InpMTCE = false;  // Madam TCE proxy (H1 flip + trendline)
input bool InpV61  = false;  // TCE Scalper V6.1
input bool InpORB  = false;  // Opening range breakout + retest
input bool InpASW  = false;  // Asian Sweep
input bool InpSB   = false;  // Silver Bullet (Intraday stand-in)
input bool InpCONT = false;  // Continuation: H1+M15 trend, M5 pullback to EMA20 (holds EMA50), M5 close past the prior high/low
input bool InpEXH  = false;  // Exhaustion: 3+ pushes, stretched from M5 EMA50, then M5 break of the last swing the other way
input bool InpExhExit = false; // close an open trade when its own move shows exhaustion (any strategy)
input bool InpTCEX = false;  // TCE combo: Madam TCE H1 flip+trendline zone (WHERE) + TCE scalper M1 confirmation (WHEN)

input group "Drawdown limits (owner 8 Dec 2026: allow a 10-15% drawdown)"
input double       InpDDHalvePct       = 10;    // drop from the highest equity at which risk per setup is HALVED (back to full once below)
input double       InpDDStopPct        = 15;    // drop from the highest equity at which NO new setups are taken; also the 5.8 check DD limit

input group "Rulebook (rulebook.json) - never loosened by a strategy"
input ENUM_RX_MODE InpRiskMode         = MODE_DEFAULT;
input double       InpRiskMoney        = 0;     // OWNER: money you accept to lose on ONE setup (account currency; 0 = use the risk %).
                                                    // With layering this is the WHOLE basket (first + every layer, stop hit). Never above the 1% hard cap.
input double       InpRiskPctLower     = 0;     // optional LOWER risk % per trade (can never raise the rulebook risk)
input double       InpTPPips           = 0;     // SCALP (owner 8 Dec 2026): fixed take-profit distance in pips (0 = use the R target)
input double       InpTPMaxPips        = 0;     // SCALP: take-profit never further than this many pips (owner: scalping max 300 pips); 0 = no cap
input double       InpTPL1             = 0;     // SCALP TP LADDER (owner 8 Dec 2026): TP1..TP3 in pips, each closes InpTPLPct of the ORIGINAL lots; TP4 = InpTPPips (rest). 0 = off
input double       InpTPL2             = 0;
input double       InpTPL3             = 0;
input double       InpTPLPct           = 25;
input int          InpTPLBE            = 0;     // move the stop to breakeven after TP n (0 = never)
input bool         InpTPLTrail         = false; // after TP2 the stop goes to TP1, after TP3 to TP2
input double       InpBasketTPPips     = 0;     // SCALP TEST ONLY (owner 8 Dec 2026): close the WHOLE basket (first + layers) when price is this many pips past the FIRST entry; 0 = off
input double       InpMinRR            = 1.5;   // minimum net reward-to-risk
input double       InpTargetR          = 2.0;   // fixed target, net R (Brad Goh beginner 2R; TEST PARAM)
input double       InpCommissionPerLot = 7.0;   // round-turn commission per lot
input int          InpSlippagePoints   = 10;
input int          InpMaxSpreadPoints  = 0;     // 0 = off
input int          InpCooldownMin      = 10;    // Brad Goh Ep22: no new trade for N minutes after a loss
input bool         InpLeaveOpen        = false; // TEST ONLY (owner 7 Dec 2026): no take-profit, skip the net-R gate; exit at stop or InpOpenFlatNy
input int          InpOpenFlatNy       = 1655;
input int          InpMaxTradesDay     = 0;     // TEST ONLY (owner 7 Dec 2026): 0 = rulebook (3), else this cap
input bool         InpNoLossLock       = false;
input int          InpMaxPositions     = 1;     // TEST ONLY: >1 lets a same-direction MARKET signal (reconfirmation) add a trade
input double       InpAddMinR          = 0.5;
input double       InpTP1R             = 0;     // TEST ONLY (owner V18 idea): close InpTP1Pct at this many R (0 = off), then stop to breakeven
input double       InpTP1Pct           = 50;
input double       InpBEAllPips        = 0;     // TEST ONLY: price this many pips past the AVERAGE entry -> every stop to average entry + spread (0 = off)
input int          InpBEAnchor         = 1;     // 1 = FIRST entry (owner), 0 = average entry of all open trades
input double       InpPipSize          = 0.10;
input group "Owner's layering (V18 style, TEST ONLY - adds to a losing trade; one trade at a time)"
input double       InpLyPips           = 0;     // add a layer every N pips AGAINST the first entry until the stop (0 = off); risk is SPLIT
input int          InpLyMax            = 5;     // most positions in the basket (first + layers)
input double       InpLyBEPips         = 0;     // price N pips past the FIRST entry -> every stop to the first entry (0 = off)
input double       InpLyLastGap        = 0;     // OWNER 8 Dec 2026: the LAST layer always sits this many pips before the stop (0 = off; owner uses 20)
input bool         InpLyOneIfSmall     = false; // OWNER 8 Dec 2026: amount too small for equal lots on every layer -> take ONE trade only (no layers)
input bool         InpLyBEOnlyLayered  = false; // breakeven only if at least one layer filled
input bool         InpLyCut            = true;
input bool         InpLyFirstFull      = false; // owner option 3: first entry at FULL risk, layers ON TOP (worst case above the risk %)
input double       InpLyLayerFrac      = 0.5;   // ...each layer = this x the first entry's lots
input double       InpLyMaxTotalPct    = 0.5;   // ...worst case of the whole basket (all layers + stop) never above this % (rulebook 0.5%)  // after layers, price back to the first entry, then back to layer 1 -> close all  // gold: 1 pip = 0.10   // ...only if every open trade is at least this many R in profit (never add to losers) // TEST ONLY: no "two losses = done for the day"  // HHMM New York: leave-open trades closed here
input bool         InpKillzonesOnly    = false; // all strategies: entries only in London 02-05 NY and New York 07-10 NY (Ep12)

input group "Shared test parameters (TEST PARAM - freeze on training data)"
input int    InpSwingBars    = 3;     // pivot bars each side (higher TFs)
input int    InpLtfSwingBars = 2;     // pivot bars each side (M5/M1)
input double InpDisplMult    = 1.5;   // displacement body vs 10-bar average body
input double InpStopAtrMult  = 0.25;  // stop buffer = max(2 x spread, this x ATR14 of the trigger TF)

input group "Continuation / Exhaustion (TEST PARAM)"
input double InpExStretch   = 2.0;   // exhaustion: extreme at least this x ATR14(M5) from EMA50(M5)
input int    InpExPushes    = 3;     // exhaustion: pushes (rising swing highs / falling swing lows) in the move
input int    InpExLookback  = 48;    // M5 bars to look back for the pushes (4 h)
input int    InpExFresh     = 12;    // reversal must come within this many M5 bars of the extreme
input double InpExTargetR   = 2.0;
input double InpContTargetR = 2.0;
input bool   InpContAddOnly = false; // owner 7 Dec 2026: continuation only ADDS to an open trade in the same direction (needs InpMaxPositions > 1)

input group "Brad Goh (BG) - Market Mechanics Ep 17 mechanical plan"
input int    InpBgMode       = 0;     // 0 intraday: H4 range+zone, M15 trigger | 1 scalper: H1 range, M15 zone, M1 trigger
input int    InpBgWindow     = 0;     // killzone for the trigger: 0 London 02-05 NY, 1 New York 07-10 NY, 2 both
input bool   InpBgPremDisc   = true;  // sell only in 4H premium, buy only in 4H discount
input bool   InpBgNeedSweep  = true;  // Ep17: sweep + market shift ("two things")
input int    InpBgTargetMode = 1;     // 0 fixed InpTargetR, 1 nearest opposing M15 swing (Ep17)
input bool   InpBgNoMonFri   = true;  // Ep19: no Mondays/Fridays (New York days)
input bool   InpBgNoDecember = true;  // Ep19: no December
input int    InpBgTouchMin   = 0;     // minutes a touched zone stays armed (0 = 24 h intraday, 4 h scalper)
input int    InpBgFillMin    = 0;     // minutes a limit may wait (0 = 120 intraday, 30 scalper)

input group "Callisto (CAL)"
input int    InpCalRetestBars = 15;   // M1 bars for the retest
input bool   InpCalBias       = true; // H1 bias gate

input group "Madam TCE proxy (MTCE)"
input double InpMtZoneAtr     = 0.25; // zone = level +/- this x ATR14(H1)
input int    InpMtLookback    = 120;  // H1 bars searched

input group "TCE combo (TCEX)"
input int    InpTxArmMin      = 240;  // minutes a confluence zone stays armed after it is found
input bool   InpTxBias        = true; // H1 and M15 trends must not disagree with the trade (V6.1 filter)
input double InpTxTargetR     = 2.0;  // single target
input bool   InpTxNeedTL      = true; // false = flipped level only (no trendline), for comparison

input group "TCE Scalper V6.1 (V61)"
input double InpV61ZoneHalf   = 0.50; // zone half-width (price)
input int    InpV61ExpiryMin  = 120;
input int    InpV61RetestMin  = 45;
input double InpV61StopBuf    = 1.0;  // 10 pips
input double InpV61MinStop    = 5.0;  // 50 pips
input double InpV61MaxStop    = 15.0; // 150 pips
input double InpV61FallStop   = 10.0; // 100-pip fallback
input double InpV61TargetR    = 3.0;  // single final target (partials stay research-only)
input int    InpV61StopMode   = 0;     // stop: 0 original (M1 swing, $5-15 else $10) | 1 retest extreme | 2 zone far edge | 3 M5 swing before the break | 4 widest of 1 and 2 | 5 M5 swing, at least InpV61AtrK x ATR(H1) | 6 InpV61AtrK x ATR(H1) from entry
input double InpV61AtrK      = 1.0;   // volatility multiple for stop modes 5 and 6
input double InpV61VolMin      = 0;     // EDGE FILTER (8 Dec 2026): only enter when ATR(14) H1 / ATR(100) H1 >= this (gold moving faster than usual); 0 = off
input int    InpV61LastHourUtc = 24;   // EDGE FILTER (8 Dec 2026): only enter before this UTC hour (13 = Asia + London); 24 = off
input int    InpV61Levels     = 1;     // MORE ENTRY LEVELS (owner 8 Dec 2026): watch up to N M5 swing levels at once (1 = original: only the last swing, one zone at a time)
input int    InpV61Htf        = 0;     // HIGHER-TF LEVELS (owner 8 Dec 2026): also watch the last swing of 1 = M15, 2 = M15 + H1 when an M5 close breaks it
input bool   InpV61HtfConfirm = false; // only take an M5 swing break when the same M5 close also breaks the last M15 or H1 swing
input bool   InpEdgeAll       = false; // apply the two edge filters above to EVERY strategy (CONT, EXH, ...), not only V61
input int    InpV61Trigger    = 0;     // M1 entry trigger: 0 = engulfing or CHOCH (original) | 1 = also any M1 candle closing past the previous M1 candle's high (buys) / low (sells) in the zone
input int    InpV61Confirm    = 3;     // M1 confirmations, ANY ONE is enough (add the numbers): 1 engulfing | 2 CHOCH | 4 pin bar | 8 sweep & reclaim |
                                       // 16 inside-bar breakout | 32 morning/evening star | 64 tweezer | 128 momentum candle. 3 = original, 255 = all 8
input bool   InpV61H1Only     = false; // direction from H1 only (a disagreeing M15 no longer blocks)
input bool   InpV61Funnel     = false; // RESEARCH: log DEAD (why each zone died) and NODIR (M5 bars with H1/M15 conflict or no trend)
input bool   InpV61FeatLog    = false; // RESEARCH: log a FEAT line (market context) at every V61 entry signal
input bool   InpV61Strict     = false; // handover queued test: H1 and M15 must AGREE (not just not conflict)

input group "Opening range (ORB)"
input int    InpOrbAnchor     = 2;    // 0 London 08:00 local, 1 New York 09:30 local, 2 both
input int    InpOrbMinutes    = 15;   // range length
input int    InpOrbWindowMin  = 120;  // trade window after the range
input bool   InpOrbBias       = true; // H1 bias gate (handover: required)

input group "Asian Sweep (ASW) - New York clock"
input int    InpAswRangeFrom  = 1200; // 20:00 NY (previous day)
input int    InpAswRangeTo    = 0;    // 00:00 NY
input int    InpAswSweepFrom  = 120;  // 02:00 NY
input int    InpAswSweepTo    = 300;  // 05:00 NY
input bool   InpAswBias       = true; // H4 bias gate

input group "Silver Bullet (SB) - New York clock"
input int    InpSbFrom        = 600;  // 10:00 NY
input int    InpSbTo          = 660;  // 11:00 NY
input int    InpSbFlat        = 955;  // 15:55 NY flat
input bool   InpSbBias        = true;

input group "Time"
input int  InpBrokerGMTOffset = 2;    // broker offset in winter
input bool InpBrokerUsDst     = true; // broker adds 1 hour during US daylight time (common GMT+2/+3 servers)
input int  InpRollStart       = 1245; // 20:45 UTC rollover block
input int  InpRollEnd         = 1335; // 22:15 UTC

input group "Output"
input string InpLogFile = "RYTHMX_Core_log.csv";
input long   InpMagic   = 2612070;

//====================================================================
#define NSTRAT 10
string SID[NSTRAT] = {"BG", "CAL", "MTCE", "V61", "ORB", "ASW", "SB", "TCEX", "CONT", "EXH"};
enum { S_BG=0, S_CAL=1, S_MTCE=2, S_V61=3, S_ORB=4, S_ASW=5, S_SB=6, S_TCEX=7, S_CONT=8, S_EXH=9 };

CTrade trade;
int    g_fh = INVALID_HANDLE;
double g_dayStartEq = 0, g_weekStartEq = 0, g_initBal = 0, g_peakEq = 0;
int    g_dayKey = 0, g_weekKey = 0, g_tradesToday = 0, g_consecLoss = 0, g_sessDay = 0;
int    g_lockDay = -1;
datetime g_lastLossUtc = 0, g_lastM1 = 0;

// the one live order/position
int      g_sid = -1, g_dir = 0;
ulong    g_ticket = 0;
bool     g_pending = false, g_open = false;
datetime g_pendExpiry = 0, g_flatUtc = 0, g_openStart = 0;
double g_best = 0, g_planR = 0;                       // best price since fill (how far it went), planned target R
double   g_invalid = 0, g_riskMoney = 0, g_entry = 0, g_sl = 0, g_tp = 0, g_lots = 0;
// add-on trades (reconfirmation), only when InpMaxPositions > 1
#define MAXADD 8
ulong ad_pid[MAXADD]; int ad_sid[MAXADD], ad_dir[MAXADD]; double ad_risk[MAXADD], ad_entry[MAXADD], ad_sl[MAXADD], ad_best[MAXADD];
double g_lyD[8]; double g_lyWorst = 0; int g_lyPlan = 1, g_lyN = 0; bool g_lyRec = false, g_lyBE = false; double g_lyLots = 0; datetime g_lyStart = 0;
int g_tpl = 0;
datetime ad_flat[MAXADD]; int ad_n = 0; bool g_addMode = false; bool ad_tp1[MAXADD]; bool g_tp1 = false;
int AdFind(ulong pid) { for(int i = 0; i < ad_n; i++) if(ad_pid[i] == pid) return i; return -1; }
void AdRemove(int i) { for(int j = i; j < ad_n - 1; j++) { ad_pid[j] = ad_pid[j+1]; ad_sid[j] = ad_sid[j+1]; ad_dir[j] = ad_dir[j+1]; ad_risk[j] = ad_risk[j+1];
                       ad_entry[j] = ad_entry[j+1]; ad_sl[j] = ad_sl[j+1]; ad_best[j] = ad_best[j+1]; ad_flat[j] = ad_flat[j+1]; ad_tp1[j] = ad_tp1[j+1]; } ad_n--; }

// per-strategy stats
int    st_trades[NSTRAT], st_wins[NSTRAT], st_signals[NSTRAT], st_blocked[NSTRAT];
double st_sumR[NSTRAT];
int    g_closed = 0, g_wins = 0; double g_sumR = 0;

//====================================================================
//  Bars and structure helpers (index 0 = oldest, closed bars only)
//====================================================================
int Bars_(ENUM_TIMEFRAMES tf, int count, MqlRates &r[])
  { ArraySetAsSeries(r, false); int n = CopyRates(_Symbol, tf, 1, count, r); return (n < 0 ? 0 : n); }

bool PivHi(const MqlRates &r[], int n, int k, int s)
  { if(k - s < 0 || k + s >= n) return false;
    for(int j = k - s; j <= k + s; j++) if(j != k && r[j].high >= r[k].high) return false; return true; }
bool PivLo(const MqlRates &r[], int n, int k, int s)
  { if(k - s < 0 || k + s >= n) return false;
    for(int j = k - s; j <= k + s; j++) if(j != k && r[j].low <= r[k].low) return false; return true; }

// most recent confirmed pivot with index < before; returns index or -1
int LastPiv(const MqlRates &r[], int n, int s, bool high, int before)
  { for(int k = MathMin(before - 1, n - 1 - s); k >= s; k--) if(high ? PivHi(r, n, k, s) : PivLo(r, n, k, s)) return k; return -1; }

double Atr(const MqlRates &r[], int n, int p)
  { if(n < p + 1) return 0; double s = 0;
    for(int i = n - p; i < n; i++) s += MathMax(r[i].high, r[i-1].close) - MathMin(r[i].low, r[i-1].close); return s / p; }

double AvgBody(const MqlRates &r[], int to, int p)
  { double s = 0; int c = 0; for(int i = MathMax(0, to - p); i < to; i++) { s += MathAbs(r[i].close - r[i].open); c++; } return (c > 0 ? s / c : 0); }

// bias = direction of the latest close beyond a confirmed swing (Brad Goh Ep5: body close)
int Bias(ENUM_TIMEFRAMES tf, int count = 150)
  {
   MqlRates r[]; int n = Bars_(tf, count, r); if(n < 20) return 0;
   int s = InpSwingBars; double lh = 0, ll = 0; bool hH = false, hL = false; int b = 0;
   for(int i = 0; i < n; i++)
     {
      if(hH && r[i].close > lh) { b = 1;  hH = false; }
      if(hL && r[i].close < ll) { b = -1; hL = false; }
      int k = i - s;
      if(k >= s) { if(PivHi(r, n, k, s)) { lh = r[k].high; hH = true; } if(PivLo(r, n, k, s)) { ll = r[k].low; hL = true; } }
     }
   return b;
  }

double Adv(const MqlRates &b, int d) { return (d > 0 ? b.low : b.high); }   // adverse extreme of a bar
double Fav(const MqlRates &b, int d) { return (d > 0 ? b.high : b.low); }   // favourable extreme
bool   Beyond(double a, double b, int d) { return d * (a - b) > 0; }        // a is past b in direction d

//====================================================================
//  Time: broker -> UTC, New York and London local minutes (DST aware)
//====================================================================
datetime MakeDate(int y, int m, int d) { MqlDateTime t; ZeroMemory(t); t.year = y; t.mon = m; t.day = d; return StructToTime(t); }
datetime NthSunday(int y, int m, int nth)
  { datetime d = MakeDate(y, m, 1); MqlDateTime t; TimeToStruct(d, t); return d + ((7 - t.day_of_week) % 7 + 7 * (nth - 1)) * 86400; }
datetime LastSunday31(int y, int m)
  { datetime d = MakeDate(y, m, 31); MqlDateTime t; TimeToStruct(d, t); return d - t.day_of_week * 86400; }
bool UsDst(datetime utc)
  { MqlDateTime t; TimeToStruct(utc, t);
    return (utc >= NthSunday(t.year, 3, 2) + 7 * 3600 && utc < NthSunday(t.year, 11, 1) + 6 * 3600); }
bool UkDst(datetime utc)
  { MqlDateTime t; TimeToStruct(utc, t);
    return (utc >= LastSunday31(t.year, 3) + 3600 && utc < LastSunday31(t.year, 10) + 3600); }
datetime ToUtc(datetime broker)
  { datetime u = broker - InpBrokerGMTOffset * 3600; if(InpBrokerUsDst && UsDst(u)) u -= 3600; return u; }
datetime UtcNow() { return ToUtc(TimeCurrent()); }
datetime NyTime(datetime utc)  { return utc - (UsDst(utc) ? 4 : 5) * 3600; }
datetime LonTime(datetime utc) { return utc + (UkDst(utc) ? 1 : 0) * 3600; }
int MinOfDay(datetime t) { MqlDateTime d; TimeToStruct(t, d); return d.hour * 60 + d.min; }
int DayKey(datetime t)   { MqlDateTime d; TimeToStruct(t, d); return d.year * 10000 + d.mon * 100 + d.day; }
bool InWin(int m, int a, int b) { if(a <= b) return (m >= a && m < b); return (m >= a || m < b); }

//====================================================================
//  Rulebook
//====================================================================
double RiskPct()      { double r = (InpRiskMode == MODE_COMPETITION ? 1.0 : 0.5); return (InpRiskPctLower > 0 ? MathMin(r, InpRiskPctLower) : r); }
double RiskCapPct()   { return (InpRiskMode == MODE_COMPETITION ? 2.0 : 1.0); }
double DailyStopPct() { return (InpRiskMode == MODE_COMPETITION ? 4.0 : 2.0); }
int    MaxTrades()    { if(InpMaxTradesDay > 0) return InpMaxTradesDay; return (InpRiskMode == MODE_COMPETITION ? 5 : 3); }

double ValuePerPrice()
  { double tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_LOSS); if(tv <= 0) tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
    double ts = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE); return (ts > 0 ? tv / ts : 0); }

void UpdatePeriods()
  {
   datetime u = UtcNow(); double eq = AccountInfoDouble(ACCOUNT_EQUITY);
   int dk = DayKey(u);
   if(dk != g_dayKey) { g_dayKey = dk; g_dayStartEq = eq; g_tradesToday = 0; g_consecLoss = 0; }
   int wk = (int)(((long)u + 3 * 86400) / 604800);
   if(wk != g_weekKey) { g_weekKey = wk; g_weekStartEq = eq; }
   if(eq > g_peakEq) g_peakEq = eq;
  }
double DDNow()   { double eq = AccountInfoDouble(ACCOUNT_EQUITY); return (g_peakEq > 0 ? MathMax(0.0, (g_peakEq - eq) / g_peakEq * 100.0) : 0.0); }
double DDScale() { return (InpDDHalvePct > 0 && DDNow() >= InpDDHalvePct ? 0.5 : 1.0); }

bool RulebookOK(string &why)
  {
   double eq = AccountInfoDouble(ACCOUNT_EQUITY); datetime u = UtcNow();
   if(InWin(MinOfDay(u), InpRollStart, InpRollEnd)) { why = "timing: daily rollover window"; return false; }
   if(g_dayStartEq > 0 && (g_dayStartEq - eq) / g_dayStartEq * 100.0 >= DailyStopPct()) { why = "rulebook: daily loss stop"; return false; }
   if(InpRiskMode == MODE_DEFAULT)
     { if(g_weekStartEq > 0 && (g_weekStartEq - eq) / g_weekStartEq * 100.0 >= 5.0) { why = "rulebook: weekly loss stop"; return false; } }
   else if(g_initBal > 0 && (g_initBal - eq) / g_initBal * 100.0 >= 8.0) { why = "rulebook: overall loss stop"; return false; }
   if(InpDDStopPct > 0 && DDNow() >= InpDDStopPct) { why = StringFormat("rulebook: drawdown %.1f%% reached the %.0f%% limit", DDNow(), InpDDStopPct); return false; }
   if(g_tradesToday >= MaxTrades())  { why = "rulebook: max trades per day"; return false; }
   if(g_lockDay == g_dayKey)         { why = "rulebook: two losses in a row, locked for the day"; return false; }
   if(InpCooldownMin > 0 && g_lastLossUtc > 0 && u - g_lastLossUtc < InpCooldownMin * 60) { why = "rulebook: cooldown after a loss"; return false; }
   if(!g_addMode && (g_open || g_pending)) { why = "rulebook: one position at a time"; return false; }
   if(InpMaxSpreadPoints > 0 && SymbolInfoInteger(_Symbol, SYMBOL_SPREAD) > InpMaxSpreadPoints) { why = "rulebook: spread above maximum"; return false; }
   return true;
  }

//====================================================================
//  Log
//====================================================================
void OpenLog()
  {
   g_fh = FileOpen(InpLogFile, FILE_WRITE | FILE_CSV | FILE_COMMON | FILE_SHARE_READ | FILE_ANSI, ',');
   if(g_fh == INVALID_HANDLE) return;
   FileWrite(g_fh, "time_utc", "strategy", "event", "dir", "entry", "sl", "tp", "lots", "result_money", "result_R", "reason");
  }
void Log(int sid, string ev, int dir, string reason, double money = 0, double r = 0)
  {
   if(g_fh == INVALID_HANDLE) return;
   FileWrite(g_fh, TimeToString(UtcNow(), TIME_DATE | TIME_MINUTES), (sid >= 0 ? SID[sid] : ""), ev,
             (dir > 0 ? "buy" : (dir < 0 ? "sell" : "")), DoubleToString(g_entry, _Digits), DoubleToString(g_sl, _Digits),
             DoubleToString(g_tp, _Digits), DoubleToString(g_lots, 2), DoubleToString(money, 2), DoubleToString(r, 2), reason);
  }

//====================================================================
//  Placing a signal (the only place an order is created)
//====================================================================
// market=true: enter now. tpR<=0 -> InpTargetR. expiry/flat are UTC (0 = none).
bool Place(int sid, int d, bool market, double entry, double sl, double tpR, double invalid, datetime expiry, datetime flat, string why)
  {
   st_signals[sid]++;
   string gate;
   if(InpEdgeAll && sid != S_V61)
     { MqlDateTime tu; TimeToStruct(UtcNow(), tu);
       if(tu.hour >= InpV61LastHourUtc) { st_blocked[sid]++; Log(sid, "BLOCK", d, "edge filter: too late in the day"); return false; }
       if(InpV61VolMin > 0) { MqlRates hv[]; int nv = Bars_(PERIOD_H1, 120, hv); double a14 = Atr(hv, nv, 14), a100 = Atr(hv, nv, 100);
          if(a100 <= 0 || a14 / a100 < InpV61VolMin) { st_blocked[sid]++; Log(sid, "BLOCK", d, "edge filter: market too quiet"); return false; } } }
   g_addMode = false;
   if(InpMaxPositions > 1 && market && g_open && !g_pending && d == g_dir && 1 + ad_n < MathMin(InpMaxPositions, MAXADD + 1))
     { double px = (d > 0 ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK));
       bool ok = (d * (g_entry - g_sl) > 0 && d * (px - g_entry) >= InpAddMinR * d * (g_entry - g_sl));
       for(int i = 0; i < ad_n && ok; i++) ok = (d * (ad_entry[i] - ad_sl[i]) > 0 && d * (px - ad_entry[i]) >= InpAddMinR * d * (ad_entry[i] - ad_sl[i]));
       g_addMode = ok; }
   if(InpKillzonesOnly) { int nm = MinOfDay(NyTime(UtcNow()));
      if(!InWin(nm, 120, 300) && !InWin(nm, 420, 600)) { st_blocked[sid]++; Log(sid, "BLOCK", d, "outside the killzones"); return false; } }
   if(!RulebookOK(gate)) { st_blocked[sid]++; Log(sid, "BLOCK", d, gate); return false; }
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK), bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(market) entry = (d > 0 ? ask : bid);
   else if(Beyond(entry, (d > 0 ? ask : bid), d)) { market = true; entry = (d > 0 ? ask : bid); }   // price already through the level
   double vpp = ValuePerPrice();
   double cost = (ask - bid) + InpSlippagePoints * _Point + (vpp > 0 ? InpCommissionPerLot / vpp : 0);
   double risk = d * (entry - sl);
   if(risk <= 0) { st_blocked[sid]++; Log(sid, "BLOCK", d, "stop on the wrong side"); return false; }
   double R = (tpR > 0 ? tpR : InpTargetR);
   double tp = entry + d * (R * (risk + cost) + cost);
   if(InpTPPips > 0) tp = entry + d * InpTPPips * InpPipSize;
   if(InpTPMaxPips > 0 && MathAbs(tp - entry) > InpTPMaxPips * InpPipSize) tp = entry + d * InpTPMaxPips * InpPipSize;
   double netR = (MathAbs(tp - entry) - cost) / (risk + cost);
   g_planR = netR;
   if(!InpLeaveOpen && netR < InpMinRR - 1e-6) { st_blocked[sid]++; Log(sid, "BLOCK", d, "net R below minimum"); return false; }
   if(InpLeaveOpen || InpTPPips > 0 || InpTPMaxPips > 0)                     // scalp / left-open trades are flat by 16:55 NY, never overnight
     { int fm = (InpOpenFlatNy / 100) * 60 + InpOpenFlatNy % 100, mins = fm - MinOfDay(NyTime(UtcNow())); if(mins <= 0) mins += 1440;
       datetime fl = UtcNow() + mins * 60; if(flat == 0 || fl < flat) flat = fl; if(InpLeaveOpen) tp = 0; }
   double eq = AccountInfoDouble(ACCOUNT_EQUITY), riskMon = (InpRiskMoney > 0 ? InpRiskMoney : eq * RiskPct() / 100.0) * DDScale();   // halved in a deep drawdown
   double lossLot = risk * vpp + InpCommissionPerLot;
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP), minL = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN), maxL = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   if(lossLot <= 0 || step <= 0) return false;
   double lots = MathMin(maxL, MathFloor(riskMon / lossLot / step) * step);
   int lyPlan = 1; double ld = InpLyPips * InpPipSize;
   if(InpLyPips > 0 && !g_addMode)                                           // split the SAME risk across first + layers
     { lyPlan = MathMax(1, MathMin(InpLyMax, 1 + (int)MathFloor((risk - 1e-9) / ld)));
       for(int k = 1; k < 8; k++) g_lyD[k] = k * ld;
       if(InpLyLastGap > 0)                                                  // layers every ld, the last one InpLyLastGap before the stop
         { double last = risk - InpLyLastGap * InpPipSize; int n = 1;
           while(n < MathMin(InpLyMax, 7) && n * ld < last - 0.5 * InpPipSize) { g_lyD[n] = n * ld; n++; }
           if(last > 0 && n < 8) { g_lyD[n] = last; n++; } lyPlan = MathMax(1, MathMin(InpLyMax, n)); }
       if(InpLyFirstFull && InpRiskMoney > 0)                                // size first + layers so the WHOLE basket loses at most InpRiskMoney
         { int got = 0; double gl = 0, gll = 0, gw = 0;
           for(int plan = lyPlan; plan >= 1 && got == 0; plan--)
             { double layLoss = 0; for(int k = 1; k < plan; k++) layLoss += (risk - k * ld) * vpp + InpCommissionPerLot;
               double l1 = MathMin(maxL, MathFloor(riskMon / (lossLot + InpLyLayerFrac * layLoss) / step) * step);
               double l2 = MathFloor(l1 * InpLyLayerFrac / step) * step;
               if(l1 >= minL && (plan == 1 || l2 >= minL)) { got = plan; gl = l1; gll = l2; gw = l1 * lossLot + l2 * layLoss; } }
           if(got == 0) { st_blocked[sid]++; Log(sid, "BLOCK", d, StringFormat("amount %.2f too small for the minimum lot with this stop: setup left", riskMon)); return false; }
           lots = gl; lyPlan = got; g_lyLots = gll; g_lyWorst = gw;
           if(gw > eq * RiskCapPct() / 100.0 + 1e-6) { st_blocked[sid]++; Log(sid, "BLOCK", d, StringFormat("amount %.2f is above the %.1f%% hard cap: setup left", gw, RiskCapPct())); return false; }
           Log(sid, "SIZE", d, StringFormat("amount %.2f: first %.2f lots + %d layers of %.2f lots, worst case %.2f", riskMon, gl, got - 1, gll, gw)); }
       else if(InpLyFirstFull)
         { double ll = MathFloor(lots * InpLyLayerFrac / step) * step; double worst = lots * lossLot;
           int plan = 1; for(int k = 1; k < lyPlan && ll >= minL; k++)
             { double add = ll * ((risk - k * ld) * vpp + InpCommissionPerLot);
               if(worst + add > eq * InpLyMaxTotalPct * DDScale() / 100.0 + 1e-6) break; worst += add; plan++; }
           lyPlan = plan; g_lyLots = ll; g_lyWorst = worst; }
       else
         { double sumLoss = lossLot; for(int k = 1; k < lyPlan; k++) sumLoss += (risk - g_lyD[k]) * vpp + InpCommissionPerLot;
           double el = MathMin(maxL, MathFloor(riskMon / sumLoss / step) * step);
           if(el < minL && InpLyOneIfSmall && lyPlan > 1)
             { lyPlan = 1; Log(sid, "SIZE", d, StringFormat("amount %.2f too small for equal lots on every layer: ONE trade only", riskMon)); }
           else { lots = el; lossLot = sumLoss;
                  Log(sid, "SIZE", d, StringFormat("amount %.2f: %d entries of %.2f lots, worst case %.2f", riskMon, lyPlan, el, el * sumLoss)); } } }
   if(lots < minL) { st_blocked[sid]++; Log(sid, "BLOCK", d, StringFormat("amount %.2f too small for the minimum lot with this stop: setup left", riskMon)); return false; }
   if(lots * lossLot > eq * RiskCapPct() / 100.0) { st_blocked[sid]++; Log(sid, "BLOCK", d, "risk above hard cap"); return false; }
   if(g_addMode)
     { double tot = g_riskMoney + lots * lossLot; for(int i = 0; i < ad_n; i++) tot += ad_risk[i];
       if(tot > eq * RiskCapPct() / 100.0 + 1e-6) { st_blocked[sid]++; Log(sid, "BLOCK", d, "add-on: total open risk above the hard cap"); g_addMode = false; return false; }
       entry = NormalizeDouble(entry, _Digits); sl = NormalizeDouble(sl, _Digits); tp = NormalizeDouble(tp, _Digits);
       bool ok2 = (d > 0 ? trade.Buy(lots, _Symbol, 0, sl, tp, "RX+" + SID[sid]) : trade.Sell(lots, _Symbol, 0, sl, tp, "RX+" + SID[sid]));
       g_addMode = false;
       if(!ok2) { Log(sid, "ERROR", d, "add-on rejected: " + trade.ResultRetcodeDescription()); return false; }
       ad_pid[ad_n] = trade.ResultOrder(); ad_sid[ad_n] = sid; ad_dir[ad_n] = d; ad_risk[ad_n] = lots * lossLot;
       ad_entry[ad_n] = entry; ad_sl[ad_n] = sl; ad_best[ad_n] = 0; ad_flat[ad_n] = flat; ad_tp1[ad_n] = false; ad_n++;
       Log(sid, "GO_ADD", d, StringFormat("reconfirmation add-on #%d (open trades in profit >= %.1fR): %s", ad_n, InpAddMinR, why));
       return true; }
   entry = NormalizeDouble(entry, _Digits); sl = NormalizeDouble(sl, _Digits); tp = NormalizeDouble(tp, _Digits);
   string cmt = "RX " + SID[sid];
   bool ok = market ? (d > 0 ? trade.Buy(lots, _Symbol, 0, sl, tp, cmt) : trade.Sell(lots, _Symbol, 0, sl, tp, cmt))
                    : (d > 0 ? trade.BuyLimit(lots, entry, _Symbol, sl, tp, ORDER_TIME_GTC, 0, cmt)
                             : trade.SellLimit(lots, entry, _Symbol, sl, tp, ORDER_TIME_GTC, 0, cmt));
   g_entry = entry; g_sl = sl; g_tp = tp; g_lots = lots;
   if(!ok) { Log(sid, "ERROR", d, "order rejected: " + trade.ResultRetcodeDescription()); return false; }
   g_sid = sid; g_dir = d; g_riskMoney = lots * lossLot; g_flatUtc = flat;
   g_lyPlan = lyPlan; g_lyN = 0; g_lyRec = false; g_lyBE = false; if(!(InpLyPips > 0 && InpLyFirstFull)) g_lyLots = lots;   // R = first entry's risk when first is full
   if(market) { g_open = true; g_pending = false; }
   else { g_pending = true; g_ticket = trade.ResultOrder(); g_pendExpiry = expiry; g_invalid = invalid; }
   Log(sid, (market ? "GO_MARKET" : "GO_LIMIT"), d, why);
   return true;
  }

bool PosOpen()
  { for(int i = PositionsTotal() - 1; i >= 0; i--) { ulong t = PositionGetTicket(i);
      if(t > 0 && PositionGetString(POSITION_SYMBOL) == _Symbol && PositionGetInteger(POSITION_MAGIC) == InpMagic) return true; } return false; }

// TP1: close part at InpTP1R x the trade's own risk, then stop to breakeven (entry + spread). done=true after.
void TP1Check(ulong pid, int d, double entry, double sl, bool &done)
  {
   if(done || InpTP1R <= 0 || !PositionSelectByTicket(pid)) return;
   double risk = d * (entry - sl); if(risk <= 0) return;
   double px = (d > 0 ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK));
   if(d * (px - entry) < InpTP1R * risk) return;
   done = true;
   double vol = PositionGetDouble(POSITION_VOLUME), tp = PositionGetDouble(POSITION_TP);
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP), minL = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double cut = MathFloor(vol * InpTP1Pct / 100.0 / step) * step;
   if(cut >= minL && vol - cut >= minL) trade.PositionClosePartial(pid, cut);
   double spr = SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID);
   trade.PositionModify(pid, NormalizeDouble(entry + d * spr, _Digits), tp);
  }
// TP ladder on the main trade: partial closes at TP1..TP3, optional breakeven / trailing to the previous TP
void LadderCheck()
  {
   if(!g_open || InpTPL1 <= 0) return;
   ulong pid = PrimaryTicket(); if(pid == 0 || !PositionSelectByTicket(pid)) return;
   double lv[3]; lv[0] = InpTPL1; lv[1] = InpTPL2; lv[2] = InpTPL3;
   double px = (g_dir > 0 ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK));
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP), minL = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   while(g_tpl < 3 && lv[g_tpl] > 0 && g_dir * (px - g_entry) >= lv[g_tpl] * InpPipSize)
     {
      if(!PositionSelectByTicket(pid)) return;
      double vol = PositionGetDouble(POSITION_VOLUME), tp = PositionGetDouble(POSITION_TP), sl = PositionGetDouble(POSITION_SL);
      double cut = MathFloor(g_lots * InpTPLPct / 100.0 / step) * step;
      g_tpl++;
      if(cut >= minL && vol - cut >= minL - 1e-9) trade.PositionClosePartial(pid, cut);
      if(!PositionSelectByTicket(pid)) return;
      double spr = SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID), nsl = sl;
      if(InpTPLBE > 0 && g_tpl >= InpTPLBE) { double be = g_entry + g_dir * spr; if(Beyond(be, nsl, g_dir)) nsl = be; }
      if(InpTPLTrail && g_tpl >= 2) { double t = g_entry + g_dir * lv[g_tpl - 2] * InpPipSize; if(Beyond(t, nsl, g_dir)) nsl = t; }
      if(nsl != sl) trade.PositionModify(pid, NormalizeDouble(nsl, _Digits), tp);
      Log(g_sid, "TPL", g_dir, StringFormat("TP%d hit at %.0f pips: closed %.2f lots%s", g_tpl, lv[g_tpl - 1], cut, (nsl != sl ? StringFormat(", stop to %.2f", nsl) : "")));
     }
  }
ulong PrimaryTicket()
  { for(int i = PositionsTotal() - 1; i >= 0; i--) { ulong t = PositionGetTicket(i);
      if(t > 0 && PositionGetString(POSITION_SYMBOL) == _Symbol && PositionGetInteger(POSITION_MAGIC) == InpMagic && AdFind(t) < 0) return t; } return 0; }

void ManageLive()
  {
   datetime u = UtcNow();
   if(g_pending)
     {
      if(!OrderSelect(g_ticket)) { g_pending = false; if(PosOpen()) { g_open = true; g_openStart = u; } return; }
      double px = (g_dir > 0 ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK));
      string why = "";
      if(g_pendExpiry > 0 && u >= g_pendExpiry) why = "limit not filled in time";
      else if(g_invalid != 0 && Beyond(g_invalid, px, g_dir)) why = "setup invalidated before fill";
      if(why != "") { trade.OrderDelete(g_ticket); g_pending = false; Log(g_sid, "CANCEL", g_dir, why); g_sid = -1; }
     }
   if(g_open && g_sl != 0)
     { double px = (g_dir > 0 ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK));
       if(g_best == 0 || g_dir * (px - g_best) > 0) g_best = px; }
   for(int i = 0; i < ad_n; i++)
     { double px = (ad_dir[i] > 0 ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK));
       if(ad_best[i] == 0 || ad_dir[i] * (px - ad_best[i]) > 0) ad_best[i] = px;
       if(ad_flat[i] > 0 && u >= ad_flat[i] && PositionSelectByTicket(ad_pid[i])) trade.PositionClose(ad_pid[i]); }
   if(InpLyPips > 0 && g_open)
     {
      int d = g_dir; double ld = InpLyPips * InpPipSize;
      double px = (d > 0 ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK));
      double ep = (d > 0 ? SymbolInfoDouble(_Symbol, SYMBOL_ASK) : SymbolInfoDouble(_Symbol, SYMBOL_BID));
      if(!g_lyBE && g_lyN + 1 < g_lyPlan && g_lyN + 1 < 8 && -d * (ep - g_entry) >= g_lyD[g_lyN + 1] && d * (ep - g_sl) > 0)
        { bool ok = (d > 0 ? trade.Buy(g_lyLots, _Symbol, 0, g_sl, 0, "RX layer") : trade.Sell(g_lyLots, _Symbol, 0, g_sl, 0, "RX layer"));
          if(ok) { g_lyN++; Log(g_sid, "LAYER", d, StringFormat("layer %d added %.0f pips against the first entry", g_lyN, g_lyD[g_lyN] / InpPipSize)); }
          else g_lyPlan = g_lyN + 1; }
      if(g_lyN > 0 && d * (px - g_entry) >= 0) g_lyRec = true;
      bool closeAll = false;
      if(InpLyCut && g_lyRec && !g_lyBE && d * (px - (g_entry - d * ld)) <= 0) { closeAll = true; Log(g_sid, "CUT", d, "back to the first entry, then back to layer 1: close all"); }
      if(!closeAll && InpLyBEPips > 0 && !g_lyBE && (!InpLyBEOnlyLayered || g_lyN > 0) && d * (px - g_entry) >= InpLyBEPips * InpPipSize)
        { g_lyBE = true;
          for(int i = PositionsTotal() - 1; i >= 0; i--) { ulong t = PositionGetTicket(i);
             if(t > 0 && PositionGetString(POSITION_SYMBOL) == _Symbol && PositionGetInteger(POSITION_MAGIC) == InpMagic) trade.PositionModify(t, NormalizeDouble(g_entry, _Digits), PositionGetDouble(POSITION_TP)); }
          Log(g_sid, "BE_FIRST", d, StringFormat("%.0f pips past the first entry: every stop to the first entry (%d layers)", InpLyBEPips, g_lyN)); }
      if(closeAll)
         for(int i = PositionsTotal() - 1; i >= 0; i--) { ulong t = PositionGetTicket(i);
            if(t > 0 && PositionGetString(POSITION_SYMBOL) == _Symbol && PositionGetInteger(POSITION_MAGIC) == InpMagic) trade.PositionClose(t); }
     }
   if(InpBasketTPPips > 0 && g_open && !g_pending)
     { double px = (g_dir > 0 ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK));
       if(g_dir * (px - g_entry) >= InpBasketTPPips * InpPipSize)
         { Log(g_sid, "BASKET_TP", g_dir, StringFormat("%.0f pips past the first entry: close the basket (%d layers)", InpBasketTPPips, g_lyN));
           for(int i = PositionsTotal() - 1; i >= 0; i--) { ulong t = PositionGetTicket(i);
              if(t > 0 && PositionGetString(POSITION_SYMBOL) == _Symbol && PositionGetInteger(POSITION_MAGIC) == InpMagic) trade.PositionClose(t); } } }
   if(InpBEAllPips > 0 && (g_open || ad_n > 0))
     {
      double vs = 0, ws = 0; int dd = 0;
      for(int i = PositionsTotal() - 1; i >= 0; i--) { ulong t = PositionGetTicket(i);
         if(t == 0 || PositionGetString(POSITION_SYMBOL) != _Symbol || PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;
         double v = PositionGetDouble(POSITION_VOLUME); vs += v; ws += v * PositionGetDouble(POSITION_PRICE_OPEN);
         dd = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1); }
      if(vs > 0)
        { double avg = (InpBEAnchor == 1 && g_open ? g_entry : ws / vs), px = (dd > 0 ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK));
          if(dd * (px - avg) >= InpBEAllPips * InpPipSize)
            { double nsl = NormalizeDouble(avg + dd * (SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID)), _Digits); bool moved = false;
              for(int i = PositionsTotal() - 1; i >= 0; i--) { ulong t = PositionGetTicket(i);
                 if(t == 0 || PositionGetString(POSITION_SYMBOL) != _Symbol || PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;
                 double sl = PositionGetDouble(POSITION_SL);
                 if(sl == 0 || dd * (nsl - sl) > 0) { if(trade.PositionModify(t, nsl, PositionGetDouble(POSITION_TP))) moved = true; } }
              if(moved) Log(g_sid, "BE_ALL", dd, StringFormat("price %.0f pips past the %s entry: all stops to breakeven", InpBEAllPips, (InpBEAnchor == 1 ? "first" : "average"))); } }
     }
   LadderCheck();
   if(InpTP1R > 0)
     { if(g_open) { ulong pt = PrimaryTicket(); if(pt > 0) TP1Check(pt, g_dir, g_entry, g_sl, g_tp1); }
       for(int i = 0; i < ad_n; i++) { bool dn = ad_tp1[i]; TP1Check(ad_pid[i], ad_dir[i], ad_entry[i], ad_sl[i], dn); ad_tp1[i] = dn; } }
   if(g_open && g_flatUtc > 0 && u >= g_flatUtc)
      for(int i = PositionsTotal() - 1; i >= 0; i--) { ulong t = PositionGetTicket(i);
         if(t > 0 && PositionGetString(POSITION_SYMBOL) == _Symbol && PositionGetInteger(POSITION_MAGIC) == InpMagic) trade.PositionClose(t); }
  }

//====================================================================
//  BG: Brad Goh Ep 17 plan. 4H trend + 4H range + premium/discount -> extreme 4H zone (pivot candle)
//      -> touched -> M15 sweep + M15 market shift in the killzone -> limit in the M15 shift zone,
//      stop a few pips beyond the sweep, target the nearest opposing M15 swing. Set and forget.
//====================================================================
struct BgState { int st; int d; double zTop, zBot, ext; datetime zTime, touchTime; int bars; };
BgState bg; datetime bg_lastM15 = 0;
ENUM_TIMEFRAMES BgRangeTF() { return (InpBgMode == 1 ? PERIOD_H1 : PERIOD_H4); }
ENUM_TIMEFRAMES BgZoneTF()  { return (InpBgMode == 1 ? PERIOD_M15 : PERIOD_H4); }
ENUM_TIMEFRAMES BgTrigTF()  { return (InpBgMode == 1 ? PERIOD_M1 : PERIOD_M15); }

bool BgDayOK(datetime ny)
  {
   MqlDateTime t; TimeToStruct(ny, t);
   if(InpBgNoMonFri && (t.day_of_week == 1 || t.day_of_week == 5)) return false;
   if(InpBgNoDecember && t.mon == 12) return false;
   return true;
  }

bool BgWindow(int nyMin)
  { return ((InpBgWindow != 1 && InWin(nyMin, 120, 300)) || (InpBgWindow != 0 && InWin(nyMin, 420, 600))); }

// extreme valid 4H pivot-candle zone inside the current 4H swing range, on the right side of 50%
bool BgFindZone(int d, double &top, double &bot, datetime &zt, double &mid)
  {
   MqlRates g[]; int gn = Bars_(BgRangeTF(), 150, g); if(gn < 40) return false;
   int ih = LastPiv(g, gn, InpSwingBars, true, gn), il = LastPiv(g, gn, InpSwingBars, false, gn);
   if(ih < 0 || il < 0) return false;
   double hi = g[ih].high, lo = g[il].low; if(hi <= lo) return false;
   mid = (hi + lo) / 2.0;
   datetime t0 = g[MathMax(0, MathMin(ih, il) - 5)].time;
   MqlRates h[]; int n = Bars_(BgZoneTF(), 400, h); if(n < 40) return false;
   int from = 11; while(from < n - 1 && h[from].time < t0) from++;
   bool found = false;
   for(int i = from; i < n - 1; i++)
     {
      MqlRates c = h[i], x = h[i+1];
      bool opp  = (d > 0 ? c.close < c.open : c.close > c.open);
      bool disp = (d > 0 ? x.close > x.open : x.close < x.open) && MathAbs(x.close - x.open) >= InpDisplMult * AvgBody(h, i + 1, 10);
      if(!opp || !disp) continue;
      double t = c.high, b = c.low;
      if(d > 0 ? t < lo || b > hi : b > hi || t < lo) continue;               // inside the range
      if(InpBgPremDisc && (d > 0 ? b >= mid : t <= mid)) continue;            // right half only
      bool broken = false; for(int k = i + 2; k < n; k++) if(d > 0 ? h[k].close < b : h[k].close > t) { broken = true; break; }
      if(broken) continue;
      if(!found || (d > 0 ? b < bot : t > top)) { top = t; bot = b; zt = c.time; found = true; }   // most extreme
     }
   return found;
  }

void StepBG()
  {
   datetime t15 = iTime(_Symbol, BgTrigTF(), 0); if(t15 == bg_lastM15) return; bg_lastM15 = t15;
   MqlRates e[]; int n = Bars_(BgTrigTF(), 160, e); if(n < 80) return;
   int touchMin = (InpBgTouchMin > 0 ? InpBgTouchMin : (InpBgMode == 1 ? 240 : 1440));
   int fillMin  = (InpBgFillMin > 0 ? InpBgFillMin : (InpBgMode == 1 ? 30 : 120));
   MqlRates b = e[n-1]; datetime u = UtcNow(), ny = NyTime(u);
   if(bg.st == 0)
     {
      int d = Bias(BgRangeTF()); if(d == 0) return;
      double top = 0, bot = 0, mid = 0; datetime zt = 0;
      if(!BgFindZone(d, top, bot, zt, mid)) return;
      if(!(d > 0 ? b.low <= top && b.close > bot : b.high >= bot && b.close < top)) return;   // touched, not broken
      bg.st = 1; bg.d = d; bg.zTop = top; bg.zBot = bot; bg.zTime = zt; bg.touchTime = b.time; bg.ext = Adv(b, d); bg.bars = 0;
      Log(S_BG, "TAP", d, (InpBgMode == 1 ? "scalper: price touched an extreme M15 zone in the right half of the H1 range" : "price touched an extreme 4H zone in the right half"));
      return;
     }
   int d = bg.d; bg.bars++;
   if(d * (Adv(b, d) - bg.ext) < 0) bg.ext = Adv(b, d);
   if(Beyond((d > 0 ? bg.zBot : bg.zTop), b.close, d)) { Log(S_BG, "CANCEL", d, "a candle closed through the zone"); bg.st = 0; return; }
   if(b.time - bg.touchTime > touchMin * 60) { Log(S_BG, "CANCEL", d, "no entry trigger in time"); bg.st = 0; return; }
   if(!BgWindow(MinOfDay(ny)) || !BgDayOK(ny)) return;                      // trigger only inside the killzone
   int extIdx = n - 1; for(int k = n - 1; k >= 0 && e[k].time >= bg.touchTime; k--) if(Adv(e[k], d) == bg.ext) { extIdx = k; break; }
   if(InpBgNeedSweep)                                                        // the extreme ran a prior M15 swing
     {
      int sp = LastPiv(e, n, InpLtfSwingBars, d < 0, extIdx);
      if(sp < 0 || !Beyond((d > 0 ? e[sp].low : e[sp].high), bg.ext, d)) return;
     }
   int ip = LastPiv(e, n, InpLtfSwingBars, d > 0, extIdx + 1); if(ip < 0) return;
   double lvl = (d > 0 ? e[ip].high : e[ip].low);
   if(!Beyond(b.close, lvl, d) || Beyond(e[n-2].close, lvl, d)) return;     // fresh market shift on this bar
   double ent = 0;                                                           // M15 zone that caused the shift
   for(int k = n - 2; k >= extIdx; k--) if(d > 0 ? e[k].close < e[k].open : e[k].close > e[k].open) { ent = (d > 0 ? e[k].high : e[k].low); break; }
   if(ent == 0) ent = (e[extIdx].open + e[extIdx].close) / 2.0;
   double spr = SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double sl = bg.ext - d * MathMax(2 * spr, InpStopAtrMult * Atr(e, n, 14));
   double tpR = 0;
   if(InpBgTargetMode == 1)                                                  // nearest opposing M15 swing beyond the entry
     {
      double best = 0;
      for(int k = n - 1 - InpLtfSwingBars; k >= InpLtfSwingBars; k--)
        { bool ph = (d > 0 ? PivHi(e, n, k, InpLtfSwingBars) : PivLo(e, n, k, InpLtfSwingBars)); if(!ph) continue;
          double lv = (d > 0 ? e[k].high : e[k].low);
          if(Beyond(lv, ent, d) && (best == 0 || Beyond(best, lv, d))) best = lv; }
      if(best == 0) { Log(S_BG, "CANCEL", d, "no opposing swing for a target"); bg.st = 0; return; }
      tpR = d * (best - ent) / (d * (ent - sl));
     }
   bg.st = 0;
   Place(S_BG, d, false, ent, sl, tpR, bg.ext, u + fillMin * 60, 0, "Ep17: 4H zone touched, sweep + M15 shift in the killzone");
  }

//====================================================================
//  CAL: Callisto (M15 FVG first tap -> M1 CHOCH body close -> limit at the broken level)
//====================================================================
struct CalState { int st; int d; double fTop, fBot, lvl, ext; datetime fTime, tapTime, until; };
CalState cal; datetime cal_lastM1 = 0, cal_usedFvg = 0;

void StepCAL()
  {
   MqlRates m[]; int n = Bars_(PERIOD_M1, 90, m); if(n < 40) return;
   MqlRates b = m[n-1];
   if(cal.st == 0)
     {
      int d = (InpCalBias ? Bias(PERIOD_H1) : 0);
      MqlRates z[]; int zn = Bars_(PERIOD_M15, 60, z); if(zn < 10) return;
      for(int i = zn - 2; i >= 2; i--)                                       // most recent unmitigated M15 FVG
        {
         int fd = 0; double t = 0, bt = 0;
         if(z[i-1].high < z[i+1].low) { fd = 1;  bt = z[i-1].high; t = z[i+1].low; }
         if(z[i-1].low > z[i+1].high) { fd = -1; t = z[i-1].low;  bt = z[i+1].high; }
         if(fd == 0 || (InpCalBias && fd != d) || z[i].time == cal_usedFvg) continue;
         bool touched = false; for(int k = i + 2; k < zn; k++) if(fd > 0 ? z[k].low <= t : z[k].high >= bt) { touched = true; break; }
         if(touched) break;                                                  // only the most recent one
         if(fd > 0 ? b.low <= t : b.high >= bt)
           { cal.st = 1; cal.d = fd; cal.fTop = t; cal.fBot = bt; cal.fTime = z[i].time; cal.tapTime = b.time; cal.ext = Adv(b, fd);
             cal_usedFvg = z[i].time; cal.until = b.time + 60 * 60; Log(S_CAL, "TAP", fd, "first tap of the M15 FVG"); }
         break;
        }
      return;
     }
   int d = cal.d;
   if(d * (Adv(b, d) - cal.ext) < 0) cal.ext = Adv(b, d);
   if(b.time > cal.until || Beyond(d > 0 ? cal.fBot : cal.fTop, b.close, d)) { Log(S_CAL, "CANCEL", d, "no CHOCH / FVG failed"); cal.st = 0; return; }
   int ip = LastPiv(m, n, InpLtfSwingBars, d > 0, n - 1);
   if(ip < 0 || m[ip].time < cal.tapTime - 30 * 60) return;
   double lvl = (d > 0 ? m[ip].high : m[ip].low);
   if(!Beyond(b.close, lvl, d)) return;
   double atr = Atr(m, n, 14), spr = SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double sl = cal.ext - d * MathMax(2 * spr, InpStopAtrMult * atr * 3);
   cal.st = 0;
   Place(S_CAL, d, false, lvl, sl, 0, cal.ext, UtcNow() + InpCalRetestBars * 60, 0, "M1 CHOCH after M15 FVG tap; retest of the broken level");
  }

//====================================================================
//  MTCE: Madam TCE proxy (H1 broken S/R becomes the zone; rising/falling trendline meets it)
//====================================================================
datetime mt_lastM15 = 0, mt_usedLvl = 0;
void StepMTCE()
  {
   datetime t15 = iTime(_Symbol, PERIOD_M15, 0); if(t15 == mt_lastM15) return; mt_lastM15 = t15;
   MqlRates h[]; int n = Bars_(PERIOD_H1, InpMtLookback, h); if(n < 40) return;
   double atr = Atr(h, n, 14); if(atr <= 0) return;
   MqlRates q[]; int qn = Bars_(PERIOD_M15, 3, q); if(qn < 1) return; MqlRates b = q[qn-1];
   for(int d = 1; d >= -1; d -= 2)
     {
      // latest H1 swing high (resistance) closed through upward -> demand (mirror for sells)
      int ip = LastPiv(h, n, InpSwingBars, d > 0, n - 1); if(ip < 0) continue;
      double lvl = (d > 0 ? h[ip].high : h[ip].low);
      int brk = -1; for(int k = ip + 1; k < n; k++) if(Beyond(h[k].close, lvl, d)) { brk = k; break; }
      if(brk < 0 || h[ip].time == mt_usedLvl) continue;
      // trendline through the last two swing lows (rising) for buys
      int l2 = LastPiv(h, n, InpSwingBars, d < 0, n - 1); if(l2 < 0) continue;
      int l1 = LastPiv(h, n, InpSwingBars, d < 0, l2); if(l1 < 0) continue;
      double p1 = (d > 0 ? h[l1].low : h[l1].high), p2 = (d > 0 ? h[l2].low : h[l2].high);
      if(!Beyond(p2, p1, d)) continue;                                      // must be rising (falling for sells)
      double slope = (p2 - p1) / (double)(l2 - l1);
      double tl = p2 + slope * (n - 1 - l2 + 1);
      double w = InpMtZoneAtr * atr;
      if(MathAbs(tl - lvl) > 2 * w) continue;                                // trendline meets the flipped level
      bool retest = (d > 0 ? b.low <= lvl + w && b.close > lvl : b.high >= lvl - w && b.close < lvl);
      if(!retest) continue;
      mt_usedLvl = h[ip].time;
      double spr = SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID);
      double sl = lvl - d * (w + MathMax(2 * spr, InpStopAtrMult * atr));
      Place(S_MTCE, d, true, 0, sl, 0, 0, 0, 0, "H1 flipped level + trendline retest (proxy rules)");
      return;
     }
  }

//====================================================================
//  Madam TCE confluence (shared): H1 swing level closed through (flip) + trendline through the last two
//  swings on the same side meeting it. Returns the level, zone half-width and the swing time.
//====================================================================
bool MtConfluence(const MqlRates &h[], int n, double atr, int d, bool needTL, double &lvl, double &w, datetime &piv)
  {
   int ip = LastPiv(h, n, InpSwingBars, d > 0, n - 1); if(ip < 0) return false;
   lvl = (d > 0 ? h[ip].high : h[ip].low);
   int brk = -1; for(int k = ip + 1; k < n; k++) if(Beyond(h[k].close, lvl, d)) { brk = k; break; }
   if(brk < 0) return false;
   w = InpMtZoneAtr * atr; piv = h[ip].time;
   if(!needTL) return true;
   int l2 = LastPiv(h, n, InpSwingBars, d < 0, n - 1); if(l2 < 0) return false;
   int l1 = LastPiv(h, n, InpSwingBars, d < 0, l2);    if(l1 < 0) return false;
   double p1 = (d > 0 ? h[l1].low : h[l1].high), p2 = (d > 0 ? h[l2].low : h[l2].high);
   if(!Beyond(p2, p1, d)) return false;
   double tl = p2 + (p2 - p1) / (double)(l2 - l1) * (n - l2);
   return (MathAbs(tl - lvl) <= 2 * w);
  }

//====================================================================
//  TCEX: TCE combo. WHERE = Madam TCE confluence zone (H1). WHEN = TCE scalper M1 confirmation
//  (engulfing or M1 CHOCH) inside the zone. Stop beyond the zone's far edge (fixes the V6.1 $10-fallback defect).
//====================================================================
struct TxState { int st; int d; double lvl, w, atr; datetime piv, until; };
TxState tx; datetime tx_lastM15 = 0, tx_used = 0;

void StepTCEX()
  {
   datetime u = UtcNow();
   datetime t15 = iTime(_Symbol, PERIOD_M15, 0);
   if(t15 != tx_lastM15)
     {
      tx_lastM15 = t15;
      MqlRates h[]; int n = Bars_(PERIOD_H1, InpMtLookback, h); if(n < 40) return;
      double atr = Atr(h, n, 14); if(atr <= 0) return;
      MqlRates q[]; int qn = Bars_(PERIOD_M15, 3, q); if(qn < 1) return;
      if(tx.st == 1)
        {
         if(u > tx.until) { Log(S_TCEX, "CANCEL", tx.d, "no confirmation in time"); tx.st = 0; }
         else if(Beyond(tx.lvl - tx.d * tx.w, q[qn-1].close, tx.d)) { Log(S_TCEX, "CANCEL", tx.d, "M15 closed through the confluence zone"); tx.st = 0; }
        }
      if(tx.st == 0)
         for(int d = 1; d >= -1; d -= 2)
           {
            double lvl, w; datetime piv;
            if(!MtConfluence(h, n, atr, d, InpTxNeedTL, lvl, w, piv) || piv == tx_used) continue;
            tx.st = 1; tx.d = d; tx.lvl = lvl; tx.w = w; tx.atr = atr; tx.piv = piv; tx.until = u + InpTxArmMin * 60; tx_used = piv;
            Log(S_TCEX, "ZONE", d, (InpTxNeedTL ? "H1 flipped level meets the trendline" : "H1 flipped level"));
            break;
           }
     }
   if(tx.st != 1) return;
   MqlRates m[]; int n = Bars_(PERIOD_M1, 40, m); if(n < 20) return;
   MqlRates b = m[n-1], p = m[n-2]; int d = tx.d;
   if(!(b.low <= tx.lvl + tx.w && b.high >= tx.lvl - tx.w)) return;      // inside the zone
   bool engulf = (d > 0 ? b.close > b.open && p.close < p.open && b.close >= p.open && b.open <= p.close
                        : b.close < b.open && p.close > p.open && b.close <= p.open && b.open >= p.close);
   int ip = LastPiv(m, n, InpLtfSwingBars, d > 0, n - 1);
   double sw = (ip >= 0 ? (d > 0 ? m[ip].high : m[ip].low) : 0);
   bool choch = (ip >= 0 && Beyond(b.close, sw, d) && !Beyond(p.close, sw, d));
   if(!engulf && !choch) return;
   if(InpTxBias) { int b1 = Bias(PERIOD_H1), b15 = Bias(PERIOD_M15); if(b1 == -d || b15 == -d) return; }
   double spr = SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double sl = tx.lvl - d * (tx.w + MathMax(2 * spr, InpStopAtrMult * tx.atr * 0.5));
   tx.st = 0;
   Place(S_TCEX, d, true, 0, sl, InpTxTargetR, 0, 0, 0, (engulf ? "confluence zone + M1 engulfing" : "confluence zone + M1 CHOCH"));
  }

//====================================================================
//  V61: TCE Scalper V6.1 (H1/M15 no conflict; M5 broken level +/-0.5 zone; M1 confirmation)
//====================================================================
struct V61State { int st; int d; double lvl, org, retExt; datetime made, left, retestUntil; bool hasLeft, touched; };
V61State v6; datetime v6_lastM5 = 0, v6_usedPiv = 0;
#define V6MAX 8
V61State v6z[V6MAX]; int v6n = 0; datetime v6_used[64]; int v6_usedN = 0;
bool V6Used(datetime t) { for(int i = 0; i < MathMin(v6_usedN, 64); i++) if(v6_used[i] == t) return true; return false; }
void V6Use(datetime t)  { v6_used[v6_usedN % 64] = t; v6_usedN++; }
void V6Compact()        { int k = 0; for(int i = 0; i < v6n; i++) if(v6z[i].st != 0) { if(k != i) v6z[k] = v6z[i]; k++; } v6n = k; }

// RESEARCH: market context at a V61 entry, direction-signed (+ = in favour of the trade). ';'-separated k=v.
string V61Feat(int d, double ent, double sl, bool engulf)
  {
   MqlRates h1[], h4[], dd[], e5[]; int nh = Bars_(PERIOD_H1, 200, h1), n4 = Bars_(PERIOD_H4, 60, h4), nd = Bars_(PERIOD_D1, 30, dd), n5 = Bars_(PERIOD_M5, 120, e5);
   if(nh < 150 || nd < 20 || n5 < 80) return "na";
   double ah = Atr(h1, nh, 14), ah100 = Atr(h1, nh, 100), ad = Atr(dd, nd, 14), a5 = Atr(e5, n5, 14);
   double ema50h = EmaAt(h1, nh, 50, nh - 1), ema50h5 = EmaAt(h1, nh, 50, nh - 6), ema200h = EmaAt(h1, nh, 100, nh - 1), ema50m5 = EmaAt(e5, n5, 50, n5 - 1);
   MqlDateTime t; TimeToStruct(UtcNow(), t);
   double todayOpen = iOpen(_Symbol, PERIOD_D1, 0), pdh = dd[nd-1].high, pdl = dd[nd-1].low;
   double pos = (pdh > pdl ? (ent - pdl) / (pdh - pdl) : 0.5); if(d < 0) pos = 1 - pos;
   double hiD = iHigh(_Symbol, PERIOD_D1, 0), loD = iLow(_Symbol, PERIOD_D1, 0);
   double used = (ad > 0 ? (hiD - loD) / ad : 0);
   return StringFormat("h=%d;wd=%d;b1=%d;b15=%d;b4=%d;bd=%d;e50h=%.2f;slh=%.2f;e100h=%.2f;atrh=%.2f;volr=%.2f;dop=%.2f;pdir=%d;pdpos=%.2f;used=%.2f;e5=%.2f;imp=%.2f;age=%d;stop=%.2f;eng=%d;spr=%.2f",
      t.hour, t.day_of_week, d * Bias(PERIOD_H1), d * Bias(PERIOD_M15), d * Bias(PERIOD_H4), d * Bias(PERIOD_D1),
      d * (ent - ema50h) / ah, d * (ema50h - ema50h5) / ah, d * (ent - ema200h) / ah, ah, (ah100 > 0 ? ah / ah100 : 0),
      (ad > 0 ? d * (ent - todayOpen) / ad : 0), d * (dd[nd-1].close > dd[nd-1].open ? 1 : -1), pos, used,
      (a5 > 0 ? d * (ent - ema50m5) / a5 : 0), (v6.org != 0 && ah > 0 ? d * (ent - v6.org) / ah : 0),
      (int)((UtcNow() - v6.made) / 60), d * (ent - sl), (engulf ? 1 : 0), SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID));
  }

void StepV61()
  {
   datetime m5 = iTime(_Symbol, PERIOD_M5, 0);
   if(m5 != v6_lastM5)
     {
      v6_lastM5 = m5;
      MqlRates e[]; int n = Bars_(PERIOD_M5, 80, e); if(n < 30) return;
      MqlRates b = e[n-1];
      int b1 = Bias(PERIOD_H1), b15 = Bias(PERIOD_M15);
      int d = (b1 != 0 ? b1 : b15);
      if(!InpV61H1Only && b1 != 0 && b15 != 0 && b1 != b15) d = 0;     // H1 and M15 conflict
      if(InpV61Strict && b1 != b15) d = 0;
      // a close through a zone kills it; expiry after InpV61ExpiryMin
      for(int i = 0; i < v6n; i++)
        { bool thru = Beyond(v6z[i].lvl - v6z[i].d * InpV61ZoneHalf, b.close, v6z[i].d), old = (UtcNow() - v6z[i].made > InpV61ExpiryMin * 60);
          if(thru || old)
            { if(InpV61Funnel) Log(S_V61, "DEAD", v6z[i].d, (thru ? "closed back through the zone" : "expired") +
                  (!v6z[i].hasLeft ? " | never left the zone" : (v6z[i].touched ? " | retest came, no M1 trigger" : " | left, no retest yet")));
              v6z[i].st = 0; } }
      if(InpV61Funnel && d == 0) Log(S_V61, "NODIR", 0, (b1 != 0 && b15 != 0 && b1 != b15) ? "H1 and M15 disagree" : "no trend");
      V6Compact();
      int maxZ = MathMax(1, MathMin(InpV61Levels, V6MAX));
      // higher-timeframe swings: is the last M15 / H1 swing freshly broken by this M5 close?
      bool htfBroke = false; double htfLvl[2]; datetime htfT[2]; bool htfNew[2] = {false, false};
      if(d != 0 && (InpV61Htf > 0 || InpV61HtfConfirm))
        for(int t = 0; t < 2; t++)
          { MqlRates hr[]; int nh = Bars_(t == 0 ? PERIOD_M15 : PERIOD_H1, 150, hr); if(nh < 20) continue;
            int hp = LastPiv(hr, nh, InpSwingBars, d > 0, nh); if(hp < 0) continue;
            htfLvl[t] = (d > 0 ? hr[hp].high : hr[hp].low); htfT[t] = hr[hp].time + 1 + t;   // +1/+2: own key, never an M5 bar time
            if(Beyond(b.close, htfLvl[t], d) && !Beyond(e[n-2].close, htfLvl[t], d)) { htfBroke = true; htfNew[t] = true; } }
      if(InpV61HtfConfirm && !htfBroke) maxZ = 0;
      if(InpV61Funnel && d != 0 && v6n >= maxZ && maxZ > 0)
        { int ip0 = LastPiv(e, n, InpSwingBars, d > 0, n - 1);
          if(ip0 >= 0) { double l0 = (d > 0 ? e[ip0].high : e[ip0].low); if(Beyond(b.close, l0, d) && !Beyond(e[n-2].close, l0, d)) Log(S_V61, "SKIPFULL", d, "fresh M5 break ignored: already watching the maximum zones"); } }                            // M5 break without a higher-TF break: no new M5 zone
      if(d != 0 && v6n < maxZ)
        {
         int before = n - 1;
         for(int lv = 0; lv < maxZ && v6n < maxZ; lv++)                     // lv 0 = the last swing (original); then older swings
           {
            int ip = LastPiv(e, n, InpSwingBars, d > 0, before); if(ip < 0) break; before = ip;
            bool used = (maxZ == 1 ? e[ip].time == v6_usedPiv : V6Used(e[ip].time));
            if(used) continue;
            double lvl = (d > 0 ? e[ip].high : e[ip].low);
            if(Beyond(b.close, lvl, d) && !Beyond(e[n-2].close, lvl, d))
              { V61State z; z.st = 1; z.d = d; z.lvl = lvl; z.made = UtcNow(); z.hasLeft = false; z.touched = false; z.retExt = 0; z.left = 0; z.retestUntil = 0;
                int io = LastPiv(e, n, InpSwingBars, d < 0, n - 1); z.org = (io >= 0 ? Adv(e[io], d) : 0);   // M5 swing the break started from
                v6z[v6n++] = z; v6_usedPiv = e[ip].time; V6Use(e[ip].time);
                Log(S_V61, "POI", d, (lv == 0 ? "M5 close beyond the last M5 swing" : StringFormat("M5 close beyond an older M5 swing (level %d)", lv + 1))); }
           }
        }
      if(d != 0 && InpV61Htf > 0)
        for(int t = 0; t < MathMin(InpV61Htf, 2) && v6n < V6MAX; t++)
          { if(!htfNew[t] || V6Used(htfT[t])) continue;
            bool dup = false; for(int i = 0; i < v6n; i++) if(MathAbs(v6z[i].lvl - htfLvl[t]) <= InpV61ZoneHalf) dup = true;
            V6Use(htfT[t]); if(dup) continue;
            V61State z; z.st = 1; z.d = d; z.lvl = htfLvl[t]; z.made = UtcNow(); z.hasLeft = false; z.touched = false; z.retExt = 0; z.left = 0; z.retestUntil = 0;
            int io = LastPiv(e, n, InpSwingBars, d < 0, n - 1); z.org = (io >= 0 ? Adv(e[io], d) : 0);
            v6z[v6n++] = z;
            Log(S_V61, "POI", d, (t == 0 ? "M5 close beyond the last M15 swing" : "M5 close beyond the last H1 swing")); }
      return;
     }
   for(int i = 0; i < v6n; i++) { v6 = v6z[i]; bool fired = V61Zone(); v6z[i] = v6; if(fired) break; }
   V6Compact();
  }

// one V61 zone on the new M1 bar (works on the global v6); true = an entry was attempted
bool V61Zone()
  {
   if(v6.st == 0) return false;
   MqlRates m[]; int n = Bars_(PERIOD_M1, 40, m); if(n < 20) return false;
   MqlRates b = m[n-1]; int d = v6.d; double zt = v6.lvl + InpV61ZoneHalf, zb = v6.lvl - InpV61ZoneHalf;
   bool inZone = (b.low <= zt && b.high >= zb);
   if(!v6.hasLeft) { if(!inZone) { v6.hasLeft = true; v6.retestUntil = UtcNow() + InpV61RetestMin * 60; } return false; }
   if(UtcNow() > v6.retestUntil) { if(InpV61Funnel) Log(S_V61, "DEAD", v6.d, (v6.touched ? "45-min retest window over | retest came, no M1 trigger" : "45-min retest window over | no retest")); v6.st = 0; return false; }
   if(v6.retExt == 0 || Beyond(v6.retExt, Adv(b, d), d)) v6.retExt = Adv(b, d);   // most adverse price of the retest
   if(!inZone) return false;
   v6.touched = true;
   // M1 confirmation: engulfing in direction, or close beyond the last M1 opposing swing
   MqlRates p = m[n-2];
   bool engulf = (d > 0 ? b.close > b.open && p.close < p.open && b.close >= p.open && b.open <= p.close
                        : b.close < b.open && p.close > p.open && b.close <= p.open && b.open >= p.close);
   int ip = LastPiv(m, n, InpLtfSwingBars, d > 0, n - 1);
   bool choch = (ip >= 0 && Beyond(b.close, (d > 0 ? m[ip].high : m[ip].low), d) && !Beyond(p.close, (d > 0 ? m[ip].high : m[ip].low), d));
   int cf = InpV61Confirm | (InpV61Trigger >= 1 ? 128 : 0);
   MqlRates q = m[n-3];
   double bb = MathAbs(b.close - b.open), br = b.high - b.low, qb = MathAbs(q.close - q.open), qr = q.high - q.low, pb = MathAbs(p.close - p.open);
   bool bWith = (d * (b.close - b.open) > 0);                                                // b closes in the trade direction
   double avgR = 0; for(int k = n - 11; k < n - 1; k++) avgR += m[k].high - m[k].low; avgR /= 10;
   // 4 pin bar: wick against the trade >= 2x body and >= half the candle, close in the favourable half
   double wickAg = (d > 0 ? MathMin(b.open, b.close) - b.low : b.high - MathMax(b.open, b.close));
   bool pin = (br > 0 && wickAg >= 2 * bb && wickAg >= 0.5 * br && d * (b.close - (b.high + b.low) / 2) > 0);
   // 8 sweep & reclaim: wick beyond the last 3 candles' extreme, close back past it in the trade direction
   double ext3 = Adv(m[n-2], d); for(int k = n - 4; k < n - 1; k++) if(Beyond(ext3, Adv(m[k], d), d)) ext3 = Adv(m[k], d);
   bool sweep = (Beyond(ext3, Adv(b, d), d) && bWith && Beyond(b.close, ext3, d));
   // 16 inside-bar breakout: p inside q, b closes past q's favourable extreme
   bool ibb = (p.high <= q.high && p.low >= q.low && bWith && Beyond(b.close, Fav(q, d), d));
   // 32 morning / evening star: strong candle against, small middle, close past the middle of the first
   bool star = (qr > 0 && d * (q.close - q.open) < 0 && qb >= 0.5 * qr && pb <= 0.35 * qb && bWith && Beyond(b.close, (q.open + q.close) / 2, d));
   // 64 tweezer: p against, b with, adverse extremes within 10% of the average M1 range
   bool tweez = (d * (p.close - p.open) < 0 && bWith && MathAbs(Adv(p, d) - Adv(b, d)) <= 0.1 * avgR);
   // 128 momentum: strong body (>= 60% of the candle) closing past the previous candle's favourable extreme
   bool push = (bWith && br > 0 && bb >= 0.6 * br && Beyond(b.close, Fav(p, d), d));
   string pat = "";
   if((cf & 1) != 0 && engulf) pat = "engulfing"; else if((cf & 2) != 0 && choch) pat = "CHOCH"; else if((cf & 4) != 0 && pin) pat = "pin bar";
   else if((cf & 8) != 0 && sweep) pat = "sweep & reclaim"; else if((cf & 16) != 0 && ibb) pat = "inside-bar breakout"; else if((cf & 32) != 0 && star) pat = (d > 0 ? "morning star" : "evening star");
   else if((cf & 64) != 0 && tweez) pat = (d > 0 ? "tweezer bottom" : "tweezer top"); else if((cf & 128) != 0 && push) pat = "momentum candle";
   if(pat == "") return false;
   engulf = (pat == "engulfing"); choch = (pat == "CHOCH");
   int il = LastPiv(m, n, InpLtfSwingBars, d < 0, n);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK), bid = SymbolInfoDouble(_Symbol, SYMBOL_BID), ent = (d > 0 ? ask : bid);
   double sl = (il >= 0 ? (d > 0 ? m[il].low : m[il].high) - d * InpV61StopBuf : ent - d * InpV61FallStop);
   double dist = d * (ent - sl);
   if(dist < InpV61MinStop || dist > InpV61MaxStop) sl = ent - d * InpV61FallStop;
   string sw = "original";
   if(InpV61StopMode > 0)                                                    // stop at the invalidation area + buffer
     {
      MqlRates e5[]; int n5 = Bars_(PERIOD_M5, 30, e5);
      double spr = ask - bid, buf = MathMax(2 * spr, (n5 > 15 ? InpStopAtrMult * Atr(e5, n5, 14) : 2 * spr));
      double retest = v6.retExt, edge = v6.lvl - d * InpV61ZoneHalf, inv = 0;
      if(InpV61StopMode == 1) { inv = retest; sw = "retest extreme"; }
      if(InpV61StopMode == 2) { inv = edge; sw = "zone far edge"; }
      if(InpV61StopMode == 3) { inv = v6.org; sw = "M5 swing before the break"; }
      if(InpV61StopMode == 5 || InpV61StopMode == 6)
        { MqlRates h1[]; int nh = Bars_(PERIOD_H1, 30, h1); double va = (nh > 15 ? InpV61AtrK * Atr(h1, nh, 14) : 0);
          if(va <= 0) { v6.st = 0; return false; }
          if(InpV61StopMode == 6) { inv = ent - d * va; buf = 0; sw = StringFormat("%.2f x ATR(H1)", InpV61AtrK); }
          else { inv = v6.org; sw = "M5 swing before the break";
                 if(inv == 0 || d * (ent - (inv - d * buf)) < va) { inv = ent - d * va; buf = 0; sw = StringFormat("minimum %.2f x ATR(H1) (M5 swing too close)", InpV61AtrK); } } }
      if(InpV61StopMode == 4) { bool r = (retest != 0 && Beyond(edge, retest, d)); inv = (r ? retest : edge); sw = (r ? "widest: retest extreme" : "widest: zone far edge"); }
      if(inv == 0 || !Beyond(ent, inv, d)) { v6.st = 0; Log(S_V61, "CANCEL", d, "invalidation area already crossed: " + sw); return false; }
      sl = inv - d * buf;
      sw = StringFormat("%s, %.2f away", sw, d * (ent - sl));
     }
   v6.st = 0;
   { MqlDateTime tu; TimeToStruct(UtcNow(), tu);
     if(tu.hour >= InpV61LastHourUtc) { st_signals[S_V61]++; st_blocked[S_V61]++; Log(S_V61, "BLOCK", d, StringFormat("edge filter: after %02d:00 UTC", InpV61LastHourUtc)); return false; }
     if(InpV61VolMin > 0)
       { MqlRates hv[]; int nv = Bars_(PERIOD_H1, 120, hv); double a14 = Atr(hv, nv, 14), a100 = Atr(hv, nv, 100);
         if(a100 <= 0 || a14 / a100 < InpV61VolMin) { st_signals[S_V61]++; st_blocked[S_V61]++; Log(S_V61, "BLOCK", d, StringFormat("edge filter: gold too quiet (ATR ratio %.2f < %.2f)", (a100 > 0 ? a14 / a100 : 0), InpV61VolMin)); return false; } } }
   if(InpV61FeatLog) Log(S_V61, "FEAT", d, V61Feat(d, ent, sl, engulf));
   Place(S_V61, d, true, 0, sl, InpV61TargetR, 0, 0, 0, ("M1 " + pat + " in the M5 retest") + " | stop: " + sw);
   return true;
  }

//====================================================================
//  ORB: opening range (London 08:00 / NY 09:30 local) -> M5 close beyond -> limit on the retest
//====================================================================
struct OrbState { int day; double hi, lo; datetime rangeEnd, windowEnd; int st; int d; };
OrbState orb[2]; datetime orb_lastM5 = 0;

void StepORB()
  {
   datetime m5 = iTime(_Symbol, PERIOD_M5, 0); if(m5 == orb_lastM5) return; orb_lastM5 = m5;
   datetime u = UtcNow();
   MqlRates e[]; int n = Bars_(PERIOD_M5, 60, e); if(n < 20) return;
   MqlRates b = e[n-1];
   for(int a = 0; a < 2; a++)
     {
      if(InpOrbAnchor != 2 && InpOrbAnchor != a) continue;
      datetime loc = (a == 0 ? LonTime(u) : NyTime(u));
      int anchor = (a == 0 ? 480 : 570), lm = MinOfDay(loc), dk = DayKey(loc);
      if(orb[a].day != dk && lm >= anchor + InpOrbMinutes && lm < anchor + InpOrbMinutes + 10)
        {
         // build the range from M1 bars of the first InpOrbMinutes after the anchor
         datetime startUtc = u - (lm - anchor) * 60;
         MqlRates m[]; int mn = Bars_(PERIOD_M1, InpOrbMinutes + 20, m);
         double hi = -DBL_MAX, lo = DBL_MAX; int c = 0;
         for(int k = 0; k < mn; k++) { datetime mu = ToUtc(m[k].time); if(mu >= startUtc && mu < startUtc + InpOrbMinutes * 60) { hi = MathMax(hi, m[k].high); lo = MathMin(lo, m[k].low); c++; } }
         if(c < InpOrbMinutes / 2) continue;
         orb[a].day = dk; orb[a].hi = hi; orb[a].lo = lo; orb[a].st = 1;
         orb[a].windowEnd = startUtc + (InpOrbMinutes + InpOrbWindowMin) * 60;
         Log(S_ORB, "RANGE", 0, (a == 0 ? "London" : "New York") + StringFormat(" range %.2f-%.2f", lo, hi));
        }
      if(orb[a].st != 1 || orb[a].day != dk) continue;
      if(u > orb[a].windowEnd) { orb[a].st = 0; continue; }
      int d = (b.close > orb[a].hi ? 1 : (b.close < orb[a].lo ? -1 : 0));
      if(d == 0) continue;
      orb[a].st = 0;                                                        // one break per range
      if(InpOrbBias && Bias(PERIOD_H1) != d) { Log(S_ORB, "CANCEL", d, "break against the H1 bias"); continue; }
      double lvl = (d > 0 ? orb[a].hi : orb[a].lo), opp = (d > 0 ? orb[a].lo : orb[a].hi);
      double atr = Atr(e, n, 14), spr = SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID);
      double sl = opp - d * MathMax(2 * spr, InpStopAtrMult * atr);
      Place(S_ORB, d, false, lvl, sl, 0, opp, orb[a].windowEnd, 0, (a == 0 ? "London" : "NY") + string(" range break, retest of the level"));
     }
  }

//====================================================================
//  ASW: Asian range (20:00-00:00 NY) swept in 02:00-05:00 NY -> M5 break of structure the other way
//====================================================================
struct AswState { int day; double hi, lo; int st; int d; double ext; datetime sweepTime; };
AswState asw; datetime asw_lastM5 = 0;

void StepASW()
  {
   datetime m5 = iTime(_Symbol, PERIOD_M5, 0); if(m5 == asw_lastM5) return; asw_lastM5 = m5;
   datetime u = UtcNow(), ny = NyTime(u); int lm = MinOfDay(ny), dk = DayKey(ny);
   MqlRates e[]; int n = Bars_(PERIOD_M5, 120, e); if(n < 80) return;
   MqlRates b = e[n-1];
   if(asw.day != dk && InWin(lm, InpAswSweepFrom, InpAswSweepTo))
     {
      double hi = -DBL_MAX, lo = DBL_MAX; int c = 0;
      MqlRates m[]; int mn = Bars_(PERIOD_M5, 160, m);
      for(int k = 0; k < mn; k++)
        { datetime kn = NyTime(ToUtc(m[k].time)); int km = MinOfDay(kn);
          bool inRange = InWin(km, InpAswRangeFrom, InpAswRangeTo) && (u - ToUtc(m[k].time)) < 10 * 3600;
          if(inRange) { hi = MathMax(hi, m[k].high); lo = MathMin(lo, m[k].low); c++; } }
      if(c < 24) return;
      asw.day = dk; asw.hi = hi; asw.lo = lo; asw.st = 1;
      Log(S_ASW, "RANGE", 0, StringFormat("Asian range %.2f-%.2f", lo, hi));
     }
   if(asw.day != dk || asw.st == 0) return;
   if(!InWin(lm, InpAswSweepFrom, InpAswSweepTo + 60)) { asw.st = 0; return; }
   if(asw.st == 1)
     {
      if(!InWin(lm, InpAswSweepFrom, InpAswSweepTo)) return;
      int d = 0;
      if(b.high > asw.hi) d = -1;                                            // swept the high -> look to sell
      else if(b.low < asw.lo) d = 1;                                         // swept the low -> look to buy
      if(d == 0) return;
      if(InpAswBias && Bias(PERIOD_H4) != d) { Log(S_ASW, "CANCEL", d, "sweep against the H4 bias"); asw.st = 0; return; }
      asw.st = 2; asw.d = d; asw.ext = Adv(b, d); asw.sweepTime = b.time;
      Log(S_ASW, "SWEEP", d, "Asian range swept"); return;
     }
   int d = asw.d;
   if(d * (Adv(b, d) - asw.ext) < 0) asw.ext = Adv(b, d);
   int extIdx = n - 1; for(int k = n - 1; k >= 0 && e[k].time >= asw.sweepTime; k--) if(Adv(e[k], d) == asw.ext) { extIdx = k; break; }
   int ip = LastPiv(e, n, InpLtfSwingBars, d > 0, extIdx + 1); if(ip < 0) return;
   double lvl = (d > 0 ? e[ip].high : e[ip].low);
   if(!Beyond(b.close, lvl, d)) return;
   MqlRates q[]; int qn = Bars_(PERIOD_M15, 30, q);
   double spr = SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double sl = asw.ext - d * MathMax(2 * spr, 0.1 * Atr(q, qn, 14));
   asw.st = 0;
   Place(S_ASW, d, true, 0, sl, 0, 0, 0, 0, "Asian range swept, M5 break of structure");
  }

//====================================================================
//  SB: Silver Bullet stand-in (NY 10-11: after a sweep of the London range, first M5 FVG the other way)
//====================================================================
struct SbState { int day; int st; double lonHi, lonLo; int d; };
SbState sb; datetime sb_lastM5 = 0;

void StepSB()
  {
   datetime m5 = iTime(_Symbol, PERIOD_M5, 0); if(m5 == sb_lastM5) return; sb_lastM5 = m5;
   datetime u = UtcNow(), ny = NyTime(u); int lm = MinOfDay(ny), dk = DayKey(ny);
   MqlRates e[]; int n = Bars_(PERIOD_M5, 200, e); if(n < 100) return;
   if(sb.day != dk && lm >= InpSbFrom && lm < InpSbTo)
     {
      // London range = 02:00-05:00 NY today; was it swept between 05:00 NY and now?
      double hi = -DBL_MAX, lo = DBL_MAX;
      for(int k = 0; k < n; k++) { datetime kn = NyTime(ToUtc(e[k].time)); if(DayKey(kn) != dk) continue; int km = MinOfDay(kn);
         if(km >= 120 && km < 300) { hi = MathMax(hi, e[k].high); lo = MathMin(lo, e[k].low); } }
      if(hi == -DBL_MAX || lo == DBL_MAX) return;
      int d = 0;
      for(int k = 0; k < n; k++) { datetime kn = NyTime(ToUtc(e[k].time)); if(DayKey(kn) != dk || MinOfDay(kn) < 300) continue;
         if(e[k].high > hi) d = -1; if(e[k].low < lo) d = (d == -1 ? 0 : 1); }
      sb.day = dk; sb.st = (d != 0 ? 1 : 0); sb.d = d; sb.lonHi = hi; sb.lonLo = lo;
      if(d == 0) return;
      if(InpSbBias && Bias(PERIOD_H4) != d) { Log(S_SB, "CANCEL", d, "sweep against the H4 bias"); sb.st = 0; return; }
      Log(S_SB, "SWEEP", d, "London range swept before the window");
     }
   if(sb.day != dk || sb.st != 1) return;
   if(lm >= InpSbTo) { sb.st = 0; return; }
   int d = sb.d; MqlRates c1 = e[n-3], c3 = e[n-1];
   bool fvg = (d > 0 ? c1.high < c3.low : c1.low > c3.high);
   if(!fvg) return;
   sb.st = 0;                                                               // first FVG only
   double edge = (d > 0 ? c3.low : c3.high);
   double spr = SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double sl = Adv(c1, d) - d * MathMax(2 * spr, InpStopAtrMult * Atr(e, n, 14));
   datetime cancelAt = u + (InpSbTo - lm) * 60, flat = u + (InpSbFlat - lm) * 60;
   Place(S_SB, d, false, edge, sl, 0, Adv(c1, d), cancelAt, flat, "Silver Bullet: first M5 FVG after the London sweep");
  }

//====================================================================
//  CONT / EXH: continuation and exhaustion (M5)
//====================================================================
double EmaAt(const MqlRates &r[], int n, int p, int at)
  { int st = MathMax(0, at - 4 * p); double k = 2.0 / (p + 1), e = r[st].close;
    for(int i = st + 1; i <= at && i < n; i++) e = r[i].close * k + e * (1 - k); return e; }

// is the move in direction dm exhausted and just reversed on the last closed M5 bar? ext = the extreme
bool ExhSignal(const MqlRates &e[], int n, int dm, double &ext, string &why)
  {
   if(n < InpExLookback + 10) return false;
   int s = InpLtfSwingBars, from = n - InpExLookback;
   int xi = n - 1; for(int k = n - 1; k >= from; k--) if(Beyond(Fav(e[k], dm), Fav(e[xi], dm), dm)) xi = k;
   if(n - 1 - xi > InpExFresh || xi == n - 1) return false;               // extreme must be recent, not this bar
   ext = Fav(e[xi], dm);
   double atr = Atr(e, n, 14); if(atr <= 0) return false;
   double st = dm * (ext - EmaAt(e, n, 50, xi)) / atr; if(st < InpExStretch) return false;
   int pushes = 0; double last = 0;                                          // count swing extremes rising (dm>0) up to the extreme
   for(int k = from; k <= xi; k++)
     { bool pv = (k == xi) || (dm > 0 ? PivHi(e, n, k, s) : PivLo(e, n, k, s)); if(!pv) continue;
       double v = Fav(e[k], dm); if(last == 0 || Beyond(v, last, dm)) { pushes++; last = v; } }
   if(pushes < InpExPushes) return false;
   int ip = LastPiv(e, n, s, dm < 0, n - 1); if(ip < 0 || ip < from) return false;   // last swing against the move
   double lvl = Fav(e[ip], -dm);
   if(!Beyond(lvl, e[n-1].close, dm) || Beyond(lvl, e[n-2].close, dm)) return false;  // fresh close back through it
   why = StringFormat("%d pushes, stretched %.1f x ATR from EMA50, M5 broke the last swing back", pushes, st);
   return true;
  }

datetime cx_lastM5 = 0, cx_lastSig = 0;
void StepCONTEXH()
  {
   datetime m5 = iTime(_Symbol, PERIOD_M5, 0); if(m5 == cx_lastM5) return; cx_lastM5 = m5;
   MqlRates e[]; int n = Bars_(PERIOD_M5, 160, e); if(n < 80) return;
   double atr = Atr(e, n, 14); if(atr <= 0) return;
   double spr = SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double buf = MathMax(2 * spr, InpStopAtrMult * atr);
   if(InpExhExit && g_open)
     { double x; string w; if(ExhSignal(e, n, g_dir, x, w))
         { for(int i = PositionsTotal() - 1; i >= 0; i--) { ulong t = PositionGetTicket(i);
             if(t > 0 && PositionGetString(POSITION_SYMBOL) == _Symbol && PositionGetInteger(POSITION_MAGIC) == InpMagic) trade.PositionClose(t); }
           Log(g_sid, "EXIT", g_dir, "exhaustion of our move: " + w); } }
   if(InpEXH)
      for(int dm = 1; dm >= -1; dm -= 2)
        { double ext; string w; if(!ExhSignal(e, n, dm, ext, w)) continue;
          Place(S_EXH, -dm, true, 0, ext + dm * buf, InpExTargetR, 0, 0, 0, "exhaustion: " + w); break; }
   if(InpCONT)
     {
      int b1 = Bias(PERIOD_H1), b15 = Bias(PERIOD_M15); if(b1 == 0 || b1 != b15) return;
      int d = b1; MqlRates b = e[n-1], p = e[n-2];
      double e20 = EmaAt(e, n, 20, n - 2), e50 = EmaAt(e, n, 50, n - 2);
      if(!Beyond(e20, e50, d)) return;                                       // EMAs stacked with the trend
      if(Beyond(Adv(p, d), e20, d)) return;                                  // prior bar reached EMA20 (pullback)
      for(int k = n - 4; k <= n - 1; k++) if(Beyond(e50, e[k].close, d)) return;   // closes held EMA50
      if(!Beyond(b.close, Fav(p, d), d)) return;                             // resumption: close past the prior bar's high/low
      if(d * (b.close - e50) / atr >= InpExStretch) return;                  // not already stretched
      if(InpContAddOnly && !(g_open && g_dir == d)) return;                 // add-on only: needs an open trade our way
      if(p.time <= cx_lastSig) return; cx_lastSig = b.time;
      double lo = Adv(b, d); for(int k = n - 6; k < n; k++) if(Beyond(lo, Adv(e[k], d), d)) lo = Adv(e[k], d);
      Place(S_CONT, d, true, 0, lo - d * buf, InpContTargetR, 0, 0, 0, "continuation: pullback to M5 EMA20 held EMA50, M5 close past the prior bar");
     }
  }

//====================================================================
//  Events
//====================================================================
int OnInit()
  {
   if(!MQLInfoInteger(MQL_TESTER)) { Alert("RYTHMX core is for the Strategy Tester only."); return INIT_FAILED; }
   trade.SetExpertMagicNumber(InpMagic); trade.SetDeviationInPoints(InpSlippagePoints);
   g_initBal = AccountInfoDouble(ACCOUNT_BALANCE);
   ZeroMemory(bg); ZeroMemory(cal); ZeroMemory(v6); ZeroMemory(asw); ZeroMemory(sb); ZeroMemory(orb[0]); ZeroMemory(orb[1]); ZeroMemory(tx);
   ArrayInitialize(st_trades, 0); ArrayInitialize(st_wins, 0); ArrayInitialize(st_signals, 0); ArrayInitialize(st_blocked, 0); ArrayInitialize(st_sumR, 0);
   OpenLog(); UpdatePeriods();
   PrintFormat("RYTHMX core v1.00 | BG=%d CAL=%d MTCE=%d V61=%d ORB=%d ASW=%d SB=%d | log Common\\Files\\%s",
               InpBG, InpCAL, InpMTCE, InpV61, InpORB, InpASW, InpSB, InpLogFile); if(InpTCEX) Print("RYTHMX core: TCE combo on");
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason)
  {
   for(int s = 0; s < NSTRAT; s++)
      if(st_signals[s] > 0 || st_trades[s] > 0)
         PrintFormat("RYTHMX strategy %s: signals=%d blocked=%d trades=%d wins=%d avg net R=%.3f",
                     SID[s], st_signals[s], st_blocked[s], st_trades[s], st_wins[s], (st_trades[s] > 0 ? st_sumR[s] / st_trades[s] : 0.0));
   PrintFormat("RYTHMX summary: closed trades=%d wins=%d avg net R=%.3f", g_closed, g_wins, (g_closed > 0 ? g_sumR / g_closed : 0.0));
   if(g_fh != INVALID_HANDLE) FileClose(g_fh);
  }

void OnTick()
  {
   ManageLive();
   datetime m1 = iTime(_Symbol, PERIOD_M1, 0);
   if(m1 == g_lastM1) return;
   g_lastM1 = m1;
   UpdatePeriods();
   if(g_open && !PosOpen()) g_open = false;                                  // safety
   if(InpBG)   StepBG();
   if(InpCAL)  StepCAL();
   if(InpMTCE) StepMTCE();
   if(InpV61)  StepV61();
   if(InpORB)  StepORB();
   if(InpASW)  StepASW();
   if(InpSB)   StepSB();
   if(InpTCEX) StepTCEX();
   if(InpCONT || InpEXH || InpExhExit) StepCONTEXH();
  }

void OnTradeTransaction(const MqlTradeTransaction &tr, const MqlTradeRequest &rq, const MqlTradeResult &rs)
  {
   if(tr.type != TRADE_TRANSACTION_DEAL_ADD || !HistoryDealSelect(tr.deal)) return;
   if(HistoryDealGetInteger(tr.deal, DEAL_MAGIC) != InpMagic) return;
   long et = HistoryDealGetInteger(tr.deal, DEAL_ENTRY);
   long pid0 = HistoryDealGetInteger(tr.deal, DEAL_POSITION_ID);
   if(InpLyPips > 0 && et == DEAL_ENTRY_IN && g_lyStart != 0 && AdFind((ulong)pid0) < 0) { Log(g_sid, "FILLED", g_dir, "layer filled"); return; }
   if(InpLyPips > 0 && (et == DEAL_ENTRY_OUT || et == DEAL_ENTRY_OUT_BY) && (PosOpen() || g_lyStart == 0)) return;   // basket not finished / already counted
   if((et == DEAL_ENTRY_OUT || et == DEAL_ENTRY_OUT_BY) && PositionSelectByTicket((ulong)pid0))
     { if(InpTPL1 <= 0) Log(g_sid, "TP1", g_dir, StringFormat("TP1: %.0f%% closed at %.1fR, stop to breakeven", InpTP1Pct, InpTP1R)); return; }
   int ai = AdFind((ulong)pid0);
   if(et == DEAL_ENTRY_IN && ai >= 0)
     { g_tradesToday++; double fp = HistoryDealGetDouble(tr.deal, DEAL_PRICE); if(fp > 0) ad_entry[ai] = fp; Log(ad_sid[ai], "FILLED", ad_dir[ai], "add-on filled"); return; }
   if((et == DEAL_ENTRY_OUT || et == DEAL_ENTRY_OUT_BY) && ai >= 0)
     {
      double pa = 0;
      if(HistorySelectByPosition(pid0))
         for(int i = 0; i < HistoryDealsTotal(); i++) { ulong dl = HistoryDealGetTicket(i);
            pa += HistoryDealGetDouble(dl, DEAL_PROFIT) + HistoryDealGetDouble(dl, DEAL_COMMISSION) + HistoryDealGetDouble(dl, DEAL_SWAP); }
      double ra = (ad_risk[ai] > 0 ? pa / ad_risk[ai] : 0); int sa = ad_sid[ai];
      double rda = ad_dir[ai] * (ad_entry[ai] - ad_sl[ai]), mfa = (rda > 0 && ad_best[ai] != 0 ? ad_dir[ai] * (ad_best[ai] - ad_entry[ai]) / rda : 0);
      g_closed++; g_sumR += ra; st_trades[sa]++; st_sumR[sa] += ra; if(pa > 0) { g_wins++; st_wins[sa]++; }
      Log(sa, "CLOSED", ad_dir[ai], StringFormat("add-on %s mfe=%.2f", (pa > 0 ? "win" : "loss"), mfa), pa, ra);
      AdRemove(ai); return;
     }
   if(et == DEAL_ENTRY_IN)
     { g_tradesToday++; g_pending = false; g_open = true; g_openStart = UtcNow(); g_best = 0; g_tp1 = false; g_tpl = 0; g_lyStart = TimeCurrent();
       double fp = HistoryDealGetDouble(tr.deal, DEAL_PRICE); if(fp > 0) g_entry = fp;
       Log(g_sid, "FILLED", g_dir, "order filled"); return; }
   if(et != DEAL_ENTRY_OUT && et != DEAL_ENTRY_OUT_BY) return;
   // total the whole position from history (entry commission included)
   long pid = HistoryDealGetInteger(tr.deal, DEAL_POSITION_ID);
   double p = 0;
   if(InpLyPips > 0)                                                         // whole basket: every deal of ours since the first fill
     { if(HistorySelect(g_lyStart - 1, TimeCurrent() + 1))
         for(int i = 0; i < HistoryDealsTotal(); i++) { ulong dl = HistoryDealGetTicket(i);
            if(HistoryDealGetInteger(dl, DEAL_MAGIC) != InpMagic) continue;
            p += HistoryDealGetDouble(dl, DEAL_PROFIT) + HistoryDealGetDouble(dl, DEAL_COMMISSION) + HistoryDealGetDouble(dl, DEAL_SWAP); }
       g_lyStart = 0; }
   else if(HistorySelectByPosition(pid))
      for(int i = 0; i < HistoryDealsTotal(); i++) { ulong dl = HistoryDealGetTicket(i);
         p += HistoryDealGetDouble(dl, DEAL_PROFIT) + HistoryDealGetDouble(dl, DEAL_COMMISSION) + HistoryDealGetDouble(dl, DEAL_SWAP); }
   double r = (g_riskMoney > 0 ? p / g_riskMoney : 0);
   int s = (g_sid >= 0 ? g_sid : 0);
   g_closed++; g_sumR += r; st_trades[s]++; st_sumR[s] += r;
   if(p > 0) { g_wins++; st_wins[s]++; g_consecLoss = 0; }
   else { g_consecLoss++; g_lastLossUtc = UtcNow(); if(g_consecLoss >= 2 && !InpNoLossLock) { g_lockDay = g_dayKey; Log(s, "LOCK", g_dir, "two losses in a row: done for the day"); } }
   double rd = g_dir * (g_entry - g_sl), mfe = (rd > 0 && g_best != 0 ? g_dir * (g_best - g_entry) / rd : 0);
   Log(s, "CLOSED", g_dir, StringFormat("%s mfe=%.2f plan=%.2f", (p > 0 ? "win" : "loss"), mfe, g_planR), p, r);
   g_best = 0;
   g_open = false; g_sid = -1; g_flatUtc = 0;
   if(ad_n > 0)                                                              // promote the oldest add-on to the main trade
     { g_open = true; g_sid = ad_sid[0]; g_dir = ad_dir[0]; g_entry = ad_entry[0]; g_sl = ad_sl[0]; g_riskMoney = ad_risk[0];
       g_best = ad_best[0]; g_flatUtc = ad_flat[0]; g_tp1 = ad_tp1[0]; AdRemove(0); }
  }

double OnTester()
  {
   double pf = TesterStatistics(STAT_PROFIT_FACTOR), dd = TesterStatistics(STAT_EQUITY_DDREL_PERCENT);
   double avgR = (g_closed > 0 ? g_sumR / g_closed : 0);
   bool pass = (pf >= 1.3 && avgR >= 0.15 && g_closed >= 60 && dd < InpDDStopPct);
   PrintFormat("RYTHMX 5.8 check: PF=%.2f (>=1.3) avgR=%.3f (>=0.15) trades=%d (>=60) DD=%.2f%% (<%.0f) => %s",
               pf, avgR, g_closed, dd, InpDDStopPct, (pass ? "PASS" : "FAIL"));
   return avgR;
  }
//+------------------------------------------------------------------+
