-- Seed data for extended catalog tables.
-- Run AFTER catalog_extended_schema.sql and sample_catalog_data.sql.

-- ============================================================
-- Size Guide (UK/EU/US conversion chart for men & women)
-- ============================================================
INSERT INTO size_guide (gender, uk_size, eu_size, us_size, foot_length_cm, foot_width_cm) VALUES
    ('men', '5',  '38', '6',  23.5, 9.0),
    ('men', '6',  '39', '7',  24.5, 9.3),
    ('men', '7',  '40', '8',  25.0, 9.5),
    ('men', '8',  '41', '9',  25.5, 9.7),
    ('men', '9',  '42', '10', 26.5, 10.0),
    ('men', '10', '43', '11', 27.0, 10.2),
    ('men', '11', '44', '12', 27.5, 10.4),
    ('men', '12', '45', '13', 28.5, 10.7),
    ('women', '3',  '36', '5',  22.0, 8.0),
    ('women', '4',  '37', '6',  22.5, 8.2),
    ('women', '5',  '38', '7',  23.5, 8.5),
    ('women', '6',  '39', '8',  24.0, 8.7),
    ('women', '7',  '40', '9',  24.5, 8.9),
    ('women', '8',  '41', '10', 25.5, 9.2),
    ('women', '9',  '42', '11', 26.0, 9.4)
ON CONFLICT DO NOTHING;

-- ============================================================
-- Collections
-- ============================================================
INSERT INTO collections (collection_id, name, description, season, theme, image_url, active) VALUES
    ('COL-HERITAGE', 'Heritage Collection',
     'Timeless silhouettes inspired by European craftsmanship. Hand-stitched details and full-grain leather define this line.',
     'All Season', 'Timeless Elegance',
     'https://avotangi.store/collections/heritage/hero.jpg', true),
    ('COL-URBAN', 'Urban Edge Collection',
     'Contemporary streetwear meets luxury. Designed for the modern professional who moves between boardroom and city streets.',
     'Spring/Summer 2026', 'City Life',
     'https://avotangi.store/collections/urban/hero.jpg', true),
    ('COL-MODERN', 'Modern Luxe Collection',
     'Clean lines and minimalist aesthetics. Premium materials reimagined for the design-conscious consumer.',
     'Fall/Winter 2026', 'Minimal Luxe',
     'https://avotangi.store/collections/modern/hero.jpg', true),
    ('COL-CLASSIC', 'Classic Essentials',
     'Wardrobe staples built to last. Every pair is an investment in enduring style and all-day comfort.',
     'All Season', 'Foundation Wardrobe',
     'https://avotangi.store/collections/classic/hero.jpg', true),
    ('COL-REFINED', 'Refined Occasions',
     'Celebration-ready footwear for weddings, galas, and milestone moments. Handmade with meticulous detail.',
     'All Season', 'Occasion Wear',
     'https://avotangi.store/collections/refined/hero.jpg', true),
    ('COL-WELLNESS', 'Wellness Walk Collection',
     'Engineered for foot health without sacrificing style. Memory foam insoles, arch support, and wide toe boxes.',
     'Spring/Summer 2026', 'Comfort First',
     'https://avotangi.store/collections/wellness/hero.jpg', true)
ON CONFLICT (collection_id) DO NOTHING;

-- ============================================================
-- Product ↔ Collection mapping  (map all 100 AVO products)
-- ============================================================
INSERT INTO product_collections (product_id, collection_id)
SELECT
    ac.product_id,
    CASE (ac.metadata->>'collection')
        WHEN 'Heritage' THEN 'COL-HERITAGE'
        WHEN 'Urban'    THEN 'COL-URBAN'
        WHEN 'Modern'   THEN 'COL-MODERN'
        WHEN 'Classic'  THEN 'COL-CLASSIC'
        WHEN 'Refined'  THEN 'COL-REFINED'
    END
FROM avotangi_catalog ac
WHERE ac.metadata->>'collection' IN ('Heritage', 'Urban', 'Modern', 'Classic', 'Refined')
ON CONFLICT DO NOTHING;

