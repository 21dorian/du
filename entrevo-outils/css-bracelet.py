#!/usr/bin/env python3
"""Nettoyage de assets/css/app.css pour la refonte « Bracelet » (4.14).

La feuille empilait cinq chartes successives (affiche, verre dépoli, « haut de gamme », Signal, Foulo).
Ce script garde la mise en page des modules et retire ce qui tenait aux anciennes chartes :
  - les blocs de variables redéfinis (un seul jeu, dans _jetons.css, placé en tête) ;
  - le verre dépoli (backdrop-filter), les ombres décoratives, les soulèvements au survol ;
  - les majuscules et espacements « affiche », les polices codées en dur ;
  - les !important (sauf mouvement réduit, impression, utilitaires d'accessibilité) ;
  - les rayons d'angle ramenés à l'échelle 4 / 6 / 8 px ; les couleurs de marque en variables.
Les composants communs sont redéfinis dans _composants.css, ajouté en fin de feuille.
Usage : python3 css-bracelet.py SOURCE.css JETONS.css|- COMPOSANTS.css|- SORTIE.css  (- : pas de tête / pas de fin)
"""
import re, sys
import tinycss2

SRC, TOK, COMP, OUT = sys.argv[1:5]
import os
DROP_TOKENS = os.path.basename(OUT) == 'app.css'  # app.css du site et de la caisse : un seul jeu de variables, placé en tête
DROP_IMPORTANT = OUT.replace('\\', '/').endswith('assets/css/app.css')  # ailleurs, les !important servent à surcharger : on les garde

OVERLAY = re.compile(r'drawer|menu-list|cal-pop|cmdk|toast|modal|dialog|popover|-pop\b|dropdown|tooltip|sheet|dd-panel|ddpanel|notif-panel|lightbox|bulk-bar|buy-sticky')
ROUND = re.compile(r'avatar|dot|ring|switch|toggle|knob|thumb|circle|rank|bullet|pip|-av\b|state-mark|spinner|radio|badge-n|count|pc-badge|lb-|swatch|color')
KEEP_IMPORTANT_SEL = re.compile(r'sr-only|\.hp\b|\[hidden\]|^\.u-|skip-link')
COLOR_MAP = [
    (r'#1b1033\b', 'var(--encre)'), (r'#e0156f\b', 'var(--primary)'), (r'#ffd23f\b', 'var(--pression)'),
    (r'#f5b3cf\b', 'var(--night-muted)'), (r'#1d1d1f\b', 'var(--encre)'), (r'#f5f5f7\b', 'var(--fond)'),
    (r'#6e6e73\b', 'var(--muted)'), (r'#86868b\b', 'var(--muted)'), (r'#424245\b', 'var(--ink-2)'),
    (r'#a1a1a6\b', 'var(--muted)'), (r'#d2d2d7\b', 'var(--line)'), (r'#6b6385\b', 'var(--muted)'), (r'#4a4163\b', 'var(--ink-2)'),
]
TOKEN_SELECTORS = {':root', 'body.pub', 'body.back', 'body.pc-body', 'body.pub.scan-app', 'body.scan-app', 'html'}

stats = dict(backdrop=0, shadow=0, important=0, upper=0, spacing=0, radius=0, font=0, color=0, lift=0, tokblocks=0)


def radius_val(v, sel):
    def one(tok):
        m = re.fullmatch(r'(\d+(?:\.\d+)?)px', tok)
        if not m:
            if tok in ('var(--r-pill)', '999px', '9999px', '100px', '50px'):
                return tok if ROUND.search(sel) else 'var(--r-sm)'
            return tok
        n = float(m.group(1))
        if n == 0: return '0'
        if n >= 40: return tok if ROUND.search(sel) else 'var(--r-sm)'
        if n <= 5: return 'var(--r-sm)'
        if n <= 12: return 'var(--r-md)'
        return 'var(--r-lg)'
    if '/' in v: return v
    parts = v.split()
    new = ' '.join(one(p) for p in parts)
    if new != v: stats['radius'] += 1
    return new


def decorative_shadow(v):
    """Vrai si l'ombre est décorative (flou ou décalage), faux pour un anneau (0 0 0 Npx) ou une ombre intérieure."""
    if v.strip() in ('none', 'var(--focus-ring)'): return False
    for layer in re.split(r',(?![^(]*\))', v):
        layer = layer.strip()
        if 'inset' in layer: continue
        nums = re.findall(r'-?\d*\.?\d+px|\b0\b', layer)
        if len(nums) >= 3 and any(float(n.replace('px', '') or 0) != 0 for n in nums[:3]):
            return True
        if 'var(--float' in layer or 'var(--shadow' in layer: return True
    return False


