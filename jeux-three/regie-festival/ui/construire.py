#!/usr/bin/env python3
"""Insère l'interface (style.css, ui.js, icônes, miniatures, police) dans le jeu, puis refait index.html et le zip.
Usage : python3 construire.py   (à relancer après chaque changement dans ce dossier)"""
import base64, json, os, re, shutil, zipfile
ICI = os.path.dirname(os.path.abspath(__file__)); JEUX = os.path.normpath(os.path.join(ICI, "../../../public/jeux")); JEU = os.path.join(JEUX, "regie-festival.html")
DEB, FIN = "<!-- INTERFACE:debut -->\n", "<!-- INTERFACE:fin -->\n"
lire = lambda n: open(os.path.join(ICI, n), encoding="utf-8").read()
uri = lambda n, t: f"data:{t};base64," + base64.b64encode(open(os.path.join(ICI, n), "rb").read()).decode()
s = open(JEU, encoding="utf-8").read()
s = re.sub(re.escape(DEB) + ".*?" + re.escape(FIN), "", s, flags=re.S)
lieux = {f[5:-5]: uri(f, "image/webp") for f in sorted(os.listdir(ICI)) if f.startswith("lieu-")}
donnees = "window.RFUI={icons:%s,mini:%s,lieux:%s};" % (lire("icones.json"), lire("miniatures.json"), json.dumps(lieux))
for nom, t in (("les données", donnees), ("ui.js", lire("ui.js"))):
    assert "</script" not in t.lower(), f"{nom} : une balise </script> couperait le bloc"
css = lire("style.css").replace("@@POLICE@@", uri("LilitaOne.woff2", "font/woff2")).replace("@@MINI@@", uri("miniatures.webp", "image/webp"))
bloc = DEB + "<style>" + css + "</style>\n<script>" + donnees + "</script>\n<script>\n" + lire("ui.js") + "</script>\n" + FIN
fin = "<script>RF.U.guardBuild(); RF.U.boot();</script>"
assert s.count(fin) == 1
s = s.replace(fin, bloc + fin)
open(JEU, "w", encoding="utf-8", newline="\n").write(s)
dos = os.path.join(JEUX, "regie-festival"); shutil.copy(JEU, os.path.join(dos, "index.html"))
z = os.path.join(JEUX, "regie-festival.zip"); os.path.exists(z) and os.remove(z)
with zipfile.ZipFile(z, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as Z:
    for r, _, fs in sorted(os.walk(dos)):
        for f in sorted(fs): p = os.path.join(r, f); Z.write(p, os.path.relpath(p, JEUX))
print("ok", round(os.path.getsize(JEU) / 1e6, 2), "Mo")
