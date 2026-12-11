# L6: demo data for the lab backend (local http://localhost:5080 or the Azure URL via -Api).
# Creates a test account and a few sessions for screenshots and the defense.
# -Reset deletes the account's existing sessions first.
param([switch]$Reset, [string]$Api = 'http://localhost:5080')

$api = $Api.TrimEnd('/')
$account = @{ email = 'demo.l6@pam.md'; password = 'demo123' }

try {
    $token = (Invoke-RestMethod "$api/auth/register" -Method Post -ContentType 'application/json' -Body ($account | ConvertTo-Json)).token
} catch {
    $token = (Invoke-RestMethod "$api/auth/login" -Method Post -ContentType 'application/json' -Body ($account | ConvertTo-Json)).token
}
$h = @{ Authorization = "Bearer $token" }

if ($Reset) {
    foreach ($s in (Invoke-RestMethod "$api/sessions?page=1&pageSize=100" -Headers $h).items) {
        Invoke-RestMethod "$api/sessions/$($s.id)" -Method Delete -Headers $h | Out-Null
    }
}

$sessions = @(
    @{ title = 'Morning breathing'; practiceType = 'breathe'; durationMin = 5; notes = 'Start the day calmly'; soundEnabled = $false },
    @{ title = 'Focus on labs'; practiceType = 'timer'; durationMin = 25; notes = 'One pomodoro without the phone'; soundEnabled = $true },
    @{ title = 'Break between classes'; practiceType = 'canvas'; durationMin = 10; notes = 'Draw something, switch off for a bit'; soundEnabled = $false },
    @{ title = 'Evening reset'; practiceType = 'meditation'; durationMin = 15; notes = 'Release the tension after the day'; soundEnabled = $true },
    @{ title = 'Breathing on the trolleybus'; practiceType = 'breathe'; durationMin = 7; notes = 'Recorded without network'; soundEnabled = $true }
)
$existing = (Invoke-RestMethod "$api/sessions?page=1&pageSize=100" -Headers $h).items
foreach ($s in $sessions) {
    if ($existing.title -notcontains $s.title) {
        $body = [Text.Encoding]::UTF8.GetBytes(($s | ConvertTo-Json))
        Invoke-RestMethod "$api/sessions" -Method Post -Headers $h -ContentType 'application/json; charset=utf-8' -Body $body | Out-Null
    }
}
"seeded: $((Invoke-RestMethod "$api/sessions?page=1&pageSize=100" -Headers $h).total) sessions"
