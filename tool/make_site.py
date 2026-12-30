"""Writes site/privacy.html and site/delete-account.html; the privacy text has one source, assets/legal/privacy.txt."""
import html
import pathlib

root = pathlib.Path(__file__).resolve().parent.parent

PAGE = """<!doctype html>
<html lang="uz">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title} | FOKUS</title>
<meta name="theme-color" content="#17153f">
<link rel="icon" href="/img/icon.png">
<link rel="stylesheet" href="/style.css">
</head>
<body>
<div class="wrap">
<header><a href="/"><img src="/img/wordmark.png" alt="FOKUS, bosh sahifa" height="36" style="height:36px;width:auto"></a></header>
<main class="text">
{body}
</main>
<footer><a href="/privacy">Maxfiylik siyosati</a><a href="/delete-account">Hisobni o‘chirish</a></footer>
</div>
</body>
</html>
"""

DELETE = """<h1>Hisobni o‘chirish</h1>
<p>FOKUS hisobingizni istalgan payt ilovaning o‘zidan o‘chirasiz:</p>
<ol>
<li>FOKUS’ni oching va <strong>Profil</strong> bo‘limiga o‘ting.</li>
<li><strong>Hisob</strong>, so‘ng <strong>Hisobni o‘chirish</strong> ni bosing.</li>
<li>Parolingiz yoki Google (Apple) orqali o‘zingizni tasdiqlang.</li>
</ol>
<p>Ilovani o‘chirib yuborgan bo‘lsangiz, uni qayta o‘rnating, hisobingizga kiring va shu qadamlarni bajaring.</p>
<h2>Nima o‘chadi</h2>
<p>Hisobingiz, email manzilingiz, ismingiz va hisobda saqlangan reja, sozlamalar, fokus tarixi hamda tanlangan ilovalar ro‘yxati darhol va butunlay o‘chadi.</p>
<h2>Nima qoladi</h2>
<p>Telefoningizdagi nusxa qoladi, uni ilovani o‘chirib tozalaysiz. Obunani Google Play yoki App Store sozlamalaridan alohida bekor qiling.</p>"""


def privacy() -> str:
    lines = (root / "assets/legal/privacy.txt").read_text(encoding="utf8").splitlines()
    out = [f"<h1>{html.escape(lines[0], quote=False)}</h1>"]
    for line in filter(None, lines[1:]):
        tag = "h2" if line.split(".")[0].isdigit() else "p"
        out.append(f"<{tag}>{html.escape(line, quote=False)}</{tag}>")
    return "\n".join(out)


for name, title, body in [("privacy", "Maxfiylik siyosati", privacy()), ("delete-account", "Hisobni o‘chirish", DELETE)]:
    (root / f"site/{name}.html").write_text(PAGE.format(title=title, body=body), encoding="utf8", newline="\n")
