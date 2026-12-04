<#
.SYNOPSIS
  Levanta la app web de demo con un solo comando: servidor de datos (mock BFF) + app Flutter.

.DESCRIPTION
  1. Arranca el mock BFF con datos de demo en el puerto 8787 (ventana minimizada).
  2. Arranca la app web en el puerto 8080 en esta terminal (la primera compilacion tarda 2-3 min).
  3. Al terminar (q o Ctrl+C) detiene tambien el mock, para no dejar procesos huerfanos.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tool\preview\run_web.ps1

  Despues abre http://localhost:8080 (o http://127.0.0.1:8080).

  Con la app corriendo: r = recarga rapida, R = reinicio completo, q = salir.
#>
param(
  [int]$MockPort = 8787,
  [int]$WebPort = 8080,
  [string]$FlutterBin = 'C:\Users\empr16\tools\flutter\bin'
)

$ErrorActionPreference = 'Stop'

# Raiz del repo = dos carpetas por encima de este archivo (tool/preview).
$repo = Resolve-Path (Join-Path $PSScriptRoot '..\..')
Set-Location $repo
$env:Path = "$FlutterBin;" + $env:Path

foreach ($port in @($MockPort, $WebPort)) {
  $busy = Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue
  if ($busy) {
    $pids = ($busy | Select-Object -ExpandProperty OwningProcess -Unique) -join ', '
    Write-Host "El puerto $port ya esta en uso (PID $pids)." -ForegroundColor Red
    Write-Host "Detenlo con: Stop-Process -Id <PID>   (o usa -MockPort / -WebPort con otro numero)"
    exit 1
  }
}

Write-Host "1/2 Arrancando servidor de datos de demo en el puerto $MockPort ..." -ForegroundColor Cyan
$mock = Start-Process -FilePath (Join-Path $FlutterBin 'dart.bat') `
  -ArgumentList @('run', 'tool/mock_bff/main.dart', "$MockPort", '--demo') `
  -WorkingDirectory $repo -WindowStyle Minimized -PassThru

try {
  Write-Host "2/2 Compilando y sirviendo la app web en el puerto $WebPort (2-3 min la primera vez) ..." -ForegroundColor Cyan
  Write-Host "    Cuando veas 'is being served', abre http://localhost:$WebPort" -ForegroundColor Cyan
  flutter run -d web-server --web-hostname localhost --web-port $WebPort -t tool/preview/main.dart
}
finally {
  Write-Host 'Deteniendo el servidor de datos ...' -ForegroundColor Cyan
  if ($mock -and -not $mock.HasExited) {
    # /T mata tambien los procesos hijos (dart.bat lanza dart.exe).
    taskkill /PID $mock.Id /T /F | Out-Null
  }
}
