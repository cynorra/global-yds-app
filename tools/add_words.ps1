<#
.SYNOPSIS
    Adds words to the shared word bank (Firestore "word_bank") right away.
.DESCRIPTION
    For planned additions, append to tools\daily_content\word_queue.txt instead.
    Input: one word per line, optionally "Word|Example sentence". Every word is tagged with
    -Exam. Uses your gcloud login (a project owner); app users cannot write to word_bank.
.EXAMPLE
    .dd_words.ps1 -Exam IELTS -InputFile .
ew_words.txt
#>

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("IELTS", "TOEFL", "TOEIC", "CAMBRIDGE", "SAT", "GRE", "PTE", "DET", "EIKEN", "YDS")]
    [string]$Exam,
    [string]$InputFile = "$PSScriptRoot
ew_words.txt"
)

$ErrorActionPreference = "Stop"
$FirestoreBase = "https://firestore.googleapis.com/v1/projects/global-yds-app/databases/(default)/documents"

function Get-NextWordId {
    param([string]$IdToken)

    $headers = @{ Authorization = "Bearer $IdToken" }
    $maxId = -1
    $pageToken = $null

    do {
        $uri = "$FirestoreBase/word_bank?pageSize=300"
        if ($pageToken) { $uri += "&pageToken=$pageToken" }
        $page = Invoke-RestMethod -Method Get -Uri $uri -Headers $headers

        foreach ($doc in $page.documents) {
            $docId = $doc.name.Split("/")[-1]
            $numericId = 0
            if ([int]::TryParse($docId, [ref]$numericId) -and $numericId -gt $maxId) {
                $maxId = $numericId
            }
        }
        $pageToken = $page.nextPageToken
    } while ($pageToken)

    return $maxId + 1
}

function Get-ExampleSentence {
    param([string]$Word)

    try {
        $entries = Invoke-RestMethod -Method Get -Uri "https://api.dictionaryapi.dev/api/v2/entries/en/$Word"
        foreach ($entry in $entries) {
            foreach ($meaning in $entry.meanings) {
                foreach ($definition in $meaning.definitions) {
                    if ($definition.example) { return $definition.example }
                }
            }
        }
    } catch {
        # Word not found in the free dictionary, or API unreachable - caller handles the empty result.
    }
    return ""
}

function New-WordDocument {
    param([string]$IdToken, [string]$Id, [string]$Word, [string]$Example)

    $headers = @{ Authorization = "Bearer $IdToken" }
    $body = @{
        fields = @{
            id              = @{ stringValue = $Id }
            englishWord     = @{ stringValue = $Word }
            exampleSentence = @{ stringValue = $Example }
            targetExam      = @{ stringValue = $Exam }
        }
    } | ConvertTo-Json -Depth 5

    Invoke-RestMethod -Method Post `
        -Uri "$FirestoreBase/word_bank?documentId=$Id" `
        -Headers $headers -ContentType "application/json" -Body $body | Out-Null
}

# --- Main ---

if (-not (Test-Path $InputFile)) {
    Write-Host "Word list not found: $InputFile" -ForegroundColor Red
    Write-Host "Create it with one word per line, e.g.:"
    Write-Host "  Ambitious|She has always been ambitious about her career."
    Write-Host "  Diligent"
    exit 1
}

Write-Host "Signing in..."
$idToken = (gcloud auth print-access-token)
if (-not $idToken) { Write-Error "Run: gcloud auth login"; exit 1 }

Write-Host "Checking current word bank..."
$nextId = Get-NextWordId -IdToken $idToken
Write-Host "Next available ID: $nextId"

$lines = Get-Content $InputFile | Where-Object { $_.Trim() -ne "" -and -not $_.Trim().StartsWith("#") }

$added = 0
$skipped = 0

foreach ($line in $lines) {
    $parts = $line.Split("|", 2)
    $word = $parts[0].Trim()
    $example = if ($parts.Length -gt 1) { $parts[1].Trim() } else { "" }

    if (-not $example) {
        Write-Host "  '$word': no example given, looking it up..." -NoNewline
        $example = Get-ExampleSentence -Word $word
        if ($example) {
            Write-Host " found." -ForegroundColor Green
        } else {
            Write-Host " none found - adding with an empty example; edit it in the Firebase console later." -ForegroundColor Yellow
        }
    }

    $id = "$nextId"
    try {
        New-WordDocument -IdToken $idToken -Id $id -Word $word -Example $example
        Write-Host "  Added '$word' as word_bank/$id" -ForegroundColor Green
        $nextId++
        $added++
    } catch {
        Write-Host "  Failed to add '$word': $_" -ForegroundColor Red
        $skipped++
    }
}

Write-Host ""
Write-Host "Done. Added $added word(s), $skipped failed." -ForegroundColor Cyan
Write-Host "Every device will pick up the new words next time it opens the Vocabulary tab."
