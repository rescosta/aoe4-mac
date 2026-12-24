#!/bin/bash
# usage: live-profile.sh <label>   - profile the running AoE4 (MetalSharp ARM64 + FEX) for ~20 s without restarting it.
# Writes ~/wine-patch/shots/live_<label>/: per-thread CPU every 2 s, memory pressure, and a 10 s `sample` of the process,
# then prints where the busiest threads spend their time, split into FEX (emulator/JIT compiler), translated game code
# (JIT cache), Wine, Mullion/Metal and kernel waits.
set -u
OUT="$HOME/wine-patch/shots/live_$1"; mkdir -p "$OUT"
P=$(ps -axo pid,command | grep -F 'Z:\' | grep -F 'RelicCardinal.exe' | grep -v -E "grep|msbridge" | awk '{print $1}' | head -1)
[ -n "$P" ] || { echo "AoE4 is not running"; exit 1; }
vmmap -w "$P" 2>/dev/null | grep -E "libarm64ecfex|ntdll|winemetal|d3d12|dxgi|RelicCardinal|Metal" | grep -E "r-x" > "$OUT/modules.txt"
for i in 1 2 3 4 5; do { date +%T; ps -M -p "$P" | sort -k4 -rn | head -8; vm_stat | grep -E "Pages free|compressor|Compressions|Decompressions|Swapouts"; } >> "$OUT/threads.txt"; sleep 2; done
sample "$P" 10 1 -mayDie -file "$OUT/sample.txt" >/dev/null 2>&1
python3 -I - "$OUT" <<'PY'
import re, sys, collections, os
out = sys.argv[1]
mods = []
for l in open(os.path.join(out, "modules.txt")):
    m = re.search(r"([0-9a-f]+)-([0-9a-f]+) .*?(\S+)$", l)
    if m: mods.append((int(m.group(1), 16), int(m.group(2), 16), os.path.basename(m.group(3))))
def where(addr, lib):
    for a, b, n in mods:
        if a <= addr < b: return n
    return lib
text = open(os.path.join(out, "sample.txt"), errors="replace").read().split("\n")
threads, cur, tot = {}, None, {}
for l in text:
    m = re.match(r"^    (\d+) (Thread_\d+.*)$", l)
    if m: cur = m.group(2)[:60]; tot[cur] = int(m.group(1)); threads[cur] = collections.Counter(); continue
    if l.startswith("Total number"): cur = None
    if cur is None: continue
    m = re.match(r"^[ +!:|]*(\d+) (.*?)  \(in ([^)]+)\).*?\[(0x[0-9a-f]+)", l)
    if not m: continue
    # leaf if next line is not deeper: approximate by recording every frame's self time later
    threads[cur][(m.group(2), where(int(m.group(4), 16), m.group(3)))] += 0
# self time per thread: reuse depth logic
def depth(s):
    m = re.match(r"^([ +!:|]*)\d", s); return len(m.group(1)) if m else -1
res = {}
cur = None; blk = []
def flush():
    if cur is None: return
    c = collections.Counter()
    for i, l in enumerate(blk):
        d = depth(l); m = re.match(r"^[ +!:|]*(\d+) (.*?)  \(in ([^)]+)\).*?\[(0x[0-9a-f]+)", l)
        if d < 0 or not m: continue
        j = i + 1; kids = []
        while j < len(blk) and depth(blk[j]) > d: kids.append(blk[j]); j += 1
        child = 0
        if kids:
            md = min(depth(k) for k in kids)
            child = sum(int(re.match(r"^[ +!:|]*(\d+)", k).group(1)) for k in kids if depth(k) == md)
        s = int(m.group(1)) - child
        if s > 0:
            lib = where(int(m.group(4), 16), m.group(3))
            if m.group(2).startswith(("mach_msg", "__psynch", "__workq", "__ulock", "kevent", "semaphore", "__semwait")): lib = "kernel wait"
            c[lib] += s
    res[cur] = c
for l in text:
    m = re.match(r"^    (\d+) (Thread_\d+.*)$", l)
    if m: flush(); cur = m.group(2)[:60]; blk = []; continue
    if l.startswith("Total number"): flush(); cur = None; continue
    if cur is not None: blk.append(l)
flush()
busy = sorted(res.items(), key=lambda kv: -(sum(kv[1].values()) - kv[1].get("kernel wait", 0)))[:6]
for name, c in busy:
    t = sum(c.values()) or 1
    print(f"{name}: " + ", ".join(f"{k} {100*v/t:.0f}%" for k, v in c.most_common(6)))
PY
tail -12 "$OUT/threads.txt"
