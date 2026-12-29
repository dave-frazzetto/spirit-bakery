#!/bin/sh
# Installs finished drawings while holding the art lock, so several agents can do it side by side: tools/art/claude_art.txt
# is one shared list. Then it imports them (the .png.import files). Never installs over a drawing of the owner's.
#   tools/art/install_locked.sh <finished folder> [part of a name]   all drawings of a scenery builder's folder, each to the
#                                                                    same path under assets/art/dungeon
#   tools/art/install_locked.sh <finished> <place> [<finished> <place> ...]   pairs, as claude_art.gd takes them
# Give absolute paths for what is finished. A drawing that is already there, pixel for pixel, is skipped with its .pxo.
# Good only when it ends with INSTALL_LOCKED_DONE. GODOT and ART_LOCK (the lock's folder) can be set from outside.
set -u
root=$(cd "$(dirname "$0")/../.." && pwd) || exit 1
godot=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
lock=${ART_LOCK:-$(git -C "$root" rev-parse --absolute-git-dir)/art.lock}
home=assets/art/dungeon

fail() { echo "INSTALL_LOCKED_FAILED: $1" >&2; exit 1; }

[ $# -gt 0 ] || fail "give a finished folder, or pairs of a finished drawing and its place"
if [ -d "$1" ]; then
	[ $# -le 2 ] || fail "a folder takes at most a part of a name"
	folder=$(cd "$1" && pwd)
	only=${2:-}
	set --
	list=$(cd "$folder" && find . -type f \( -name '*.png' -o -name '*.pxo' \) | sed 's|^\./||' | sort)
	[ -n "$list" ] || fail "no drawings in $folder"
	while IFS= read -r file; do
		case $file in *"$only"*) ;; *) continue ;; esac
		piece=${file%.*}
		if [ -f "$root/$home/$piece.pxo" ] && cmp -s "$folder/$piece.png" "$root/$home/$piece.png"; then
			echo "unchanged: $home/$file"
			continue
		fi
		set -- "$@" "$folder/$file" "$home/$file"
	done <<EOF
$list
EOF
fi

tries=0
until mkdir "$lock" 2>/dev/null; do
	owner=$(cat "$lock/pid" 2>/dev/null || true)
	if [ -n "$owner" ] && ! kill -0 "$owner" 2>/dev/null; then
		# Left behind by a run that was killed. Renamed first, so only one of those waiting takes it away.
		mv "$lock" "$lock.dead.$$" 2>/dev/null && rm -rf "$lock.dead.$$"
		continue
	fi
	tries=$((tries + 1))
	[ $tries -lt 300 ] || fail "the lock $lock is still taken after 10 minutes"
	sleep 2
done
echo $$ > "$lock/pid"
trap 'rm -rf "$lock"' EXIT
trap 'exit 1' INT TERM HUP

if [ $# -gt 0 ]; then
	out=$("$godot" --headless --path "$root" -s tools/art/claude_art.gd -- install "$@" 2>&1)
	echo "$out"
	case $out in *CLAUDE_ART_DONE*) ;; *) fail "nothing was installed" ;; esac
fi
"$godot" --headless --path "$root" --import > "$lock/import.log" 2>&1 || { tail -n 20 "$lock/import.log"; fail "installed, but the import failed"; }
echo "INSTALL_LOCKED_DONE: $(($# / 2)) files"
