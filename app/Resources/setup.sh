#!/bin/bash
# Multisim 14.2 for Mac - setup engine
#
# Copyright (C) 2026  Giovanni De Rosa, Lorenzo Pappalardo
#   (NI-Multisim-14-for-Linux-and-MacOS, the installer for Multisim 14.3)
# Copyright (C) 2026  Joseph Moreno  (its Apple Silicon support)
# Copyright (C) 2026  the Multisim 14.2 for Mac contributors
#
# Changed from the original in December 2026: installs 14.2 instead of 14.3,
# runs only on Apple Silicon, needs nothing that a new Mac does not have, checks
# every download, and reports its progress to the app that starts it.
# See NOTICE.md for the full list of changes.
#
# This program is free software: you can redistribute it and/or modify it under
# the terms of the GNU General Public License as published by the Free Software
# Foundation, either version 3 of the License, or (at your option) any later
# version. It comes with ABSOLUTELY NO WARRANTY. See the LICENSE file.
#
# usage: setup.sh install [--no-compilers] | compilers | fixes | uninstall | status
#
# Lines that start with @@ are for the app:
#   @@stage NAME   @@bytes DONE TOTAL   @@count DONE TOTAL   @@rosetta   @@again
#   @@no-compilers   @@fail CODE   @@done

set -u
umask 022

# Only the tools every Mac comes with. python3, git and ar are deliberately not
# used: on a new Mac they are placeholders that ask to install developer tools.
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
export LC_ALL=en_US.UTF-8

: "${HOME:?HOME is not set}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PREFIX="$HOME/.multisim142"
WINE_HOME="$HOME/.multisim-wine"
CACHE="$HOME/Library/Caches/multisim-14.2-mac"
LOG="$HOME/Library/Logs/Multisim 14.2 for Mac.log"
RUN_LOG="$HOME/Library/Logs/Multisim 14.2 while running.log" # these two are the app's
REPORT="$HOME/Library/Logs/Multisim 14.2 report/Multisim 14.2 report.txt"
APP_ID=io.github.multisim142mac

HANG_MARK="$PREFIX/.setup-hung"
HANG_LIMIT=90 # seconds
NEW_WINE_MARK="$PREFIX/.wine-changed" # Multisim must not start before refresh_prefix
GECKO="$PREFIX/drive_c/windows/syswow64/gecko/2.47.4"

SUITE="Program Files (x86)/National Instruments/Circuit Design Suite 14.2"
MULTISIM="$PREFIX/drive_c/$SUITE/multisim.exe"

# There are two kinds of the same Wine. The arm64 one needs macOS 27. Before that it
# is the x86_64 one, which runs with Apple's Rosetta. The app chooses the same way.
MACOS="$(sw_vers -productVersion)"
WINE_KIND="${MULTISIM_WINE:-}" # to test the other one
[[ -n "$WINE_KIND" ]] || if ((${MACOS%%.*} >= 27)); then WINE_KIND=arm64; else WINE_KIND=x86_64; fi
WINE_VERSION=17.0
WINE_TEAM=TQK8H7V7RP
if [[ "$WINE_KIND" == arm64 ]]; then
  WINE_APP=MetalSharp-Wine.app
  WINE_NAMES=Contents/lib/wine/aarch64-unix/wine.app/Contents/Resources/en.lproj
  WINE_ZIP=wine.zip
  WINE_DOWNLOAD="1626604585|58cf423adc02731d9ab285d2b47c30d16eb6826c834c2f0e4ba512dba08fe6a9|4|https://github.com/metalsharp/MetalSharp-Wine/releases/download/v17.0/MetalSharp-Wine-17.0-arm64.zip"
  NEEDED_GB=16
else
  WINE_APP=MetalSharp-Wine-x86_64.app
  WINE_ZIP=wine-x86_64.zip
  WINE_DOWNLOAD="1646501974|90d4d326346b6c9e8c1d094860b0e2b20d32c6ca48a918bf9761c71550833801|4|https://github.com/metalsharp/MetalSharp-Wine/releases/download/v17.0/MetalSharp-Wine-17.0-x86_64.zip"
  NEEDED_GB=18
fi

# name | size in bytes | SHA-256 | connections | address
DOWNLOADS=(
  "$WINE_ZIP|$WINE_DOWNLOAD"
  "multisim.iso|927229952|f6d5ad8a6f3b9e7e7cca123996e6729702497be710949781f12296216515822a|8|https://download.ni.com/support/nipkg/products/ni-c/ni-cds-educational/14.2/offline/ni-cds-educational_14.2.0_offline.iso"
  "dotnet40.exe|50449456|65e064258f2e418816b304f646ff9e87af101e4c9552ab064bb74d281c38659f|4|https://download.microsoft.com/download/9/5/A/95A9616B-7A37-4AF6-BC36-D6EA96C8DAAE/dotNetFx40_Full_x86_x64.exe"
  "dotnet48.exe|72721568|95889d6de3f2070c07790ad6cf2000d33d9a1bdfc6a381725ab82ab1c314fd53|8|https://download.visualstudio.microsoft.com/download/pr/7afca223-55d2-470a-8edc-6a1739ae3252/abd170b4b0ec15ad0222a809b761a036/ndp48-x86-x64-allos-enu.exe"
  "jet40.exe|3872168|b060246cd499085a31f15873689d5fa7df817e407c8261a5c71fa6b9f7042560|1|https://web.archive.org/web/20210225171713/http://download.microsoft.com/download/4/3/9/4393c9ac-e69e-458d-9f6d-2fe191c51469/Jet40SP8_9xNT.exe"
)
# Wine's own web engine. The arm64 Wine has it inside. The other one would ask people
# to download it as soon as Multisim shows a web page.
[[ "$WINE_KIND" == arm64 ]] || DOWNLOADS+=(
  "gecko-x86.msi|55187968|26cecc47706b091908f7f814bddb074c61beb8063318e9efc5a7f789857793d6|2|https://dl.winehq.org/wine/wine-gecko/2.47.4/wine-gecko-2.47.4-x86.msi"
  "gecko-x86_64.msi|53898752|e590b7d988a32d6aa4cf1d8aa3aa3d33766fdd4cf4c89c2dcc2095ecb28d066f|2|https://dl.winehq.org/wine/wine-gecko/2.47.4/wine-gecko-2.47.4-x86_64.msi"
)

