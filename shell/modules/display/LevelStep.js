.pragma library

// One key step of a level, 0..1: display.step (percent) of `settings` (the Settings singleton), for Brightness
// and its gallery fixture
function of(settings) {
    return settings.values.display.step / 100;
}
