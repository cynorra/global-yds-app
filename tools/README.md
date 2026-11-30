# Word bank tooling

## Daily job
`.github/workflows/daily-content.yml` runs every day at 00:07 UTC (backup at 06:37). It adds 3 words from
`daily_content/word_queue.txt` to Firestore `word_bank` (plus the Turkish meaning to
`words/tr/items`) and creates that day's "Exam of the Day". It signs in to Google Cloud
without a stored key, as `daily-content@global-yds-app.iam.gserviceaccount.com`.

- Add words: append `EXAM|Word|Turkish meaning|Example` lines to the queue and push.
- The run fails on purpose when fewer than 15 words are left, so GitHub e-mails you.
- Check the files locally: `python tools/daily_content/publish.py --check`
- The last step re-enables the workflow so GitHub's 60-day inactivity pause should not hit;
  if it ever does, re-enable it on the Actions tab.

## Adding words by hand
`add_words.ps1 -Exam IELTS` reads `new_words.txt` (see the `.example` file) and writes with
your `gcloud` login. App users cannot create words (see `firestore.rules`).
