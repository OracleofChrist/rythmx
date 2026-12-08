# Runs each RYTHMX_Core strategy ALONE on gold: training period, then the untouched holdout.
# One line per run in mt5/results/core-results.csv. Backtest only (Strategy Tester).
param(
  [string] $TrainFrom = "2025.01.01", [string] $TrainTo = "2026.06.30", [int] $TrainModel = 1,
  [string] $HoldFrom  = "2026.07.01", [string] $HoldTo  = "2026.11.30", [int] $HoldModel  = 4,
  [string[]] $Only = @(), [string[]] $Periods = @("train", "holdout"), [string] $Symbol = "XAUUSD.m",
  [hashtable] $Extra = @{}, [string] $TrainLabel = "train"
)
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$agentLogs = "$env:APPDATA\MetaQuotes\Tester\D0E8209F77C8CF37AD8BF550E51FF075\Agent-127.0.0.1-3000\logs"
$common = "$env:APPDATA\MetaQuotes\Terminal\Common\Files"
$out = Join-Path $root "mt5\results"; New-Item -ItemType Directory -Force $out | Out-Null
$csv = Join-Path $out "core-results.csv"
if (-not (Test-Path $csv)) { "symbol,run,period,model,signals,blocked,trades,wins,win_rate_pct,avg_net_R,profit_factor,max_dd_pct,check_5_8" | Set-Content $csv }

