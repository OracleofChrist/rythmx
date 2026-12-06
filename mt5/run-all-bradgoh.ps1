# Runs every Brad Goh test version (V1-V5 x Intraday/Scalper) on a training period, then on the holdout.
# Writes one line per run to mt5/results/bradgoh-results.csv. Backtest only.
param(
  [string] $TrainFrom = "2025.01.01", [string] $TrainTo = "2026.06.30", [int] $TrainModel = 1,   # 1 = 1-minute OHLC (fast screening)
  [string] $HoldFrom  = "2026.07.01", [string] $HoldTo  = "2026.11.30", [int] $HoldModel  = 4,   # 4 = real ticks
  [string[]] $Only = @()   # e.g. -Only V6,V7
)
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$agentLogs = "$env:APPDATA\MetaQuotes\Tester\D0E8209F77C8CF37AD8BF550E51FF075\Agent-127.0.0.1-3000\logs"
$common = "$env:APPDATA\MetaQuotes\Terminal\Common\Files"
$out = Join-Path $root "mt5\results"; New-Item -ItemType Directory -Force $out | Out-Null
$csv = Join-Path $out "bradgoh-results.csv"
if (-not (Test-Path $csv)) { "version,style,period,model,trades,wins,win_rate_pct,avg_net_R,profit_factor,max_dd_pct,check_5_8" | Set-Content $csv }

$versions = [ordered]@{
  V1 = @{}
  V2 = @{ InpConfirm = 1 }
  V3 = @{ InpEntryMode = 1 }
  V4 = @{ InpStopVariant = 1 }
  V5 = @{ InpExtremeOnly = "true" }
  # V6+: rules found in Brad Goh's YouTube lessons (docs/strategies/brad-goh-youtube-check.md)
  V6 = @{ InpStopVariant = 1; InpPremDisc = "true"; InpLondonOnly = "true"; InpBiasAgree = "true"; InpFixedTarget = "true"; InpFixedR = 2.0 }
  V7 = @{ InpStopVariant = 1; InpPremDisc = "true"; InpLondonOnly = "true"; InpBiasAgree = "true"; InpMinRR = 2.0 }
  V8 = @{ InpStopVariant = 1; InpPremDisc = "true"; InpBiasAgree = "true"; InpFixedTarget = "true"; InpFixedR = 2.0 }
  V9 = @{ InpPremDisc = "true"; InpLondonOnly = "true"; InpBiasAgree = "true"; InpFixedTarget = "true"; InpFixedR = 2.0 }
  # V10+: Brad's zone rules (supply/demand base, used only at a 50% fill, no 24-bar expiry)
  V10 = @{ InpBradZones = "true"; InpZoneMaxAgeBars = 0; InpStopVariant = 1; InpPremDisc = "true"; InpBiasAgree = "true"; InpFixedTarget = "true"; InpFixedR = 2.0 }
  V11 = @{ InpBradZones = "true"; InpZoneMaxAgeBars = 0; InpStopVariant = 1; InpPremDisc = "true"; InpBiasAgree = "true"; InpFixedTarget = "true"; InpFixedR = 2.0; InpLondonOnly = "true" }
  V12 = @{ InpBradZones = "true"; InpZoneMaxAgeBars = 96; InpStopVariant = 1; InpPremDisc = "true"; InpBiasAgree = "true"; InpFixedTarget = "true"; InpFixedR = 2.0 }
  V13 = @{ InpBradZones = "true"; InpZoneMaxAgeBars = 0 }
  # V14+: wider stop buffer (76% of trades hit the full stop; median stop was only ~4 price units on gold)
  V14 = @{ InpStopAtrMult = 0.5 }
  V15 = @{ InpStopAtrMult = 1.0 }
  V16 = @{ InpBradZones = "true"; InpZoneMaxAgeBars = 0; InpStopAtrMult = 1.0 }
  V17 = @{ InpStopAtrMult = 1.0; InpFixedTarget = "true"; InpFixedR = 1.5 }
  # V18+: owner's trade management: TP1 = 1R closes 50%, rest to TP2; breakeven after 50 pips; a layer every 40 pips
  #       against the trade until the stop. Gold: 1 pip = 0.10. All layers together risk the Rulebook 0.5% (split).
  V18 = @{ InpManage = "true" }
  V19 = @{ InpManage = "true"; InpStopAtrMult = 1.0; InpFixedTarget = "true"; InpFixedR = 2.0 }
  V20 = @{ InpManage = "true"; InpStopAtrMult = 1.0 }
}
if ($Only.Count -gt 0) { foreach ($k in @($versions.Keys)) { if ($Only -notcontains $k) { $versions.Remove($k) } } }
$styles = [ordered]@{ intraday = 0; scalper = 1 }
$periods = @(
  @{ name = "train"; from = $TrainFrom; to = $TrainTo; model = $TrainModel },
  @{ name = "holdout"; from = $HoldFrom; to = $HoldTo; model = $HoldModel }
)

foreach ($p in $periods) {
  foreach ($v in $versions.Keys) {
    foreach ($s in $styles.Keys) {
      $name = "${v}_${s}_$($p.name)"
      $inputs = @{ InpStyle = $styles[$s] } + $versions[$v]
      $before = Get-Date
      & (Join-Path $PSScriptRoot "run-backtest.ps1") -Name $name -From $p.from -To $p.to -Model $p.model -Inputs $inputs | Out-Host
      $log = Get-ChildItem $agentLogs -Filter *.log | Sort-Object LastWriteTime | Select-Object -Last 1
      $lines = Get-Content $log.FullName -Encoding Unicode
      $check = ($lines | Select-String "RYTHMX 5.8 check" | Select-Object -Last 1).Line
      $summ  = ($lines | Select-String "RYTHMX summary"   | Select-Object -Last 1).Line
      $trades = [int]([regex]::Match($summ, "closed trades=(\d+)").Groups[1].Value)
      $wins   = [int]([regex]::Match($summ, "wins=(\d+)").Groups[1].Value)
      $avgR   = [regex]::Match($summ, "avg net R=(-?[\d.]+)").Groups[1].Value
      $pf     = [regex]::Match($check, "PF=(-?[\d.]+)").Groups[1].Value
      $dd     = [regex]::Match($check, "DD=(-?[\d.]+)").Groups[1].Value
      $verdict = if ($check -match "=> PASS") { "PASS" } else { "FAIL" }
      $wr = if ($trades -gt 0) { [math]::Round(100 * $wins / $trades, 1) } else { "" }
      "$v,$s,$($p.name),$($p.model),$trades,$wins,$wr,$avgR,$pf,$dd,$verdict" | Add-Content $csv
      if (Test-Path "$common\RYTHMX_BradGoh_log.csv") { Copy-Item "$common\RYTHMX_BradGoh_log.csv" (Join-Path $out "log_$name.csv") -Force }
      "{0}: trades={1} wins={2} avgR={3} PF={4} DD={5} {6} ({7:n0} min)" -f $name, $trades, $wins, $avgR, $pf, $dd, $verdict, ((Get-Date) - $before).TotalMinutes
    }
  }
}
"ALL DONE"
