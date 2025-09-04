# PowerShell script to test n8n webhook
param(
    [string]$Url = "https://n8n.persimmonlabs.cc/webhook/inbox",
    [string]$JsonFile = "..\fixtures\sample_reminder.json"
)

# Read JSON from file if provided
if (Test-Path $JsonFile) {
    $body = Get-Content $JsonFile -Raw
} else {
    # Default test payload
    $body = @{
        text = "Remind me to review the Q4 report tomorrow at 3pm"
        meta = @{
            source = "test"
            timestamp = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ssZ")
        }
    } | ConvertTo-Json
}

Write-Host "Testing webhook at: $Url" -ForegroundColor Green
Write-Host "Payload:" -ForegroundColor Yellow
Write-Host $body

try {
    $response = Invoke-RestMethod -Uri $Url -Method Post -Body $body -ContentType "application/json"
    Write-Host "`nResponse:" -ForegroundColor Green
    $response | ConvertTo-Json -Depth 10
} catch {
    Write-Host "Error: $_" -ForegroundColor Red
}