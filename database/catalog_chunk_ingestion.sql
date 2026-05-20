-- Chunk ingestion runbook for chunk-level RAG retrieval
-- 1) Ensure chunks exist for all products.
-- 2) Populate real embeddings for catalog_chunks.chunk_text.

-- Rebuild chunks from catalog data.
SELECT refresh_catalog_chunks();

-- IMPORTANT:
-- Do NOT populate random vectors in production or QA.
-- Generate real embeddings for catalog_chunks.chunk_text using Ollama/API pipeline.

-- Quick verification queries.
SELECT COUNT(*) AS total_chunks FROM catalog_chunks;

SELECT
    product_id,
    COUNT(*) AS chunk_count,
    SUM(CASE WHEN embedding IS NOT NULL THEN 1 ELSE 0 END) AS embedded_chunks
FROM catalog_chunks
GROUP BY product_id
ORDER BY product_id
LIMIT 20;
