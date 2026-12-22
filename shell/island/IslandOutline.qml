pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// The island's outline as a function of its numbers, without drawing
// anything: IslandShape's paths, and the idle dim's hole (lock/DimShade),
// so the hole is the island's own outline. shape() gives the outline and
// the frame as SVG paths in the coordinates of an IslandShape item (the
// top edge at y = pad), the lip as drawn and the bar's bottom.
QtObject {
    readonly property int pad: 1

    function clamp(v: real, lo: real, hi: real): real {
        return Math.max(lo, Math.min(hi, v));
    }

    // An elliptic arc to (x, y), or a line where a radius is about 0 (an SVG
    // arc divides by its radii). sweep 1 turns clockwise (a convex corner of
    // this clockwise outline), 0 counter-clockwise (a concave fillet).
    function arc(rx: real, ry: real, sweep: int, x: real, y: real): string {
        if (rx < 0.01 || ry < 0.01)
            return ` L ${x} ${y}`;
        return ` A ${rx} ${ry} 0 0 ${sweep} ${x} ${y}`;
    }

    function shape(hw: real, hh: real, hy: real, cr: real, fr: real, lw: real, depth: real, fh: real, tx: real, rise: real): var {
        // A lip without width has no depth either (it would be a spike)
        const ld = lw >= 1 ? depth : 0;
        // The stroke lies inside the outline: its edges are drawn half a px in
        const h = 0.5;
        // The centre line (this item's, from the inputs alone: its width
        // may not have caught up while they change)
        const cx = pad + fr + hw / 2;
        // 0 hanging from the edge .. 1 floating
        const q = clamp(hy / Theme.floatGap, 0, 1);
        const yBo = pad + hy + hh;
        const yB = yBo - h;
        const L = cx - hw / 2 + h;
        const R = cx + hw / 2 - h;
        // Hanging, the top runs one px above the edge, so its stroke is out
        // of sight
        const y0 = pad + hy + h - (1 - q) * (1 + h);
        const side = Math.max(0, yB - y0);

        // Top corners: the fillets give way to rounded corners as the header
        // floats down; only one of the two is drawn at a time
        const convex = clamp(q * cr - fr, 0, side / 2);
        const concave = Math.max(0, fr - q * cr);

        // The lip sits on the header's flat bottom. Its shoulders take room
        // from the bottom corners as it grows, never more than the header has.
        const attach = clamp(ld / Theme.lipShoulderHeight, 0, 1);
        const rFree = Math.min(cr, hw / 2, side / 2);
        const rLip = clamp((hw - lw) / 2 - Theme.lipShoulderWidth, 0, rFree);
        const rc = rFree + (rLip - rFree) * attach;
        const flat = Math.max(0, hw - 2 * rc);
        const sw = clamp((flat - lw) / 2, 0, Theme.lipShoulderWidth);
        const lipW = Math.max(0, Math.min(lw, flat - 2 * sw));
        const sh = Math.min(Theme.lipShoulderHeight, ld);
        const lr = Math.min(Theme.lipRadius, Math.max(0, ld - sh), lipW / 2);
        const lipL = cx - lipW / 2 + h;
        const lipR = cx + lipW / 2 - h;
        const yL = yBo + ld - h;

        const topR = Math.max(convex, concave);
        const topV = convex > 0 ? convex : Math.min(concave, Math.max(0, side - rc));
        const topSweep = convex > 0 ? 1 : 0;
        const xTL = L + convex - concave;
        const xTR = R - convex + concave;

        let outline = `M ${xTL} ${y0} L ${xTR} ${y0}`;
        outline += arc(topR, topV, topSweep, R, y0 + topV);
        outline += ` L ${R} ${yB - rc}` + arc(rc, rc, 1, R - rc, yB);
        outline += ` L ${lipR + sw} ${yB}` + arc(sw, sh, 0, lipR, yB + sh);
        outline += ` L ${lipR} ${yL - lr}` + arc(lr, lr, 1, lipR - lr, yL);
        outline += ` L ${lipL + lr} ${yL}` + arc(lr, lr, 1, lipL, yL - lr);
        outline += ` L ${lipL} ${yB + sh}` + arc(sw, sh, 0, lipL - sw, yB);
        outline += ` L ${L + rc} ${yB}` + arc(rc, rc, 1, L, yB - rc);
        outline += ` L ${L} ${y0 + topV}` + arc(topR, topV, topSweep, xTL, y0) + " Z";

        // The frame: inset in the lip, its tab rising towards the bar around
        // the open icon, with concave fillets where tab and frame meet
        let frame = "";
        const fL = lipL - h + Theme.frameInset;
        const fR = lipR + h - Theme.frameInset;
        if (fh >= 0.5 && ld > 0 && fR - fL >= 1) {
            const fB = yBo + ld - Math.min(Theme.frameInset, fh);
            const fT = fB - fh;
            const rF = Math.min(Theme.frameRadius, fh / 2, Math.max(0, fR - fL) / 2);
            const r0 = clamp(rise, 0, fT - yBo);
            const f0 = Math.min(Theme.tabFillet, r0 / 2);
            const tw = Theme.tabWidth;
            const lo = fL + rF + f0 + tw / 2;
            const hi = fR - rF - f0 - tw / 2;
            // The tab sinks into the frame as a side of it comes within a
            // tab's width (a closing lip narrowing past the open icon),
            // instead of being pushed along by that side
            const room = Math.min(cx + tx - lo, hi - cx - tx);
            const up = lo <= hi ? r0 * clamp(room / tw, 0, 1) : 0;
            const f = Math.min(f0, up / 2);
            const tc = clamp(cx + tx, lo, Math.max(lo, hi));
            const tr = Math.min(Theme.tabRadius, Math.max(0, up - f), tw / 2);
            const tL = tc - tw / 2;
            const tR = tc + tw / 2;
            const tT = fT - up;

            frame = `M ${fL + rF} ${fT}`;
            if (up > 0) {
                frame += ` L ${tL - f} ${fT}` + arc(f, f, 0, tL, fT - f);
                frame += ` L ${tL} ${tT + tr}` + arc(tr, tr, 1, tL + tr, tT);
                frame += ` L ${tR - tr} ${tT}` + arc(tr, tr, 1, tR, tT + tr);
                frame += ` L ${tR} ${fT - f}` + arc(f, f, 0, tR + f, fT);
            }
            frame += ` L ${fR - rF} ${fT}` + arc(rF, rF, 1, fR, fT + rF);
            frame += ` L ${fR} ${fB - rF}` + arc(rF, rF, 1, fR - rF, fB);
            frame += ` L ${fL + rF} ${fB}` + arc(rF, rF, 1, fL, fB - rF);
            frame += ` L ${fL} ${fT + rF}` + arc(rF, rF, 1, fL + rF, fT) + " Z";
        }

        return {
            outline: outline,
            frame: frame,
            lipW: lipW,
            lipL: lipL - h,
            barBottom: yBo
        };
    }
}
