param([string]$Program = (Join-Path $PSScriptRoot '..\build\win\Weeks.exe'))
$ErrorActionPreference = 'Stop'
$os = Get-CimInstance Win32_OperatingSystem
$build = [int]$os.BuildNumber
if ($os.ProductType -ne 1) { $label = 'Windows Server' }
elseif ($build -ge 22000) { $label = 'Windows 11' }
elseif ($build -ge 10240) { $label = 'Windows 10' }
else { throw "Unsupported Windows build" }
$p = Start-Process -FilePath $Program -ArgumentList '--self-test' -PassThru
if (-not $p.WaitForExit(90000)) { $p.Kill(); throw "Test timed out on $label" }
$p.WaitForExit()
if ($p.ExitCode -ne 0) { throw "Test failed on $label ($($p.ExitCode))" }
Write-Output "PASS | $label | build $build | UI + isolated render only"
