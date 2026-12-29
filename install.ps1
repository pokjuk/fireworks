# Installs the `fireworks` command for the current user (no admin rights needed).
#   irm https://raw.githubusercontent.com/pokjuk/fireworks/main/install.ps1 | iex
& {
  $ErrorActionPreference = 'Stop'
  $ProgressPreference = 'SilentlyContinue'
  $base = 'https://raw.githubusercontent.com/pokjuk/fireworks/main'
  if ($env:FIREWORKS_BASE) { $base = $env:FIREWORKS_BASE }   # for testing or forks
  $dir = Join-Path $HOME '.fireworks'

  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
  New-Item -ItemType Directory -Force $dir | Out-Null
  foreach ($f in 'fireworks-show.ps1', 'fireworks.cmd') {
    Invoke-WebRequest "$base/$f" -OutFile (Join-Path $dir $f) -UseBasicParsing
  }

  # Append to the user PATH, leaving existing entries (and %VARS% in them) as they are
  $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
  $path = [string]$key.GetValue('Path', '', 'DoNotExpandEnvironmentNames')
  if (($path -split ';') -notcontains $dir) {
    $new = $dir
    if ($path) { $new = $path.TrimEnd(';') + ';' + $dir }
    $key.SetValue('Path', $new, 'ExpandString')
    # setting any variable this way tells Windows that the environment changed
    [Environment]::SetEnvironmentVariable('FIREWORKS_REFRESH', $null, 'User')
  }
  $key.Close()
  if (($env:Path -split ';') -notcontains $dir) { $env:Path += ";$dir" }

  Write-Host "Installed to $dir. Type: fireworks" -ForegroundColor Green
}
