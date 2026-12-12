"""Ràpid app icon 2A: castell silhouette at dusk.

Writes icon-2a.svg. Render at 1024 x 1024, no transparency, no rounded corners
(iOS masks the shape). The tower is a 3 de 7: three levels of three with linked
arms, two, the crouching acotxador and the enxaneta with a raised hand, over a
pinya crowd. Every casteller stands on the shoulders below, with the lower
person's head between their legs.
"""
import sys

NAVY = "#1C2A3B"
SKY_TOP, SKY_BOTTOM = "#EDB65E", "#C8573A"
SUN = "#F7E2A8"
ROOFS = "#A9493A"


def person(P, C, px, u, yfeet, L, T, r, sh=0.44, waist=0.30, foot=0.36,
           legw=0.13, armup=False, bottom_extra=0):
    yh = yfeet - L
    top = yh - T
    for s in (-1, 1):
        hx_o = px + s * waist * u
        hx_i = px + s * (waist - legw - 0.02) * u
        fx_o = px + s * (foot + legw / 2) * u
        fx_i = px + s * (foot - legw / 2) * u
        P.append(f"M{hx_i:.1f} {yh-4:.1f} L{hx_o:.1f} {yh-4:.1f} "
                 f"L{fx_o:.1f} {yfeet+bottom_extra:.1f} L{fx_i:.1f} {yfeet+bottom_extra:.1f}Z")
    rr = 0.20 * u
    P.append(f"M{px-waist*u:.1f} {yh:.1f} L{px-sh*u:.1f} {top+rr:.1f} "
             f"Q{px-sh*u:.1f} {top:.1f} {px-sh*u+rr:.1f} {top:.1f} "
             f"L{px+sh*u-rr:.1f} {top:.1f} Q{px+sh*u:.1f} {top:.1f} {px+sh*u:.1f} {top+rr:.1f} "
             f"L{px+waist*u:.1f} {yh:.1f}Z")
    C.append((px, top - r - 0.05 * u, r))
    if armup:
        a = sh
        P.append(f"M{px+(a-0.14)*u:.1f} {top+0.04*u:.1f} L{px+(a+0.05)*u:.1f} {top-0.50*u:.1f} "
                 f"L{px+(a+0.07)*u:.1f} {top-0.86*u:.1f} "
                 f"Q{px+(a+0.15)*u:.1f} {top-0.95*u:.1f} {px+(a+0.23)*u:.1f} {top-0.86*u:.1f} "
                 f"L{px+(a+0.21)*u:.1f} {top-0.46*u:.1f} L{px+(a+0.02)*u:.1f} {top+0.20*u:.1f}Z")
    return top


def bar(P, x0, x1, y, h):
    P.append(f"M{x0:.1f} {y:.1f} L{x1:.1f} {y:.1f} L{x1:.1f} {y+h:.1f} L{x0:.1f} {y+h:.1f}Z")


def castell(cx, yfeet, u):
    P, C = [], []
    r, L, T = 0.16 * u, 0.44 * u, 0.74 * u
    y = yfeet
    for t in range(3):
        tops = [person(P, C, cx + (k - 1) * u, u, y, L, T, r,
                       bottom_extra=(90 if t == 0 else 0)) for k in range(3)]
        bar(P, cx - 1.3 * u, cx + 1.3 * u, tops[0] + 0.03 * u, 0.10 * u)
        y = tops[0] + 2
    tops = [person(P, C, cx + d * u, u, y, L, T, r) for d in (-0.5, 0.5)]
    bar(P, cx - 0.8 * u, cx + 0.8 * u, tops[0] + 0.03 * u, 0.10 * u)
    y = tops[0] + 2
    # acotxador: crouched over the two dosos, only the rounded back shows
    hw, hh = 0.27 * u, 0.26 * u
    P.append(f"M{cx-hw:.1f} {y+2:.1f} L{cx-hw:.1f} {y-hh*0.45:.1f} "
             f"Q{cx-hw:.1f} {y-hh:.1f} {cx-hw*0.1:.1f} {y-hh:.1f} "
             f"Q{cx+hw:.1f} {y-hh:.1f} {cx+hw:.1f} {y-hh*0.45:.1f} L{cx+hw:.1f} {y+2:.1f}Z")
    y = y - hh + 2
    person(P, C, cx, u * 0.8, y, L * 0.8, T * 0.8, r * 0.82,
           foot=0.30, armup=True)
    # pinya: a row of shoulders each side, packed into the ground
    step = 0.80 * u
    for side in (-1, 1):
        for k in range(5):
            px = cx + side * (1.55 * u + k * step)
            top = yfeet + 0.02 * u + k * 0.02 * u
            w, rr = 0.42 * u, 0.16 * u
            P.append(f"M{px-w:.1f} 1040 L{px-w:.1f} {top+rr:.1f} Q{px-w:.1f} {top:.1f} {px-w+rr:.1f} {top:.1f} "
                     f"L{px+w-rr:.1f} {top:.1f} Q{px+w:.1f} {top:.1f} {px+w:.1f} {top+rr:.1f} L{px+w:.1f} 1040Z")
            C.append((px, top - r - 0.05 * u, r))
    P.append(f"M0 {yfeet+0.55*u:.1f} L1024 {yfeet+0.55*u:.1f} L1024 1040 L0 1040Z")
    d = "".join(f'<path d="{p}"/>' for p in P)
    d += "".join(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{rr:.1f}"/>' for x, y, rr in C)
    return d


def roofs():
    # distant plaça rooftops, one paper layer behind the crowd
    return (f'<path d="M0 840 L70 840 L70 790 L190 790 L190 820 L250 820 L250 870 '
            f'L774 870 L774 800 L840 800 L840 770 L930 770 L930 825 L1024 825 L1024 1024 L0 1024Z" '
            f'fill="{ROOFS}" filter="url(#shadowS)"/>')


def icon():
    u, yfeet = 112, 905
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
<defs>
 <linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="{SKY_TOP}"/><stop offset="1" stop-color="{SKY_BOTTOM}"/></linearGradient>
 <filter id="shadow" x="-20%" y="-20%" width="140%" height="140%">
  <feDropShadow dx="0" dy="7" stdDeviation="7" flood-color="#000" flood-opacity="0.32"/></filter>
 <filter id="shadowS" x="-20%" y="-20%" width="140%" height="140%">
  <feDropShadow dx="0" dy="4" stdDeviation="5" flood-color="#000" flood-opacity="0.22"/></filter>
 <filter id="grain">
  <feTurbulence type="fractalNoise" baseFrequency="0.9" numOctaves="2" seed="4"/>
  <feColorMatrix values="0 0 0 0 0.5  0 0 0 0 0.45  0 0 0 0 0.4  0 0 0 0.10 0"/></filter>
</defs>
<rect width="1024" height="1024" fill="url(#sky)"/>
<circle cx="512" cy="430" r="318" fill="{SUN}" opacity="0.35"/>
<circle cx="512" cy="430" r="290" fill="{SUN}" filter="url(#shadowS)"/>
{roofs()}
<g fill="{NAVY}" filter="url(#shadow)">{castell(512, yfeet, u)}</g>
<rect width="1024" height="1024" filter="url(#grain)"/>
</svg>'''


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "icon-2a.svg"
    open(out, "w").write(icon())