# ── Messages, errors, stopping ────────────────────────────────────────────────

log() { printf '%s  %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >>"$LOG"; }

stage() {
  log "=== $1"
  echo "@@stage $1"
}

fail() { # code, detail
  log "FAILED ($1): ${2:-}"
  stop_wine
  if [[ -f "$HANG_MARK" && -f "$PREFIX/.setup-unfinished" && "${SETUP_TRY:-1}" -lt 3 ]]; then
    # What was downloaded stays, the Windows environment is made anew.
    export SETUP_TRY=$((${SETUP_TRY:-1} + 1))
    log "starting over, attempt $SETUP_TRY"
    echo "@@again"
    exec /bin/bash "$HERE/setup.sh" install ${NO_COMPILERS:-}
  fi
  echo "@@fail $1"
  exit 1
}

kill_tree() {
  local child
  for child in $(pgrep -P "$1"); do kill_tree "$child"; done
  kill "$1" 2>/dev/null
}

on_stop() {
  trap - TERM INT HUP
  local job
  for job in $(jobs -p); do kill_tree "$job"; done
  stop_wine
  log "stopped by the user"
  exit 130
}

# In the background with a wait: bash only reacts to being stopped between
# commands or while it waits, and some of these take minutes.
run() {
  "$@" >>"$LOG" 2>&1 </dev/null &
  wait $!
}

# The same for Windows programs, which now and then hang. A program that works uses
# processor time, one that hangs uses next to none.
run_watched() {
  local job watcher code
  rm -f -- "$HANG_MARK"
  "$@" >>"$LOG" 2>&1 </dev/null &
  job=$!
  watch_for_hang "$job" &
  watcher=$!
  wait "$job"
  code=$?
  kill_tree "$watcher"
  [[ ! -f "$HANG_MARK" ]] || return 124
  return "$code"
}

watch_for_hang() {
  local count used removal last_count='' last_used=0 last_removal='' still=0 same=0
  # Counts looks, not seconds: the Mac may have been asleep in between.
  while ((still < HANG_LIMIT / 5)); do
    sleep 5
    read -r count used removal <<<"$(time_used "$1")"
    # .NET 4.8's setup removes .NET 4.0 with a program that often does its work and
    # then never ends. The setup only waits for that, so ending it is enough.
    if [[ "$removal" != - && "$removal" == "$last_removal" ]]; then same=$((same + 1)); else same=0; fi
    last_removal=$removal
    if ((same == 3)); then
      log "ended program ${removal%:*}, which was done removing .NET 4.0"
      kill -9 "${removal%:*}" 2>/dev/null
    fi
    # Less than before: one program ended and another one started. Even programs
    # that hang wake up for a hundredth of a second now and then.
    if [[ "$count" != "$last_count" ]] || ((used < last_used || used > last_used + 30)); then
      last_count=$count last_used=$used still=0
    else
      still=$((still + 1))
    fi
    ((still != 12)) || log "no activity for a minute"
  done
  log "hangs: no activity for $HANG_LIMIT seconds"
  touch "$HANG_MARK"
  stop_wine
}

# How many processes a program consists of, and the hundredths of a second of
# processor time they used so far. .NET's setup leaves its compiling to a service,
# so that counts too. Then the process that removes an old .NET, once it has no
# helpers left, with its own time, or "-".
time_used() {
  ps -axo pid=,ppid=,time=,command= | awk -v root="$1" '
    function hundredths(time,   t, n, i, sum) {
      n = split(time, t, ":")
      for (i = 1; i <= n; i++) sum = sum * 60 + t[i]
      return sprintf("%.0f", sum * 100)
    }
    {
      parent[$1] = $2; time[$1] = $3; helpers[$2]++
      if (index($0, "mscorsvw.exe")) service[$1] = 1
      if (index($0, "msiexec") && index($0, "REMOVE=ALL")) removes[$1] = 1
    }
    END {
      removal = "-"
      for (p in time) {
        for (q = p; q != root && q in parent && parent[q] != q; q = parent[q]);
        if (q != root && !(p in service)) continue
        total += hundredths(time[p]); count++
        if (p in removes && !(p in helpers)) removal = p ":" hundredths(time[p])
      }
      printf "%d %d %s\n", count, total, removal
    }'
}

# The only place that deletes anything with something in it. It refuses whatever
# is not one of this setup's own three folders, something inside them, or one of
# the traces that the app and Wine leave in the Library and in macOS's cache.
remove() {
  local target
  for target in "$@"; do
    case "$target" in
    */../* | */..) log "refused to delete $target" ;;
    "${HOME:?}/.multisim142" | "${HOME:?}/.multisim142/"?* | \
      "${HOME:?}/.multisim-wine" | "${HOME:?}/.multisim-wine/"?* | \
      "${HOME:?}/Library/Caches/multisim-14.2-mac" | "${HOME:?}/Library/Caches/multisim-14.2-mac/"?* | \
      "${HOME:?}/Library/"*"/$APP_ID" | "${HOME:?}/Library/"*"/$APP_ID".* | \
      "${HOME:?}/Library/Logs/WineMetalGL" | \
      /var/folders/*"/C/$APP_ID" | /var/folders/*/C/com.metalsharp.wine | /var/folders/*/C/mullion | \
      /var/folders/*/C/org.winehq.wine)
      rm -rf -- "${target:?}" 2>>"$LOG"
      ;;
    *) log "refused to delete $target" ;;
    esac
  done
}

