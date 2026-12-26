#!/usr/bin/env bash
# Test en installeert Stremio Native op een geroote LG-tv, vanaf een telefoon met Termux
# (pkg install openssh curl) of een computer. De tv heeft Homebrew Channel nodig met SSH aan.
#
#   curl -fsSL https://jochemdu.github.io/egn-test/tv-test.sh | bash -s -- <tv-adres> [opdracht]
#
#   (geen)    controleert de tv en de app, start de app en stelt vragen over beeld en geluid
#   check     controleert alleen, zonder de app te starten of te sluiten
#   install   zet de nieuwste versie van egn-test op de tv en test die daarna
#
# Het verslag blijft op je eigen toestel. Adressen, e-mailadressen en serienummers staan er niet in.
# Broncode en tests: tools/tv-test.sh en tests/tools/test-tv-test.sh in het project.
set -u

ID=stremio-native-fast.app
REPO=https://jochemdu.github.io/egn-test
TV_IPK=/media/developer/temp/egn-test.ipk

# ---- Het deel dat op de tv draait (busybox sh): regels "SOORT|tekst" ----
# TV_ROOT is leeg op een tv; de tests zetten er een map mee klaar die op een tv lijkt.
tv_script() {
    cat <<'TV_SCRIPT'
ROOT="${TV_ROOT:-}"
MODE="$1"; ID="$2"
APP="$ROOT/media/developer/apps/usr/palm/applications/$ID"
PROGRAMS="stremio-native bin/ffmpeg bin/stream-server"

json() { sed -n "s/.*\"$2\"[[:space:]]*:[[:space:]]*\"\([^\"]*\)\".*/\1/p" "$1" 2>/dev/null | head -n 1; }
pid() { set -- $(pidof stremio-native 2>/dev/null); echo "${1:-}"; }
not_executable() {
    list=""
    for p in $PROGRAMS; do [ -f "$APP/$p" ] && [ ! -x "$APP/$p" ] && list="$list $p"; done
    echo "${list# }"
}

check_tv() {
    os="$ROOT/var/run/nyx/os_info.json"; device="$ROOT/var/run/nyx/device_info.json"
    model=$(json "$device" product_id)
    echo "INFO|${model:-onbekend model}, webOS $(json "$os" webos_release), firmware $(json "$os" webos_manufacturing_version)"
    echo "INFO|kernel $(uname -r) $(uname -m), $(sed -n 's/^MemAvailable: *\([0-9]*\).*/\1/p' /proc/meminfo) kB geheugen vrij"
    [ "$(id -u)" = 0 ] && echo "OK|ingelogd als root" || echo "LET OP|niet ingelogd als root: een deel van de controles lukt niet"
    set -- $(df -k "$ROOT/media/developer" 2>/dev/null | tail -n 1)
    [ $# -eq 5 ] && free="$3" || free="${4:-0}"
    if [ "$free" -lt 102400 ] 2>/dev/null; then echo "LET OP|nog maar $((free / 1024)) MB vrij voor apps"
    else echo "OK|$((free / 1024)) MB vrij voor apps"; fi
}

check_libraries() {
    if [ -f "$APP/stremio-native" ] && [ -x "$ROOT/lib/ld-linux.so.3" ]; then
        # De lader van de tv zoekt elke bibliotheek en functie op, zonder de app te starten.
        missing=$(LD_WARN=yes LD_BIND_NOW=yes "$ROOT/lib/ld-linux.so.3" --list "$APP/stremio-native" 2>&1 < /dev/null \
            | grep -E "not found|undefined symbol|cannot open|symbol lookup error" | head -n 5)
        if [ -n "$missing" ]; then echo "$missing" | while read -r line; do echo "FOUT|ontbreekt op deze tv: $line"; done
        else echo "OK|de tv heeft alle bibliotheken en functies die de app nodig heeft"; fi
        return
    fi
    for lib in ld-linux.so.3 libSDL2-2.0.so.0 libGLESv2.so.2 libluna-service2.so.3 libglib-2.0.so.0; do
        [ -e "$ROOT/lib/$lib" ] || [ -e "$ROOT/usr/lib/$lib" ] || echo "FOUT|ontbreekt op deze tv: $lib"
    done
}

check_app() {
    if [ ! -f "$APP/appinfo.json" ]; then
        echo "FOUT|de app staat niet op de tv; draai dit script met 'install' achter het adres"
        return 1
    fi
    echo "OK|versie $(json "$APP/appinfo.json" version) staat op de tv"
    grep -q '"requiredACG"' "$APP/appinfo.json" \
        && echo "LET OP|requiredACG staat in appinfo.json: webOS 26 neemt de app daardoor rechten af (oude versie?)"
    list=$(not_executable)
    [ -n "$list" ] && echo "FOUT|niet uitvoerbaar: $list" || echo "OK|de programma's zijn uitvoerbaar"
    if [ -x "$APP/bin/ffmpeg" ]; then
        version=$("$APP/bin/ffmpeg" -version 2>&1 < /dev/null | head -n 1 | cut -c1-40)
        case "$version" in
            "ffmpeg version"*)
                echo "OK|geluid omzetten kan: $version"
                if "$APP/bin/ffmpeg" -hide_banner -bsfs 2>/dev/null < /dev/null | grep -q '^ *setts *$'; then
                    echo "OK|geluid verschuiven kan (Audio Delay)"
                else
                    echo "LET OP|deze ffmpeg kan geen geluid verschuiven: Audio Delay ontbreekt in de speler"
                fi ;;
            *) echo "FOUT|ffmpeg start niet, DTS-geluid omzetten lukt niet: $version" ;;
        esac
    fi
    rights=$(find "$ROOT/var/luna-service2-dev" "$ROOT/var/palm/ls2-dev" -path "*client-permissions*" -name "*$ID*" 2>/dev/null)
    if [ -z "$rights" ]; then echo "INFO|de rechten van de app zijn niet gevonden op deze webOS-versie"
    elif cat $rights | grep -qE '"(application\.launcher|public|all)"'; then echo "OK|de app heeft rechten op de tv (application.launcher)"
    else echo "FOUT|de tv gaf de app geen rechten: YouTube en browser openen en de taal lezen lukken niet"; fi
}

