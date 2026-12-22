// File URLs of local paths.
.pragma library

// An absolute path as a file URL, each folder and the name percent-encoded (so "#", "?", "%" and spaces
// stay part of the path); "" for ""
function fromPath(path) {
    return path === "" ? "" : "file://" + path.split("/").map(encodeURIComponent).join("/");
}
