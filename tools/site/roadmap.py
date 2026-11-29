"""
The website's Roadmap: docs/roadmap/ and docs/<lang>/roadmap/, from roadmap.json
(the one file to change). Ready ideas first (newest version first), then
"Coming in <version>" for in-progress ideas with a preview, then every other
idea by group with its status, a filter by status, and "Ideas welcome". No dates.

The header, footer and styles come from that language's main page, like the
changelog pages. Called by build.py.
"""
import html
import json
import os
import re

SITE = "https://warcrest-addon.com/"
DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "roadmap.json")
LANGS = ("en", "de", "fr", "es")
DISCORD = "https://discord.gg/qeSMwQWyPR"

TEXT = {
    "en": {
        "title": "Roadmap: what's coming to Warcrest",
        "description": "What's coming to Warcrest, the guild addon for World of Warcraft: Forever: what's being built for 5.0, what's next and what's being thought about.",
        "label": "Roadmap", "h1": "What's coming to Warcrest.",
        "intro": "What's being built for 5.0, what comes after, and what's being thought about.",
        "nodates": "There are no dates: an idea moves up when it's ready, and the list changes as we go.",
        "all": "All", "show": "Show", "version": "Version", "expected": "Expected in",
        "coming": "Coming in {v}", "preview": "Preview",
        "previewtext": "What the ideas marked In progress will do once they're out, in plain words.",
        "notyet": "Not out yet", "notyettext": "{v} is not out yet and has no date. Any of this may change before it comes out.",
        "empty": "Nothing here yet: ideas move here as they come out.",
        "welcome": "Ideas welcome",
        "welcometext": 'Something you\'d like to see, or an idea on this list you want sooner? Tell us on <a href="%s" target="_blank" rel="noopener">Discord</a>.' % DISCORD,
    },
    "de": {
        "title": "Roadmap: was zu Warcrest kommt",
        "description": "Was zu Warcrest kommt, dem Gilden-Addon für World of Warcraft: Forever: was für 5.0 gebaut wird, was als Nächstes kommt und was überlegt wird.",
        "label": "Roadmap", "h1": "Was zu Warcrest kommt.",
        "intro": "Was für 5.0 gebaut wird, was danach kommt und was überlegt wird.",
        "nodates": "Es gibt keine Termine: Eine Idee rückt auf, wenn sie fertig ist, und die Liste ändert sich unterwegs.",
        "all": "Alle", "show": "Zeigen", "version": "Version", "expected": "Erwartet in",
        "coming": "Kommt in {v}", "preview": "Vorschau",
        "previewtext": "Was die Ideen mit „In Arbeit“ können werden, wenn sie da sind, in einfachen Worten.",
        "notyet": "Noch nicht da", "notyettext": "{v} ist noch nicht da und hat keinen Termin. Bis dahin kann sich alles noch ändern.",
        "empty": "Noch nichts hier: Ideen landen hier, sobald sie da sind.",
        "welcome": "Ideen willkommen",
        "welcometext": 'Etwas, das du gern sehen würdest, oder eine Idee von der Liste, die du früher willst? Sag es uns auf <a href="%s" target="_blank" rel="noopener">Discord</a>.' % DISCORD,
    },
    "fr": {
        "title": "Feuille de route : ce qui arrive dans Warcrest",
        "description": "Ce qui arrive dans Warcrest, l'addon de guilde pour World of Warcraft: Forever : ce qui se construit pour la 5.0, ce qui suit et ce qui est à l'étude.",
        "label": "Feuille de route", "h1": "Ce qui arrive dans Warcrest.",
        "intro": "Ce qui se construit pour la 5.0, ce qui vient ensuite et ce qui est à l'étude.",
        "nodates": "Il n'y a pas de dates : une idée avance quand elle est prête, et la liste change en cours de route.",
        "all": "Tout", "show": "Afficher", "version": "Version", "expected": "Prévu pour la",
        "coming": "Dans la {v}", "preview": "Aperçu",
        "previewtext": "Ce que feront les idées marquées En cours une fois disponibles, en mots simples.",
        "notyet": "Pas encore sortie", "notyettext": "La {v} n'est pas encore sortie et n'a pas de date. Tout cela peut changer d'ici là.",
        "empty": "Rien ici pour l'instant : les idées arrivent ici à leur sortie.",
        "welcome": "Vos idées sont les bienvenues",
        "welcometext": 'Quelque chose que vous aimeriez voir, ou une idée de la liste que vous voulez plus tôt ? Dites-le-nous sur <a href="%s" target="_blank" rel="noopener">Discord</a>.' % DISCORD,
    },
    "es": {
        "title": "Hoja de ruta: lo que llega a Warcrest",
        "description": "Lo que llega a Warcrest, el addon de hermandad para World of Warcraft: Forever: lo que se construye para la 5.0, lo siguiente y lo que se está pensando.",
        "label": "Hoja de ruta", "h1": "Lo que llega a Warcrest.",
        "intro": "Lo que se construye para la 5.0, lo que viene después y lo que se está pensando.",
        "nodates": "No hay fechas: una idea avanza cuando está lista, y la lista cambia sobre la marcha.",
        "all": "Todo", "show": "Mostrar", "version": "Versión", "expected": "Prevista en",
        "coming": "Llega en la {v}", "preview": "Avance",
        "previewtext": "Lo que harán las ideas marcadas En marcha cuando salgan, en palabras sencillas.",
        "notyet": "Aún no ha salido", "notyettext": "La {v} aún no ha salido y no tiene fecha. Todo esto puede cambiar antes.",
        "empty": "Aún no hay nada: las ideas llegan aquí al salir.",
        "welcome": "Se aceptan ideas",
        "welcometext": '¿Algo que te gustaría ver, o una idea de la lista que quieres antes? Cuéntanoslo en <a href="%s" target="_blank" rel="noopener">Discord</a>.' % DISCORD,
    },
}

