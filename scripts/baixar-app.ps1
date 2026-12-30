<#
  Baixa o .ipa da última compilação aprovada para a pasta entrega\ e abre o Sideloadly.
  Não precisa de login: o arquivo vem das Releases públicas do repositório.

  Uso:  powershell -ExecutionPolicy Bypass -File scripts\baixar-app.ps1
        ... -Fase fase-3     baixa o .ipa guardado de uma fase
        ... -Widget          baixa a versão experimental com widget
        ... -SemAbrir        só baixa
#>
param([string]$Fase, [switch]$Widget, [switch]$SemAbrir)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$entrega = Join-Path (Split-Path $PSScriptRoot -Parent) 'entrega'
New-Item -ItemType Directory -Force $entrega | Out-Null

$versao = if ($Fase) { $Fase } elseif ($Widget) { 'ultima-widget' } else { 'ultima' }
$nome = if ($versao -eq 'ultima') { 'AppFinancas.ipa' } else { "AppFinancas-$versao.ipa" }
$arquivo = Join-Path $entrega $nome
$parcial = "$arquivo.parcial"
$url = "https://github.com/Cm-Kauan/App-----Contas/releases/download/$versao/AppFinancas.ipa"

try { Invoke-WebRequest -Uri $url -OutFile $parcial -UseBasicParsing }
catch { throw "Não foi possível baixar '$versao'. Confira a internet e as versões em https://github.com/Cm-Kauan/App-----Contas/releases ($($_.Exception.Message))" }
Move-Item $parcial $arquivo -Force
Write-Host "Pronto: $arquivo"
if ($SemAbrir) { return }

Start-Process explorer.exe "/select,`"$arquivo`""
$sideloadly = @((Join-Path $env:LOCALAPPDATA 'Sideloadly\sideloadly.exe'), (Join-Path $env:ProgramFiles 'Sideloadly\sideloadly.exe')) |
    Where-Object { Test-Path $_ } | Select-Object -First 1
if ($sideloadly) { Start-Process $sideloadly -WorkingDirectory (Split-Path $sideloadly); Write-Host 'Arraste o .ipa para o Sideloadly.' }
else { Write-Host 'Sideloadly não encontrado. Rode scripts\preparar-pc.ps1.' }