# ── Wine ──────────────────────────────────────────────────────────────────────

wine_is_ok() { # app bundle: right version, untouched, signed by its developer
  [[ -x "$1/Contents/MacOS/wine" ]] || return 1
  [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$1/Contents/Info.plist" 2>/dev/null)" == "$WINE_VERSION" ]] || return 1
  [[ "$WINE_KIND" != arm64 ]] || remove "$1/$WINE_NAMES" # the one thing that is added to it, see name_wine
  run codesign --verify --deep --strict \
    -R="anchor apple generic and certificate leaf[subject.OU] = \"$WINE_TEAM\"" "$1"
}

# The Dock shows Multisim under the name of the app inside Wine that runs it,
# "MetalSharp Wine". That name is signed, and macOS does not start the app if it
# is changed. A translation of the name is not checked and does the same.
# The x86_64 Wine has no such app. It gets a small library that sets the name, see
# wine-fixes.c. This copy is without the mark for downloaded files, so macOS does not
# ask about it.
name_wine() {
  if [[ "$WINE_KIND" == arm64 ]]; then
    mkdir -p "$1/$WINE_NAMES" &&
      printf '"%s" = "Multisim 14.2";\n' CFBundleName CFBundleDisplayName >"$1/$WINE_NAMES/InfoPlist.strings"
  else
    cat "$HERE/wine-fixes.dylib" >"$WINE_HOME/wine-fixes.dylib"
  fi || log "warning: the Dock will not say Multisim"
}

use_wine() {
  WINE_BIN="$1/Contents/MacOS"
  WINE="$WINE_BIN/wine"
  # The x86_64 Wine leaves its faster synchronization (WINEMSYNC) off. With it, NI's
  # installer stood still for a minute each time, for no reason.
  export WINEPREFIX="$PREFIX" WINEDEBUG=fixme-all FEX_X87REDUCEDPRECISION=0
  # Wine's driver for game controllers also opens some mice and keyboards. macOS would
  # then ask whether Multisim may receive keystrokes. It needs neither.
  export WINEDLLOVERRIDES=winebus.sys=d
  # Only for Wine: with System Integrity Protection off, macOS's own tools would try
  # to load it too, and stop because it is not made for them.
  WINE_RUN=("$WINE")
  [[ "${1##*/}" != *x86_64* || ! -f "$WINE_HOME/wine-fixes.dylib" ]] ||
    WINE_RUN=(env "DYLD_INSERT_LIBRARIES=$WINE_HOME/wine-fixes.dylib" "$WINE")
}

wine() { run_watched "${WINE_RUN[@]}" "$@"; }
wine_path() { "$WINE" winepath -w "$1" 2>/dev/null </dev/null | tr -d '\r'; }

# Waits until Windows has nothing left to do. .NET's compile service never ends by
# itself, so ten seconds in which it does nothing are enough. On a Mac that nobody
# is using, it compiles the whole library, so there is a limit too.
wait_wine() {
  local limit=$((SECONDS + 90)) now last='' still=0
  "$WINE_BIN/wineserver" -w >>"$LOG" 2>&1 </dev/null &
  while kill -0 $! 2>/dev/null; do
    ((SECONDS < limit && still < 10)) || break
    sleep 1
    now="$(time_used none)" # only that service
    if [[ "$now" == "$last" && "$now" != "0 "* ]]; then still=$((still + 1)); else still=0; fi
    last="$now"
  done
  stop_wine
}

stop_wine() {
  [[ -n "${WINE_BIN:-}" && -d "$PREFIX" ]] || return 0
  run "$WINE_BIN/wineserver" -k
  run "$WINE_BIN/wineserver" -w
}

# ── Downloads ─────────────────────────────────────────────────────────────────

size_of() { stat -f %z "$1" 2>/dev/null || echo 0; }

is_complete() { # file, size, SHA-256
  [[ "$(size_of "$1")" == "$2" ]] && [[ "$(shasum -a 256 "$1" | cut -d' ' -f1)" == "$3" ]]
}

# One range of a file. Continues where it stopped, and gives up after about five
# minutes without a single new byte. --max-filesize refuses a server that ignores
# the range and sends the whole file, --disable leaves out a personal .curlrc.
#
# Some connections start fast and then crawl, while a new one is fast again. So a
# connection below 300 KB/s is replaced after five seconds. If the new one is slow
# as well, it may be the line or a slow server: each one gets twice as long as the
# one before.
fetch_part() { # address, file, first byte, last byte
  local want=$(($4 - $3 + 1)) have got started seconds patience=5 last_byte=$SECONDS
  touch "$2" || return 1
  (($(size_of "$2") <= want)) || : >"$2"
  while have=$(size_of "$2"); ((have < want)); do
    started=$SECONDS
    curl --disable --silent --fail --location --proto '=https' --proto-redir '=https' --connect-timeout 20 \
      --speed-limit 300000 --speed-time "$patience" --max-filesize "$((want - have))" --range "$(($3 + have))-$4" "$1" >>"$2" 2>>"$LOG"
    got=$(($(size_of "$2") - have))
    seconds=$((SECONDS - started + 1))
    ((have + got < want)) || break
    if ((got / seconds > 300000)); then patience=5; elif ((patience < 120)); then patience=$((patience * 2)); fi
    if ((got > 0)); then
      last_byte=$SECONDS
      ((seconds > 2)) || sleep 1
    else
      ((SECONDS - last_byte < 300)) || return 1
      sleep 5
    fi
  done
  (($(size_of "$2") == want))
}

