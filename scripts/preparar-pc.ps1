<#
  Prepara este PC para compilar os testes e instalar o app no iPhone.
  Pode ser executado quantas vezes quiser: só instala o que estiver faltando.

  Uso:  powershell -ExecutionPolicy Bypass -File scripts\preparar-pc.ps1
        powershell -ExecutionPolicy Bypass -File scripts\preparar-pc.ps1 -SoConferir
#>
param(
    [switch]$SoConferir,
    [switch]$Elevado
)

$ErrorActionPreference = 'Stop'
$pastaLog = Join-Path $env:LOCALAPPDATA 'app-financas'
New-Item -ItemType Directory -Force $pastaLog | Out-Null
$log = Join-Path $pastaLog 'preparar-pc.log'

function Write-Passo([string]$texto) {
    Write-Host $texto
    Add-Content -Path $log -Value ("{0:HH:mm:ss} {1}" -f (Get-Date), $texto) -Encoding utf8
}

function Get-ProgramaInstalado([string]$padrao) {
    $chaves = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
              'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
              'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    Get-ItemProperty $chaves -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -match $padrao } | Select-Object -First 1
}

function Update-CaminhoSessao {
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' +
                [Environment]::GetEnvironmentVariable('Path', 'User')
}

function Install-PeloWinget([string]$id, [string[]]$extras = @()) {
    Write-Passo "Instalando $id..."
    & winget install --id $id -e --source winget --silent --accept-package-agreements `
        --accept-source-agreements --disable-interactivity @extras | Out-Host
    $codigo = $LASTEXITCODE
    # -1978335189 = já instalado e sem atualização; 3010 = pede reinício
    if ($codigo -notin 0, -1978335189, 3010) {
        Write-Passo "FALHOU: $id (código $codigo)"
    } else {
        Write-Passo "OK: $id"
    }
}

function Test-ComponentesVisualStudio {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (-not (Test-Path $vswhere)) { return $false }
    $achou = & $vswhere -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    $sdk = Test-Path (Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\Include\*\um\Windows.h')
    return ([bool]$achou -and $sdk)
}

function Get-Sideloadly {
    $item = Get-ProgramaInstalado '^Sideloadly'
    $locais = @(
        (Join-Path $env:LOCALAPPDATA 'Sideloadly\sideloadly.exe'),
        (Join-Path $env:ProgramFiles 'Sideloadly\sideloadly.exe')
    )
    $exe = $locais | Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($exe) { return $exe }
    if ($item) { return $item.DisplayName }
    return $null
}

function Get-Pendencias {
    Update-CaminhoSessao
    $faltam = @()
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { $faltam += 'git' }
    if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { $faltam += 'gh' }
    if (-not (Test-ComponentesVisualStudio)) { $faltam += 'visualstudio' }
    if (-not (Get-Command swift -ErrorAction SilentlyContinue)) { $faltam += 'swift' }
    if (-not (Get-ProgramaInstalado '^iTunes$')) { $faltam += 'itunes' }
    if (-not (Get-Service 'Apple Mobile Device Service' -ErrorAction SilentlyContinue)) { $faltam += 'servicoapple' }
    if (-not (Get-ProgramaInstalado '^iCloud')) { $faltam += 'icloud' }
    if (-not (Get-Sideloadly)) { $faltam += 'sideloadly' }
    return $faltam
}

function Install-Sideloadly {
    # Somente do site oficial. Antes de abrir, passamos o antivírus.
    $url = 'https://sideloadly.io/SideloadlySetup64.exe'
    $destino = Join-Path $pastaLog 'SideloadlySetup64.exe'
    Write-Passo "Baixando o Sideloadly de $url..."
    $ProgressPreference = 'SilentlyContinue'
    Invoke-WebRequest -Uri $url -OutFile $destino -UseBasicParsing
    # O Sideloadly não assina o instalador. Por isso ele só é aberto depois de o Windows Defender aprovar.
    Write-Passo ("SHA256: " + (Get-FileHash $destino).Hash)
    $defender = Get-ChildItem "$env:ProgramData\Microsoft\Windows Defender\Platform\*\MpCmdRun.exe" -ErrorAction SilentlyContinue |
        Sort-Object FullName | Select-Object -Last 1
    if (-not $defender) {
        Write-Passo "PAROU: não encontrei o Windows Defender para analisar o instalador. Analise com seu antivírus e abra: $destino"
        return
    }
    & $defender.FullName -Scan -ScanType 3 -File $destino -DisableRemediation | Out-Host
    if ($LASTEXITCODE -ne 0) {
        Write-Passo "PAROU: o Windows Defender não aprovou o instalador. Nada foi executado. Arquivo: $destino"
        return
    }
    Write-Passo 'Windows Defender: nenhuma ameaça encontrada.'
    $p = Start-Process $destino -ArgumentList '/S' -PassThru
    if (-not $p.WaitForExit(240000)) { Write-Passo 'O instalador do Sideloadly ainda está aberto: conclua pela janela dele.' }
    else { Write-Passo "Instalador do Sideloadly terminou (código $($p.ExitCode))." }
}

# ---------- 1. Versões da Microsoft Store ----------
$iTunesLoja = Get-AppxPackage -Name 'AppleInc.iTunes' -ErrorAction SilentlyContinue
$iCloudLoja = Get-AppxPackage -Name 'AppleInc.iCloud' -ErrorAction SilentlyContinue
if ($iCloudLoja) {
    Write-Passo 'ATENÇÃO: o iCloud da Microsoft Store está instalado. Ele NÃO será removido automaticamente,'
    Write-Passo 'porque pode haver arquivos sincronizando. Confira a sincronização e remova-o você mesmo.'
}

# ---------- 2. Instalação ----------
$faltam = @(Get-Pendencias)
if ($iCloudLoja) { $faltam = @($faltam | Where-Object { $_ -ne 'icloud' }) }

if (-not $SoConferir -and $faltam.Count -gt 0) {
    Write-Passo ("Falta instalar: " + ($faltam -join ', '))
    $admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)

    # Itens por usuário: não precisam de administrador.
    if (-not $Elevado) {
        if ($iTunesLoja -and $faltam -contains 'itunes') {
            Write-Passo 'Removendo o iTunes da Microsoft Store (o Sideloadly precisa da versão comum)...'
            $iTunesLoja | Remove-AppxPackage
        }
        $doSistema = @($faltam | Where-Object { $_ -in 'git', 'gh', 'visualstudio', 'itunes', 'servicoapple', 'icloud' })
        if ($doSistema.Count -gt 0 -and -not $admin) {
            Write-Passo 'O Windows vai pedir permissão de administrador uma vez. Clique em Sim.'
            try {
                Start-Process powershell.exe -Verb RunAs -Wait -ArgumentList @(
                    '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Elevado')
            } catch {
                Write-Passo 'A permissão de administrador não foi concedida. Execute o script de novo e clique em Sim.'
            }
        }
    }

    if ($admin -or $Elevado) {
        if ($faltam -contains 'git') { Install-PeloWinget 'Git.Git' }
        if ($faltam -contains 'gh') { Install-PeloWinget 'GitHub.cli' }
        if ($faltam -contains 'visualstudio') {
            Install-PeloWinget 'Microsoft.VisualStudio.2022.BuildTools' @('--override',
                '--quiet --wait --norestart --add Microsoft.VisualStudio.Component.VC.Tools.x86.x64 --add Microsoft.VisualStudio.Component.Windows11SDK.26100')
        }
        if ($faltam -contains 'itunes') { Install-PeloWinget 'Apple.iTunes' }
        if ($faltam -contains 'servicoapple') { Install-PeloWinget 'Apple.AppleMobileDeviceSupport' }
        if ($faltam -contains 'icloud') { Install-PeloWinget 'Apple.iCloud' }
    }

    if (-not $Elevado) {
        if ($faltam -contains 'swift') { Install-PeloWinget 'Swift.Toolchain' }
        if ($faltam -contains 'sideloadly') { Install-Sideloadly }
    }
}

if ($Elevado) { exit 0 }

# ---------- 3. Conferência ----------
Update-CaminhoSessao
Write-Passo ''
Write-Passo '=== Conferência ==='
$ordem = [ordered]@{
    'Git'        = { (& git --version) }
    'GitHub CLI' = { (& gh --version | Select-Object -First 1) }
    'Swift'      = { (& cmd /c 'swift --version 2>nul' | Select-Object -First 1) }
    'VS (C++)'   = { if (Test-ComponentesVisualStudio) { 'componentes presentes' } }
    'iTunes'     = { (Get-ProgramaInstalado '^iTunes$').DisplayVersion }
    'iCloud'     = { (Get-ProgramaInstalado '^iCloud').DisplayVersion }
    'Sideloadly' = { Get-Sideloadly }
    'Apple Mobile Device' = {
        $s = Get-Service 'Apple Mobile Device Service' -ErrorAction SilentlyContinue
        if ($s) { [string]$s.Status }
    }
}
foreach ($nome in $ordem.Keys) {
    $valor = $null
    try { $valor = & $ordem[$nome] } catch { $valor = $null }
    if (-not $valor) { $valor = 'FALTANDO' }
    Write-Passo ("{0,-22} {1}" -f $nome, $valor)
}

$reiniciar = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or
             (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
if ($reiniciar) { Write-Passo 'O Windows tem um reinício pendente. Reinicie quando puder (o script não reinicia sozinho).' }
else { Write-Passo 'Não é preciso reiniciar o PC.' }
Write-Passo "Registro completo: $log"
