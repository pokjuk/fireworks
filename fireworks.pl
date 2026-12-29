#!/usr/bin/env perl
# New Year countdown and fireworks for macOS / Linux terminals.
# Uses only modules that ship with Perl. Press any key (or Ctrl+C) to stop.
#   perl fireworks.pl [-Countdown 10] [-Seconds 60]
use strict;
use warnings;
no warnings 'qw';                               # the font uses # inside qw()
use Time::HiRes qw(time);
use POSIX qw(floor ceil);

my ($seconds, $countdown) = (60, 10);
while (@ARGV) {
  my $a = shift @ARGV;
  if    ($a =~ /^--?s(econds)?$/i   && @ARGV && $ARGV[0] =~ /^\d+(\.\d+)?$/) { $seconds = shift @ARGV }
  elsif ($a =~ /^--?c(ountdown)?$/i && @ARGV && $ARGV[0] =~ /^\d+$/)         { $countdown = shift @ARGV }
  else { print "usage: perl fireworks.pl [-Countdown 10] [-Seconds 60]\n"; exit($a =~ /^--?h(elp)?$/i ? 0 : 1) }
}

my $block = "\xe2\x96\x88";                       # full block, UTF-8
my $year  = (localtime(time + 60 * 86400))[5] + 1900;

my %font = (                                      # 5x5, one string per row
  H => [qw(#...# #...# ##### #...# #...#)], A => [qw(.###. #...# ##### #...# #...#)],
  P => [qw(####. #...# ####. #.... #....)], Y => [qw(#...# .#.#. ..#.. ..#.. ..#..)],
  N => [qw(#...# ##..# #.#.# #..## #...#)], E => [qw(##### #.... ####. #.... #####)],
  W => [qw(#...# #...# #.#.# ##.## #...#)], R => [qw(####. #...# ####. #..#. #...#)],
  0 => [qw(.###. #...# #...# #...# .###.)], 1 => [qw(..#.. .##.. ..#.. ..#.. .###.)],
  2 => [qw(####. ....# .###. #.... #####)], 3 => [qw(####. ....# .###. ....# ####.)],
  4 => [qw(#..#. #..#. ##### ...#. ...#.)], 5 => [qw(##### #.... ####. ....# ####.)],
  6 => [qw(.###. #.... ####. #...# .###.)], 7 => [qw(##### ....# ...#. ..#.. ..#..)],
  8 => [qw(.###. #...# .###. #...# .###.)], 9 => [qw(.###. #...# .#### ....# .###.)],
);

# start -> end of a spark (256-color codes, readable on light and dark backgrounds)
my @palettes = (
  [203,203,196,196,160,124,88], [214,214,208,208,172,136,94], [45,39,39,33,33,26,25],
  [77,41,41,35,35,29,28], [213,207,201,201,164,127,90], [209,209,202,202,166,130,94],
  [141,135,99,99,63,62,61],
);
my @rainbow = (196,202,208,214,178,142,106,70,35,37,38,39,33,63,99,135,171,207,201,199,198,197);

my ($W, $H, $top, $bottom, @text);
my (%prev, @rockets, @sparks);
my ($stop, $resized, $shown) = (0, 0, -1);

open(my $tty, '<', '/dev/tty') or die "fireworks needs a terminal\n";
binmode STDOUT;
$| = 1;
my $saved = `stty -g < /dev/tty`;
chomp $saved;

sub term_size {
  my ($h, $w) = split ' ', (`stty size < /dev/tty` || '');
  return ($w && $h && $w >= 10 && $h >= 5) ? ($w, $h) : (80, 24);
}

sub tty_ready {                                   # input waiting within $wait seconds?
  my $bits = '';
  vec($bits, fileno($tty), 1) = 1;
  my $n = select($bits, undef, undef, $_[0]);
  return $n > 0;
}

sub cursor_row {                                  # 0-based; bottom row if the terminal does not answer
  print "\e[6n";
  my ($reply, $until) = ('', time + 0.5);
  while (time < $until) {
    next unless tty_ready(0.1);
    sysread($tty, my $c, 1) or last;
    $reply .= $c;
    return $1 - 1 if $reply =~ /\e\[(\d+);\d+R/;
  }
  return $H - 1;
}

# Pixels of the greeting: [x, y, letter index, char]; y starts at 0
sub text_pixels {
  my @px;
  my $lines;
  for my $l (['HAPPY NEW YEAR', $year], ['HAPPY', 'NEW YEAR', $year], ['HAPPY', 'NEW', 'YEAR'], ['HAPPY NEW YEAR']) {
    my ($max) = sort { $b <=> $a } map { length } @$l;
    if ($max * 6 - 1 <= $W - 2 && @$l * 7 - 2 <= $H - 2) { $lines = $l; last }
  }
  if (!$lines) {
    my $s = "HAPPY NEW YEAR $year";
    my $x0 = int(($W - length $s) / 2);
    $x0 = 0 if $x0 < 0;
    for my $i (0 .. length($s) - 1) {
      my $c = substr($s, $i, 1);
      push @px, [$x0 + $i, 0, $i, $c] if $c ne ' ' && $x0 + $i < $W;
    }
    return @px;
  }
  my ($y0, $order) = (0, 0);
  for my $line (@$lines) {
    my $x0 = int(($W - (length($line) * 6 - 1)) / 2);
    for my $i (0 .. length($line) - 1) {
      my $g = $font{substr($line, $i, 1)} or next;
      for my $r (0 .. 4) { for my $c (0 .. 4) {
        push @px, [$x0 + $i * 6 + $c, $y0 + $r, $order, $block] if substr($g->[$r], $c, 1) eq '#';
      } }
      $order++;
    }
    $y0 += 7;
  }
  return @px;
}

# A terminal here cannot be asked what is on screen, so everything is drawn below the
# cursor. If that is too little room, older text scrolls up into the scrollback.
sub stage {
  my ($row) = @_;
  @text = text_pixels();
  my $height = 1;
  for (@text) { $height = $_->[1] + 1 if $_->[1] + 1 > $height }
  my $want = int($H * 0.75);
  $want = $height + 2 if $want < $height + 2;
  my $missing = $want - ($H - $row);
  $missing = $row if $missing > $row;
  if ($missing > 0) {
    print "\e[$H;1H" . ("\n" x $missing);
    $row -= $missing;
  }
  $top = $row;
  my $offset = int(($H - $row - $height) / 2);
  $offset = 0 if $offset < 0;
  $_->[1] += $row + $offset for @text;
  $bottom = $row + $offset + $height;
}

sub put { my ($k, $s) = @_; my $y = int($k / 1000); return "\e[" . ($y + 1) . ';' . ($k - $y * 1000 + 1) . "H$s" }

$SIG{INT} = $SIG{TERM} = $SIG{HUP} = sub { $stop = 1 };
$SIG{WINCH} = sub { $resized = 1 };
$SIG{TSTP} = 'IGNORE';

my $started = 0;
END {
  my $code = $?;
  if ($started) {
    $started = 0;
    # remove the sparks, leave the greeting, and put the prompt right below it
    my %keep = map { ($_->[1] * 1000 + $_->[0] => 1) } grep { $_->[2] <= $shown } @text;
    my $row = defined $bottom ? ($bottom + 1 > $H ? $H : $bottom + 1) : $H;
    print join('', map { put($_, ' ') } grep { !$keep{$_} } keys %prev), "\e[0m\e[?25h\e[$row;1H\n";
    system("stty $saved < /dev/tty") if $saved;
  }
  $? = $code;
}

$started = 1;
# -isig: Ctrl+C arrives as an ordinary key. As a signal it would make the terminal throw
# away pending output, which can leave broken characters and sparks on screen.
system('stty -icanon -echo -isig min 1 time 0 < /dev/tty');
print "\e[?25l";
($W, $H) = term_size();
stage(cursor_row());

my $zero = time + $countdown;
my ($last, $next_launch, $salvo) = (-$countdown, 0, 5);

while (!$stop) {
  my $t = time - $zero;                           # negative while counting down
  last if $t >= $seconds;
  my $dt = $t - $last;
  $dt = 0.1 if $dt > 0.1;
  $last = $t;

  if ($resized) {
    $resized = 0;
    ($W, $H) = term_size();
    my $row = $top < $H ? $top : $H - 1;
    print "\e[0m\e[" . ($row + 1) . ";1H\e[J";
    %prev = ();
    stage($row);
  }
  my $R = $H - $top;                              # rows we may draw on

  # launch; stop near the end so the sky clears
  if ($t >= $next_launch && $t < $seconds - 2.5 && @sparks < 400) {
    push @rockets, { x => $W * (0.08 + rand() * 0.84), y1 => $top + $R * (0.12 + rand() * 0.4),
                     t0 => $t, rise => 1 + rand() * 0.4, pal => $palettes[rand @palettes] };
    if ($salvo > 1) { $salvo-- } else { $next_launch = $t + 0.25 + rand() * 0.6 }
  }

  my %cells;                                      # y*1000+x => colored character

  my @flying;
  for my $r (@rockets) {
    my $p = ($t - $r->{t0}) / $r->{rise};
    if ($p >= 1) {
      my $n = 45 + int(rand 30);
      my $power = $R * (0.35 + rand() * 0.35);
      my $ring = rand() < 0.25;
      for my $k (0 .. $n - 1) {
        my $a = 6.28318530718 * $k / $n;
        my $v = $ring ? $power : $power * sqrt(rand());
        # cells are about twice as tall as wide, so double the x speed
        push @sparks, [$r->{x}, $r->{y1}, cos($a) * $v * 2, sin($a) * $v, $t, 1.3 + rand() * 0.9, $r->{pal}];
      }
      next;
    }
    push @flying, $r;
    my $y = int($H + ($r->{y1} - $H) * (1 - (1 - $p) ** 2));
    my $x = int $r->{x};
    my $i = 0;
    for my $s ("\e[38;5;208m|", "\e[38;5;214m:", "\e[38;5;94m.") {
      my $yy = $y + $i++;
      $cells{$yy * 1000 + $x} = $s if $yy >= $top && $yy < $H && $x < $W;
    }
  }
  @rockets = @flying;

  my $drag = exp(-1.9 * $dt);
  @sparks = grep { ($t - $_->[4]) / $_->[5] < 1 } @sparks;
  for my $s (@sparks) {
    my $age = ($t - $s->[4]) / $s->[5];
    $s->[2] *= $drag;
    $s->[3] = $s->[3] * $drag + 5 * $dt;
    $s->[0] += $s->[2] * $dt;
    $s->[1] += $s->[3] * $dt;
    my ($x, $y) = (floor($s->[0]), floor($s->[1]));
    next if $x < 0 || $x >= $W || $y < $top || $y >= $H;
    my $ch = $age < 0.3 ? '@' : $age < 0.55 ? '*' : $age < 0.8 ? '+' : '.';
    $cells{$y * 1000 + $x} = "\e[38;5;" . $s->[6][int($age * 7)] . "m$ch";
  }

  if ($t < 0) {
    my $n = ceil(-$t);
    my $color = $n <= 3 ? 196 : $rainbow[$n * 5 % @rainbow];
    my ($sx, $sy) = $R >= 12 && $W >= 46 ? (4, 2) : (1, 1);
    my $x0 = int(($W - (length($n) * 6 - 1) * $sx) / 2);
    my $y0 = $top + int(($R - 5 * $sy) / 2);
    for my $i (0 .. length($n) - 1) {
      my $g = $font{substr($n, $i, 1)};
      for my $r (0 .. 5 * $sy - 1) { for my $c (0 .. 5 * $sx - 1) {
        next if substr($g->[int($r / $sy)], int($c / $sx), 1) ne '#';
        my ($x, $y) = ($x0 + $i * 6 * $sx + $c, $y0 + $r);
        $cells{$y * 1000 + $x} = "\e[38;5;${color}m$block" if $x >= 0 && $x < $W && $y >= $top && $y < $H;
      } }
    }
  }

  # greeting appears letter by letter after 2s, on top of the sparks
  $shown = ($t - 2) / 0.13;
  my $shift = int(($t > 0 ? $t : 0) * 14);
  for my $q (@text) {
    next if $q->[2] > $shown;
    my $color = $rainbow[(int($q->[0] / 3) + $q->[1] + $shift) % @rainbow];
    $cells{$q->[1] * 1000 + $q->[0]} = "\e[38;5;${color}m$q->[3]";
  }

  # draw only what changed
  my $out = '';
  for (keys %prev)  { $out .= put($_, ' ') unless exists $cells{$_} }
  for (keys %cells) { $out .= put($_, $cells{$_}) if !defined $prev{$_} || $prev{$_} ne $cells{$_} }
  print $out;
  %prev = %cells;

  # wait for the next frame; any key stops the show
  my $wait = 0.033 - (time - $zero - $t);
  if (tty_ready($wait > 0 ? $wait : 0)) { sysread($tty, my $k, 64); last }
}