fetch() { # name, size, SHA-256, connections, address
  local file="$CACHE/$1" size=$2 sum=$3 parts=$4 url=$5
  local length=$(((size + parts - 1) / parts)) i first last job jobs=() ok=0
  mkdir -p "$file.parts" || return 1
  for ((i = 0; i < parts; i++)); do
    first=$((i * length))
    last=$((first + length - 1))
    ((last < size)) || last=$((size - 1))
    fetch_part "$url" "$file.parts/$i" "$first" "$last" &
    jobs+=($!)
  done
  for job in "${jobs[@]}"; do wait "$job" || ok=1; done
  ((ok == 0)) || return 1
  for ((i = 0; i < parts; i++)); do cat "$file.parts/$i" || return 1; done >"$file.joined"
  if ! is_complete "$file.joined" "$size" "$sum"; then
    log "wrong checksum: $1"
    remove "$file.joined" "$file.parts"
    return 2
  fi
  # The parts go last, so that stopping before this loses nothing.
  mv "$file.joined" "$file" && remove "$file.parts"
}

downloaded_bytes() {
  local entry name size rest total=0 got part
  for entry in ${WANTED[@]+"${WANTED[@]}"}; do
    IFS='|' read -r name size rest <<<"$entry"
    if [[ -f "$CACHE/$name" || -f "$CACHE/$name.joined" ]]; then
      got=$size
    else
      got=0
      for part in "$CACHE/$name.parts/"*; do got=$((got + $(size_of "$part"))); done
    fi
    total=$((total + got))
  done
  echo "$total"
}

download_all() {
  local entry name size sum parts url total=0 job jobs=() result=0 code alive
  WANTED=()
  for entry in "${DOWNLOADS[@]}"; do
    IFS='|' read -r name size sum parts url <<<"$entry"
    [[ "$name" == "$WINE_ZIP" && "$HAVE_WINE" == yes ]] && continue
    if [[ "$name" != "$WINE_ZIP" && "$HAVE_MULTISIM" == yes ]]; then
      [[ "$name" == gecko-* && ! -d "$GECKO" ]] || continue
    fi
    WANTED+=("$entry")
    total=$((total + size))
    mkdir -p "$(dirname "$CACHE/$name")" || fail disk "cannot write to $CACHE"
    if [[ -f "$CACHE/$name" ]]; then
      is_complete "$CACHE/$name" "$size" "$sum" && continue
      remove "$CACHE/$name"
    fi
    log "downloading $name from $url"
    fetch "$name" "$size" "$sum" "$parts" "$url" &
    jobs+=($!)
  done
  while :; do
    alive=no
    for job in ${jobs[@]+"${jobs[@]}"}; do kill -0 "$job" 2>/dev/null && alive=yes; done
    echo "@@bytes $(downloaded_bytes) $total"
    [[ "$alive" == yes ]] || break
    sleep 1
  done
  for job in ${jobs[@]+"${jobs[@]}"}; do
    wait "$job"
    code=$?
    ((code > result)) && result=$code
  done
  case $result in
  0) ;;
  2) fail damaged "a download did not match its checksum" ;;
  *) fail network "a download stopped" ;;
  esac
}

# ── Installation steps ────────────────────────────────────────────────────────

check_mac() {
  local free
  [[ "$(uname -s)" == Darwin && "$(sysctl -in hw.optional.arm64)" == 1 ]] || fail chip "not Apple Silicon"
  ((${MACOS%%.*} >= 15)) || fail macos "macOS $MACOS"
  mkdir -p "$CACHE" "$WINE_HOME" || fail disk "cannot create folders"
  free=$(($(df -k "$HOME" | awk 'NR==2 {print $4}') / 1048576))
  # What an earlier attempt left behind does not have to fit again. An unfinished
  # Windows environment is deleted, the rest is used.
  local used=("$CACHE" "$WINE_HOME")
  [[ ! -f "$PREFIX/.setup-unfinished" ]] || used+=("$PREFIX")
  free=$((free + $(du -sk "${used[@]}" 2>/dev/null | awk '{sum += $1} END {printf "%d", sum / 1048576}')))
  log "macOS $MACOS, $(sysctl -n machdep.cpu.brand_string), $free GB free, $WINE_KIND Wine"
  ((free >= NEEDED_GB)) || fail space "$free GB free, $NEEDED_GB GB needed"
  [[ "$WINE_KIND" == arm64 ]] || install_rosetta
}

has_rosetta() { arch -x86_64 /usr/bin/true 2>/dev/null; }

# macOS has it from the start or gets it from Apple, once for all programs. The app
# asks to accept Apple's terms for it.
install_rosetta() {
  has_rosetta && return
  echo "@@rosetta"
  log "installing Rosetta"
  run softwareupdate --install-rosetta --agree-to-license
  has_rosetta && return
  # Not every Mac allows that without a password, so have macOS ask for it.
  log "asking for the password"
  run osascript -e 'do shell script "/usr/sbin/softwareupdate --install-rosetta --agree-to-license" with prompt "Multisim 14.2 needs Rosetta from Apple." with administrator privileges'
  has_rosetta || fail rosetta "Rosetta does not work"
}

