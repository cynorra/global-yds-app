"""Daily content job: adds a few curated words and today's exam to Firestore.

Run by .github/workflows/daily-content.yml. Uses only the standard library.
    python tools/daily_content/publish.py --check   # validate files, no network
    ACCESS_TOKEN=... python tools/daily_content/publish.py
The token must belong to a Google identity with Firestore write access; such access is not
subject to firestore.rules.
"""
import json
import os
import random
import re
import sys
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
QUEUE = ROOT / "tools" / "daily_content" / "word_queue.txt"
ASSETS = ROOT / "app" / "src" / "main" / "assets"

PROJECT = "global-yds-app"
DOCS = f"projects/{PROJECT}/databases/(default)/documents"
API = "https://firestore.googleapis.com/v1/"

WORDS_PER_DAY = 3
QUESTIONS_PER_EXAM = 10
LOW_QUEUE = 15
EXAMS = {"IELTS", "TOEFL", "TOEIC", "CAMBRIDGE", "SAT", "GRE", "PTE", "DET", "EIKEN", "YDS"}


def load_json(name):
    return json.loads((ASSETS / name).read_text(encoding="utf-8-sig"))


def load_queue():
    bundled = {w["englishWord"].lower() for w in load_json("words_bank.json")}
    seen, by_exam, errors = set(), {}, []
    for number, line in enumerate(QUEUE.read_text(encoding="utf-8-sig").splitlines(), 1):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        parts = [p.strip() for p in line.split("|")]
        if len(parts) != 4 or not all(parts):
            errors.append(f"line {number}: expected EXAM|Word|Meaning|Example")
            continue
        exam, word, meaning, example = parts
        if exam not in EXAMS:
            errors.append(f"line {number}: unknown exam {exam}")
        if word.lower() in seen:
            errors.append(f"line {number}: duplicate word {word}")
        if word.lower() in bundled:
            errors.append(f"line {number}: {word} is already bundled with the app")
        seen.add(word.lower())
        by_exam.setdefault(exam, []).append(
            {"exam": exam, "word": word, "meaning": meaning, "example": example}
        )
    if errors:
        sys.exit("\n".join(errors))
    # Round-robin so consecutive days cover different exams.
    ordered = []
    while any(by_exam.values()):
        for items in by_exam.values():
            if items:
                ordered.append(items.pop(0))
    return ordered


def call(method, url, body=None):
    request = urllib.request.Request(
        url,
        data=json.dumps(body).encode() if body is not None else None,
        method=method,
        headers={
            "Authorization": "Bearer " + os.environ["ACCESS_TOKEN"],
            "Content-Type": "application/json",
        },
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        return json.load(response)


def list_docs(collection):
    docs, token = [], ""
    while True:
        page = call("GET", f"{API}{DOCS}/{collection}?pageSize=300{token}")
        docs += page.get("documents", [])
        if "nextPageToken" not in page:
            return docs
        token = "&pageToken=" + page["nextPageToken"]


def exists(path):
    try:
        call("GET", f"{API}{DOCS}/{path}")
        return True
    except urllib.error.HTTPError as error:
        if error.code == 404:
            return False
        raise


def value(item):
    if isinstance(item, bool):
        return {"booleanValue": item}
    if isinstance(item, int):
        return {"integerValue": str(item)}
    if isinstance(item, list):
        return {"arrayValue": {"values": [value(v) for v in item]}}
    return {"stringValue": item}


def write(path, data, only_if_new=True):
    entry = {"update": {"name": f"{DOCS}/{path}", "fields": {k: value(v) for k, v in data.items()}}}
    if only_if_new:
        entry["currentDocument"] = {"exists": False}
    return entry


def commit(writes):
    call("POST", f"{API}{DOCS}:commit", {"writes": writes})


def publish_words(queue, today):
    docs = list_docs("word_bank")
    fields = [d.get("fields", {}) for d in docs]
    existing = {f.get("englishWord", {}).get("stringValue", "").lower() for f in fields}
    added_today = sum(f.get("addedOn", {}).get("stringValue") == today for f in fields)
    pending = [w for w in queue if w["word"].lower() not in existing]
    batch = pending[: max(0, WORDS_PER_DAY - added_today)]

    writes = []
    for item in batch:
        word_id = "daily_" + re.sub(r"[^a-z0-9]+", "_", item["word"].lower())
        writes.append(write(f"word_bank/{word_id}", {
            "id": word_id,
            "englishWord": item["word"],
            "exampleSentence": item["example"],
            "targetExam": item["exam"],
            "addedOn": today,
        }))
        # Hand-written Turkish meaning, so Turkish devices skip machine translation.
        writes.append(write(f"words/tr/items/{word_id}", {
            "id": word_id,
            "englishWord": item["word"],
            "turkishMeaning": item["meaning"],
            "exampleSentence": item["example"],
            "targetExam": item["exam"],
        }, only_if_new=False))
    if writes:
        commit(writes)

    left = len(pending) - len(batch)
    print(f"word_bank had {len(docs)} words; added {len(batch)}: "
          + ", ".join(w["word"] for w in batch))
    print(f"{left} words left in the queue")
    return left


def publish_daily_exam(today):
    exam_id = f"exam-daily-{today}"
    if exists(f"exams/{exam_id}"):
        print(f"{exam_id} already exists")
        return
    pool = [q for exam in load_json("exams_bank.json") for q in exam["questions"]]
    questions = random.Random(today).sample(pool, QUESTIONS_PER_EXAM)
    writes = [write(f"exams/{exam_id}", {
        "id": exam_id,
        "title": f"Exam of the Day ({today})",
        "totalQuestions": len(questions),
        "durationMinutes": 15,
    })]
    for index, question in enumerate(questions, 1):
        writes.append(write(f"exams/{exam_id}/questions/q{index}", {
            "id": f"q{index}",
            "text": question["text"],
            "options": question["options"],
            "correctOptionIndex": question["correctOptionIndex"],
            "explanation": question["explanation"],
        }, only_if_new=False))
    commit(writes)
    print(f"created {exam_id}")


def main():
    queue = load_queue()
    if "--check" in sys.argv:
        pool = sum(len(e["questions"]) for e in load_json("exams_bank.json"))
        print(f"queue OK: {len(queue)} words; question pool: {pool}")
        return
    today = datetime.now(timezone.utc).strftime("%Y-%m-%d")
    publish_daily_exam(today)
    left = publish_words(queue, today)
    if left < LOW_QUEUE:
        # Fail so GitHub e-mails the owner before the queue runs dry.
        sys.exit(f"Only {left} words left: append more to {QUEUE.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
