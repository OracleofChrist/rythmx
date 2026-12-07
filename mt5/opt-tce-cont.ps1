# Optimise the owner's scalper (7 Dec 2026): TCE scalper V6.1 (~1 trade/day) + continuation ADD-ONS.
# Fixed: gold, $10 stop, trades left open (stop or 16:55 NY), 0.25% risk, add-ons only when every open trade
# is in profit, total risk under the 1% cap. Grid on training only; the label decides the period.
param([string] $From = "2025.01.01", [string] $To = "2026.06.30", [string] $Label = "train", [string[]] $Only = @())
$base = @{ InpV61 = "true"; InpCONT = "true"; InpContAddOnly = "true"; InpLeaveOpen = "true"; InpRiskPctLower = 0.25;
           InpMaxTradesDay = 99; InpNoLossLock = "true" }
$grid = @{}
foreach ($m in 2, 3, 4) { foreach ($a in 0.25, 0.5, 1.0) { foreach ($x in 1.5, 2.0, 3.0) {
  $n = "OPT_P${m}_A$($a*100)_X$($x*10)"; $h = @{}; foreach ($k in $base.Keys) { $h[$k] = $base[$k] }
  $h.InpMaxPositions = $m; $h.InpAddMinR = $a; $h.InpExStretch = $x; $grid[$n] = $h } } }
if ($Only.Count -gt 0) { $keep = @{}; foreach ($k in $Only) { $keep[$k] = $grid[$k] }; $grid = $keep }
& (Join-Path $PSScriptRoot "run-core.ps1") -Periods train -TrainFrom $From -TrainTo $To -TrainLabel $Label -Extra $grid -Only @($grid.Keys)
