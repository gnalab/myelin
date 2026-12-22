# shellcheck shell=sh
# Clipboard helper for Clipboard.qml: every cliphist call of the shell runs here,
# under umask 077 with fixed flags. Paths and limits come as arguments, never
# inside a command string.
#
#   watch <db> <state file> <max items> <max images> <images 1|0> <temp dir>
#       one event from `wl-paste --watch`; prints `<action> state=… bytes=… type=…`,
#       never the content
#   list <db> | copy <db> <id> <mime type> <temp dir> | delete <db> <id> | wipe <db>
#   primary <mime type> <temp dir>   the clipboard onto PRIMARY too; exit 1 when
#                                    nothing came, 3 when wl-copy --primary failed
#   pin <history db> <pinned db> <id> <temp dir>   prints the pinned copy's id
#   unpin <history db> <pinned db> <id> <temp dir> <max items> <max images>
#                                    back on top of the history when it is gone there
#   thumb <db> <id> <file> | exists <path>... | init <dir>... | empty <dir> | remove <file>...
#
# Clear rule (watch): empty text or a single NUL byte removes the newest entry
# only when the last event stored it (the state file); after a password manager
# copy (`sensitive`) or a skipped copy it removes nothing. A gone selection
# (`nil`) leaves the state file: Firefox/Zen clear as `nil` then empty text.
# Stored: text/plain, else the first of png, jpeg, gif, bmp, tiff, else a
# text/uri-list as text; at most $cap bytes (a bigger image: a placeholder).

set -u
umask 077

# The user's cliphist settings never change what the shell stores
unset CLIPHIST_DB_PATH CLIPHIST_MAX_ITEMS CLIPHIST_MAX_DEDUPE_SEARCH \
    CLIPHIST_MIN_STORE_LENGTH CLIPHIST_PREVIEW_WIDTH CLIPHIST_CONFIG_PATH

tab=$(printf '\t')
# cliphist's own limit (it drops anything longer silently): a bigger image becomes the placeholder
cap=5000000
# Image bytes kept at most (256 MiB): the session history is in RAM
budget=268435456
# Pins are never trimmed; pinning an equal entry replaces it
pins=1000000000
# Seconds a copy may take to arrive, so a stalling source can't hold up the
# watcher; reading also stops one byte past $cap. A copy cut off is not stored.
wait=10
pruned=

ch() {
    db=$1
    shift
    cliphist -config-path= -db-path "$db" -min-store-length 0 "$@"
}

# At most <n> entries; an equal copy anywhere in <db> goes (the new one is on top)
store() {
    ch "$1" -max-dedupe-search "$2" -max-items "$2" store
}

# The newest entry's id, or nothing
newest() {
    ch "$1" -preview-width 1 list 2>/dev/null | head -n 1 | cut -f 1
}

# Removed when the script ends
mktmp() {
    tmp=$(mktemp "$1/clip.XXXXXX") || exit 1
    trap 'rm -f "$tmp"' EXIT
}

