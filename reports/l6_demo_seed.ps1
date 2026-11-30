# L6: демо-данные для локального backend-а (http://localhost:5080).
# Создаёт тестовый аккаунт и несколько сессий для скриншотов и защиты.
# Только для локального лабораторного сервера.
$api = 'http://localhost:5080'
$account = @{ email = 'demo.l6@pam.md'; password = 'demo123' }

try {
    $token = (Invoke-RestMethod "$api/auth/register" -Method Post -ContentType 'application/json' -Body ($account | ConvertTo-Json)).token
} catch {
    $token = (Invoke-RestMethod "$api/auth/login" -Method Post -ContentType 'application/json' -Body ($account | ConvertTo-Json)).token
}
$h = @{ Authorization = "Bearer $token" }

$sessions = @(
    @{ title = 'Утреннее дыхание'; practiceType = 'breathe'; durationMin = 5; notes = 'Спокойно начать день'; soundEnabled = $false },
    @{ title = 'Фокус на лабах'; practiceType = 'timer'; durationMin = 25; notes = 'Один помидор без телефона'; soundEnabled = $true },
    @{ title = 'Перерыв между парами'; practiceType = 'canvas'; durationMin = 10; notes = 'Порисовать, переключиться'; soundEnabled = $false },
    @{ title = 'Вечерняя перезагрузка'; practiceType = 'meditation'; durationMin = 15; notes = 'Снять напряжение после дня'; soundEnabled = $true }
)
$existing = (Invoke-RestMethod "$api/sessions?page=1&pageSize=50" -Headers $h).items
foreach ($s in $sessions) {
    if ($existing.title -notcontains $s.title) {
        $body = [Text.Encoding]::UTF8.GetBytes(($s | ConvertTo-Json))
        Invoke-RestMethod "$api/sessions" -Method Post -Headers $h -ContentType 'application/json; charset=utf-8' -Body $body | Out-Null
    }
}
"seeded: $((Invoke-RestMethod "$api/sessions?page=1&pageSize=50" -Headers $h).total) sessions"
