# Renders the villager homes (block houses) to assets/globe/homes.png with
# headless Edge: the helpers from sprites.html, then homes_part.js.
cd "$(dirname "$0")"; D="$(cygpath -m "$PWD")"; O="$(cygpath -m "$PWD/../../assets/globe")"
{ sed -n '1,/^const hs=/p' sprites.html | sed 's/W=3072,H=2688/W=2688,H=1920/'; cat homes_part.js; } > homes.tmp.html
"/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe" --headless=new --use-angle=swiftshader --enable-unsafe-swiftshader --ignore-gpu-blocklist --allow-file-access-from-files --hide-scrollbars --default-background-color=00000000 --force-device-scale-factor=1 --window-size=2688,1920 --virtual-time-budget=90000 --user-data-dir="$(cygpath -m "$TEMP")/mrw-edge-prof" --enable-logging=stderr --screenshot="$O/homes.png" "file:///${D// /%20}/homes.tmp.html" 2>&1 | grep -E "CONSOLE|written" | cut -c1-400 | head
rm -f homes.tmp.html
