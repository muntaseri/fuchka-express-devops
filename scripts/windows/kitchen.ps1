$ErrorActionPreference = 'Stop'

$retentionDays = 7
$tempRoot = Join-Path $env:TEMP 'FuchkaKitchen'
New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null

Write-Output 'Disk usage:'
Get-Volume |
  Where-Object { $_.DriveLetter -and $_.Size -gt 0 } |
  Select-Object DriveLetter, FileSystemLabel,
    @{Name = 'UsedPercent'; Expression = { [math]::Round((($_.Size - $_.SizeRemaining) / $_.Size) * 100, 1) }},
    SizeRemaining, Size |
  Format-Table -AutoSize |
  Out-String |
  Write-Output

Write-Output 'Running services:'
Get-Service |
  Where-Object Status -eq 'Running' |
  Select-Object -First 30 Name, DisplayName, Status |
  Format-Table -AutoSize |
  Out-String |
  Write-Output

$cutoff = (Get-Date).AddDays(-$retentionDays)
$oldFiles = Get-ChildItem -LiteralPath $tempRoot -File -Force |
  Where-Object LastWriteTime -lt $cutoff
$removed = @($oldFiles).Count
$oldFiles | Remove-Item -Force

Write-Output "Windows kitchen complete: removed $removed old file(s) from $tempRoot; retention=${retentionDays}d."
