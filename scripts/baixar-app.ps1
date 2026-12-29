<#
  Baixa o .ipa da última compilação aprovada para a pasta entrega\ e abre o Sideloadly.

  Uso:  powershell -ExecutionPolicy Bypass -File scripts\baixar-app.ps1
        ... -Fase fase-3     baixa o .ipa guardado de uma fase
        ... -Ramo widget     baixa a versão experimental com widget
        ... -SemAbrir        só baixa
#>
param([string]$Fase, [string]$Ramo = 'main', [switch]$SemAbrir)

$ErrorActionPreference = 'Stop'
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
$raiz = Split-Path $PSScriptRoot -Parent
$entrega = Join-Path $raiz 'entrega'
New-Item -ItemType Directory -Force $entrega | Out-Null

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { throw 'O GitHub CLI não está instalado. Rode antes scripts\preparar-pc.ps1.' }
Push-Location $raiz
try {
    if ($Fase) {
        $nome = "AppFinancas-$Fase.ipa"
        gh release download $Fase --pattern '*.ipa' --output (Join-Path $entrega $nome) --clobber
        if ($LASTEXITCODE -ne 0) { throw "Não encontrei o .ipa da $Fase. Veja as versões com: gh release list" }
    } else {
        $execucao = gh run list --workflow compilar.yml --branch $Ramo --status success --limit 1 --json databaseId --jq '.[0].databaseId'
        if (-not $execucao) { throw "Nenhuma compilação aprovada em '$Ramo'. Se nunca entrou no GitHub, rode: gh auth login" }
        $nome = if ($Ramo -eq 'main') { 'AppFinancas.ipa' } else { "AppFinancas-$Ramo.ipa" }
        $temp = Join-Path ([IO.Path]::GetTempPath()) "app-financas-$execucao-$PID"
        gh run download $execucao --name AppFinancas-ipa --dir $temp
        if ($LASTEXITCODE -ne 0) { throw 'O download falhou. Confira a internet e tente de novo.' }
        Move-Item (Join-Path $temp 'AppFinancas.ipa') (Join-Path $entrega $nome) -Force
        Remove-Item $temp -Recurse -Force
    }
} finally { Pop-Location }

$arquivo = Join-Path $entrega $nome
Write-Host "Pronto: $arquivo"
if ($SemAbrir) { return }

Start-Process explorer.exe "/select,`"$arquivo`""
$sideloadly = @((Join-Path $env:LOCALAPPDATA 'Sideloadly\sideloadly.exe'), (Join-Path $env:ProgramFiles 'Sideloadly\sideloadly.exe')) |
    Where-Object { Test-Path $_ } | Select-Object -First 1
if ($sideloadly) { Start-Process $sideloadly; Write-Host 'Arraste o .ipa para o Sideloadly.' }
else { Write-Host 'Sideloadly não encontrado. Rode scripts\preparar-pc.ps1.' }
