import math
def fig(x,y,s,shirt="#C94A3A",skin="#E6B98F",helmet=False,arm=False):
    # x,y = feet centre; s = scale (figure height ~ 7 heads)
    h=7*s; w=2.2*s
    g=[]
    top=y-h
    # legs (white trousers)
    g.append(f'<rect x="{x-w*0.42}" y="{y-h*0.45}" width="{w*0.38}" height="{h*0.45}" rx="{s*0.18}" fill="#F7F1E6"/>')
    g.append(f'<rect x="{x+w*0.04}" y="{y-h*0.45}" width="{w*0.38}" height="{h*0.45}" rx="{s*0.18}" fill="#EDE5D6"/>')
    # torso
    g.append(f'<rect x="{x-w/2}" y="{top+h*0.16}" width="{w}" height="{h*0.42}" rx="{s*0.45}" fill="{shirt}"/>')
    # faixa
    g.append(f'<rect x="{x-w/2}" y="{y-h*0.5}" width="{w}" height="{h*0.09}" fill="#1B2A3A"/>')
    # arm raised
    if arm:
        g.append(f'<rect x="{x+w*0.38}" y="{top-h*0.08}" width="{w*0.28}" height="{h*0.4}" rx="{s*0.14}" fill="{shirt}" transform="rotate(12 {x+w*0.5} {top+h*0.25})"/>')
    # head
    g.append(f'<ellipse cx="{x}" cy="{top+h*0.08}" rx="{s*0.52}" ry="{s*0.6}" fill="{skin}"/>')
    g.append(f'<path d="M{x+s*0.1} {top+h*0.08-s*0.58} a{s*0.52} {s*0.6} 0 0 1 0 {s*1.2} a{s*0.3} {s*0.6} 0 0 0 0 {-s*1.2}z" fill="#000" opacity="0.10"/>')
    if helmet:
        g.append(f'<path d="M{x-s*0.58} {top+h*0.06} a{s*0.58} {s*0.6} 0 0 1 {s*1.16} 0z" fill="#FFFDF8"/>')
    else:
        g.append(f'<path d="M{x-s*0.55} {top+h*0.05} a{s*0.55} {s*0.55} 0 0 1 {s*1.1} 0 q{-s*0.5} {-s*0.2} {-s*1.1} 0z" fill="#3A2A22"/>')
    return "".join(g)

FILT='''<defs>
<filter id="paper" x="-20%" y="-20%" width="140%" height="140%">
 <feMorphology in="SourceAlpha" operator="dilate" radius="7" result="edge"/>
 <feFlood flood-color="#FFFDF8"/><feComposite in2="edge" operator="in" result="white"/>
 <feGaussianBlur in="edge" stdDeviation="14" result="b"/><feOffset dy="12" in="b" result="sb"/>
 <feFlood flood-color="#0B1620" flood-opacity="0.35"/><feComposite in2="sb" operator="in" result="shadow"/>
 <feMerge><feMergeNode in="shadow"/><feMergeNode in="white"/><feMergeNode in="SourceGraphic"/></feMerge>
</filter>
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3B5F73"/><stop offset="1" stop-color="#1E3442"/></linearGradient>
<linearGradient id="dusk" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2D4A5C"/><stop offset="0.7" stop-color="#7A6A5E"/><stop offset="1" stop-color="#D9A35B"/></linearGradient>
<linearGradient id="gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#F2D98A"/><stop offset="1" stop-color="#C98A12"/></linearGradient>
<linearGradient id="coral" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#D45A48"/><stop offset="1" stop-color="#B23E2F"/></linearGradient>
<filter id="grain"><feTurbulence type="fractalNoise" baseFrequency="0.9" numOctaves="2" seed="3"/><feColorMatrix values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 0.06 0"/></filter>
</defs>'''
SK=["#E6B98F","#C99167","#8D5A3B","#F0CBA8","#A8714C"]
def tower(cx,base,s,rows=(3,2,1),shirt="#C94A3A"):
    out=[];h=7*s;w=2.2*s;k=0
    for t,n in enumerate(rows):
        y=base-t*h*0.70
        for i in range(n):
            x=cx+(i-(n-1)/2)*w*1.12
            out.append(fig(x,y,s,shirt,SK[k%5]));k+=1
    y=base-len(rows)*h*0.70
    out.append(fig(cx,y,s*0.78,shirt,SK[k%5],helmet=True,arm=True))
    return "".join(out)
def svg(body): return f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">{FILT}{body}<rect width="1024" height="1024" filter="url(#grain)"/></svg>'

A=svg(f'''<rect width="1024" height="1024" fill="url(#dusk)"/>
<circle cx="512" cy="430" r="270" fill="url(#gold)" opacity="0.9" filter="url(#paper)"/>
<path d="M0 820 L120 780 L120 700 L260 700 L260 760 L380 760 L380 820 L640 820 L640 740 L780 740 L780 690 L900 690 L900 780 L1024 780 L1024 1024 L0 1024z" fill="#C98E4E" filter="url(#paper)"/>
<rect x="0" y="880" width="1024" height="144" fill="#A9763F"/>
<g filter="url(#paper)">{tower(512,905,40)}</g>''')
B=svg(f'''<rect width="1024" height="1024" fill="url(#coral)"/>
<g filter="url(#paper)"><path d="M300 820 V230 H540 Q720 230 720 410 Q720 540 600 580 L740 820 H600 L480 600 H430 V820Z M430 340 V500 H530 Q590 500 590 420 Q590 340 530 340Z" fill="#FBF3E6" fill-rule="evenodd"/></g>
<g filter="url(#paper)"><rect x="560" y="95" width="70" height="170" rx="16" fill="url(#gold)" transform="rotate(-38 595 180)"/></g>''')
C=svg(f'''<rect width="1024" height="1024" fill="url(#sky)"/>
<g filter="url(#paper)">
<rect x="262" y="770" width="500" height="110" rx="14" fill="#2D4A5C"/>
<rect x="302" y="650" width="420" height="110" rx="14" fill="#9E4B35"/>
<rect x="342" y="530" width="340" height="110" rx="14" fill="#C94A3A"/>
<rect x="382" y="410" width="260" height="110" rx="14" fill="#D9A35B"/>
<rect x="422" y="290" width="180" height="110" rx="14" fill="url(#gold)"/>
</g>
<g filter="url(#paper)">{fig(512,282,30,helmet=True,arm=True)}</g>''')
for n,s in [("A",A),("B",B),("C",C)]: open(f"/tmp/icon/{n}.svg","w").write(s)