$off = @{ InpCONT = "false"; InpEXH = "false"; InpExhExit = "false"; InpTCEX = "false"; InpBG = "false"; InpCAL = "false"; InpMTCE = "false"; InpV61 = "false"; InpORB = "false"; InpASW = "false"; InpSB = "false" }
$runs = [ordered]@{
  BG       = @{ InpBG = "true" }
  BG_BOTH  = @{ InpBG = "true"; InpBgWindow = 2 }
  BG_2R    = @{ InpBG = "true"; InpBgWindow = 2; InpBgTargetMode = 0 }
  CAL      = @{ InpCAL = "true" }
  MTCE     = @{ InpMTCE = "true" }
  V61      = @{ InpV61 = "true" }
  ORB      = @{ InpORB = "true" }
  ASW      = @{ InpASW = "true" }
  SB       = @{ InpSB = "true" }
  BGS      = @{ InpBG = "true"; InpBgMode = 1; InpBgWindow = 2 }
  BGS_2R   = @{ InpBG = "true"; InpBgMode = 1; InpBgWindow = 2; InpBgTargetMode = 0 }
  BGS_ALL  = @{ InpBG = "true"; InpBgMode = 1; InpBgWindow = 2; InpBgTargetMode = 0; InpBgNoMonFri = "false"; InpBgPremDisc = "false" }
  TCEX     = @{ InpTCEX = "true" }
  TCEX_3R  = @{ InpTCEX = "true"; InpTxTargetR = 3.0 }
  TCEX_NOTL= @{ InpTCEX = "true"; InpTxNeedTL = "false" }
  # owner 7 Dec 2026: take the trade, no target, leave it open (stop or 16:55 NY); logs how far each trade went
  BG_OPEN  = @{ InpBG = "true"; InpBgWindow = 2; InpLeaveOpen = "true" }
  BGS_OPEN = @{ InpBG = "true"; InpBgMode = 1; InpBgWindow = 2; InpLeaveOpen = "true" }
  V61_OPEN = @{ InpV61 = "true"; InpLeaveOpen = "true" }
  TCEX_OPEN= @{ InpTCEX = "true"; InpLeaveOpen = "true" }
  V61_OPEN_NOCAP = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpMaxTradesDay = 99; InpNoLossLock = "true" }
  V61_NOCAP      = @{ InpV61 = "true"; InpMaxTradesDay = 99; InpNoLossLock = "true" }
  V61_OPEN_R30 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.30 }
  V61_OPEN_R25 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25 }
  V61_INV1 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpV61StopMode = 1 }
  V61_INV2 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpV61StopMode = 2 }
  V61_INV3 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpV61StopMode = 3 }
  V61_INV4 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpV61StopMode = 4 }
  V61_SWMIN05 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpV61StopMode = 5; InpV61AtrK = 0.5 }
  V61_VOL05   = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpV61StopMode = 6; InpV61AtrK = 0.5 }
  V61_SWMIN075 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpV61StopMode = 5; InpV61AtrK = 0.75 }
  V61_VOL075   = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpV61StopMode = 6; InpV61AtrK = 0.75 }
  V61_SWMIN10 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpV61StopMode = 5; InpV61AtrK = 1.0 }
  V61_VOL10   = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpV61StopMode = 6; InpV61AtrK = 1.0 }
  CONT        = @{ InpCONT = "true"; InpRiskPctLower = 0.25 }
  EXH         = @{ InpEXH = "true"; InpRiskPctLower = 0.25 }
  CONT_OPEN   = @{ InpCONT = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25 }
  EXH_OPEN    = @{ InpEXH = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25 }
  V61F_EXIT   = @{ InpV61 = "true"; InpExhExit = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25 }
  V61F_CONT_EXH = @{ InpV61 = "true"; InpCONT = "true"; InpEXH = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25 }
  ALL3_NOCAP  = @{ InpV61 = "true"; InpCONT = "true"; InpEXH = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true" }
  ALL3_ADD2   = @{ InpV61 = "true"; InpCONT = "true"; InpEXH = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpMaxPositions = 2 }
  ALL3_ADD4   = @{ InpV61 = "true"; InpCONT = "true"; InpEXH = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpMaxPositions = 4 }
  V61T_BASE     = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true" }
  V61T_TP1      = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpTP1R = 1.0 }
  V61T_ADD3     = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpMaxPositions = 3 }
  V61T_TP1_ADD3 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpTP1R = 1.0; InpMaxPositions = 3 }
  ALL3_ADD4_BE30 = @{ InpV61 = "true"; InpCONT = "true"; InpEXH = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpMaxPositions = 4; InpBEAllPips = 30 }
  ALL3_ADD4_BE40 = @{ InpV61 = "true"; InpCONT = "true"; InpEXH = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpMaxPositions = 4; InpBEAllPips = 40 }
  ALL3_ADD4_BE50 = @{ InpV61 = "true"; InpCONT = "true"; InpEXH = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpMaxPositions = 4; InpBEAllPips = 50 }
  ALL3_ADD4_BEAVG30 = @{ InpV61 = "true"; InpCONT = "true"; InpEXH = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpMaxPositions = 4; InpBEAllPips = 30; InpBEAnchor = 0 }
  ALL3_ADD4_BEAVG50 = @{ InpV61 = "true"; InpCONT = "true"; InpEXH = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpMaxPositions = 4; InpBEAllPips = 50; InpBEAnchor = 0 }
  LY_NOBE     = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpLyPips = 40 }
  LY_BE30     = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpLyPips = 40; InpLyBEPips = 30 }
  LY_BE40     = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpLyPips = 40; InpLyBEPips = 40 }
  LY_BE50     = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpLyPips = 40; InpLyBEPips = 50 }
  LY_BE50_LO  = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpLyPips = 40; InpLyBEPips = 50; InpLyBEOnlyLayered = "true" }
  LY_BE50_NOCUT = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpLyPips = 40; InpLyBEPips = 50; InpLyCut = "false" }
  LYF_H_BE50LO = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpLyPips = 40; InpLyFirstFull = "true"; InpLyLayerFrac = 0.5; InpLyBEPips = 50; InpLyBEOnlyLayered = "true" }
  # Edge filter (8 Dec 2026): before 13:00 UTC and H1 ATR(14) >= ATR(100). Found on train + 2023-24 + 2021-22 FEAT logs.
  V61E   = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61LastHourUtc = 13 }
  LYF_E  = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpLyPips = 40; InpLyFirstFull = "true"; InpLyLayerFrac = 0.5; InpLyBEPips = 50; InpLyBEOnlyLayered = "true" }
  # "More trades" checks (8 Dec 2026), all with the edge filter
  E_MP3   = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpMaxPositions = 3; InpAddMinR = 0 }
  EV_MP3  = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpMaxPositions = 3; InpAddMinR = 0 }
  E_CONTA = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpEdgeAll = "true"; InpCONT = "true"; InpContAddOnly = "true"; InpMaxPositions = 3; InpAddMinR = 0.5 }
  E_CONTS = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpEdgeAll = "true"; InpCONT = "true" }
  EV_CONTS= @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpEdgeAll = "true"; InpCONT = "true" }
  E_LONG  = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61RetestMin = 90; InpV61ExpiryMin = 240 }
  XAG_E   = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61ZoneHalf = 0.006; InpV61StopBuf = 0.012; InpV61MinStop = 0.06; InpV61MaxStop = 0.18; InpV61FallStop = 0.12; InpPipSize = 0.001 }
  XAG_EV  = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61ZoneHalf = 0.006; InpV61StopBuf = 0.012; InpV61MinStop = 0.06; InpV61MaxStop = 0.18; InpV61FallStop = 0.12; InpPipSize = 0.001 }
  # Idea 4 (owner's priority, 8 Dec 2026): watch several M5 swing levels at once
  L1_REG  = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 1 }
  L3      = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3 }
  L5      = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 5 }
  E_L3    = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Levels = 3 }
  E_L5    = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Levels = 5 }
  EV_L3   = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61Levels = 3 }
  EV_L5   = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61Levels = 5 }
  E_L3_MP = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Levels = 3; InpMaxPositions = 3; InpAddMinR = 0 }
  # Higher-TF swing levels (owner 8 Dec 2026): M5 close breaking the last M15 / H1 swing
  HTF2     = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Htf = 2 }
  E_HTF1   = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Htf = 1 }
  E_HTF2   = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Htf = 2 }
  EV_HTF2  = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61Htf = 2 }
  E_L3HTF2 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Levels = 3; InpV61Htf = 2 }
  HCONF    = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61HtfConfirm = "true" }
  E_HCONF  = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61HtfConfirm = "true" }
  EV_HCONF = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61HtfConfirm = "true" }
  # Funnel fixes (8 Dec 2026): looser M1 trigger, H1-only direction, longer retest
  F_TRIG  = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Levels = 3; InpV61Htf = 2; InpV61Trigger = 1 }
  F_H1    = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Levels = 3; InpV61Htf = 2; InpV61H1Only = "true" }
  F_RET90 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Levels = 3; InpV61Htf = 2; InpV61RetestMin = 90; InpV61ExpiryMin = 240 }
  F_ALL   = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Levels = 3; InpV61Htf = 2; InpV61Trigger = 1; InpV61H1Only = "true"; InpV61RetestMin = 90; InpV61ExpiryMin = 240 }
  # SCALP (owner 8 Dec 2026): take-profit at most 300 pips; trades still close at the stop, the target or 16:55 NY
  SC150   = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpTPPips = 150 }
  SC150_E = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpTPPips = 150; InpV61VolMin = 1.0; InpV61LastHourUtc = 13 }
  SC200   = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpTPPips = 200 }
  SC200_E = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpTPPips = 200; InpV61VolMin = 1.0; InpV61LastHourUtc = 13 }
  SC250   = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpTPPips = 250 }
  SC250_E = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpTPPips = 250; InpV61VolMin = 1.0; InpV61LastHourUtc = 13 }
  SC300   = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpTPPips = 300 }
  SC300_E = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpTPPips = 300; InpV61VolMin = 1.0; InpV61LastHourUtc = 13 }
  SC3R300  = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61TargetR = 3; InpTPMaxPips = 300 }
  SC3R300_E= @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61TargetR = 3; InpTPMaxPips = 300; InpV61VolMin = 1.0; InpV61LastHourUtc = 13 }
  # 8 M1 confirmations (owner 8 Dec 2026): each alone, then any of the 8; left open and scalp (TP <= 300 pips)
  CF1 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Confirm = 1 }
  CF2 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Confirm = 2 }
  CF4 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Confirm = 4 }
  CF8 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Confirm = 8 }
  CF16 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Confirm = 16 }
  CF32 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Confirm = 32 }
  CF64 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Confirm = 64 }
  CF128 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Confirm = 128 }
  CF255 = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Confirm = 255 }
  SCF150 = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Confirm = 255; InpTPPips = 150 }
  SCF200 = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Confirm = 255; InpTPPips = 200 }
  SCF300 = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Confirm = 255; InpTPPips = 300 }
  SCF3R = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpV61Confirm = 255; InpV61TargetR = 3; InpTPMaxPips = 300 }
  # TP1-TP4 ladder (owner 8 Dec 2026): TP4 = 300 pips, 25% at each of TP1..TP3, rest at TP4
  LAD_A     = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpTPPips = 300; InpTPL1 = 75; InpTPL2 = 150; InpTPL3 = 225 }
  LAD_A_BE1 = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpTPPips = 300; InpTPL1 = 75; InpTPL2 = 150; InpTPL3 = 225; InpTPLBE = 1 }
  LAD_A_BE2 = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpTPPips = 300; InpTPL1 = 75; InpTPL2 = 150; InpTPL3 = 225; InpTPLBE = 2 }
  LAD_A_TR  = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpTPPips = 300; InpTPL1 = 75; InpTPL2 = 150; InpTPL3 = 225; InpTPLBE = 1; InpTPLTrail = "true" }
  LAD_B_BE2 = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpTPPips = 300; InpTPL1 = 50; InpTPL2 = 100; InpTPL3 = 200; InpTPLBE = 2 }
  LAD_B_TR  = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpTPPips = 300; InpTPL1 = 50; InpTPL2 = 100; InpTPL3 = 200; InpTPLBE = 1; InpTPLTrail = "true" }
  LAD_A255  = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpTPPips = 300; InpTPL1 = 75; InpTPL2 = 150; InpTPL3 = 225; InpTPLBE = 2; InpV61Confirm = 255 }
  # Best 4 confirmations (engulfing + CHOCH + star + momentum = 163)
  CF163    = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpLeaveOpen = "true"; InpV61Confirm = 163 }
  SC300_163= @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpTPPips = 300; InpV61Confirm = 163 }
  LAD_A163 = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61VolMin = 1.0; InpV61LastHourUtc = 13; InpTPPips = 300; InpV61Confirm = 163; InpTPL1 = 75; InpTPL2 = 150; InpTPL3 = 225; InpTPLBE = 2 }
  # Relaxed filter (owner 8 Dec 2026), best 4 confirmations, open and 300-pip scalp
  RX14_100   = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpLeaveOpen = "true"; InpV61LastHourUtc = 14; InpV61VolMin = 1.0 }
  RXS14_100  = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpTPPips = 300; InpV61LastHourUtc = 14; InpV61VolMin = 1.0 }
  RX14_95   = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpLeaveOpen = "true"; InpV61LastHourUtc = 14; InpV61VolMin = 0.95 }
  RXS14_95  = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpTPPips = 300; InpV61LastHourUtc = 14; InpV61VolMin = 0.95 }
  RX16_100   = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpLeaveOpen = "true"; InpV61LastHourUtc = 16; InpV61VolMin = 1.0 }
  RXS16_100  = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpTPPips = 300; InpV61LastHourUtc = 16; InpV61VolMin = 1.0 }
  RX16_95   = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpLeaveOpen = "true"; InpV61LastHourUtc = 16; InpV61VolMin = 0.95 }
  SP_H1_L_B = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpV61VolMin = 0.95; InpV61LastHourUtc = 24; InpV61MinStop = 10.0; InpV61MaxStop = 10.0; InpV61FallStop = 10.0; InpTPMaxPips = 300; InpV61H1Only = "true"; InpLyPips = 40; InpLyFirstFull = "true"; InpLyLayerFrac = 0.5; InpLyBEPips = 50; InpLyBEOnlyLayered = "true"; InpBasketTPPips = 50 }  # SCALP TEST ONLY (8 Dec 2026)
  SP_H1_L_T = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpV61VolMin = 0.95; InpV61LastHourUtc = 24; InpV61MinStop = 10.0; InpV61MaxStop = 10.0; InpV61FallStop = 10.0; InpTPMaxPips = 300; InpV61H1Only = "true"; InpLyPips = 40; InpLyFirstFull = "true"; InpLyLayerFrac = 0.5; InpLyBEPips = 50; InpLyBEOnlyLayered = "true"; InpTPPips = 300; InpTPL1 = 50; InpTPL2 = 100; InpTPL3 = 200; InpTPLBE = 2 }  # SCALP TEST ONLY (8 Dec 2026)
  SP_H1_N_B = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpV61VolMin = 0.95; InpV61LastHourUtc = 24; InpV61MinStop = 10.0; InpV61MaxStop = 10.0; InpV61FallStop = 10.0; InpTPMaxPips = 300; InpV61H1Only = "true"; InpBasketTPPips = 50 }  # SCALP TEST ONLY (8 Dec 2026)
  SP_H1_N_T = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpV61VolMin = 0.95; InpV61LastHourUtc = 24; InpV61MinStop = 10.0; InpV61MaxStop = 10.0; InpV61FallStop = 10.0; InpTPMaxPips = 300; InpV61H1Only = "true"; InpTPPips = 300; InpTPL1 = 50; InpTPL2 = 100; InpTPL3 = 200; InpTPLBE = 2 }  # SCALP TEST ONLY (8 Dec 2026)
  SP_HM_L_B = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpV61VolMin = 0.95; InpV61LastHourUtc = 24; InpV61MinStop = 10.0; InpV61MaxStop = 10.0; InpV61FallStop = 10.0; InpTPMaxPips = 300; InpLyPips = 40; InpLyFirstFull = "true"; InpLyLayerFrac = 0.5; InpLyBEPips = 50; InpLyBEOnlyLayered = "true"; InpBasketTPPips = 50 }  # SCALP TEST ONLY (8 Dec 2026)
  SP_HM_L_T = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpV61VolMin = 0.95; InpV61LastHourUtc = 24; InpV61MinStop = 10.0; InpV61MaxStop = 10.0; InpV61FallStop = 10.0; InpTPMaxPips = 300; InpLyPips = 40; InpLyFirstFull = "true"; InpLyLayerFrac = 0.5; InpLyBEPips = 50; InpLyBEOnlyLayered = "true"; InpTPPips = 300; InpTPL1 = 50; InpTPL2 = 100; InpTPL3 = 200; InpTPLBE = 2 }  # SCALP TEST ONLY (8 Dec 2026)
  SP_HM_N_B = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpV61VolMin = 0.95; InpV61LastHourUtc = 24; InpV61MinStop = 10.0; InpV61MaxStop = 10.0; InpV61FallStop = 10.0; InpTPMaxPips = 300; InpBasketTPPips = 50 }  # SCALP TEST ONLY (8 Dec 2026)
  SP_HM_N_T = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpV61VolMin = 0.95; InpV61LastHourUtc = 24; InpV61MinStop = 10.0; InpV61MaxStop = 10.0; InpV61FallStop = 10.0; InpTPMaxPips = 300; InpTPPips = 300; InpTPL1 = 50; InpTPL2 = 100; InpTPL3 = 200; InpTPLBE = 2 }  # SCALP TEST ONLY (8 Dec 2026)
  RXS16_95  = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpTPPips = 300; InpV61LastHourUtc = 16; InpV61VolMin = 0.95 }
  RX24_100   = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpLeaveOpen = "true"; InpV61LastHourUtc = 24; InpV61VolMin = 1.0 }
  RXS24_100  = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpTPPips = 300; InpV61LastHourUtc = 24; InpV61VolMin = 1.0 }
  RX24_95   = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpLeaveOpen = "true"; InpV61LastHourUtc = 24; InpV61VolMin = 0.95 }
  RXS24_95  = @{ InpV61 = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61Levels = 3; InpV61Htf = 2; InpV61Confirm = 163; InpTPPips = 300; InpV61LastHourUtc = 24; InpV61VolMin = 0.95 }
  V61E_V = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpV61VolMin = 1.0 }
  LYF_F_BE50LO = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpLyPips = 40; InpLyFirstFull = "true"; InpLyLayerFrac = 1.0; InpLyBEPips = 50; InpLyBEOnlyLayered = "true" }
  LYF_H_NOBE   = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpLyPips = 40; InpLyFirstFull = "true"; InpLyLayerFrac = 0.5 }
  LYF_H_BE50NC = @{ InpV61 = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25; InpMaxTradesDay = 99; InpNoLossLock = "true"; InpLyPips = 40; InpLyFirstFull = "true"; InpLyLayerFrac = 0.5; InpLyBEPips = 50; InpLyCut = "false" }
  # round 2 (train first): handover queued tests + Brad Goh killzones on the best candidates
  V61_KZ   = @{ InpV61 = "true"; InpKillzonesOnly = "true" }
  V61_ST   = @{ InpV61 = "true"; InpV61Strict = "true" }
  V61_ST_KZ= @{ InpV61 = "true"; InpV61Strict = "true"; InpKillzonesOnly = "true" }
  V61_2R   = @{ InpV61 = "true"; InpV61TargetR = 2.0 }
  CAL_KZ   = @{ InpCAL = "true"; InpKillzonesOnly = "true" }
  ORB_KZ   = @{ InpORB = "true"; InpKillzonesOnly = "true" }
  SB_ALL   = @{ InpSB = "true"; InpSbBias = "false" }
  ALL_KZ   = @{ InpCAL = "true"; InpV61 = "true"; InpORB = "true"; InpSB = "true"; InpKillzonesOnly = "true" }
}
foreach ($k in $Extra.Keys) { $runs[$k] = $Extra[$k] }
if ($Only.Count -gt 0) { foreach ($k in @($runs.Keys)) { if ($Only -notcontains $k) { $runs.Remove($k) } } }
$per = @(
  @{ name = $TrainLabel; from = $TrainFrom; to = $TrainTo; model = $TrainModel },
  @{ name = "holdout"; from = $HoldFrom; to = $HoldTo; model = $HoldModel }
) | Where-Object { $Periods -contains $_.name -or ($_.name -eq $TrainLabel -and $Periods -contains "train") }