-- Also add wellness-feature products to COL-WELLNESS
INSERT INTO product_collections (product_id, collection_id)
SELECT ac.product_id, 'COL-WELLNESS'
FROM avotangi_catalog ac
WHERE ac.wellness_features ILIKE '%memory foam%'
   OR ac.wellness_features ILIKE '%arch support%'
ON CONFLICT DO NOTHING;

-- ============================================================
-- Product Images (3-5 images per product for first 100 items)
-- Uses placeholder URLs; replace with real Shopify CDN links.
-- ============================================================
INSERT INTO product_images (product_id, image_url, image_type, alt_text, display_order)
SELECT
    ac.product_id,
    'https://avotangi.store/products/' || lower(ac.product_id) || '/main.jpg',
    'main',
    ac.product_name || ' - Main View',
    0
FROM avotangi_catalog ac
ON CONFLICT DO NOTHING;

INSERT INTO product_images (product_id, image_url, image_type, alt_text, display_order)
SELECT
    ac.product_id,
    'https://avotangi.store/products/' || lower(ac.product_id) || '/side.jpg',
    'detail',
    ac.product_name || ' - Side Detail',
    1
FROM avotangi_catalog ac
ON CONFLICT DO NOTHING;

INSERT INTO product_images (product_id, image_url, image_type, alt_text, display_order)
SELECT
    ac.product_id,
    'https://avotangi.store/products/' || lower(ac.product_id) || '/lifestyle.jpg',
    'lifestyle',
    ac.product_name || ' - Lifestyle Shot',
    2
FROM avotangi_catalog ac
ON CONFLICT DO NOTHING;

-- Add outfit images for 'heels' and 'loafers' — key consultation items
INSERT INTO product_images (product_id, image_url, image_type, alt_text, display_order)
SELECT
    ac.product_id,
    'https://avotangi.store/products/' || lower(ac.product_id) || '/outfit.jpg',
    'outfit',
    ac.product_name || ' - Styled Outfit',
    3
FROM avotangi_catalog ac
WHERE ac.product_type IN ('heels', 'loafers')
ON CONFLICT DO NOTHING;

-- Add color swatch images
INSERT INTO product_images (product_id, image_url, image_type, alt_text, display_order)
SELECT
    ac.product_id,
    'https://avotangi.store/products/' || lower(ac.product_id) || '/swatch-' || lower(ac.color) || '.jpg',
    'swatch',
    ac.product_name || ' - ' || ac.color || ' Swatch',
    4
FROM avotangi_catalog ac
ON CONFLICT DO NOTHING;

-- ============================================================
-- Product Sizes (UK sizes 5-12 for all products, with stock)
-- ============================================================
-- Generate UK sizes per product.  Stock quantity varies to simulate real inventory.
INSERT INTO product_sizes (product_id, size_system, size_label, in_stock, stock_quantity)
SELECT
    ac.product_id,
    'UK',
    sz.label,
    (random() > 0.15),  -- ~85% of sizes in stock
    CASE WHEN random() > 0.15 THEN floor(random() * 20 + 1)::int ELSE 0 END
FROM avotangi_catalog ac
CROSS JOIN (
    SELECT unnest(ARRAY['5','6','7','8','9','10','11','12']) AS label
) sz
ON CONFLICT (product_id, size_system, size_label) DO NOTHING;

-- Generate EU equivalents
INSERT INTO product_sizes (product_id, size_system, size_label, in_stock, stock_quantity)
SELECT
    ac.product_id,
    'EU',
    sz.label,
    (random() > 0.15),
    CASE WHEN random() > 0.15 THEN floor(random() * 20 + 1)::int ELSE 0 END
FROM avotangi_catalog ac
CROSS JOIN (
    SELECT unnest(ARRAY['38','39','40','41','42','43','44','45']) AS label
) sz
ON CONFLICT (product_id, size_system, size_label) DO NOTHING;