unpack_wine() {
  local new="$WINE_HOME/unpacking"
  # The old one goes first, because its space was counted as free. The other kind is
  # from before macOS was updated.
  remove "$new" "$WINE_HOME/MetalSharp-Wine.app" "$WINE_HOME/MetalSharp-Wine-x86_64.app" "$WINE_HOME/wine-fixes.dylib"
  run ditto -x -k "$CACHE/$WINE_ZIP" "$new" || fail wine "could not unpack Wine"
  wine_is_ok "$new/$WINE_APP" || fail damaged "Wine's signature is not valid"
  mv "$new/$WINE_APP" "$WINE_HOME/" || fail disk "could not move Wine"
  remove "$new" "$CACHE/$WINE_ZIP"
}

# Wine adds an empty Screenshots folder to Pictures. Multisim has no use for it.
drop_screenshots() {
  [[ $HAD_SCREENSHOTS == yes ]] || rmdir "$HOME/Pictures/Screenshots" 2>/dev/null
}

make_prefix() {
  if [[ -z "${HAD_SCREENSHOTS:-}" ]]; then
    export HAD_SCREENSHOTS=no # exported for when fail starts over
    [[ ! -e "$HOME/Pictures/Screenshots" ]] || HAD_SCREENSHOTS=yes
  fi
  if [[ -f "$PREFIX/.setup-unfinished" ]]; then
    stop_wine
    remove "$PREFIX"
  elif [[ -e "$PREFIX" ]]; then
    # Not something this setup left behind, so keep it.
    mv "$PREFIX" "$PREFIX.old-$(date +%Y%m%d%H%M%S)" || fail disk "could not move the old folder"
  fi
  mkdir -p "$PREFIX" && touch "$PREFIX/.setup-unfinished" || fail disk "cannot create $PREFIX"
  # .NET replaces Wine Mono, so do not set Mono up first.
  WINEDLLOVERRIDES="$WINEDLLOVERRIDES;mscoree=d" wine wineboot || fail wine "wineboot"
  wait_wine
  [[ -f "$PREFIX/system.reg" ]] || fail wine "no Windows environment was created"
  drop_screenshots
  note_crashes || fail wine "crash settings"
  install_gecko
}

install_gecko() {
  local engine
  for engine in "$CACHE"/gecko-*.msi; do
    [[ ! -f "$engine" ]] || wine msiexec /i "$(wine_path "$engine")" /qn || fail wine "${engine##*/}"
  done
}

# A different Wine first brings the Windows environment up to date. For .NET that ends
# in a question that nobody expects and that Multisim would wait behind, so leave .NET
# out of it.
refresh_prefix() {
  WINEDLLOVERRIDES="$WINEDLLOVERRIDES;mscoree=d" wine wineboot --init && wait_wine || fail wine "update"
}

# When a program crashes, Wine shows a technical message and a console window.
# Have it write down where the crash happened instead. The app tells the user and
# puts this in its report.
note_crashes() {
  local key
  for key in 'HKLM\Software' 'HKLM\Software\Wow6432Node'; do
    wine reg add "$key\\Microsoft\\Windows NT\\CurrentVersion\\AeDebug" /v Debugger /t REG_SZ /f \
      /d 'C:\windows\system32\cmd.exe /c winedbg --auto %ld %ld >C:\windows\temp\crash.txt 2>&1' || return 1
  done
  wine reg add 'HKCU\Software\Wine\WineDbg' /v ShowCrashDialog /t REG_DWORD /d 0 /f
}

# .NET 4.8 goes on top of 4.0. The Windows versions and settings are the ones
# winetricks uses, which is where these steps come from.
install_dotnet() {
  local net='HKLM\Software\Microsoft'
  wine winecfg -v winxp64 && wait_wine || fail dotnet "winecfg"
  microsoft_setup dotnet dotnet40.exe /q '/c:install.exe /q'
  wine reg add 'HKCU\Software\Wine\DllOverrides' /v '*mscoree' /d native /f &&
    wine reg add "$net\\NET Framework Setup\\NDP\\v4\\Full" /v Install /t REG_DWORD /d 1 /f &&
    wine reg add "$net\\NET Framework Setup\\NDP\\v4\\Full" /v Version /d 4.0.30319 /f &&
    wine reg add "$net\\.NETFramework" /v OnlyUseLatestCLR /t REG_DWORD /d 1 /f &&
    wine winecfg -v win7 && wait_wine || fail dotnet "settings"
  microsoft_setup dotnet dotnet48.exe /sfxlang:1027 /q /norestart
  # That compiling would go on every time Multisim runs.
  local service
  for service in clr_optimization_v4.0.30319_32 clr_optimization_v4.0.30319_64; do
    wine reg add "HKLM\\System\\CurrentControlSet\\Services\\$service" /v Start /t REG_DWORD /d 4 /f
  done
  wine winecfg -v win10 && wait_wine || fail dotnet "winecfg"
  [[ -f "$PREFIX/drive_c/windows/Microsoft.NET/Framework/v4.0.30319/csc.exe" ]] || fail dotnet ".NET is missing"
}

microsoft_setup() { # step, file, options
  local step=$1 file=$2 code
  shift 2
  WINEDLLOVERRIDES="$WINEDLLOVERRIDES;fusion=b" wine "$CACHE/$file" "$@"
  code=$?
  # Cut to eight bits: 194 and 105 are "restart needed" (3010 and 1641), 102 is
  # "a newer version is there already" (1638).
  case $code in
  0 | 102 | 105 | 194) wait_wine ;;
  *) fail "$step" "$file, exit code $code" ;;
  esac
}

