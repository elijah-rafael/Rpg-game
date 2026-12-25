"""Writes the SVGs of the app icon and the splash emblem: python3 tools/icon/make.py, then node tools/icon/render.js
A fedora with nobody under it, a pointer hanging in the light of a street lamp, and the empty slot it points to."""
import random, os
HERE = os.path.dirname(os.path.abspath(__file__))
DEFS = '''<defs>
<filter id="s" x="-80%" y="-80%" width="260%" height="260%"><feGaussianBlur stdDeviation="1.1"/></filter>
<filter id="m" x="-80%" y="-80%" width="260%" height="260%"><feGaussianBlur stdDeviation="2.6"/></filter>
<filter id="l" x="-80%" y="-80%" width="260%" height="260%"><feGaussianBlur stdDeviation="6"/></filter>
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#070a1c"/><stop offset=".45" stop-color="#1b1546"/><stop offset=".72" stop-color="#5a1f63"/><stop offset=".86" stop-color="#17123a"/><stop offset="1" stop-color="#070817"/></linearGradient>
<radialGradient id="moon" cx="50%" cy="50%" r="50%"><stop offset="0" stop-color="#ff7aa8" stop-opacity=".85"/><stop offset=".55" stop-color="#c13b9a" stop-opacity=".35"/><stop offset="1" stop-color="#5a1f8a" stop-opacity="0"/></radialGradient>
<linearGradient id="felt" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#4b3a7e"/><stop offset=".45" stop-color="#231b49"/><stop offset="1" stop-color="#0d0b22"/></linearGradient>
<linearGradient id="brim" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3a2d68"/><stop offset="1" stop-color="#0c0a20"/></linearGradient>
<linearGradient id="rim" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#ffd98a"/><stop offset=".5" stop-color="#ffab3d"/><stop offset="1" stop-color="#ff5f8f"/></linearGradient>
<linearGradient id="band" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#ffcf70"/><stop offset="1" stop-color="#ff6d5f"/></linearGradient>
<linearGradient id="fa" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#d9fbff"/><stop offset="1" stop-color="#3fb4ff"/></linearGradient>
<linearGradient id="fb" x1="1" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2f86ff"/><stop offset="1" stop-color="#123a9e"/></linearGradient>
<linearGradient id="beam" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#6fe3ff" stop-opacity=".45"/><stop offset="1" stop-color="#6fe3ff" stop-opacity="0"/></linearGradient>
</defs>'''
HAT = "M22,46.5 C20.5,43 27,41.2 36.6,40.6 C37.2,33.5 38.6,26.6 41.8,23.6 C45,20.8 50,23.2 54,25.6 C57.6,22.6 63.6,20.4 66.8,23.4 C70,26.6 71,33.4 71.6,40.6 C81,41.2 87.6,43 86,46.5 C83,52.4 69.5,54.6 54,54.6 C38.5,54.6 25,52.4 22,46.5 Z"
BRIM = "M22,46.5 C25,49.6 38.5,51 54,51 C69.5,51 83,49.6 86,46.5 C83,52.4 69.5,54.6 54,54.6 C38.5,54.6 25,52.4 22,46.5 Z"
BAND = "M36.9,35.6 C44,38.6 64,38.6 71.2,35.6 L71.9,42 C62,45.6 46,45.6 36.3,42 Z"

def hat():
    return f'''<path d="{HAT}" fill="none" stroke="#ff9a3d" stroke-width="4" filter="url(#m)" opacity=".75"/>
<path d="{HAT}" fill="url(#felt)"/>
<path d="M43.5,26 C46.5,24.6 51,27.4 54,29.6 C56.8,27.2 61.6,24.6 64.6,25.8" fill="none" stroke="#0a0820" stroke-width="1.7" stroke-linecap="round" opacity=".5"/>
<path d="M41.4,28 C39.8,31 39,34 38.8,36" fill="none" stroke="#9c86e8" stroke-width="1.6" stroke-linecap="round" opacity=".8" filter="url(#s)"/>
<path d="{BAND}" fill="url(#band)"/><path d="{BAND}" fill="url(#band)" filter="url(#m)" opacity=".55"/>
<path d="M24,45.6 C36,42.8 72,42.8 84,45.6 C75,49.6 33,49.6 24,45.6 Z" fill="#080718" opacity=".32"/>
<path d="{BRIM}" fill="url(#brim)"/>
<path d="{HAT}" fill="none" stroke="url(#rim)" stroke-width="1.7" stroke-linejoin="round"/>
<path d="M22,46.5 C25,49.6 38.5,51 54,51 C69.5,51 83,49.6 86,46.5" fill="none" stroke="#ffd98a" stroke-width=".8" opacity=".7"/>'''

