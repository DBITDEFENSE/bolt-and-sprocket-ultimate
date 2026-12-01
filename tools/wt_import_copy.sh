#!/usr/bin/env sh
# Copy Godot import data from the main checkout into a worktree (run from the worktree's root).
# A fresh worktree has the LFS files but no import data: ~25 unit tests fail with "missing/unimported file" and
# nothing renders. This copies .godot/imported (about 2 GB), the uid cache and class cache, and the git-ignored
# .import sidecars (about 4,000). Safe to rerun: only newer files are copied.
# usage: sh tools/wt_import_copy.sh
set -e
WT="$(pwd)"
[ -f "$WT/project.godot" ] || { echo "run from a worktree root"; exit 1; }
MAIN="$(cd "$(git rev-parse --path-format=absolute --git-common-dir)/.." && pwd)"
[ "$MAIN" = "$WT" ] && { echo "this is the main checkout: nothing to copy"; exit 0; }
# A reused worktree can hold Git LFS pointers instead of the real assets: an import pass over pointers flips hundreds
# of tracked .import files to valid=false. Pull the real files first (fast: they come from the local LFS cache).
if git lfs ls-files >/dev/null 2>&1; then
	git lfs pull || echo "git lfs pull failed: check assets are real files before any Godot import"
fi
mkdir -p "$WT/.godot/imported"
cp -ru "$MAIN/.godot/imported/." "$WT/.godot/imported/"
for f in uid_cache.bin extension_list.cfg .gdignore global_script_class_cache.cfg; do
	[ -f "$MAIN/.godot/$f" ] && cp "$MAIN/.godot/$f" "$WT/.godot/$f"
done
( cd "$MAIN" && git ls-files -o -i --exclude-standard | grep '\.import$' > "$WT/.godot/_sidecars.txt" || true )
( cd "$MAIN" && tar -cf - -T "$WT/.godot/_sidecars.txt" ) | ( cd "$WT" && tar -xf - )
echo "copied: $(wc -l < "$WT/.godot/_sidecars.txt") sidecars, imported dir $(du -sh "$WT/.godot/imported" | cut -f1)"