start_app() {
    luna-send -n 1 luna://com.webos.applicationManager/closeByAppId "{\"id\":\"$ID\"}" < /dev/null > /dev/null 2>&1
    sleep 2
    luna-send -n 1 luna://com.webos.applicationManager/launch "{\"id\":\"$ID\"}" < /dev/null > /dev/null 2>&1
    i=0; while [ -z "$(pid)" ] && [ $i -lt 15 ]; do sleep 1; i=$((i + 1)); done
    first=$(pid)
    if [ -z "$first" ]; then echo "FOUT|de app start niet"; return 1; fi
    sleep 8
    if [ "$(pid)" != "$first" ]; then echo "FOUT|de app start wel, maar stopt meteen weer"; return 1; fi
    echo "OK|de app is gestart en blijft draaien ($(sed -n 's/^VmRSS:[^0-9]*\([0-9]*\).*/\1/p' "$ROOT/proc/$first/status") kB geheugen)"
    window=$(sed -n 's/.*\[start\] window \([0-9x]*\).*/\1/p' "$ROOT/proc/$first/root/tmp/$ID.log" 2>/dev/null | head -n 1)
    [ -n "$window" ] && echo "OK|venster $window" || echo "FOUT|de app draait, maar opende geen venster"
    url=http://127.0.0.1:11470/heartbeat
    answer=$(wget -q -O - "$url" < /dev/null 2>/dev/null || curl -s -m 5 "$url" < /dev/null 2>/dev/null)
    [ -n "$answer" ] && echo "OK|de streamserver antwoordt" || echo "FOUT|de streamserver antwoordt niet"
}

show_log() {
    running=$(pid)
    if [ -z "$running" ]; then echo "LET OP|de app draait niet (meer), dus er is geen logboek"; return; fi
    log="$ROOT/proc/$running/root/tmp/$ID.log"
    if [ ! -r "$log" ]; then echo "INFO|het logboek van de app is niet te lezen"; return; fi
    grep -iE "refused|denied|not permitted|could not|failed|error" "$log" | tail -n 12 | while read -r line; do echo "LET OP|$line"; done
    echo "LOG|--- laatste regels van het logboek"
    tail -n 60 "$log" | while read -r line; do echo "LOG|$line"; done
}