def gem():
    # an arrow that points down, cut like a stone
    o = "M37.5,57.5 L70.5,57.5 L54,81.5 Z"
    return f'''<path d="{o}" fill="none" stroke="#49c8ff" stroke-width="6" stroke-linejoin="round" filter="url(#m)" opacity=".9"/>
<path d="M37.5,57.5 L54,57.5 L54,81.5 Z" fill="url(#fa)"/><path d="M70.5,57.5 L54,57.5 L54,81.5 Z" fill="url(#fb)"/>
<path d="M37.5,57.5 L70.5,57.5 L62,63 L46,63 Z" fill="#f4feff" opacity=".85"/>
<path d="M46,63 L62,63 L54,74.6 Z" fill="#1c66e8" opacity=".9"/><path d="M46,63 L54,63 L54,74.6 Z" fill="#7fe4ff" opacity=".85"/>
<path d="{o}" fill="none" stroke="#e8fdff" stroke-width="1.3" stroke-linejoin="round"/>'''

def slot():
    r = 'cx="54" cy="87.5" rx="19" ry="5.4"'
    d = 'stroke-dasharray="8.1 4.9" stroke-linecap="round"'
    return f'''<ellipse {r} fill="#ff4f8f" opacity=".22" filter="url(#m)"/><ellipse {r} fill="#0a0618" opacity=".75"/>
<ellipse {r} fill="none" stroke="#ff4f8f" stroke-width="3.4" {d} filter="url(#s)" opacity=".9"/><ellipse {r} fill="none" stroke="#ffa3c2" stroke-width="1.5" {d}/>'''

def back():
    rnd = random.Random(7)
    s = '<rect width="108" height="108" fill="url(#sky)"/><circle cx="54" cy="52" r="46" fill="url(#moon)"/>'
    for layer, (col, edge, lo, hi, op) in enumerate([("#1d1750", "#8a5cff", 34, 58, .35), ("#120f36", "#35d0e8", 24, 46, .6)]):
        x = -3.0
        while x < 108:
            w = rnd.uniform(7, 14); mid = abs(x + w / 2 - 54) / 54
            h = rnd.uniform(lo, hi) * (.35 + .75 * mid)
            y = 92 - h
            s += f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h+20:.1f}" fill="{col}"/><path d="M{x:.1f},{y:.1f} h{w:.1f}" stroke="{edge}" stroke-width=".9" opacity="{op}"/>'
            for i in range(int(w / 2.6)):
                for j in range(int(h / 3.6)):
                    if rnd.random() < .26:
                        c = rnd.choice(["#ffc46b", "#ff8fb4", "#7fe4ff"])
                        s += f'<rect x="{x+1.2+i*2.5:.1f}" y="{y+2.4+j*3.5:.1f}" width="1.3" height="1.9" fill="{c}" opacity="{rnd.uniform(.35,.9)*(.5+layer*.5):.2f}"/>'
            x += w + .6
    # the wet street
    s += '<path d="M0,92 H108 V108 H0 Z" fill="#090818"/><path d="M0,92 H108" stroke="#ff5f8f" stroke-width=".8" opacity=".6"/>'
    for i in range(26):
        x = rnd.uniform(0, 108)
        s += f'<path d="M{x:.1f},93 v{rnd.uniform(4,15):.1f}" stroke="{rnd.choice(["#ff5f8f","#35d0e8","#ffc46b","#8a5cff"])}" stroke-width="{rnd.uniform(.8,2.4):.1f}" opacity=".28" filter="url(#s)"/>'
    for i in range(34):
        x, y = rnd.uniform(-5, 108), rnd.uniform(-5, 95); l = rnd.uniform(5, 12)
        s += f'<path d="M{x:.1f},{y:.1f} l{-l*.18:.1f},{l:.1f}" stroke="#cfe6ff" stroke-width=".35" opacity="{rnd.uniform(.12,.4):.2f}"/>'
    return s

def light():
    return '<path d="M40,56 L68,56 L82,90 L26,90 Z" fill="url(#beam)" opacity=".55" filter="url(#s)"/>'

def svg(name, body, box="0 0 108 108"):
    open(os.path.join(HERE, name + ".svg"), "w").write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{box}">{DEFS}{body}</svg>')

mark = light() + slot() + gem() + hat()
fit = f'<g transform="translate(54 54) scale(.90) translate(-54 -56)">{mark}</g>'
svg("icon_bg", back())
svg("icon_fg", fit)
svg("icon", f'<clipPath id="c"><rect x="18" y="18" width="72" height="72" rx="16.5"/></clipPath><g clip-path="url(#c)">{back()}{fit}</g><rect x="18.5" y="18.5" width="71" height="71" rx="16" fill="none" stroke="#fff" stroke-opacity=".14"/>', "18 18 72 72")
# the first thing you see, 720 x 1280: the title screen starts with the very same emblem in the same place
svg("splash", f'<circle cx="54" cy="96" r="50" fill="url(#moon)" opacity=".45"/><g transform="translate(0 40)">{mark}</g>', "0 0 108 192")
svg("icon_mono", f'<g transform="translate(54 54) scale(.90) translate(-54 -56)" fill="#fff"><path d="{HAT}"/><path d="M37.5,58.5 L70.5,58.5 L54,81.5 Z"/><ellipse cx="54" cy="87.5" rx="19" ry="5.4" fill="none" stroke="#fff" stroke-width="2.6" stroke-dasharray="8.1 4.9"/></g>')
