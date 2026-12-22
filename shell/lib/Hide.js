// The rule every hide list (media.hide, tray.hide, sound.hide, launcher.hide) follows.
.pragma library

// True when one of `names` (an id, a title, …) equals an entry of `hide`, in any case; "" never matches.
function named(hide, names) {
    if (hide.length === 0)
        return false;
    const folded = hide.map(i => String(i).toLowerCase());
    return names.some(n => (n ?? "") !== "" && folded.includes(String(n).toLowerCase()));
}