def fix_decls(sel, content, keep_important, drop_tokens=False):
    out = []
    decls = tinycss2.parse_declaration_list(content, skip_comments=True, skip_whitespace=True)
    for d in decls:
        if d.type != 'declaration':
            continue
        name = d.lower_name
        val = tinycss2.serialize(d.value).strip()
        imp = d.important
        if name.startswith('--'):
            if drop_tokens: stats['tokblocks'] += 1; continue
            out.append(f'{d.name}:{val}' + ('!important' if imp else ''))
            continue
        if name in ('backdrop-filter', '-webkit-backdrop-filter'):
            stats['backdrop'] += 1; continue
        if name == 'text-transform' and val.lower() == 'uppercase' and '.u-upper' not in sel:
            stats['upper'] += 1; continue
        if name == 'letter-spacing':
            stats['spacing'] += 1; continue
        if name == 'box-shadow' and decorative_shadow(val):
            if OVERLAY.search(sel):
                val = 'var(--shadow-pop)'
            else:
                stats['shadow'] += 1; continue
        if name == 'transform' and ':hover' in sel and re.search(r'translateY\(-|scale\(1\.0', val):
            stats['lift'] += 1; continue
        if name == 'border-radius' or name.startswith('border-') and name.endswith('-radius'):
            val = radius_val(val, sel)
        if name in ('font-family', 'font') or name.startswith('--'):
            # repli d'une variable : var(--font,Schibsted) -> var(--font)
            val = re.sub(r'var\((--[\w-]+)\s*,[^()]*?(?:Schibsted|Barlow|-apple-system|SF Pro)[^()]*\)', r'var(\1)', val)
            # var(--display),Schibsted,sans-serif -> var(--display)
            val = re.sub(r'(var\(--[\w-]+\))\s*,\s*"?(?:Schibsted|Barlow|-apple-system|SF Pro)[^;]*$', r'\1', val)
        if name in ('font-family', 'font'):
            nv = re.sub(r'Schibsted[^;]*?(?=$)|(?:"?Barlow(?: Condensed)?"?|-apple-system|BlinkMacSystemFont|"SF Pro[^"]*"|Schibsted)(?:\s*,\s*[^,;]+)*', 'var(--font)', val) if re.search(r'Schibsted|Barlow|-apple-system|SF Pro', val) else val
            if nv != val: stats['font'] += 1; val = nv
        lv = val
        for pat, rep in COLOR_MAP:
            lv = re.sub(pat, rep, lv, flags=re.I)
        if lv != val: stats['color'] += 1; val = lv
        if imp and not keep_important and DROP_IMPORTANT:  # feuilles secondaires : leurs !important surchargent app.css, on les garde
            stats['important'] += 1; imp = False
        if val.count('(') != val.count(')'): raise SystemExit(f'parenthèses déséquilibrées : {sel} {{{d.name}:{val}}}')
        out.append(f'{d.name}:{val}' + ('!important' if imp else ''))
    return ';'.join(out)


def walk(rules, ctx_keep=False, depth=0):
    parts = []
    for r in rules:
        if r.type == 'comment':
            txt = r.value.strip()
            # garde les intitulés de section, pas les remarques d'une ligne au milieu des règles
            parts.append('/*' + r.value + '*/')
            continue
        if r.type == 'whitespace' or r.type == 'error':
            continue
        if r.type == 'at-rule':
            kw = r.lower_at_keyword
            prelude = tinycss2.serialize(r.prelude).strip()
            if kw == 'font-face':
                body = tinycss2.serialize(r.content)
                if 'Schibsted' in body: continue
                parts.append(f'@font-face{{{body.strip()}}}'); continue
            if kw in ('keyframes', '-webkit-keyframes'):
                parts.append(f'@{kw} {prelude}{{{tinycss2.serialize(r.content).strip()}}}'); continue
            if kw in ('media', 'container', 'supports', 'layer'):
                keep = ctx_keep or 'reduced-motion' in prelude or kw == 'media' and 'print' in prelude
                inner = walk(tinycss2.parse_rule_list(r.content, skip_comments=False, skip_whitespace=True), keep, depth + 1)
                if inner.strip():
                    parts.append(f'@{kw} {prelude}{{\n{inner}\n}}')
                continue
            parts.append(tinycss2.serialize([r])); continue
        if r.type == 'qualified-rule':
            sel = re.sub(r'\s+', ' ', tinycss2.serialize(r.prelude)).strip()
            sels = {s.strip() for s in sel.split(',')}
            decls = [d for d in tinycss2.parse_declaration_list(r.content, skip_comments=True, skip_whitespace=True) if d.type == 'declaration']
            if sel.startswith(':where(body *)'):
                continue
            body = fix_decls(sel, r.content, ctx_keep or bool(KEEP_IMPORTANT_SEL.search(sel)), sels <= TOKEN_SELECTORS and depth == 0 and DROP_TOKENS)
            if body:
                parts.append(f'{sel}{{{body}}}')
    return '\n'.join(parts)


src = open(SRC, encoding='utf-8').read()
rules = tinycss2.parse_stylesheet(src, skip_comments=False, skip_whitespace=True)
body = walk(rules)
head = '' if TOK == '-' else open(TOK, encoding='utf-8').read().rstrip() + '\n\n'
tail = '' if COMP == '-' else '\n\n' + open(COMP, encoding='utf-8').read().rstrip()
out = head + body + tail + '\n'
open(OUT, 'w', encoding='utf-8').write(out)
print(stats, file=sys.stderr)