# NI's Licensing Wizard opens without any buttons unless fonts called "Segoe UI"
# and "Segoe UI Semibold" exist. Every Windows PC has them, Wine does not. Copy
# Wine's own free Tahoma under those names and register the copies the way a
# Windows font installer would.
make_fonts() {
  local source="$WINE_BIN/../share/wine/fonts" fonts="$PREFIX/drive_c/windows/Fonts"
  local key='HKLM\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
  mkdir -p "$fonts"
  run perl "$HERE/standin-font.pl" "$source/tahoma.ttf" "$fonts/segoeui.ttf" "Segoe UI" Regular 400 &&
    run perl "$HERE/standin-font.pl" "$source/tahomabd.ttf" "$fonts/segoeuib.ttf" "Segoe UI" Bold 700 &&
    run perl "$HERE/standin-font.pl" "$source/tahomabd.ttf" "$fonts/seguisb.ttf" "Segoe UI Semibold" Regular 600 &&
    wine reg add "$key" /v 'Segoe UI (TrueType)' /d segoeui.ttf /f &&
    wine reg add "$key" /v 'Segoe UI Bold (TrueType)' /d segoeuib.ttf /f &&
    wine reg add "$key" /v 'Segoe UI Semibold (TrueType)' /d seguisb.ttf /f || fail fonts "fonts"
}

unpack_nipkg() { # package, folder
  tar -xOf "$1" data.tar.gz 2>>"$LOG" | tar -C "$2" -xzf - 2>>"$LOG"
}

# 14.2's graphical installer stops at a wizard and has no silent mode. NI's own
# command-line tool, nipkg, is on the same disc. It needs no windows and says
# through its exit code whether it worked.
install_multisim() {
  local disc="$CACHE/disc" tool="$CACHE/nipkg" disc_win config msi job code progress finished
  remove "$disc" "$tool"
  mkdir -p "$disc" "$tool/runtime"
  # NI recorded "no access for anyone" as the permissions of every file on the
  # disc (its Rock Ridge data), so leave those out.
  run tar --options 'iso9660:!rockridge' -C "$disc" -xf "$CACHE/multisim.iso" \
    bin/nipkgclient.dll bin/ni-package-manager-packages feeds pool || fail disc "could not read the disc"

  # Multisim's windows are built on Microsoft's Visual C++ 2015 runtime. NI's tool
  # counts it as present once the three packages below are there as well.
  unpack_nipkg "$disc"/pool/ni-msvcrt-2015_*.nipkg "$tool/runtime" || fail disc "runtime package"
  microsoft_setup multisim nipkg/runtime/vc_redist.x86.exe /q /norestart
  microsoft_setup multisim nipkg/runtime/vc_redist.x64.exe /q /norestart
  [[ -f "$PREFIX/drive_c/windows/syswow64/mfc140u.dll" ]] || fail multisim "mfc140u.dll is missing"
  for msi in VC2015-32Wrapper VC2015-64Wrapper VC2015Core; do
    wine msiexec /i "$(wine_path "$tool/runtime/$msi.msi")" LicenseAccepted=1 /qn /norestart || fail multisim "$msi"
  done

  unpack_nipkg "$disc/bin/ni-package-manager-packages/ni-package-manager.nipkg" "$tool" || fail disc "package manager"
  # nipm.cab is the first of a set, so tar may complain about the next one.
  run tar -C "$tool" -xf "$tool/nipm.cab" nipkgexe.NIPKG
  mv "$tool/nipkgexe.NIPKG" "$tool/nipkg.exe" && cp "$disc/bin/nipkgclient.dll" "$tool/" || fail disc "nipkg.exe"

  disc_win="$(wine_path "$disc")"
  cat >"$tool/nipkg.ini" <<INI
[nipkg]
applysystemsettings=true
applysystemrepositories=false
arch=

[nipkg.repo.ni-package-manager-packages]
enabled=true
name=ni-package-manager-packages
uri=${disc_win}\bin\ni-package-manager-packages

[nipkg.repo.ni-cds-educational]
enabled=true
name=ni-cds-educational
uri=${disc_win}\feeds\ni-cds-educational

[nipkg.plugin.wininst]
override-windows-fast-startup=false
INI
  config="--config=$(wine_path "$tool/nipkg.ini")"
  wine "$tool/nipkg.exe" update "$config" || fail multisim "nipkg update"

  wine "$tool/nipkg.exe" install "$config" --accept-eulas --yes --verbose ni-package-manager ni-cds-2014-educational &
  job=$!
  while kill -0 "$job" 2>/dev/null; do
    progress="$(ls -t "$PREFIX"/drive_c/users/*/AppData/Local/"National Instruments/NI Package Manager/Logs/NIPkgLogs/"* 2>/dev/null | head -1)"
    finished=0
    [[ -n "$progress" ]] && finished=$(grep -ac 'API END   OnTransactionStep.*Transaction: Install' "$progress")
    echo "@@count $finished 88"
    sleep 2
  done
  wait "$job"
  code=$?
  # -125071, "a system reboot is needed to complete the transaction", arrives as
  # 113. Stopping Wine is that reboot.
  [[ $code == 0 || $code == 113 ]] || fail multisim "nipkg exit code $code"
  stop_wine
  [[ -f "$MULTISIM" ]] || fail multisim "multisim.exe is missing"
  remove "$disc" "$tool"
}

# NI also installs network services for its lab hardware. They start with Multisim,
# some listen to the whole local network, and nobody updates them any more.
# Multisim does not need them.
disable_services() {
  local service
  for service in lkClassAds lkTimeSync niauth NIDomainService nimDNSResponder NINetworkDiscovery NiSvcLoc; do
    wine reg add "HKLM\\System\\CurrentControlSet\\Services\\$service" /v Start /t REG_DWORD /d 4 /f ||
      fail multisim "disabling $service"
  done
  stop_wine
}