-- Generate US equivalents
INSERT INTO product_sizes (product_id, size_system, size_label, in_stock, stock_quantity)
SELECT
    ac.product_id,
    'US',
    sz.label,
    (random() > 0.15),
    CASE WHEN random() > 0.15 THEN floor(random() * 20 + 1)::int ELSE 0 END
FROM avotangi_catalog ac
CROSS JOIN (
    SELECT unnest(ARRAY['6','7','8','9','10','11','12','13']) AS label
) sz
ON CONFLICT (product_id, size_system, size_label) DO NOTHING;

-- ============================================================
-- Styling Tips (2-3 tips per product type)
-- ============================================================
-- Loafers
INSERT INTO styling_tips (product_id, tip_text, occasion, outfit_type)
SELECT ac.product_id,
    'Pair these loafers with tailored chinos and a crisp linen shirt for a smart-casual look that transitions from brunch to evening.',
    'casual', 'smart casual'
FROM avotangi_catalog ac WHERE ac.product_type = 'loafers';

INSERT INTO styling_tips (product_id, tip_text, occasion, outfit_type)
SELECT ac.product_id,
    'For the office, wear with slim-fit trousers and a blazer. The penny loafer detail adds a refined European touch.',
    'office', 'business formal'
FROM avotangi_catalog ac WHERE ac.product_type = 'loafers';

-- Sneakers
INSERT INTO styling_tips (product_id, tip_text, occasion, outfit_type)
SELECT ac.product_id,
    'Elevate streetwear with these premium sneakers — try dark denim, a fitted tee, and an unstructured blazer.',
    'casual', 'street luxe'
FROM avotangi_catalog ac WHERE ac.product_type = 'sneakers';

INSERT INTO styling_tips (product_id, tip_text, occasion, outfit_type)
SELECT ac.product_id,
    'For travel, these sneakers pair perfectly with joggers and a lightweight bomber jacket. Comfort meets style at 30,000 feet.',
    'travel', 'travel casual'
FROM avotangi_catalog ac WHERE ac.product_type = 'sneakers';

-- Boots
INSERT INTO styling_tips (product_id, tip_text, occasion, outfit_type)
SELECT ac.product_id,
    'Style these boots with dark denim and a leather jacket for an effortlessly rugged look. Add a knit scarf for winter edge.',
    'casual', 'rugged chic'
FROM avotangi_catalog ac WHERE ac.product_type = 'boots';

INSERT INTO styling_tips (product_id, tip_text, occasion, outfit_type)
SELECT ac.product_id,
    'For formal occasions, pair ankle boots with a well-cut suit — the slightly raised heel adds commanding presence.',
    'formal', 'formal suit'
FROM avotangi_catalog ac WHERE ac.product_type = 'boots';

-- Heels
INSERT INTO styling_tips (product_id, tip_text, occasion, outfit_type)
SELECT ac.product_id,
    'These heels are made for celebrations. Pair with a flowing midi dress or tailored jumpsuit for weddings and galas.',
    'wedding', 'evening wear'
FROM avotangi_catalog ac WHERE ac.product_type = 'heels';

INSERT INTO styling_tips (product_id, tip_text, occasion, outfit_type)
SELECT ac.product_id,
    'For the office, style with a pencil skirt and silk blouse. The block heel ensures comfort through long workdays.',
    'office', 'power dressing'
FROM avotangi_catalog ac WHERE ac.product_type = 'heels';

-- Sandals
INSERT INTO styling_tips (product_id, tip_text, occasion, outfit_type)
SELECT ac.product_id,
    'Perfect for summer soirées — pair with linen trousers and a relaxed cotton shirt. The handcrafted straps catch the light beautifully.',
    'party', 'resort wear'
FROM avotangi_catalog ac WHERE ac.product_type = 'sandals';

INSERT INTO styling_tips (product_id, tip_text, occasion, outfit_type)
SELECT ac.product_id,
    'Festival-ready: wear with flowy ethnic kurta or boho maxi dress. The cushioned sole handles all-day walking.',
    'festival', 'ethnic wear'
