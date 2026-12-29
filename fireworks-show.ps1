# Terminal fireworks, drawn in place: text already on screen stays. Press any key (or Ctrl+C) to stop.
# -Countdown 0 skips the countdown; -Seconds is the length of the fireworks after it.
param([double]$Seconds = 60, [int]$Countdown = 10)

$esc = [char]27
$block = [string][char]0x2588
$rand = New-Object System.Random
$year = (Get-Date).AddDays(60).Year

# 5x5 font, one string per row
$font = @{
  'H' = '#...#','#...#','#####','#...#','#...#'
  'A' = '.###.','#...#','#####','#...#','#...#'
  'P' = '####.','#...#','####.','#....','#....'
  'Y' = '#...#','.#.#.','..#..','..#..','..#..'
  'N' = '#...#','##..#','#.#.#','#..##','#...#'
  'E' = '#####','#....','####.','#....','#####'
  'W' = '#...#','#...#','#.#.#','##.##','#...#'
  'R' = '####.','#...#','####.','#..#.','#...#'
  '0' = '.###.','#...#','#...#','#...#','.###.'
  '1' = '..#..','.##..','..#..','..#..','.###.'
  '2' = '####.','....#','.###.','#....','#####'
  '3' = '####.','....#','.###.','....#','####.'
  '4' = '#..#.','#..#.','#####','...#.','...#.'
  '5' = '#####','#....','####.','....#','####.'
  '6' = '.###.','#....','####.','#...#','.###.'
  '7' = '#####','....#','...#.','..#..','..#..'
  '8' = '.###.','#...#','.###.','#...#','.###.'
  '9' = '.###.','#...#','.####','....#','.###.'
}

# start -> end of a spark (256-color codes, readable on light and dark backgrounds)
$palettes = @(
  @(203,203,196,196,160,124,88), @(214,214,208,208,172,136,94),
  @(45,39,39,33,33,26,25),       @(77,41,41,35,35,29,28),
  @(213,207,201,201,164,127,90), @(209,209,202,202,166,130,94),
  @(141,135,99,99,63,62,61)
)
$rainbow = 196,202,208,214,178,142,106,70,35,37,38,39,33,63,99,135,171,207,201,199,198,197

function Get-TermSize {
  $w = 0; $h = 0
  try { $w = [Console]::WindowWidth; $h = [Console]::WindowHeight } catch {}
  if ($w -lt 10 -or $h -lt 5) { $w = 100; $h = 30 }
  return $w, $h
}

# Pixels of the greeting: x, y, order (letter index, used for the reveal)
function Get-TextPixels([int]$w, [int]$h) {
  $layouts = @(
    @('HAPPY NEW YEAR', "$year"),
    @('HAPPY', 'NEW YEAR', "$year"),
    @('HAPPY', 'NEW', 'YEAR'),
    @('HAPPY NEW YEAR')
  )
  $lines = $null
  foreach ($l in $layouts) {
    $maxLen = ($l | Measure-Object -Property Length -Maximum).Maximum
    if (($maxLen * 6 - 1) -le ($w - 2) -and ($l.Count * 7 - 2) -le ($h - 2)) { $lines = $l; break }
  }
  $px = New-Object System.Collections.ArrayList
  if ($null -eq $lines) {
    $s = "HAPPY NEW YEAR $year"
    $x0 = [Math]::Max(0, [int](($w - $s.Length) / 2))
    for ($i = 0; $i -lt $s.Length -and ($x0 + $i) -lt $w; $i++) {
      if ($s[$i] -ne ' ') { [void]$px.Add(@(($x0 + $i), 0, $i, [string]$s[$i])) }
    }
    return ,$px
  }
  $y0 = 0
  $order = 0
  foreach ($line in $lines) {
    $x0 = [int](($w - ($line.Length * 6 - 1)) / 2)
    for ($i = 0; $i -lt $line.Length; $i++) {
      $g = $font[[string]$line[$i]]
      if ($g) {
        for ($r = 0; $r -lt 5; $r++) { for ($c = 0; $c -lt 5; $c++) {
          if ($g[$r][$c] -eq '#') { [void]$px.Add(@(($x0 + $i * 6 + $c), ($y0 + $r), $order, $block)) }
        } }
        $order++
      }
    }
    $y0 += 7
  }
  return ,$px
}

