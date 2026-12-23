.pragma library

.import "../../lib/Url.js" as Url

// The apps the theme export writes for, in the panel's order: `id` (the key theme.export.<id> and the
// template theme/export/<id>.template), the `file` matugen writes into <state>/theme/, the `line` the app's
// own config takes to read it (given the file's absolute path; README says where), and the post_hook that
// reloads running instances (run by sh -c; "" where the app watches the file or reads it only at start).
// pkill matches the process name, which in a Nix build is the wrapped `.<app>-wrapped` (cut to 15 bytes).
var all = [
    {
        id: "gtk4",
        file: "gtk4.css",
        line: p => `@import url("${Url.fromPath(p)}");`,
        hook: ""
    },
    {
        id: "gtk3",
        file: "gtk3.css",
        line: p => `@import url("${Url.fromPath(p)}");`,
        hook: ""
    },
    {
        id: "qt6ct",
        file: "qt6ct-colors.conf",
        line: p => `color_scheme_path=${p}`,
        hook: ""
    },
    {
        id: "niri",
        file: "niri.kdl",
        line: p => `include optional=true ${JSON.stringify(p)}`,
        hook: ""
    },
    {
        id: "hyprland",
        file: "hyprland.lua",
        // pcall: a missing file is no config error; Hyprland watches the file only from the reload that
        // found it
        line: p => `pcall(require, ${JSON.stringify(p)})`,
        hook: ""
    },
    {
        id: "kitty",
        file: "kitty.conf",
        line: p => `include ${p}`,
        hook: "pkill -USR1 -x 'kitty|\\.kitty-wrapped'"
    },
    {
        id: "foot",
        file: "foot.ini",
        line: p => `include=${p}`,
        hook: ""
    },
    {
        id: "alacritty",
        file: "alacritty.toml",
        line: p => `import = [${JSON.stringify(p)}]`,
        hook: ""
    },
    {
        id: "ghostty",
        file: "ghostty.conf",
        line: p => `config-file = ?${p}`,
        hook: "pkill -USR2 -x 'ghostty|\\.ghostty-wrappe'"
    }
];