# Multisim's component database is a Jet 4.0 (Access) database. Jet's own setup
# refuses to run on many large disks because its free space check overflows, so
# do what its jetsetup.inf says directly.
install_database() {
  local jet="$CACHE/jet" sys="$PREFIX/drive_c/windows/syswow64" dll
  local dao="$PREFIX/drive_c/Program Files (x86)/Common Files/Microsoft Shared/DAO"
  remove "$jet"
  mkdir -p "$jet" "$dao"
  run tar -C "$jet" -xf "$CACHE/jet40.exe" && run tar -C "$jet" -xf "$jet/jetsetup.exe" &&
    run tar -C "$jet" -xf "$jet/jetsetup.cab" || fail database "unpacking"
  for dll in msjet40 msjter40 msrd2x40 msrd3x40 msrepl40 mswstr10 mswdat10 msjint40 \
    msexch40 msexcl40 msltus40 mspbde40 mstext40 msxbde40 msjtes40 expsrv vbajet32 \
    odbcji32 odbcjt32 oddbse32 odexl32 odfox32 odpdx32 odtext32 dao360; do
    cp "$jet/$dll.dll" "$sys/" || fail database "$dll"
  done
  cp "$jet/msjetol1.dll" "$sys/msjetoledb40.dll" && cp "$jet/dao360.dll" "$dao/" || fail database "copying"
  for dll in msjet40 msjetoledb40 msrd2x40 msrd3x40 msexch40 msexcl40 msltus40 mspbde40 \
    mstext40 msxbde40 msjtes40; do
    wine 'C:\windows\syswow64\regsvr32.exe' /s "C:\\windows\\syswow64\\$dll.dll" || fail database "registering $dll"
  done
  wine 'C:\windows\syswow64\regsvr32.exe' /s 'C:\Program Files (x86)\Common Files\Microsoft Shared\DAO\dao360.dll' || fail database "registering dao360"
  remove "$jet"
}

# NI only copies the setup programs of the HI-TECH C compilers (8051 and PIC).
# They have no silent mode, so a small program answers their questions. C is
# extra: if this fails, everything else still works.
install_compilers() {
  local setups="$PREFIX/drive_c/$SUITE/hitech" temp="$PREFIX/drive_c/windows/temp" setup
  local installed="$PREFIX/drive_c/Program Files (x86)/HI-TECH Software" folder compiler missing=0
  run cp "$HERE/hitech.cs" "$temp/hitech.cs"
  wine 'C:\windows\Microsoft.NET\Framework\v4.0.30319\csc.exe' /nologo /platform:x86 \
    '/out:C:\windows\temp\hitech.exe' 'C:\windows\temp\hitech.cs'
  while IFS='|' read -r setup folder compiler; do
    [[ -f "$installed/$folder/$compiler" ]] && continue
    # A folder from an attempt that was cut short makes the setup ask questions.
    remove "$installed/$folder"
    wine "$temp/hitech.exe" "$(wine_path "$setups/$setup")"
    if [[ ! -f "$installed/$folder/$compiler" ]]; then
      log "warning: $setup was not installed"
      missing=1
    fi
  done <<<"HC51-lite-9.60.exe|HC51|9.60/bin/c51.exe
picc-9_82-win.exe|PICC|9.82/bin/picc.exe"
  remove "$temp/hitech.exe" "$temp/hitech.cs"
  ((missing == 0))
}

# multisim-fixes.cs corrects what Wine gets wrong about Multisim's windows, and speeds up
# circuits. Its source goes next to it last, and tells the app which version is
# installed. If this fails, the next start tries again.
install_fixes() {
  local folder="$PREFIX/drive_c/$SUITE" temp="$PREFIX/drive_c/windows/temp"
  # In this Wine, Cmd+click locks the mouse inside a window, for games. Never lock it.
  wine reg add 'HKCU\Software\Wine\X11 Driver' /v GrabPointer /t REG_SZ /d n /f
  # Without this, only a black frame moves when a window inside Multisim is dragged.
  wine reg add 'HKCU\Control Panel\Desktop' /v DragFullWindows /t REG_SZ /d 1 /f
  # NI's licence check also looks for licence dongles, which cannot be used here.
  # Under Wine that means waiting five seconds for a Linux service at every start,
  # and then a search through the whole local network. Do without that library.
  wine reg add 'HKCU\Software\Wine\AppDefaults\multisim.exe\DllOverrides' /v haspsrm_win32 /t REG_SZ /d '' /f ||
    log "warning: Multisim will start more slowly"
  run cp "$HERE/multisim-fixes.cs" "$temp/MultisimFixes.cs" &&
    wine 'C:\windows\Microsoft.NET\Framework\v4.0.30319\csc.exe' /nologo /target:library /platform:x86 \
      '/out:C:\windows\temp\MultisimFixes.dll' 'C:\windows\temp\MultisimFixes.cs' &&
    run mv -f "$temp/MultisimFixes.dll" "$folder/" &&
    run mv -f "$temp/MultisimFixes.cs" "$folder/" || log "warning: the window fixes were not installed"
}

# Only these, for an installation from an earlier version of the app.
fixes() {
  trap on_stop TERM INT HUP
  find_wine && [[ -f "$MULTISIM" ]] || exit 1
  log "installing the window fixes"
  install_fixes
}

# Only the compilers, for an installation that does not have them.
compilers() {
  trap on_stop TERM INT HUP
  stage compilers
  find_wine || fail wine "Wine is missing"
  [[ -f "$MULTISIM" ]] || fail multisim "multisim.exe is missing"
  install_compilers || fail compilers "at least one was not installed"
  stop_wine
  echo "@@done"
}

