"""Builds the iOS resources from the Android project, so content and translations
have one source. Run from the repository root after changing either."""
import json, os, re, xml.etree.ElementTree as ET
from PIL import Image

RES = "app/src/main/res"
REPO = "app/src/main/java/com/vocabmaster/app/data/repository"
OUT = "ios/Resources"
LANGS = {"en": "values", "de": "values-de", "es": "values-es", "fr": "values-fr", "it": "values-it",
         "nl": "values-nl", "pl": "values-pl", "pt": "values-pt", "ru": "values-ru", "tr": "values-tr"}
# Screens that only exist as literals on Android.
EXTRA = {
    "trademark_notice": ("IELTS, TOEFL, TOEIC, PTE and other exam names are trademarks of their owners. This app is an independent study aid, not affiliated with or endorsed by them.",
                         "IELTS, TOEFL, TOEIC, PTE ve diğer sınav adları sahiplerinin ticari markalarıdır. Bu uygulama bağımsız bir çalışma aracıdır; onlarla bağlantılı veya onlarca onaylanmış değildir."),
    "flash_title": ("Flashcards", "Kelime Kartları"),
    "flash_tap": ("Tap to flip", "Çevirmek için dokun"),
    "flash_hard": ("Hard", "Zor"), "flash_review": ("Review", "Tekrar"), "flash_easy": ("Easy", "Kolay"),
    "flash_done": ("Session complete!", "Çalışma tamamlandı!"),
    "flash_stage": ("Stage %d/5", "Seviye %d/5"),
    "home_quota": ("Daily goal", "Günlük hedef"),
    "home_cards": ("%d / %d cards", "%d / %d kart"),
    "home_quota_done": ("Today's goal is complete!", "Bugünkü hedef tamam!"),
    "home_quota_left": ("%d cards left today", "Bugün %d kart kaldı"),
    "home_streak": ("%d days", "%d gün"),
    "guest_name": ("Guest", "Misafir"),
    "common_close": ("Close", "Kapat"),
    "common_save": ("Save", "Kaydet"),
    "exam_minutes": ("%d min", "%d dk"),
    "exam_questions": ("%d questions", "%d soru"),
    "exam_quit": ("Leave the exam? Your answers will be lost.", "Sınavdan çıkılsın mı? Cevapların silinir."),
    "exam_quit_confirm": ("Leave", "Çık"),
    "privacy_choices": ("Ad privacy choices", "Reklam gizlilik tercihleri"),
    "vocab_learned_action": ("Learned", "Öğrendim"),
    "reset_sent": ("Password reset e-mail sent.", "Şifre sıfırlama e-postası gönderildi."),
    "forgot_password": ("Forgot password?", "Şifremi unuttum"),
}

# The other languages of the iOS-only texts.
with open("ios/tools/extra_strings.json", encoding="utf-8") as f:
    TRANSLATED = json.load(f)

def android_strings(folder):
    out = {}
    for node in ET.parse(f"{RES}/{folder}/strings.xml").getroot():
        if node.tag == "string":
            out[node.get("name")] = "".join(node.itertext())
    return out

def ios_value(text):
    # The Android share text ends with its Play Store link.
    text = re.sub(r"\s*https://play\.google\.com\S*", "", text).strip()
    if len(text) > 1 and text[0] == text[-1] == '"':
        text = text[1:-1]
    text = text.replace("\\'", "'").replace('\\"', '"').replace("\\@", "@").replace("\\?", "?")
    text = re.sub(r"%(\d+\$)?s", lambda m: "%" + (m.group(1) or "") + "@", text)
    return text.replace("\\n", "\n")

def quote(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'

base = android_strings("values")
for lang, folder in LANGS.items():
    merged = {**base, **android_strings(folder)}
    for key, (en, tr) in EXTRA.items():
        merged[key] = tr if lang == "tr" else TRANSLATED.get(lang, {}).get(key, en)
    os.makedirs(f"{OUT}/{lang}.lproj", exist_ok=True)
    with open(f"{OUT}/{lang}.lproj/Localizable.strings", "w", encoding="utf-8") as f:
        for key, value in merged.items():
            f.write(f"{quote(key)} = {quote(ios_value(value))};\n")

# Grammar topics and reading passages are written as Kotlin literals.
def literals(path, type_name):
    src = open(path, encoding="utf-8").read()
    items = []
    for block in re.finditer(type_name + r"\(\s*id = (.*?)\n\s{8}\)", src, re.S):
        body = "id = " + block.group(1)
        item = {}
        for field in re.finditer(r"(\w+) = ((?:\"(?:\\.|[^\"\\])*\"\s*\+?\s*)+)", body):
            parts = re.findall(r"\"((?:\\.|[^\"\\])*)\"", field.group(2))
            item[field.group(1)] = "".join(parts).replace('\\"', '"').replace("\\'", "'").replace("\\n", "\n")
        items.append(item)
    return items

grammar = literals(f"{REPO}/RealGrammarRepositoryImpl.kt", "MasterTopic")
reading = literals(f"{REPO}/RealReadingRepositoryImpl.kt", "ReadingPassageEntity")
json.dump(grammar, open(f"{OUT}/grammar.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
json.dump(reading, open(f"{OUT}/reading.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)

icon = Image.open("store_assets/app_icon_512x512.png").convert("RGBA")
flat = Image.new("RGB", icon.size, (255, 255, 255))
flat.paste(icon, mask=icon.split()[3])
flat.resize((1024, 1024), Image.LANCZOS).save("ios/Assets.xcassets/AppIcon.appiconset/icon.png")
print("strings", len(base) + len(EXTRA), "grammar", len(grammar), "reading", len(reading))