CSS = """
/* The roadmap page: ideas by group, each with its status; no dates. */
.rm-head { padding-block: 56px 18px; }
.rm-head h1 { font-size: clamp(2.1rem, 4.2vw, 3.1rem); line-height: 1.08; }
.rm-head p { color: var(--muted); max-width: 46em; margin: 0 0 10px; }
.rm { padding-bottom: 80px; }
ul.legend { list-style: none; margin: 0 0 22px; padding: 0; display: flex; flex-wrap: wrap; gap: 10px 28px; color: var(--muted); font-size: .92rem; }
ul.legend li { display: flex; align-items: center; gap: 10px; }
.rm-filters { display: flex; flex-wrap: wrap; gap: 8px; margin: 0 0 22px; }
.rm-filters .chip { height: 34px; padding: 0 14px; border: 1px solid var(--edge); background: var(--panel); color: var(--muted); font: 600 .88rem var(--f-body); border-radius: 2px; cursor: pointer; }
.rm-filters .chip span { color: var(--faint); font-family: var(--f-mono); margin-left: 6px; font-size: .8rem; }
.rm-filters .chip[aria-pressed="true"] { border-color: var(--gold); color: var(--text); background: var(--gold-dim); }
.tag { display: inline-flex; align-items: center; min-height: 22px; padding: 2px 8px; font: 700 .7rem/1.1 var(--f-body); letter-spacing: .08em; text-transform: uppercase; white-space: nowrap; border: 1px solid currentColor; border-radius: 2px; }
.tag.ready { color: var(--good); }
.tag.ready::before { content: "\\2713"; margin-right: 6px; }
.tag.progress { background: var(--gold); border-color: var(--gold); color: var(--on-gold); }
.tag.next { color: var(--gold); }
.tag.planned { color: var(--soft); border-color: var(--edge); }
.tag.thinking { color: var(--faint); border-style: dashed; }
.rm-group { padding-block: 30px 6px; border-top: 1px solid var(--line); }
.rm-group[hidden], .rm-coming[hidden], .idea[hidden] { display: none; }
.rm-group > header { display: flex; flex-wrap: wrap; align-items: baseline; gap: 4px 18px; margin-bottom: 18px; }
.rm-group > header h2, .rm-coming h2 { font-size: 1.7rem; line-height: 1.1; margin: 0; }
.rm-group > header p { margin: 0; color: var(--muted); }
.rm-ready { border-top: 0; padding-top: 8px; }
ul.ideas { list-style: none; margin: 0; padding: 0; display: grid; grid-template-columns: repeat(auto-fill, minmax(min(100%, 270px), 1fr)); gap: 14px; }
.idea { border: 1px solid var(--line); background: var(--panel); padding: 18px 20px 16px; border-radius: 2px; }
.idea h3 { font: 600 1.08rem var(--f-body); color: var(--text); margin: 12px 0 6px; }
.idea p { margin: 0; font-size: .94rem; color: var(--muted); }
.idea .rm-ver { display: block; margin-top: 8px; color: var(--faint); font: 500 .78rem var(--f-mono); }
.idea:has(.tag.progress), .idea:has(.tag.next) { border-color: color-mix(in srgb, var(--gold) 40%, var(--line)); }
.idea:has(.tag.ready) { border-color: color-mix(in srgb, var(--good) 30%, var(--line)); }
.rm-coming { padding-block: 30px 10px; border-top: 1px solid var(--line); scroll-margin-top: 84px; }
.rm-coming > header { display: grid; gap: 8px; margin-bottom: 16px; }
.rm-coming > header p { margin: 0; color: var(--muted); }
.notyet { margin: 0 0 20px; padding: 12px 16px; border: 1px dashed var(--edge); color: var(--soft); max-width: 80ch; line-height: 1.7; }
.tag-soon { display: inline-flex; vertical-align: middle; margin-right: 10px; padding: 2px 8px; font: 700 .7rem/1.1 var(--f-body); letter-spacing: .08em; text-transform: uppercase; color: var(--gold); border: 1px dashed currentColor; border-radius: 2px; }
.previews { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 440px), 1fr)); gap: 16px; }
.pv { border: 1px solid color-mix(in srgb, var(--gold) 40%, var(--line)); background: var(--panel); padding: 20px 22px 18px; border-radius: 2px; }
.pv h3 { font-family: var(--f-display); font-weight: 400; font-size: 1.45rem; color: var(--text); margin: 12px 0 8px; }
.pv p { margin: 0 0 14px; color: var(--soft); }
.pv p.after { margin: 14px 0 0; font-size: .92rem; color: var(--muted); }
.pv code { font: 500 .86em var(--f-mono); color: var(--text); }
.sketch { margin: 0; padding: 14px 16px; background: var(--card); border-left: 2px solid var(--gold); }
.sketch figcaption { margin: 0 0 10px; color: var(--faint); font: 700 .74rem/1.3 var(--f-body); letter-spacing: .08em; text-transform: uppercase; }
.sketch ol, .sketch ul { list-style: none; margin: 0; padding: 0; }
.sketch li { position: relative; padding: 0 0 10px 34px; color: var(--soft); font-size: .94rem; }
.sketch li:last-child { padding-bottom: 0; }
.sketch ol { counter-reset: sk; }
.sketch ol li { counter-increment: sk; }
.sketch ol li::before { content: counter(sk); position: absolute; left: 0; top: 0; width: 22px; height: 22px; display: grid; place-items: center; font: 700 .76rem/1 var(--f-body); color: var(--on-gold); background: var(--gold); border-radius: 2px; }
.sketch ol li:not(:last-child)::after { content: ""; position: absolute; left: 10px; top: 24px; bottom: 2px; border-left: 2px dotted var(--gold); }
.sketch ul li::before { content: ""; position: absolute; left: 7px; top: .55em; width: 7px; height: 7px; background: var(--gold); transform: rotate(45deg); }
.welcome { margin-top: 34px; padding: 26px 28px; border: 1px solid var(--line); background: var(--card); border-radius: 2px; }
.welcome h2 { font-size: 1.5rem; margin: 0 0 8px; }
.welcome p { margin: 0; color: var(--soft); }
.sr-only { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; }
@media (max-width: 860px) { .pv { padding: 18px 16px; } .welcome { padding: 20px 18px; } }
"""

