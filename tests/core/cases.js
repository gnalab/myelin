// The inputs every function of lib/ runs over (lib.qml)
.pragma library

var percent = [0, 1, 0.5, 0.425, 0.005, 0.015, 0.0049, 0.995, 0.994999, 0.145, 0.285, 1.005, 0.123456, 1e-9,
    1.5, 2, -0.005, -0.015, -0.2, -0.5, NaN, Infinity, -Infinity, undefined, null, "0.5", "", true, 0.825, 1 / 3];

var markup = ["", "plain", "<b>bold</b> text", "a&amp;b", "&lt;b&gt;", "&LT;x&GT;", "&Amp; &aMp;",
    "&quot;q&quot; &apos;a&apos;", "&#39;", "&#x27;", "&#X41;", "&#65;", "&#0;", "&#x110000;", "&#1114111;",
    "&#xFFFFFFFFFF;", "&#99999999999999999999;", "&#X1f600;", "&#128512;", "&nbsp;", "a&nbsp;&nbsp;b",
    "&NBSP;x", "&#160;", "&hellip;", "&constructor;", "&toString;", "&__proto__;", "&amp;lt;", "&amp;amp;",
    "&amp;nbsp;", "&;", "&#;", "&#x;", "& amp;", "&amp", "a\n\nb\t c", "  lead trail  ", "<p>one</p><p>two</p>",
    "<P>one</P>two", "line<br>break", "x<br/>y", "x<BR />y", "a</div>b", "<a href=\"u\">link</a>",
    "<img src=x>", "a < b", "a <b c", "日本 &#x1F600; 😀", "é", "<b>&amp;</b>&lt;i&gt;",
    "&#10;next", "first&#10;second", "1 &lt; 2 &amp;&amp; 3 &gt; 2", "<br>\n  <br>second", "  \n  third",
    "x\r\ny", "&nbsp;\nnext", "<i>&lt;</i><br>&gt;", "&#9;tab", " nb ", "&lt;br&gt;split?"];

var escape = ["", "plain", "a&b", "<b>", "a>b", "&amp;", "\"'", "日本", "&<>&<>", "&lt;", "<font color=\"red\">"];

// PeekView's pairing code goes through the escape one code point at a time
var chars = Array.from("0123456789<>&\"' a日😀");
