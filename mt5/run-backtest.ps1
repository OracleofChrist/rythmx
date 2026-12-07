# Runs ONE Strategy Tester backtest of the RYTHMX Brad Goh EA from the command line.
# Backtest only: the EA refuses to run outside the tester. No live orders are ever placed.
# Example:
#   .\mt5\run-backtest.ps1 -Name v1_intraday_train -From 2026.08.01 -To 2026.09.30
#   .\mt5\run-backtest.ps1 -Name v2_intraday_train -From 2026.08.01 -To 2026.09.30 -Inputs @{ InpConfirm = 1 }
param(
  [Parameter(Mandatory)] [string] $Name,
  [Parameter(Mandatory)] [string] $From,   # yyyy.MM.dd
  [Parameter(Mandatory)] [string] $To,     # yyyy.MM.dd
  [string] $Symbol = "XAUUSD.m",
  [string] $Expert = "RYTHMX_BradGoh_Core",
  [hashtable] $Inputs = @{},
  [int] $Model = 4,          # 4 = every tick based on real ticks
  [int] $DelayMs = 100,
  [string] $Terminal = "C:\Program Files\MetaTrader 5\terminal64.exe",
  [string] $DataDir = "$env:APPDATA\MetaQuotes\Terminal\D0E8209F77C8CF37AD8BF550E51FF075"
)
$ErrorActionPreference = "Stop"
if (Get-Process terminal64 -ErrorAction SilentlyContinue) { throw "Close MetaTrader 5 first (one tester run at a time)." }

$set = Join-Path $DataDir "MQL5\Profiles\Tester\RYTHMX_$Name.set"
New-Item -ItemType Directory -Force (Split-Path $set) | Out-Null
$lines = foreach ($k in $Inputs.Keys) { "$k=$($Inputs[$k])" }
Set-Content -Path $set -Value ($lines -join "`r`n") -Encoding Unicode

$reportRel = "RYTHMX\$Name"
New-Item -ItemType Directory -Force (Join-Path $DataDir "RYTHMX") | Out-Null
$ini = Join-Path $env:TEMP "rythmx_$Name.ini"
@"
[Tester]
Expert=RYTHMX\$Expert.ex5
ExpertParameters=RYTHMX_$Name.set
Symbol=$Symbol
Period=M5
Model=$Model
ExecutionMode=$DelayMs
Optimization=0
FromDate=$From
ToDate=$To
ForwardMode=0
Deposit=10000
Currency=USD
Leverage=1:100
Report=$reportRel
ReplaceReport=1
ShutdownTerminal=1
Visual=0
"@ | Set-Content -Path $ini -Encoding Unicode

$start = Get-Date
Start-Process -FilePath $Terminal -ArgumentList "/config:`"$ini`"" -WindowStyle Minimized -Wait
"Finished in {0:n0} s. Report: {1}" -f ((Get-Date) - $start).TotalSeconds, (Join-Path $DataDir "$reportRel.htm")