SCRIPT = """
<script>
// The status chips show every idea, or only those with one status; a group with none left is hidden.
(function () {
  var chips = [].slice.call(document.querySelectorAll(".rm-filters .chip")), say = document.getElementById("rm-count");
  function show(which) {
    var n = 0;
    chips.forEach(function (c) { c.setAttribute("aria-pressed", String(c.dataset.show === which)); });
    [].forEach.call(document.querySelectorAll(".rm-group"), function (g) {
      var any = false;
      [].forEach.call(g.querySelectorAll(".idea"), function (i) {
        var on = which === "all" || i.dataset.status === which;
        i.hidden = !on; if (on) { any = true; n++; }
      });
      g.hidden = !any && !(g.dataset.keep && (which === "all" || which === g.dataset.keep));
    });
    [].forEach.call(document.querySelectorAll(".rm-coming"), function (c) { c.hidden = !(which === "all" || which === "progress"); });
    if (say) say.textContent = String(n);
  }
  chips.forEach(function (c) { c.addEventListener("click", function () { show(c.dataset.show); }); });
})();
</script>
"""


def load():
    d = json.load(open(DATA, encoding="utf-8"))
    statuses = {s["id"] for s in d["statuses"]}
    groups = {g["id"] for g in d["groups"]}
    seen = set()

    def check(where, t):
        if not isinstance(t, dict) or any(not t.get(c) for c in LANGS):
            raise SystemExit("roadmap.json: %s needs en, de, fr and es" % where)

    for s in d["statuses"] + d["groups"]:
        check(s["id"], s["name"]); check(s["id"], s["text"])
    for i in d["ideas"]:
        where = "idea %s" % i["n"]
        if i["status"] not in statuses: raise SystemExit("roadmap.json: %s has the status %r" % (where, i["status"]))
        if i["group"] not in groups: raise SystemExit("roadmap.json: %s has the group %r" % (where, i["group"]))
        if i["n"] in seen: raise SystemExit("roadmap.json: two ideas numbered %s" % i["n"])
        if i["status"] in ("ready", "progress") and not i.get("version"): raise SystemExit("roadmap.json: %s has no version" % where)
        if "heat" in json.dumps(i).lower(): raise SystemExit("roadmap.json: no heat maps")
        seen.add(i["n"])
        for k in ("title", "text", "preview", "after"):
            if k in i: check(where + " " + k, i[k])
        if i.get("sketch"):
            check(where + " sketch", i["sketch"]["title"])
            for line in i["sketch"]["lines"]: check(where + " sketch line", line)
    return d