install_app() {
    package="$ROOT$3"; result="$package.log"
    luna-send -i luna://com.webos.appInstallService/dev/install "{\"id\":\"$ID\",\"ipkUrl\":\"$3\",\"subscribe\":true}" \
        < /dev/null > "$result" 2>&1 &
    sender=$!
    i=0
    while [ $i -lt 120 ] && ! grep -qE '"state" *: *"(installed|install failed)"' "$result"; do sleep 1; i=$((i + 1)); done
    kill "$sender" 2>/dev/null
    if grep -q '"state" *: *"installed"' "$result"; then
        for p in $(not_executable); do chmod 755 "$APP/$p"; done
        echo "OK|geinstalleerd: versie $(json "$APP/appinfo.json" version)"
    else
        reason=$(json "$result" reason); [ -n "$reason" ] || reason=$(json "$result" errorText)
        echo "FOUT|de tv weigerde het pakket: ${reason:-geen antwoord binnen 2 minuten}"
    fi
    rm -f "$package" "$result"
}

main() {
    case "$MODE" in
        check) check_tv; check_app; check_libraries ;;
        start) start_app ;;
        log) show_log ;;
        install) install_app "$@" ;;
    esac
}
main "$@" < /dev/null
TV_SCRIPT
}

# ---- Het deel dat op de telefoon draait ----

usage() {
    echo "Gebruik: curl -fsSL $REPO/tv-test.sh | bash -s -- <tv-adres> [check|install]"
    echo "Voorbeeld: ... | bash -s -- 192.168.1.50"
}

tv() {
    ssh -o ConnectTimeout=10 -o ServerAliveInterval=15 -o StrictHostKeyChecking=accept-new \
        -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa \
        -o ControlMaster=auto -o ControlPath="$WORK/ssh" -o ControlPersist=600 \
        -p "${TV_PORT:-22}" "root@$ADDRESS" "$@"
}

# Wat iemand anders niet hoeft te zien: webadressen (met sleutels), e-mail en adressen in huis.
hide_private() {
    sed -E -e 's#[a-zA-Z][a-zA-Z0-9+.-]*://[^ "]+#<adres>#g' \
           -e 's#[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z0-9.-]+#<e-mail>#g' \
           -e 's#(^|[^0-9.])([0-9]{1,3}\.){3}[0-9]{1,3}($|[^0-9.])#\1<ip>\3#g'
}

show() { # leest regels "SOORT|tekst", telt ze en bewaart ze in het verslag
    local kind text color
    while IFS='|' read -r kind text; do
        case "$kind" in
            OK) GOOD=$((GOOD + 1)); color=32 ;;
            FOUT) WRONG=$((WRONG + 1)); color=31 ;;
            "LET OP") WARNED=$((WARNED + 1)); color=33 ;;
            LOG) printf '%s\n' "$text" >> "$REPORT"; continue ;;
            *) color=0 ;;
        esac
        printf '%-7s %s\n' "$kind" "$text" >> "$REPORT"
        if [ -t 1 ]; then printf '\033[%sm%-7s\033[0m %s\n' "$color" "$kind" "$text"; else printf '%-7s %s\n' "$kind" "$text"; fi
    done
}

on_tv() { # on_tv <onderdeel> [pakket]
    tv_script | tv "sh -s -- $1 $ID ${2:-}" > "$WORK/answer" 2> "$WORK/problem" \
        || echo "FOUT|de verbinding met de tv viel weg bij '$1'" >> "$WORK/answer"
    hide_private < "$WORK/answer" > "$WORK/lines"
    show < "$WORK/lines"
}

install_package() {
    local manifest="$WORK/manifest.json" package="$WORK/app.ipk" url sha actual
    echo "Nieuwste versie ophalen..."
    curl -fsSL "$REPO/$ID.manifest.json" -o "$manifest" || { echo "FOUT: $REPO is niet te lezen."; return 1; }
    url=$(sed -n 's/.*"ipkUrl" *: *"\(https:[^"]*\)".*/\1/p' "$manifest" | head -n 1)
    sha=$(sed -n 's/.*"sha256" *: *"\([0-9a-f]\{64\}\)".*/\1/p' "$manifest" | head -n 1)
    [ -n "$url" ] && [ -n "$sha" ] || { echo "FOUT: de gegevens van de nieuwste versie kloppen niet."; return 1; }
    curl -fsSL "$url" -o "$package" || { echo "FOUT: het pakket is niet op te halen."; return 1; }
    actual=$(sha256sum "$package" | cut -d' ' -f1)
    [ "$actual" = "$sha" ] || { echo "FOUT: het pakket is beschadigd (controlegetal klopt niet). Er is niets geinstalleerd."; return 1; }
    echo "Naar de tv sturen en installeren (duurt ongeveer een minuut)..."
    tv "mkdir -p \"\${TV_ROOT:-}${TV_IPK%/*}\" && cat > \"\${TV_ROOT:-}$TV_IPK\" && chmod 644 \"\${TV_ROOT:-}$TV_IPK\"" < "$package" \
        || { echo "FOUT: het pakket kon niet naar de tv."; return 1; }
    on_tv install "$TV_IPK"
    [ "$WRONG" -eq 0 ]
}

