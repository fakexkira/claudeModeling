"""Turns interface dumps from e2e.luau into screenshots. Fonts and 3D pictures are approximations."""
import json, sys, glob, os, html
D = sys.argv[1]; W, H = (844, 390) if sys.argv[2:] == ['phone'] else (1280, 720)
def r(c): return f"rgb({c[0]},{c[1]},{c[2]})"
def node(n, layout=None, cell=None):
    if n["c"].startswith("UI"): return "".join(node(k) for k in n["kids"]) if False else ""
    if not n.get("vis", True) and "pos" in n: return ""
    st = ["box-sizing:border-box"]; k = {q["c"]: q for q in n["kids"]}
    if "pos" in n:
        p, s = n["pos"], n["size"]
        w, h = f"calc({s[0]*100}% + {s[1]}px)", f"calc({s[2]*100}% + {s[3]}px)"
        if cell: st += ["position:relative", f"width:{cell[1]}px", f"height:{cell[3]}px", "flex:none"]
        elif layout: st += ["position:relative", f"width:{w}", f"height:{'auto' if s[3]==0 and s[2]==0 else h}", "flex:none"]
        else: st += ["position:absolute", f"left:calc({p[0]*100}% + {p[1]}px)", f"top:calc({p[2]*100}% + {p[3]}px)", f"width:{w}", f"height:{h}", f"transform:translate({-n['ax']*100}%,{-n['ay']*100}%) rotate({n['rot']}deg)"]
        if n["bt"] < 1: st.append(f"background:rgba({','.join(map(str,n['bg']))},{1-n['bt']})")
        st.append(f"z-index:{n['z']}")
        if n["c"] == "ViewportFrame": st.append("background:repeating-linear-gradient(45deg,#ffffff22,#ffffff22 4px,#0000 4px,#0000 8px)")
    else: st += ["position:absolute;inset:0"]
    if "UIScale" in k: st = [x + f" scale({k['UIScale']['scale']})" if x.startswith("transform") else x for x in st]
    if "UICorner" in k: st.append(f"border-radius:{k['UICorner']['r']}px")
    if "UIStroke" in k: st.append(f"box-shadow:0 0 0 {k['UIStroke']['w']}px {r(k['UIStroke']['col'])}")
    if n["c"] == "ScrollingFrame": st.append("overflow:hidden")
    if "text" in n:
        a = {"Left":"flex-start","Center":"center","Right":"flex-end","Top":"flex-start","Bottom":"flex-end"}
        st += [f"font:{700 if 'Bold' in n['font'] or 'Fredoka' in n['font'] else 500} {n['ts']*.86}px/1.12 Montserrat,DejaVu Sans,Noto Color Emoji,sans-serif", f"color:{r(n['tc'])}", f"opacity:{1-n['tt']*.6}", "display:flex", f"justify-content:{a[n['xa']]}", f"align-items:{a[n['ya']]}", f"text-align:{n['xa'].lower()}", "white-space:pre-wrap"]
    inner = ""; lay = k.get("UIGridLayout") or k.get("UIListLayout"); g = k.get("UIGridLayout")
    kids = "".join(node(q, lay, g and g["cell"]) for q in n["kids"])
    if lay: kids = f'<div style="display:flex;flex-wrap:{"wrap" if g else "nowrap"};flex-direction:{"row" if g or lay["dir"]=="Horizontal" else "column"};gap:14px;padding:{12 if g else 0}px;width:100%;align-items:{"flex-start" if g or lay["dir"]=="Horizontal" else "center"}">{kids}</div>'
    return f'<div style="{";".join(st)}">{html.escape(n.get("text",""))}{kids}</div>'
for f in glob.glob(f"{D}/*.json"):
    open(f[:-5] + ".html", "w").write(f'<meta charset=utf8><body style="margin:0;background:#2c4650"><div style="position:relative;width:{W}px;height:{H}px;overflow:hidden">{node(json.load(open(f)))}</div>')