def vkey(v):
    return [int(x) for x in str(v).split(".") if x.isdigit()]


def anchor(v):
    return "coming-" + str(v).replace(".", "-")


def coming_versions(d=None):
    d = d or load()
    return sorted({str(i["version"]) for i in d["ideas"] if i["status"] == "progress" and i.get("preview")}, key=vkey)


def body(lang, d):
    t = TEXT[lang]
    e = lambda x: html.escape(x[lang], quote=False)
    st = {s["id"]: s for s in d["statuses"]}
    gname = {g["id"]: g["name"] for g in d["groups"]}
    order = [s["id"] for s in d["statuses"]]
    count = {s: sum(1 for i in d["ideas"] if i["status"] == s) for s in order}
    chips = ['<button class="chip" type="button" data-show="all" aria-pressed="true">%s<span>%d</span></button>' % (t["all"], len(d["ideas"]))]
    chips += ['<button class="chip" type="button" data-show="%s" aria-pressed="false">%s<span>%d</span></button>' % (s["id"], e(s["name"]), count[s["id"]]) for s in d["statuses"]]
    legend = "".join('<li><span class="tag %s">%s</span> %s</li>' % (s["id"], e(s["name"]), e(s["text"])) for s in d["statuses"])

    def tag(sid): return '<span class="tag %s">%s</span>' % (sid, e(st[sid]["name"]))

    done = sorted((i for i in d["ideas"] if i["status"] == "ready"), key=lambda i: ([-x for x in vkey(i["version"])], i["n"]))
    items = "".join('<li class="idea" data-status="ready">%s<span class="rm-ver">%s %s · %s</span><h3>%s</h3><p>%s</p></li>'
                    % (tag("ready"), t["version"], html.escape(str(i["version"])), e(gname[i["group"]]), e(i["title"]), e(i["text"]))
                    for i in done) or '<li class="empty">%s</li>' % t["empty"]
    secs = ['<section class="rm-group rm-ready" id="ready" data-keep="ready" aria-labelledby="h-ready"><header><h2 id="h-ready">%s</h2><p>%s</p></header><ul class="ideas">%s</ul></section>'
            % (e(st["ready"]["name"]), e(st["ready"]["text"]), items)]

    gorder = {g["id"]: k for k, g in enumerate(d["groups"])}
    for v in coming_versions(d):
        ideas = sorted((i for i in d["ideas"] if i["status"] == "progress" and i.get("preview") and str(i["version"]) == v),
                       key=lambda i: (gorder[i["group"]], i["n"]))
        cards = []
        for i in ideas:
            sk = ""
            if i.get("sketch"):
                s = i["sketch"]
                tagname = "ol" if s.get("kind") == "steps" else "ul"
                sk = '<figure class="sketch"><figcaption>%s</figcaption><%s>%s</%s></figure>' % (
                    e(s["title"]), tagname, "".join("<li>%s</li>" % line[lang] for line in s["lines"]), tagname)
            after = '<p class="after">%s</p>' % i["after"][lang] if i.get("after") else ""
            cards.append('<article class="pv" id="pv-%d" aria-labelledby="pv-h-%d">%s<h3 id="pv-h-%d">%s</h3><p>%s</p>%s%s</article>'
                         % (i["n"], i["n"], tag("progress"), i["n"], e(i["title"]), i["preview"][lang], sk, after))
        a = anchor(v)
        secs.append('<section class="rm-coming" id="%s" aria-labelledby="h-%s"><header><span class="label">%s</span><h2 id="h-%s">%s</h2><p>%s</p></header>'
                    '<p class="notyet" role="note"><b class="tag-soon">%s</b>%s</p><div class="previews">%s</div></section>'
                    % (a, a, t["preview"], a, t["coming"].format(v=html.escape(v)), t["previewtext"], t["notyet"],
                       t["notyettext"].format(v=html.escape(v)), "".join(cards)))

    for g in d["groups"]:
        ideas = sorted((i for i in d["ideas"] if i["group"] == g["id"] and i["status"] != "ready"), key=lambda i: (order.index(i["status"]), i["n"]))
        if not ideas:
            continue
        items = "".join('<li class="idea" data-status="%s">%s%s<h3>%s</h3><p>%s</p></li>'
                        % (i["status"], tag(i["status"]),
                           '<span class="rm-ver">%s %s</span>' % (t["expected"], html.escape(str(i["version"]))) if i["status"] == "progress" else "",
                           e(i["title"]), e(i["text"])) for i in ideas)
        secs.append('<section class="rm-group" id="%s" aria-labelledby="h-%s"><header><h2 id="h-%s">%s</h2><p>%s</p></header><ul class="ideas">%s</ul></section>'
                    % (g["id"], g["id"], g["id"], e(g["name"]), e(g["text"]), items))

    return """
<main id="top">
  <section class="rm-head">
    <div class="wrap">
      <div class="sec-head" style="margin-bottom:0">
        <span class="label">%s</span>
        <h1>%s</h1>
        <p>%s</p>
        <p>%s</p>
      </div>
    </div>
  </section>
  <div class="wrap rm">
    <ul class="legend">%s</ul>
    <div class="rm-filters" role="group" aria-label="%s">%s</div>
    <p class="sr-only" id="rm-count" role="status"></p>
    %s
    <aside class="welcome" aria-labelledby="h-welcome"><h2 id="h-welcome">%s</h2><p>%s</p></aside>
  </div>
</main>
""" % (t["label"], t["h1"], t["intro"], t["nodates"], legend, t["show"], "".join(chips), "\n    ".join(secs), t["welcome"], t["welcometext"])