explain_login_problem() {
    echo "FOUT: kan niet inloggen op $ADDRESS."
    if grep -q "IDENTIFICATION HAS CHANGED" "$WORK/problem"; then
        echo "Dit toestel kent op dit adres een andere tv. Dat klopt als je in een ander huis bent, waar een tv"
        echo "hetzelfde adres heeft, of als SSH op de tv opnieuw is ingesteld. Alleen dan: vergeet de oude met"
        echo "  ssh-keygen -R $ADDRESS"
        echo "en draai dit script opnieuw."
    elif grep -q "Permission denied" "$WORK/problem"; then
        echo "Het wachtwoord klopt niet, of de tv laat alleen een sleutel toe."
    else
        echo "Staat de tv aan, zit je op dezelfde wifi en staat SSH aan in Homebrew Channel?"
        tail -n 2 "$WORK/problem"
    fi
}

ask_questions() {
    [ -z "${EGN_NO_QUESTIONS:-}" ] && (: < /dev/tty) 2>/dev/null || return 0
    local question answer
    echo; echo "Kijk nu op de tv. Antwoord met j (ja), n (nee) of enter (overslaan)."
    while IFS= read -r question <&3; do
        printf '  %s ' "$question" > /dev/tty
        read -r answer < /dev/tty || return 0
        case "$answer" in
            [jJyY]*) echo "OK|$question ja" ;;
            [nN]*) echo "FOUT|$question nee" ;;
            *) echo "INFO|$question overgeslagen" ;;
        esac >> "$WORK/answers"
    done 3<<'QUESTIONS'
Zie je het startscherm van de app?
Werken de pijltjes, OK en BACK?
Werkt de aanwijzer van de Magic Remote?
Speelt een film met beeld?
Hoor je geluid?
Zie je ondertitels als je ze aanzet?
Kun je vooruit- en terugspoelen?
Speelt een trailer?
Speelt een live-tv-zender?
Werken de gekleurde knoppen?
QUESTIONS
    [ -f "$WORK/answers" ] && show < "$WORK/answers" > /dev/null
}

main() {
    ADDRESS="${1:-}"; local command="${2:-test}"
    [ -n "$ADDRESS" ] || { usage; return 2; }
    case "$ADDRESS" in *[!A-Za-z0-9.:-]* | -*) echo "FOUT: '$ADDRESS' is geen tv-adres."; usage; return 2 ;; esac
    case "$command" in test | check | install) ;; *) echo "FOUT: '$command' ken ik niet."; usage; return 2 ;; esac
    local tool
    for tool in ssh curl sha256sum; do
        command -v "$tool" > /dev/null || { echo "FOUT: $tool ontbreekt. In Termux: pkg install openssh curl coreutils"; return 2; }
    done

    GOOD=0; WRONG=0; WARNED=0
    WORK=$(mktemp -d) || return 2
    trap 'tv -O exit > /dev/null 2>&1; rm -rf "$WORK"' EXIT
    REPORT="$PWD/egn-test-$(date +%Y%m%d-%H%M%S).txt"
    echo "Inloggen op de tv als root (wachtwoord van Homebrew Channel, standaard: alpine)"
    if ! tv true < /dev/null 2> "$WORK/problem"; then
        explain_login_problem
        return 1
    fi
    echo "Test van $ID, $(date '+%Y-%m-%d %H:%M')" > "$REPORT"

    if [ "$command" = install ]; then install_package || { rm -f "$REPORT"; return 1; }; fi
    on_tv check
    if [ "$command" != check ] && ! grep -q "staat niet op de tv" "$WORK/lines"; then
        echo "De app start nu op de tv..."
        on_tv start
        ask_questions
        on_tv log
    fi
    echo "Uitslag: $GOOD goed, $WARNED let op, $WRONG fout" | tee -a "$REPORT"
    echo "Verslag: $REPORT"
    [ "$WRONG" -eq 0 ]
}

# Op de laatste regel: een half opgehaald script doet niets.
main "$@"
