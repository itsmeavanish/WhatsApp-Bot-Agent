-- Extended catalog schema for Avotangi luxury footwear consultation
-- Adds product images, sizes, collections, styling tips, and care instructions.
-- Run AFTER session_schema.sql (depends on avotangi_catalog).

-- ============================================================
-- 1. Product Images — multiple images per product
-- ============================================================
CREATE TABLE IF NOT EXISTS product_images (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    product_id VARCHAR(100) NOT NULL,
    image_url TEXT NOT NULL,
    image_type VARCHAR(30) NOT NULL DEFAULT 'main',
        -- main | lifestyle | detail | outfit | swatch
    alt_text VARCHAR(255),
    display_order INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT fk_product_images_product
        FOREIGN KEY (product_id) REFERENCES avotangi_catalog(product_id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_product_images_product_id
    ON product_images(product_id, display_order);

-- ============================================================
-- 2. Product Sizes — size availability & stock per product
-- ============================================================
CREATE TABLE IF NOT EXISTS product_sizes (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    product_id VARCHAR(100) NOT NULL,
    size_system VARCHAR(10) NOT NULL DEFAULT 'UK',  -- UK | EU | US
    size_label VARCHAR(10) NOT NULL,                 -- e.g. '8', '42', '9'
    in_stock BOOLEAN DEFAULT true,
    stock_quantity INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT fk_product_sizes_product
        FOREIGN KEY (product_id) REFERENCES avotangi_catalog(product_id) ON DELETE CASCADE,
    CONSTRAINT uq_product_sizes UNIQUE (product_id, size_system, size_label)
);

CREATE INDEX IF NOT EXISTS idx_product_sizes_product_id
    ON product_sizes(product_id);
CREATE INDEX IF NOT EXISTS idx_product_sizes_in_stock
    ON product_sizes(product_id, in_stock) WHERE in_stock = true;

-- ============================================================
-- 3. Size Guide — cross-system conversion & measurements
-- ============================================================
CREATE TABLE IF NOT EXISTS size_guide (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    gender VARCHAR(10) NOT NULL DEFAULT 'unisex',   -- men | women | unisex
    uk_size VARCHAR(10) NOT NULL,
    eu_size VARCHAR(10) NOT NULL,
    us_size VARCHAR(10) NOT NULL,
    foot_length_cm DECIMAL(5,1),
    foot_width_cm DECIMAL(5,1),
    CONSTRAINT uq_size_guide UNIQUE (gender, uk_size)
);

-- ============================================================
-- 4. Collections — brand collections / capsule lines
-- ============================================================
CREATE TABLE IF NOT EXISTS collections (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    collection_id VARCHAR(50) UNIQUE NOT NULL,
    name VARCHAR(100) NOT NULL,
    description TEXT,
    season VARCHAR(50),       -- e.g. 'Spring/Summer 2026'
    theme VARCHAR(100),       -- e.g. 'Timeless Elegance'
    image_url TEXT,
    active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================
-- 5. Product ↔ Collection mapping (many-to-many)
-- ============================================================
CREATE TABLE IF NOT EXISTS product_collections (
    product_id VARCHAR(100) NOT NULL,
    collection_id VARCHAR(50) NOT NULL,
    PRIMARY KEY (product_id, collection_id),
    CONSTRAINT fk_pc_product
        FOREIGN KEY (product_id) REFERENCES avotangi_catalog(product_id) ON DELETE CASCADE,
    CONSTRAINT fk_pc_collection
        FOREIGN KEY (collection_id) REFERENCES collections(collection_id) ON DELETE CASCADE
);

-- ============================================================
-- 6. Styling Tips — per-product consultation content
-- ============================================================
CREATE TABLE IF NOT EXISTS styling_tips (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    product_id VARCHAR(100) NOT NULL,
    tip_text TEXT NOT NULL,
    occasion VARCHAR(50),     -- wedding, office, casual, party, festival
    outfit_type VARCHAR(50),  -- e.g. 'formal suit', 'ethnic wear', 'smart casual'
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT fk_styling_tips_product
        FOREIGN KEY (product_id) REFERENCES avotangi_catalog(product_id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_styling_tips_product_id
    ON styling_tips(product_id);
CREATE INDEX IF NOT EXISTS idx_styling_tips_occasion
    ON styling_tips(occasion);

-- ============================================================
-- 7. Product Care — care instructions per product
-- ============================================================
CREATE TABLE IF NOT EXISTS product_care (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    product_id VARCHAR(100) NOT NULL,
    care_instruction TEXT NOT NULL,
    material_type VARCHAR(100),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT fk_product_care_product
        FOREIGN KEY (product_id) REFERENCES avotangi_catalog(product_id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_product_care_product_id
    ON product_care(product_id);
