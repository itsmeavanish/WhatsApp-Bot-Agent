# Test WhatsApp webhook with a simulated Meta payload (text message).
# Usage: .\scripts\test_webhook.ps1 [webhook_url]
# Default: http://localhost:5678/webhook/whatsapp-incoming

param([string]$WebhookUrl = "http://localhost:5678/webhook/whatsapp-incoming")

$payload = @{
    object = "whatsapp_business_account"
    entry = @(
        @{
            id = "TEST_BUSINESS_ACCOUNT_ID"
            changes = @(
                @{
                    value = @{
                        messaging_product = "whatsapp"
                        metadata = @{ display_phone_number = "15550000000"; phone_number_id = "123" }
                        messages = @(
                            @{
                                from = "15551234567"
                                id = "wamid.test123"
                                timestamp = "1730000000"
                                type = "text"
                                text = @{ body = "I need comfortable shoes for walking. What do you recommend?" }
                            }
                        )
                    }
                    field = "messages"
                }
            )
        }
    )
} | ConvertTo-Json -Depth 10 -Compress

Write-Host "POSTing to $WebhookUrl ..."
try {
    $r = Invoke-WebRequest -Uri $WebhookUrl -Method POST -Body $payload -ContentType "application/json" -UseBasicParsing -TimeoutSec 30
    Write-Host "Status: $($r.StatusCode)"
    Write-Host "Response: $($r.Content)"
} catch {
    Write-Host "Error: $_"
    if ($_.Exception.Response) {
        $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
        Write-Host $reader.ReadToEnd()
    }
}