def page(lang, main_page, version, d):
    t = TEXT[lang]
    base = "/" if lang == "en" else "/%s/" % lang
    url = SITE + ("roadmap/" if lang == "en" else lang + "/roadmap/")
    style = re.search(r"<style>.*?</style>", main_page, re.S).group(0).replace("</style>", CSS + "</style>")
    header = re.search(r'<header class="top">.*?\n</header>', main_page, re.S).group(0)
    footer = re.search(r"<footer>.*?</footer>", main_page, re.S).group(0)

    def relink(part):
        part = re.sub(r'href="/((?:de/|fr/|es/)?)"', r'href="/\1roadmap/"', part)        # language menus
        part = re.sub(r'href="#([a-z-]*)"', lambda m: 'href="%s%s"' % (base, "#" + m.group(1) if m.group(1) != "top" else ""), part)
        return part.replace('aria-label="Warcrest, back to top"', 'aria-label="Warcrest"')

    header, footer = relink(header), relink(footer)
    header = header.replace('<a href="%sroadmap/">' % base, '<a href="%sroadmap/" aria-current="page">' % base)
    footer = re.sub(r'data-version="">[^<]*<', 'data-version="">%s<' % version, footer)
    alternates = "\n".join('<link rel="alternate" hreflang="%s" href="%s%sroadmap/">' % (c, SITE, "" if c == "en" else c + "/") for c in LANGS)
    alternates += '\n<link rel="alternate" hreflang="x-default" href="%sroadmap/">' % SITE
    head = """<!doctype html>
<html lang="%s">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>%s</title>
<meta name="description" content="%s">
%s
<link rel="canonical" href="%s">
<meta property="og:type" content="website">
<meta property="og:site_name" content="Warcrest">
<meta property="og:title" content="%s">
<meta property="og:description" content="%s">
<meta property="og:url" content="%s">
<meta property="og:image" content="%sog.jpg">
<meta name="twitter:card" content="summary_large_image">
<meta name="theme-color" content="#e0b94c">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Marcellus&family=Inter:wght@400;500;600;700&family=JetBrains+Mono:wght@500&display=swap">
%s
<link rel="icon" href="/img/crest.png">
</head>
<body>
""" % (lang, html.escape(t["title"]), html.escape(t["description"]), alternates, url, html.escape(t["title"]),
       html.escape(t["description"]), url, SITE, style)
    return head + header + "\n" + body(lang, d) + "\n" + footer + "\n" + SCRIPT + "\n</body>\n</html>\n"


def build(docs, pages, version):
    """docs/roadmap/ and docs/<lang>/roadmap/. pages: lang -> its built main page."""
    d = load()
    for lang in LANGS:
        out = os.path.join(docs, *([] if lang == "en" else [lang]), "roadmap", "index.html")
        os.makedirs(os.path.dirname(out), exist_ok=True)
        with open(out, "w", encoding="utf-8") as f:
            f.write(page(lang, pages[lang], version, d))