# In the same order as the app, and only its own copies: any other Wine would first
# bring the Windows environment up to date, see refresh_prefix. When macOS is updated,
# the x86_64 one stays in use on macOS 27, but macOS 28 has no Rosetta for it any more.
find_wine() {
  local app apps=()
  [[ "$WINE_KIND" != arm64 ]] || apps=("$WINE_APP")
  ((${MACOS%%.*} >= 28)) || apps+=(MetalSharp-Wine-x86_64.app)
  for app in ${apps[@]+"${apps[@]}"}; do
    if [[ -x "$WINE_HOME/$app/Contents/MacOS/wine" ]]; then
      use_wine "$WINE_HOME/$app"
      return 0
    fi
  done
  return 1
}

# Whether this Mac has another Wine, for other programs.
other_wine() {
  local app
  for app in {,"$HOME"}/Applications/{*[Ww]ine*,CrossOver}.app {/opt/homebrew,/usr/local}/bin/wine; do
    [[ ! -e "$app" ]] || return 0
  done
  return 1
}

install() {
  local wine_app="$WINE_HOME/$WINE_APP"
  NO_COMPILERS="${1:-}"
  trap on_stop TERM INT HUP
  rm -f -- "$HANG_MARK"
  log "setup started"
  stage check
  # Multisim is there and only Wine is not, or not the right one any more: keep
  # Multisim, with its licence.
  HAVE_MULTISIM=no
  if [[ -f "$MULTISIM" && ! -f "$PREFIX/.setup-unfinished" ]]; then
    HAVE_MULTISIM=yes
    NEEDED_GB=8
  fi
  check_mac
  HAVE_WINE=no
  wine_is_ok "$wine_app" && HAVE_WINE=yes

  stage download
  download_all

  stage wine
  if [[ "$HAVE_WINE" != yes ]]; then
    [[ "$HAVE_MULTISIM" != yes ]] || touch "$NEW_WINE_MARK" || fail disk "cannot write to $PREFIX"
    unpack_wine
  fi
  name_wine "$wine_app"
  use_wine "$wine_app"
  if [[ "$HAVE_MULTISIM" == yes ]]; then
    refresh_prefix
    install_gecko
    stop_wine
    remove "$NEW_WINE_MARK" "$CACHE"
    log "Wine was put back"
    echo "@@done"
    return
  fi
  make_prefix

  stage dotnet
  install_dotnet
  make_fonts

  stage multisim
  install_multisim
  disable_services

  stage database
  install_database

  if [[ "$NO_COMPILERS" != --no-compilers ]]; then
    stage compilers
    install_compilers || echo "@@no-compilers"
  fi

  stage finish
  install_fixes
  stop_wine
  drop_screenshots
  echo "$WINE_VERSION" >"$PREFIX/.setup-complete"
  remove "$PREFIX/.setup-unfinished" "$CACHE"
  log "setup finished"
  echo "@@done"
}

# Everything goes, except the circuits in the Documents folder. The app moves
# itself to the Trash afterwards.
uninstall() {
  local cache was_used=no
  ls -d "$PREFIX"/drive_c/users/*/AppData/Roaming/"National Instruments/Circuit Design Suite" >/dev/null 2>&1 && was_used=yes
  find_wine && stop_wine
  remove "$PREFIX" "$WINE_HOME" "$CACHE"
  if [[ -e "$PREFIX" || -e "$WINE_HOME" ]]; then
    echo "@@fail remove"
    exit 1
  fi
  # Multisim makes these two in Documents by itself. Only empty folders go, so
  # circuits stay. Without a first start there are none, and macOS would ask for
  # access to Documents for nothing.
  if [[ $was_used == yes ]]; then
    find "$HOME/Documents/LabVIEW Data" "$HOME/Documents/National Instruments" -name .DS_Store -delete 2>/dev/null
    find "$HOME/Documents/LabVIEW Data" "$HOME/Documents/National Instruments" -mindepth 1 -type d -empty -delete 2>/dev/null
    rmdir "$HOME/Documents/LabVIEW Data" "$HOME/Documents/National Instruments" 2>/dev/null
  fi
  cache="$(getconf DARWIN_USER_CACHE_DIR)"
  remove "$cache$APP_ID" "$HOME/Library/Caches/$APP_ID" "$HOME/Library/HTTPStorages/$APP_ID" \
    "$HOME/Library/Preferences/$APP_ID.plist" "$HOME/Library/Saved Application State/$APP_ID.savedState"
  # Wine's own, unless there is another Wine that uses them too.
  other_wine || remove "${cache}com.metalsharp.wine" "${cache}org.winehq.wine" "${cache}mullion" "$HOME/Library/Logs/WineMetalGL"
  # FEX leaves these behind. rmdir only takes them if they are empty.
  rmdir "$HOME/.config/fex-emu/AppConfig" "$HOME/.config/fex-emu" "$HOME/.config" 2>/dev/null
  rm -f -- "${LOG:?}" "${RUN_LOG:?}" "${REPORT:?}"
  rmdir "$(dirname "$REPORT")" 2>/dev/null
  echo "@@done"
}

main() {
  mkdir -p "$(dirname "$LOG")"
  case "${1:-}" in
  install) install "${2:-}" ;;
  compilers) compilers ;;
  fixes) fixes ;;
  uninstall) uninstall ;;
  status) [[ -f "$MULTISIM" && ! -f "$PREFIX/.setup-unfinished" ]] && echo installed || echo "not installed" ;;
  *)
    echo "usage: setup.sh install [--no-compilers] | compilers | fixes | uninstall | status" >&2
    exit 2
    ;;
  esac
}

# On one line, so that bash has read the whole script before it starts: the app
# may be replaced with a newer version while this runs.
main "$@"; exit