watch() {
    db=$1 state=$2 max=$3 maximages=$4 images=$5 dir=$6
    ev=${CLIPBOARD_STATE:-data}
    # cliphist store reads it too ("clear" would delete its newest entry)
    unset CLIPBOARD_STATE
    type=-
    action=skipped
    record=skipped
    note=
    case $ev in
    sensitive | nil)
        # Read and dropped, never kept
        bytes=$(timeout "$wait" head -c $((cap + 1)) | wc -c)
        ;;
    *)
        mktmp "$dir"
        # late: cut off by the time
        late=0
        timeout "$wait" head -c $((cap + 1)) >"$tmp" || late=1
        bytes=$(wc -c <"$tmp")
        types=$(wl-paste --list-types 2>/dev/null)
        if printf '%s\n' "$types" | grep -q '^text/plain'; then
            type=text
            nonnul=$(tr -d '\000' <"$tmp" | head -c 1 | wc -c)
            if [ "$late" = 1 ] && [ "$bytes" -le "$cap" ]; then
                # Cut off: what came is not the copy (nor a clear)
                note=" timeout"
            elif [ "$bytes" -eq 0 ] || { [ "$bytes" -eq 1 ] && [ "$nonnul" -eq 0 ]; }; then
                type=clear
                last=$(cat "$state" 2>/dev/null)
                top=$(newest "$db")
                if [ -n "$top" ] && [ "$top" = "$last" ]; then
                    printf '%s\n' "$top" | ch "$db" delete && action=cleared
                fi
            elif [ "$bytes" -gt "$cap" ]; then
                note=" too-large"
            elif [ "$nonnul" -eq 0 ]; then
                :
            else
                keep "$db" "$max"
            fi
        else
            for t in image/png image/jpeg image/gif image/bmp image/tiff; do
                if printf '%s\n' "$types" | grep -qx "$t"; then
                    type=$t
                    break
                fi
            done
            if [ "$type" != - ]; then
                if [ "$images" = 1 ] && fetch "$type"; then
                    if [ "$bytes" -gt "$cap" ]; then
                        # The "Image too large" row; a pick copies nothing
                        printf '\001myelin:too-large %s' "$type" >"$tmp"
                        note=" too-large"
                    fi
                    keep "$db" "$max"
                    [ "$action" = stored ] && prune "$db" "$maximages"
                fi
            elif printf '%s\n' "$types" | grep -qx 'text/uri-list'; then
                # Stored as text: it pastes as the list of URLs
                type=text/uri-list
                if fetch "$type"; then
                    if [ "$bytes" -gt "$cap" ]; then
                        note=" too-large"
                    else
                        keep "$db" "$max"
                    fi
                fi
            fi
        fi
        ;;
    esac
    [ "$ev" = nil ] || printf '%s\n' "$record" >"$state"
    printf '%s state=%s bytes=%s type=%s%s%s\n' "$action" "$ev" "$bytes" "$type" "$note" "${pruned:+ pruned=$pruned}"
}

# <type>'s data into $tmp and its size into $bytes; fails when nothing came or it timed out
fetch() {
    late=0
    timeout "$wait" sh -c 'wl-paste --no-newline --type "$1" | head -c "$2" >"$3"' sh "$1" $((cap + 1)) "$tmp" || late=1
    bytes=$(wc -c <"$tmp")
    if [ "$late" = 1 ] && [ "$bytes" -le "$cap" ]; then
        note=" timeout"
        return 1
    fi
    [ "$bytes" -gt 0 ]
}

# Sets action and record when the newest entry changed (cliphist skips whitespace only)
keep() {
    before=$(newest "$1")
    store "$1" "$2" <"$tmp"
    after=$(newest "$1")
    if [ -n "$after" ] && [ "$after" != "$before" ]; then
        action=stored
        record=$after
    fi
}

# Keeps the newest <n> image entries of <db> within $budget bytes; deletes the older ones
prune() {
    old=$(ch "$1" -preview-width 1 list 2>/dev/null | grep -E "^[0-9]+$tab\\[\\[ binary data " | {
        n=0 total=0
        while IFS="$tab" read -r id preview; do
            # [[ binary data <size> <unit> <format> <w>x<h> ]]
            size=${preview#"[[ binary data "}
            unit=${size#* }
            unit=${unit%% *}
            size=${size%% *}
            case $unit in
            KiB) size=$((size * 1024)) ;;
            MiB) size=$((size * 1048576)) ;;
            esac
            n=$((n + 1))
            total=$((total + size))
            if [ "$n" -gt "$2" ] || [ "$total" -gt "$budget" ]; then
                printf '%s\n' "$id"
            fi
        done
    })
    if [ -n "$old" ]; then
        printf '%s\n' "$old" | ch "$1" delete && pruned=$(printf '%s\n' "$old" | wc -l)
    fi
}

# Fails, copying nothing, when the entry is gone or empty: an empty clipboard
# would read as a clear
copy() {
    db=$1 id=$2 type=$3
    mktmp "$4"
    ch "$db" decode "$id" >"$tmp" || exit 1
    [ -s "$tmp" ] || exit 1
    wl-copy --type "$type" <"$tmp"
}

