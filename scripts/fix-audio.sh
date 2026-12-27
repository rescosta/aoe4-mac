#!/bin/bash
# usage: fix-audio.sh [--undo]
# Wine bug: when the microphone buffer overflows after a pause, capture_resample() leaves the read position past the
# end of the buffer, and the game's voice chat (PartyWin.dll) then reads invalid memory and crashes.
# This changes one instruction of winecoreaudio.so in app-live, our copy of MetalSharp-Wine 17.0. The source change is
# audio/capture-overrun.patch. A driver without that exact code is left alone.
set -eu
M="$HOME/wine-patch/ms17"; F=MetalSharp-Wine.app/Contents/lib/wine/aarch64-unix/winecoreaudio.so
SRC="$M/app/$F"; DST="$M/app-live/$F"; NEW="$DST.new"
if pgrep -f 'RelicCardinal[.]exe|msbridge[.]exe' >/dev/null; then echo "AoE4 is running - quit it and re-run"; exit 1; fi
[ -f "$SRC" ] && [ -f "$DST" ] || { echo "MetalSharp-Wine 17.0 is not installed in $M"; exit 1; }
trap 'rm -f "$NEW"' EXIT
cp "$SRC" "$NEW"
if [ "${1:-}" != --undo ]; then
  # ldr w10,[x19,#0x84]; cmp w10,w9; csel w10,w8,wzr,hi; add w9,w10,w9; str w9,[x19,#0x84]   (csel -> mov w10,#0)
  perl -e '
    my ($f) = @ARGV; local $/; open(my $h, "+<:raw", $f) or die "$f: $!\n"; my $b = <$h>;
    my $bad = pack("V5", 0xB940866A, 0x6B09015F, 0x1A9F810A, 0x0B090149, 0xB9008669);
    my $n = () = $b =~ /\Q$bad\E/g; die "audio driver not recognised, left as it is\n" unless $n == 1;
    my $at = index($b, $bad); die "unexpected position\n" if $at % 4;
    seek($h, $at + 8, 0); print $h pack("V", 0x5280000A); close($h) or die "$f: $!\n";' "$NEW"
  codesign -f -s - "$NEW" 2>/dev/null   # ad hoc: the changed file no longer matches MetalSharp's signature
  codesign -v "$NEW"
fi
mv "$NEW" "$DST"
if [ "${1:-}" = --undo ]; then echo "original audio driver restored"; else echo "audio driver fixed (microphone buffer overflow)"; fi
