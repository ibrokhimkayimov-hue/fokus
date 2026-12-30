"""Writes the site's privacy and account deletion pages; the privacy text has one source, assets/legal/."""
import html
import pathlib

root = pathlib.Path(__file__).resolve().parent.parent

PAGE = """<!doctype html>
<html lang="{lang}">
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
<header><a href="/"><img src="/img/wordmark.png" alt="FOKUS" height="36" style="height:36px;width:auto"></a></header>
<main class="text">
<nav aria-label="Til / Язык / Language">{links}</nav>
{body}
</main>
<footer><a href="/privacy{suffix}">{privacy}</a><a href="/delete-account{suffix}">{delete}</a></footer>
</div>
</body>
</html>
"""

LANGUAGES = {"uz": "O‘zbekcha", "ru": "Русский", "en": "English"}
TITLES = {
    "uz": ("Maxfiylik siyosati", "Hisobni o‘chirish"),
    "ru": ("Политика конфиденциальности", "Удаление аккаунта"),
    "en": ("Privacy policy", "Delete your account"),
}
DELETE = {
    "uz": """<h1>Hisobni o‘chirish</h1>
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
<p>Telefoningizdagi nusxa qoladi, uni ilovani o‘chirib tozalaysiz. Obunani Google Play yoki App Store sozlamalaridan alohida bekor qiling.</p>""",
    "ru": """<h1>Удаление аккаунта</h1>
<p>Аккаунт FOKUS можно удалить в любой момент в самом приложении:</p>
<ol>
<li>Откройте FOKUS и перейдите в раздел <strong>Профиль</strong>.</li>
<li>Нажмите <strong>Аккаунт</strong>, затем <strong>Удалить аккаунт</strong>.</li>
<li>Подтвердите, что это вы: паролем или через Google (Apple).</li>
</ol>
<p>Если приложение уже удалено, установите его снова, войдите в аккаунт и выполните эти шаги.</p>
<h2>Что удаляется</h2>
<p>Аккаунт, адрес почты, имя и сохранённые в аккаунте план, настройки, история фокуса и список выбранных приложений удаляются сразу и навсегда.</p>
<h2>Что остаётся</h2>
<p>Копия на телефоне остаётся, она удалится вместе с приложением. Подписку отмените отдельно в настройках Google Play или App Store.</p>""",
    "en": """<h1>Delete your account</h1>
<p>You can delete your FOKUS account at any time in the app itself:</p>
<ol>
<li>Open FOKUS and go to <strong>Profile</strong>.</li>
<li>Tap <strong>Account</strong>, then <strong>Delete account</strong>.</li>
<li>Confirm that it’s you with your password or Google (Apple).</li>
</ol>
<p>If you have already removed the app, install it again, sign in and follow these steps.</p>
<h2>What is deleted</h2>
<p>Your account, email address, name, and the plan, settings, focus history and list of chosen apps kept in it are deleted at once and for good.</p>
<h2>What stays</h2>
<p>The copy on your phone stays until you remove the app. Cancel a subscription separately in the Google Play or App Store settings.</p>""",
}


def privacy(lang: str) -> str:
    source = root / f"assets/legal/privacy{'' if lang == 'uz' else '_' + lang}.txt"
    lines = source.read_text(encoding="utf8").splitlines()
    out = [f"<h1>{html.escape(lines[0], quote=False)}</h1>"]
    for line in filter(None, lines[1:]):
        tag = "h2" if line.split(".")[0].isdigit() else "p"
        out.append(f"<{tag}>{html.escape(line, quote=False)}</{tag}>")
    return "\n".join(out)


def suffix(lang: str) -> str:
    return "" if lang == "uz" else f"-{lang}"


for lang in LANGUAGES:
    for i, (name, body) in enumerate([("privacy", privacy(lang)), ("delete-account", DELETE[lang])]):
        links = " ".join(
            f"<strong>{label}</strong>" if code == lang else f'<a href="/{name}{suffix(code)}" lang="{code}">{label}</a>'
            for code, label in LANGUAGES.items()
        )
        page = PAGE.format(
            lang=lang, title=TITLES[lang][i], links=links, body=body, suffix=suffix(lang),
            privacy=TITLES[lang][0], delete=TITLES[lang][1],
        )
        (root / f"site/{name}{suffix(lang)}.html").write_text(page, encoding="utf8", newline="\n")
