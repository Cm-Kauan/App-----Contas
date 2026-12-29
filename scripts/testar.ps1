# Roda os testes da logica no Windows. Uso: powershell -ExecutionPolicy Bypass -File scripts\testar.ps1
$env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
$sdk = [Environment]::GetEnvironmentVariable('SDKROOT','User')
if (-not $sdk) { $sdk = [Environment]::GetEnvironmentVariable('SDKROOT','Machine') }
if ($sdk) { $env:SDKROOT = $sdk }
swift test --package-path (Join-Path $PSScriptRoot '..\FinancasCore') @args
exit $LASTEXITCODE
