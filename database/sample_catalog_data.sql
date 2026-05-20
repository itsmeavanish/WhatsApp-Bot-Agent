-- Seed 100 dummy products for Avotangi catalog testing.
-- Embeddings are left NULL here; use catalog_chunk_ingestion.sql to create chunk vectors for retrieval tests.

WITH
names AS (
    SELECT ARRAY[
        'Aster', 'Breeze', 'Crest', 'Dune', 'Echo', 'Flare', 'Glide', 'Halo', 'Iris', 'Jade',
        'Kite', 'Lumen', 'Muse', 'Nova', 'Orbit', 'Pulse', 'Quartz', 'Ridge', 'Solace', 'Trail'
    ] AS v
),
styles AS (
    SELECT ARRAY['Classic', 'Modern', 'Heritage', 'Urban', 'Refined'] AS v
),
product_types AS (
    SELECT ARRAY['shoes', 'sneakers', 'loafers', 'heels', 'sandals', 'flats', 'boots'] AS v
),
occasions AS (
    SELECT ARRAY['wedding', 'office', 'party', 'casual', 'festival'] AS v
),
colors AS (
    SELECT ARRAY['Black', 'Brown', 'Tan', 'White', 'Navy', 'Beige', 'Burgundy', 'Olive', 'Grey', 'Rose Gold'] AS v
),
materials AS (
    SELECT ARRAY['Genuine Leather', 'Suede', 'Vegan Leather', 'Mesh', 'Canvas'] AS v
),
features AS (
    SELECT ARRAY[
        'Arch support', 'Memory foam insole', 'Shock absorption', 'Breathable upper',
        'Cushioned heel', 'Slip-resistant sole', 'Lightweight midsole', 'Wide toe box'
    ] AS v
),
seed AS (
    SELECT
        gs AS n,
        (SELECT v[(gs % array_length(v, 1)) + 1] FROM names) AS base_name,
        (SELECT v[(gs % array_length(v, 1)) + 1] FROM styles) AS style_name,
        (SELECT v[(gs % array_length(v, 1)) + 1] FROM product_types) AS product_type,
        (SELECT v[(gs % array_length(v, 1)) + 1] FROM occasions) AS occasion,
        (SELECT v[(gs % array_length(v, 1)) + 1] FROM colors) AS color,
        (SELECT v[(gs % array_length(v, 1)) + 1] FROM materials) AS material,
        (SELECT v[(gs % array_length(v, 1)) + 1] FROM features) AS feature_a,
        (SELECT v[((gs + 3) % array_length(v, 1)) + 1] FROM features) AS feature_b,
        ROUND((3499 + (gs * 127))::numeric, 2) AS price
    FROM generate_series(1, 100) gs
)
INSERT INTO avotangi_catalog (
    product_id,
    product_name,
    description,
    product_type,
    price,
    available,
    wellness_features,
    color,
    material,
    metadata,
    embedding
)
SELECT
    'AVO-' || LPAD(n::text, 3, '0') AS product_id,
    style_name || ' ' || base_name || ' ' || initcap(product_type) AS product_name,
    'European-crafted ' || product_type || ' for ' || occasion || ' wear with premium comfort, all-day support, and durable finish.' AS description,
    product_type,
    price,
    true,
    feature_a || ', ' || feature_b AS wellness_features,
    color,
    material,
    jsonb_build_object(
        'occasion', occasion,
        'collection', style_name,
        'sku_index', n,
        'target_budget_band', CASE
            WHEN price < 7000 THEN 'entry'
            WHEN price < 11000 THEN 'mid'
            ELSE 'premium'
        END
    ) AS metadata,
    NULL
FROM seed
ON CONFLICT (product_id) DO UPDATE
SET
    product_name = EXCLUDED.product_name,
    description = EXCLUDED.description,
    product_type = EXCLUDED.product_type,
    price = EXCLUDED.price,
    available = EXCLUDED.available,
    wellness_features = EXCLUDED.wellness_features,
    color = EXCLUDED.color,
    material = EXCLUDED.material,
    metadata = EXCLUDED.metadata;

-- Verify seed volume.
SELECT COUNT(*) AS total_catalog_products FROM avotangi_catalog;
