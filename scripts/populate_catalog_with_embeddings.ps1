param(
    [string]$OllamaBaseUrl = "http://localhost:11434",
    [string]$EmbedModel = "nomic-embed-text",
    [string]$DbService = "postgres",
    [string]$DbUser = "n8n",
    [string]$DbName = "avotangi_bot",
    [int]$Limit = 0
)

$ErrorActionPreference = "Stop"

function Invoke-DbJson {
    param([string]$Sql)
    $output = & docker compose exec -T $DbService psql -U $DbUser -d $DbName -t -A -F "|" -c $Sql
    return $output
}

Write-Host "Refreshing chunk records from catalog..."
Invoke-DbJson "SELECT refresh_catalog_chunks();" | Out-Null

$limitClause = if ($Limit -gt 0) { "LIMIT $Limit" } else { "" }
$selectSql = @"
SELECT id::text, chunk_text
FROM catalog_chunks
WHERE embedding IS NULL
ORDER BY created_at ASC
$limitClause;
"@

$rows = Invoke-DbJson $selectSql | Where-Object { $_ -and $_.Trim().Length -gt 0 }
if (-not $rows -or $rows.Count -eq 0) {
    Write-Host "No chunk rows pending embedding updates."
    exit 0
}

Write-Host "Generating embeddings for $($rows.Count) chunk(s)..."
$processed = 0

foreach ($line in $rows) {
    $parts = $line -split '\|', 2
    if ($parts.Count -lt 2) { continue }

    $chunkId = $parts[0]
    $chunkText = $parts[1]

    $payload = @{ model = $EmbedModel; prompt = $chunkText } | ConvertTo-Json -Depth 6
    $response = Invoke-RestMethod -Uri "$OllamaBaseUrl/api/embeddings" -Method Post -ContentType "application/json" -Body $payload

    if (-not $response.embedding -or $response.embedding.Count -eq 0) {
        Write-Warning "Skipping chunk $chunkId because embedding was empty."
        continue
    }

    $embeddingString = "[" + (($response.embedding | ForEach-Object { [string]$_ }) -join ",") + "]"
    $embeddingEscaped = $embeddingString.Replace("'", "''")

    $updateSql = "UPDATE catalog_chunks SET embedding = '$embeddingEscaped'::vector(768), updated_at = NOW() WHERE id = '$chunkId'::uuid;"
    Invoke-DbJson $updateSql | Out-Null

    $processed++
    if (($processed % 25) -eq 0) {
        Write-Host "Processed $processed / $($rows.Count) chunks..."
    }
}

Write-Host "Completed embedding updates for $processed chunk(s)."
Write-Host "Verification snapshot:"
Invoke-DbJson "SELECT product_id, COUNT(*) AS total_chunks, SUM(CASE WHEN embedding IS NOT NULL THEN 1 ELSE 0 END) AS embedded_chunks FROM catalog_chunks GROUP BY product_id ORDER BY product_id LIMIT 20;"