# Measure the screen, make room for the greeting below the cursor, and note which
# cells already hold text so that nothing is ever drawn over them.
function Initialize-Stage {
  $script:W, $script:H = Get-TermSize
  $script:text = Get-TextPixels $W $H
  $height = 1
  foreach ($q in $text) { if ($q[1] + 1 -gt $height) { $height = $q[1] + 1 } }
  $row = 0
  try { $row = [Console]::CursorTop - [Console]::WindowTop } catch {}
  $row = [Math]::Max(0, [Math]::Min($H - 1, $row))
  $missing = [Math]::Min($row, ($height + 2) - ($H - $row))
  if ($missing -gt 0) {
    [Console]::Write("$esc[$H;1H" + ("`n" * $missing))   # scrolls old text up, into the scrollback
    $row -= $missing
  }
  $script:top = $row
  $offset = $row + [Math]::Max(0, [int][Math]::Floor(($H - $row - $height) / 2))
  foreach ($q in $text) { $q[1] += $offset }
  $script:bottom = $offset + $height

  $script:busy = @{}
  try {
    $wt = [Console]::WindowTop
    $rect = New-Object System.Management.Automation.Host.Rectangle 0, $wt, ($W - 1), ($wt + $H - 1)
    $buf = $Host.UI.RawUI.GetBufferContents($rect)
    for ($y = 0; $y -lt $row; $y++) { for ($x = 0; $x -lt $W; $x++) {
      $c = $buf[$y, $x]
      if ($c.BufferCellType -ne 'Complete' -or ($c.Character -ne ' ' -and [int]$c.Character -ne 0)) { $busy[$y * 1000 + $x] = $true }
    } }
  } catch {
    # screen not readable: keep off every row above the cursor
    for ($y = 0; $y -lt $row; $y++) { for ($x = 0; $x -lt $W; $x++) { $busy[$y * 1000 + $x] = $true } }
  }
}

function Clear-Cells($keys) {
  $sb = New-Object System.Text.StringBuilder
  foreach ($k in $keys) {
    $y = [Math]::Floor($k / 1000)
    [void]$sb.Append("$esc[$($y + 1);$($k - $y * 1000 + 1)H ")
  }
  [Console]::Write($sb.ToString())
}

$rockets = New-Object System.Collections.ArrayList
$sparks = New-Object System.Collections.ArrayList
$prev = @{}
$nextLaunch = 0.0
$last = [double](-$Countdown)
$shown = -1.0
$salvo = 5   # rockets fired together at zero