# For Shift+Insert. Read from the clipboard, not by id (the watcher re-stores
# the pick and dedupe deletes the old id). On failure the service sends other
# keys, so a terminal never pastes an old PRIMARY.
primary() {
    # A password manager's offer never goes to PRIMARY (it would outlive the manager's clearing)
    wl-paste --list-types 2>/dev/null | grep -qx x-kde-passwordManagerHint && exit 1
    mktmp "$2"
    fetch "$1" && [ "$bytes" -le "$cap" ] || exit 1
    wl-copy --primary --type "$1" <"$tmp" || exit 3
    # ... nor stays there when it landed between that check and the fetch
    if wl-paste --list-types 2>/dev/null | grep -qx x-kde-passwordManagerHint; then
        wl-copy --primary --clear
        exit 1
    fi
}

# Fails when <db> didn't take $tmp (cliphist silently drops oversized or blank text)
taken() {
    after=$(newest "$1")
    if [ -z "$after" ] || [ "$after" = "$2" ]; then
        echo "clipboard.sh: cliphist did not store the entry ($(wc -c <"$tmp") bytes)" >&2
        return 1
    fi
}

pin() {
    mktmp "$4"
    ch "$1" decode "$3" >"$tmp" || exit 1
    [ -s "$tmp" ] || exit 1
    before=$(newest "$2")
    store "$2" "$pins" <"$tmp" || exit 1
    taken "$2" "$before" || exit 1
    printf '%s\n' "$after"
}

unpin() {
    hdb=$1 pdb=$2 id=$3 max=$5 maximages=$6
    mktmp "$4"
    ch "$pdb" decode "$id" >"$tmp" || exit 1
    [ -s "$tmp" ] || exit 1
    if ! inhistory "$hdb" "$pdb" "$id"; then
        if [ "$(wc -c <"$tmp")" -gt "$cap" ]; then
            echo "clipboard.sh: the entry is over $cap bytes, too large for the history; it stays pinned" >&2
            exit 1
        fi
        before=$(newest "$hdb")
        store "$hdb" "$max" <"$tmp" || exit 1
        taken "$hdb" "$before" || exit 1
        prune "$hdb" "$maximages"
    fi
    printf '%s\n' "$id" | ch "$pdb" delete
}

# History <db> holds $tmp: same preview as pinned <id> and same checksum
inhistory() {
    preview=$(ch "$2" -preview-width 400 list 2>/dev/null | grep "^$3$tab" | cut -f 2-)
    sum=$(cksum <"$tmp")
    found=$(ch "$1" -preview-width 400 list 2>/dev/null | while IFS="$tab" read -r hid hpreview; do
        if [ "$hpreview" = "$preview" ] && [ "$(ch "$1" decode "$hid" | cksum)" = "$sum" ]; then
            echo yes
            break
        fi
    done)
    [ -n "$found" ]
}

cmd=${1:-}
[ $# -gt 0 ] && shift
case $cmd in
watch) watch "$@" ;;
list) ch "$1" -preview-width 400 list ;;
copy) copy "$@" ;;
primary) primary "$@" ;;
pin) pin "$@" ;;
unpin) unpin "$@" ;;
delete) printf '%s\n' "$2" | ch "$1" delete ;;
wipe) ch "$1" wipe ;;
thumb)
    if ! ch "$1" decode "$2" >"$3.part"; then
        rm -f "$3.part"
        exit 1
    fi
    mv -f "$3.part" "$3"
    ;;
init) mkdir -p "$@" && chmod 700 "$@" ;;
empty)
    for f in "$1"/*; do
        if [ -f "$f" ]; then rm -f -- "$f"; fi
    done
    ;;
remove) rm -f -- "$@" ;;
exists)
    for p in "$@"; do
        if [ -e "$p" ]; then printf '%s\n' "$p"; fi
    done
    ;;
*)
    echo "clipboard.sh: unknown command: $cmd" >&2
    exit 2
    ;;
esac