foreach ($p in $per) {
  foreach ($r in $runs.Keys) {
    $sym = $Symbol -replace "\W", ""
    $name = if ($Symbol -eq "XAUUSD.m") { "core_${r}_$($p.name)" } else { "core_${sym}_${r}_$($p.name)" }
    $inputs = @{}; foreach ($k in $off.Keys) { $inputs[$k] = $off[$k] }; foreach ($k in $runs[$r].Keys) { $inputs[$k] = $runs[$r][$k] }
    $before = Get-Date
    & (Join-Path $PSScriptRoot "run-backtest.ps1") -Name $name -Expert "RYTHMX_Core" -Symbol $Symbol -From $p.from -To $p.to -Model $p.model -Inputs $inputs | Out-Host
    $log = Get-ChildItem $agentLogs -Filter *.log | Sort-Object LastWriteTime | Select-Object -Last 1
    $lines = Get-Content $log.FullName -Encoding Unicode
    $check = ($lines | Select-String "RYTHMX 5.8 check" | Select-Object -Last 1).Line
    $strat = ($lines | Select-String "RYTHMX strategy" | Select-Object -Last 1).Line
    $summ  = ($lines | Select-String "RYTHMX summary" | Select-Object -Last 1).Line
    $sig = [regex]::Match("$strat", "signals=(\d+)").Groups[1].Value
    $blk = [regex]::Match("$strat", "blocked=(\d+)").Groups[1].Value
    $trades = [int]([regex]::Match("$summ", "closed trades=(\d+)").Groups[1].Value)
    $wins   = [int]([regex]::Match("$summ", "wins=(\d+)").Groups[1].Value)
    $avgR   = [regex]::Match("$summ", "avg net R=(-?[\d.]+)").Groups[1].Value
    $pf     = [regex]::Match("$check", "PF=(-?[\d.]+)").Groups[1].Value
    $dd     = [regex]::Match("$check", "DD=(-?[\d.]+)").Groups[1].Value
    $verdict = if ("$check" -match "=> PASS") { "PASS" } else { "FAIL" }
    $wr = if ($trades -gt 0) { [math]::Round(100 * $wins / $trades, 1) } else { "" }
    "$Symbol,$r,$($p.name),$($p.model),$sig,$blk,$trades,$wins,$wr,$avgR,$pf,$dd,$verdict" | Add-Content $csv
    if (Test-Path "$common\RYTHMX_Core_log.csv") { Copy-Item "$common\RYTHMX_Core_log.csv" (Join-Path $out "corelog_$name.csv") -Force }
    "{0}: signals={1} trades={2} wins={3} avgR={4} PF={5} DD={6} {7} ({8:n1} min)" -f $name, $sig, $trades, $wins, $avgR, $pf, $dd, $verdict, ((Get-Date) - $before).TotalMinutes
  }
}
"ALL DONE"