$oldEncoding = [Console]::OutputEncoding
try {
  [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
  [Console]::Write("$esc[?25l")   # hide cursor
  Initialize-Stage
  $clock = [Diagnostics.Stopwatch]::StartNew()

  while (($clock.Elapsed.TotalSeconds - $Countdown) -lt $Seconds) {
    $t = $clock.Elapsed.TotalSeconds - $Countdown   # negative while counting down
    $dt = [Math]::Min(0.1, $t - $last); $last = $t
    $key = $false
    try { $key = [Console]::KeyAvailable } catch {}
    if ($key) { [void][Console]::ReadKey($true); break }

    $nw, $nh = Get-TermSize
    if ($nw -ne $W -or $nh -ne $H) {
      Clear-Cells $prev.Keys
      $prev = @{}
      [Console]::Write("$esc[$([Math]::Min($nh, $top + 1));1H")
      Initialize-Stage
    }

    # launch; stop near the end so the sky clears
    if ($t -ge $nextLaunch -and $t -lt ($Seconds - 2.5) -and $sparks.Count -lt 260) {
      $rise = 1.0 + $rand.NextDouble() * 0.4
      $target = $H * (0.12 + $rand.NextDouble() * 0.4)
      [void]$rockets.Add(@{ x = $W * (0.08 + $rand.NextDouble() * 0.84); y0 = [double]$H; y1 = $target; t0 = $t; rise = $rise; pal = $rand.Next($palettes.Count) })
      if ($salvo -gt 1) { $salvo-- } else { $nextLaunch = $t + 0.25 + $rand.NextDouble() * 0.6 }
    }

    $cells = @{}   # key = y*1000+x -> "color|char" as a ready escape string

    for ($i = $rockets.Count - 1; $i -ge 0; $i--) {
      $r = $rockets[$i]
      $p = ($t - $r.t0) / $r.rise
      if ($p -ge 1) {
        $rockets.RemoveAt($i)
        $n = $rand.Next(45, 75)
        $power = $H * (0.35 + $rand.NextDouble() * 0.35)
        $ring = $rand.Next(4) -eq 0
        for ($k = 0; $k -lt $n; $k++) {
          $a = 2 * [Math]::PI * $k / $n
          $v = $power
          if (-not $ring) { $v = $power * [Math]::Sqrt($rand.NextDouble()) }
          # cells are about twice as tall as wide, so double the x speed
          [void]$sparks.Add(@(($r.x), ($r.y1), ([Math]::Cos($a) * $v * 2), ([Math]::Sin($a) * $v), $t, (1.3 + $rand.NextDouble() * 0.9), $r.pal))
        }
        continue
      }
      $ease = 1 - (1 - $p) * (1 - $p)
      $y = [int]($r.y0 + ($r.y1 - $r.y0) * $ease)
      $x = [int]$r.x
      if ($x -lt $W) {
        if ($y -ge 0 -and $y -lt $H) { $cells[$y * 1000 + $x] = "$esc[38;5;208m|" }
        if ($y + 1 -lt $H) { $cells[($y + 1) * 1000 + $x] = "$esc[38;5;214m:" }
        if ($y + 2 -lt $H) { $cells[($y + 2) * 1000 + $x] = "$esc[38;5;94m." }
      }
    }

    $drag = [Math]::Exp(-1.9 * $dt)
    for ($i = $sparks.Count - 1; $i -ge 0; $i--) {
      $s = $sparks[$i]
      $age = ($t - $s[4]) / $s[5]
      if ($age -ge 1) { $sparks.RemoveAt($i); continue }
      $s[2] *= $drag
      $s[3] = $s[3] * $drag + 5.0 * $dt
      $s[0] += $s[2] * $dt
      $s[1] += $s[3] * $dt
      $x = [int]$s[0]; $y = [int]$s[1]
      if ($x -lt 0 -or $x -ge $W -or $y -lt 0 -or $y -ge $H) { continue }
      $ch = '.'
      if ($age -lt 0.3) { $ch = '@' } elseif ($age -lt 0.55) { $ch = '*' } elseif ($age -lt 0.8) { $ch = '+' }
      $color = $palettes[$s[6]][[int][Math]::Floor($age * 7)]
      $cells[$y * 1000 + $x] = "$esc[38;5;${color}m$ch"
    }

    if ($t -lt 0) {
      $n = [string][int][Math]::Ceiling(-$t)
      $rows = $H - $top
      $sx = 0; $sy = 0
      if ($rows -ge 12 -and $W -ge 46) { $sx = 4; $sy = 2 } elseif ($rows -ge 5) { $sx = 1; $sy = 1 }
      $color = $rainbow[([int]$n * 5) % $rainbow.Count]
      if ([int]$n -le 3) { $color = 196 }
      if ($sx -eq 0) {
        $cells[$top * 1000 + [int](($W - $n.Length) / 2)] = "$esc[38;5;${color}m$n"
      } else {
        $x0 = [int](($W - ($n.Length * 6 - 1) * $sx) / 2)
        $y0 = $top + [int][Math]::Floor(($rows - 5 * $sy) / 2)
        for ($i = 0; $i -lt $n.Length; $i++) {
          $g = $font[[string]$n[$i]]
          for ($r = 0; $r -lt 5 * $sy; $r++) { for ($c = 0; $c -lt 5 * $sx; $c++) {
            if ($g[[Math]::Floor($r / $sy)][[Math]::Floor($c / $sx)] -eq '#') {
              $cells[($y0 + $r) * 1000 + $x0 + $i * 6 * $sx + $c] = "$esc[38;5;${color}m$block"
            }
          } }
        }
      }
    }

    # greeting appears letter by letter after 2s, on top of the sparks
    $shown = ($t - 2.0) / 0.13
    $shift = [int]($t * 14)
    foreach ($q in $text) {
      if ($q[2] -gt $shown) { continue }
      $color = $rainbow[([int]($q[0] / 3) + $q[1] + $shift) % $rainbow.Count]
      $cells[$q[1] * 1000 + $q[0]] = "$esc[38;5;${color}m" + $q[3]
    }

    foreach ($k in @($cells.Keys)) { if ($busy.ContainsKey($k)) { $cells.Remove($k) } }

    # draw only what changed
    $sb = New-Object System.Text.StringBuilder
    foreach ($k in $prev.Keys) {
      if (-not $cells.ContainsKey($k)) {
        $y = [Math]::Floor($k / 1000)
        [void]$sb.Append("$esc[$($y + 1);$($k - $y * 1000 + 1)H ")
      }
    }
    foreach ($k in $cells.Keys) {
      if ($prev[$k] -cne $cells[$k]) {
        $y = [Math]::Floor($k / 1000)
        [void]$sb.Append("$esc[$($y + 1);$($k - $y * 1000 + 1)H").Append($cells[$k])
      }
    }
    [Console]::Write($sb.ToString())
    $prev = $cells
    $script:frames++

    $spent = ($clock.Elapsed.TotalSeconds - $Countdown - $t) * 1000
    if ($spent -lt 33) { Start-Sleep -Milliseconds ([int](33 - $spent)) }
  }
}
finally {
  # remove the sparks, leave the greeting, and put the prompt right below it
  $keep = @{}
  foreach ($q in $text) { if ($q[2] -le $shown) { $keep[$q[1] * 1000 + $q[0]] = $true } }
  Clear-Cells @($prev.Keys | Where-Object { -not $keep.ContainsKey($_) })
  [Console]::Write("$esc[0m$esc[?25h$esc[$([Math]::Min($H, $bottom + 1));1H`r`n")
  try { [Console]::OutputEncoding = $oldEncoding } catch {}
}
if ($env:FIREWORKS_DEBUG) { Write-Host "frames: $script:frames in $([Math]::Round($clock.Elapsed.TotalSeconds, 1))s" }
