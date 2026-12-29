# Removes the `fireworks` command and its PATH entry.
#   irm https://raw.githubusercontent.com/pokjuk/fireworks/main/uninstall.ps1 | iex
& {
  $ErrorActionPreference = 'Stop'
  $dir = Join-Path $HOME '.fireworks'
  foreach ($f in 'fireworks-show.ps1', 'fireworks.cmd') {
    $p = Join-Path $dir $f
    if (Test-Path $p) { Remove-Item $p }
  }
  # remove the folder only if nothing else is in it
  if ((Test-Path $dir) -and -not (Get-ChildItem $dir -Force)) { Remove-Item $dir }

  $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
  $path = [string]$key.GetValue('Path', '', 'DoNotExpandEnvironmentNames')
  if (($path -split ';') -contains $dir) {
    $key.SetValue('Path', (($path -split ';' | Where-Object { $_ -ne $dir }) -join ';'), 'ExpandString')
    [Environment]::SetEnvironmentVariable('FIREWORKS_REFRESH', $null, 'User')
  }
  $key.Close()
  $env:Path = ($env:Path -split ';' | Where-Object { $_ -ne $dir }) -join ';'
  Write-Host 'fireworks removed.' -ForegroundColor Green
}
