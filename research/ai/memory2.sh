#!/bin/sh
# Measures how much memory the exported game needs while it is played with the language model: game, drawing, simulation and model together.
#   tools/memory.sh [MINUTES] [COUNTRY]
# Exports a copy of the game with a driver that plays by itself (game/tests/memory_player.gd): opens every page, moves the map, ends months, and
# writes orders and questions. Every half second it adds up the proportional memory (PSS) of the game and everything it started. Shared pages
# count once. Linux only. Needs Godot, its export templates and build/mind (tools/mind/get.sh), or STATECRAFT_MIND.
# Without a graphics card the picture is drawn by the processor, and what would be video memory is counted here as well.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
godot=${GODOT:-godot}
minutes=${1:-2}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -r "$root/game" "$work/game"
cd "$work/game"
mkdir -p driver && mv tests/memory_player.gd driver/player.gd
sed -i 's/^\[display\]/[autoload]\n\nPlayer="*res:\/\/driver\/player.gd"\n\n[display]/' project.godot
grep -q 'driver/player.gd' project.godot
"$godot" --headless --path . --import >"$work/log" 2>&1
"$godot" --headless --path . --export-release Linux "$work/Statecraft.x86_64" >>"$work/log" 2>&1
export STATECRAFT_MIND=${STATECRAFT_MIND:-$root/build/mind} XDG_DATA_HOME="$work/home" PLAYER_MINUTES="$minutes" PLAYER_COUNTRY="${2:-DEU}"
run="$work/Statecraft.x86_64"
if [ -z "${DISPLAY:-}" ]; then xvfb-run -a -s "-screen 0 1920x1080x24" "$run" --resolution 1920x1080 >"$work/out" 2>&1 & else "$run" >"$work/out" 2>&1 & fi
python3 - "$run" "$work/out" <<'P'
import glob, os, sys, time
exe, out = sys.argv[1:]
def pss(pid):
    try: return sum(int(l.split()[1]) for l in open("/proc/%s/smaps_rollup" % pid) if l.startswith("Pss:")) // 1024
    except OSError: return 0
def pids():
    game, mind = [], []
    for p in glob.glob("/proc/[0-9]*"):
        try: a = os.readlink(p + "/exe")
        except OSError: continue
        if a == exe: game.append(p[6:])
        elif "llama-server" in a and "/tmp/claude-0/s/251858680665/scratchpad/mind" in open(p + "/cmdline").read(): mind.append(p[6:])
    return game, mind
start = time.time(); rows = []; seen = False
while time.time() - start < 1800:
    g, m = pids()
    if seen and not g: break
    seen = seen or bool(g)
    a, b = sum(map(pss, g)), sum(map(pss, m)); rows.append((a + b, a, b)); time.sleep(0.5)
print(open(out).read().strip()[-3000:])
rows = [r for r in rows if r[1]]
top = max(rows); on = [r for r in rows if r[2]]; off = [r for r in rows if not r[2]]
print("Peak together: %d MB (game %d, language model %d)" % top)
print("Highest each: game %d MB, language model %d MB" % (max(r[1] for r in rows), max(r[2] for r in rows)))
if off: print("Without the model running: highest %d MB" % max(r[0] for r in off))
mid = sorted(r[0] for r in on)
if mid: print("Typical with the model: %d MB" % mid[len(mid) // 2])
sys.exit(0 if top[0] < 1600 else 1)
P
