// The rule every hide list (media.hide, tray.hide, sound.hide,
// launcher.hide) follows, for the module that reads it and its gallery
// fixture.
.pragma library

// `hide` names a thing: one of its `names` (an id, a title, …) equals an
// entry of `hide`, in any case. An empty name never matches.
function named(hide, names) {
    if (hide.length === 0)
        return false;
    const folded = hide.map(i => String(i).toLowerCase());
    return names.some(n => (n ?? "") !== "" && folded.includes(String(n).toLowerCase()));
}