FROM avotangi_catalog ac WHERE ac.product_type = 'sandals';

-- Flats
INSERT INTO styling_tips (product_id, tip_text, occasion, outfit_type)
SELECT ac.product_id,
    'These ballet flats pair beautifully with ankle-length pants and a structured handbag for polished everyday style.',
    'casual', 'polished casual'
FROM avotangi_catalog ac WHERE ac.product_type = 'flats';

INSERT INTO styling_tips (product_id, tip_text, occasion, outfit_type)
SELECT ac.product_id,
    'Transition to evening — style with a little black dress and statement earrings. Comfort without compromising elegance.',
    'party', 'evening casual'
FROM avotangi_catalog ac WHERE ac.product_type = 'flats';

-- Shoes (generic)
INSERT INTO styling_tips (product_id, tip_text, occasion, outfit_type)
SELECT ac.product_id,
    'Classic shoes that anchor any formal outfit. Pair with a well-tailored suit and a quality leather belt for timeless sophistication.',
    'formal', 'formal suit'
FROM avotangi_catalog ac WHERE ac.product_type = 'shoes';

INSERT INTO styling_tips (product_id, tip_text, occasion, outfit_type)
SELECT ac.product_id,
    'Dress down with dark jeans and a cashmere knit for weekend elegance that still turns heads.',
    'casual', 'smart casual'
FROM avotangi_catalog ac WHERE ac.product_type = 'shoes';

-- ============================================================
-- Product Care (per material type)
-- ============================================================
INSERT INTO product_care (product_id, care_instruction, material_type)
SELECT ac.product_id,
    'Wipe with a damp cloth after each wear. Condition with premium leather balm monthly. Store with cedar shoe trees to maintain shape. Avoid direct sunlight and heat sources.',
    'Genuine Leather'
FROM avotangi_catalog ac WHERE ac.material = 'Genuine Leather';

INSERT INTO product_care (product_id, care_instruction, material_type)
SELECT ac.product_id,
    'Brush gently with a suede brush to remove surface dirt. Use a suede protector spray before first wear. Avoid water; blot stains immediately. Store in a dust bag.',
    'Suede'
FROM avotangi_catalog ac WHERE ac.material = 'Suede';

INSERT INTO product_care (product_id, care_instruction, material_type)
SELECT ac.product_id,
    'Clean with a soft damp cloth. Apply vegan leather conditioner quarterly. Keep away from sharp objects. Store upright in a cool, dry place.',
    'Vegan Leather'
FROM avotangi_catalog ac WHERE ac.material = 'Vegan Leather';

INSERT INTO product_care (product_id, care_instruction, material_type)
SELECT ac.product_id,
    'Remove insoles and laces before cleaning. Hand wash mesh upper with mild soap and lukewarm water. Air dry completely — never use a dryer. Deodorize with baking soda after intense wear.',
    'Mesh'
FROM avotangi_catalog ac WHERE ac.material = 'Mesh';

INSERT INTO product_care (product_id, care_instruction, material_type)
SELECT ac.product_id,
    'Spot clean with a damp cloth and mild detergent. For deeper cleaning, hand wash and air dry. Apply canvas protector spray seasonally. Store flat to prevent creasing.',
    'Canvas'
FROM avotangi_catalog ac WHERE ac.material = 'Canvas';

-- ============================================================
-- Verification
-- ============================================================
SELECT 'product_images' AS table_name, COUNT(*) AS row_count FROM product_images
UNION ALL
SELECT 'product_sizes', COUNT(*) FROM product_sizes
UNION ALL
SELECT 'size_guide', COUNT(*) FROM size_guide
UNION ALL
SELECT 'collections', COUNT(*) FROM collections
UNION ALL
SELECT 'product_collections', COUNT(*) FROM product_collections
UNION ALL
SELECT 'styling_tips', COUNT(*) FROM styling_tips
UNION ALL
SELECT 'product_care', COUNT(*) FROM product_care
ORDER BY table_name;
