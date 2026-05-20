-- PostgreSQL Schema for WhatsApp Bot Session Management
-- Stores user context and message history for conversation continuity

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Enable pgvector extension for embeddings (if using PostgreSQL for vector store)
CREATE EXTENSION IF NOT EXISTS vector;

-- User Sessions Table
-- Stores conversation context and message history
CREATE TABLE IF NOT EXISTS user_sessions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    phone_number VARCHAR(20) UNIQUE NOT NULL,
    context JSONB DEFAULT '{}'::jsonb,
    message_history JSONB DEFAULT '[]'::jsonb,
    last_color_mentioned VARCHAR(50),
    last_outfit_style VARCHAR(100),
    preferences JSONB DEFAULT '{}'::jsonb,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    expires_at TIMESTAMP WITH TIME ZONE DEFAULT (NOW() + INTERVAL '24 hours')
);

-- Index for fast phone number lookups
CREATE INDEX IF NOT EXISTS idx_user_sessions_phone_number ON user_sessions(phone_number);

-- Index for expiration cleanup
CREATE INDEX IF NOT EXISTS idx_user_sessions_expires_at ON user_sessions(expires_at);

-- Message History Table (optional, for detailed logging)
CREATE TABLE IF NOT EXISTS message_history (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    phone_number VARCHAR(20) NOT NULL,
    message_id VARCHAR(100),
    message_type VARCHAR(20) NOT NULL, -- 'text', 'image', 'audio', etc.
    message_content TEXT,
    media_id VARCHAR(100),
    direction VARCHAR(10) NOT NULL, -- 'inbound' or 'outbound'
    ai_response TEXT,
    context_snapshot JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    FOREIGN KEY (phone_number) REFERENCES user_sessions(phone_number) ON DELETE CASCADE
);

-- Index for message history queries
CREATE INDEX IF NOT EXISTS idx_message_history_phone_number ON message_history(phone_number, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_message_history_created_at ON message_history(created_at);

-- Avotangi Catalog Table (for vector store)
CREATE TABLE IF NOT EXISTS avotangi_catalog (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    product_id VARCHAR(100) UNIQUE NOT NULL,
    product_name VARCHAR(255) NOT NULL,
    description TEXT,
    product_type VARCHAR(50),
    price DECIMAL(10, 2),
    available BOOLEAN DEFAULT true,
    wellness_features TEXT,
    color VARCHAR(50),
    size VARCHAR(20),
    material VARCHAR(100),
    metadata JSONB DEFAULT '{}'::jsonb,
    embedding vector(1536), -- text-embedding-3-small dimensions
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Index for vector similarity search
CREATE INDEX IF NOT EXISTS idx_avotangi_catalog_embedding ON avotangi_catalog 
USING ivfflat (embedding vector_cosine_ops) WITH (lists = 100);

-- Index for product filtering
CREATE INDEX IF NOT EXISTS idx_avotangi_catalog_product_type ON avotangi_catalog(product_type, available);
CREATE INDEX IF NOT EXISTS idx_avotangi_catalog_product_id ON avotangi_catalog(product_id);

-- Chunked catalog table for chunk-level RAG retrieval
-- Embedding dimension is 768 to match nomic-embed-text from Ollama.
CREATE TABLE IF NOT EXISTS catalog_chunks (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    product_id VARCHAR(100) NOT NULL,
    chunk_index INTEGER NOT NULL,
    chunk_text TEXT NOT NULL,
    token_estimate INTEGER DEFAULT 0,
    embedding vector(768),
    metadata JSONB DEFAULT '{}'::jsonb,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT fk_catalog_chunks_product_id
        FOREIGN KEY (product_id) REFERENCES avotangi_catalog(product_id) ON DELETE CASCADE,
    CONSTRAINT uq_catalog_chunks_product_chunk UNIQUE (product_id, chunk_index)
);

CREATE INDEX IF NOT EXISTS idx_catalog_chunks_product_id ON catalog_chunks(product_id);
CREATE INDEX IF NOT EXISTS idx_catalog_chunks_metadata ON catalog_chunks USING GIN (metadata);
CREATE INDEX IF NOT EXISTS idx_catalog_chunks_embedding ON catalog_chunks
USING ivfflat (embedding vector_cosine_ops) WITH (lists = 100);

-- Generic Products Table
CREATE TABLE IF NOT EXISTS products (
    id SERIAL PRIMARY KEY,
    name TEXT,
    description TEXT,
    price NUMERIC,
    image_url TEXT,
    product_url TEXT,
    embedding VECTOR(768)
);

-- Function to update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Trigger to auto-update updated_at
CREATE TRIGGER update_user_sessions_updated_at BEFORE UPDATE ON user_sessions
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_avotangi_catalog_updated_at BEFORE UPDATE ON avotangi_catalog
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_catalog_chunks_updated_at BEFORE UPDATE ON catalog_chunks
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Build chunked documents from product catalog text.
-- Enriches chunks with data from extended tables: sizes, collections, styling tips, care.
-- Use this before generating embeddings for catalog_chunks.chunk_text.
CREATE OR REPLACE FUNCTION refresh_catalog_chunks(
    p_product_id VARCHAR DEFAULT NULL,
    p_chunk_size INTEGER DEFAULT 80,
    p_overlap INTEGER DEFAULT 20
)
RETURNS INTEGER AS $$
DECLARE
    rec RECORD;
    v_text TEXT;
    v_sizes_text TEXT;
    v_collections_text TEXT;
    v_styling_text TEXT;
    v_care_text TEXT;
    v_images_text TEXT;
    v_tokens TEXT[];
    v_total INTEGER;
    v_start INTEGER;
    v_end INTEGER;
    v_idx INTEGER;
    v_chunk_text TEXT;
    v_step INTEGER;
    v_changed INTEGER := 0;
    v_main_image TEXT;
BEGIN
    v_step := GREATEST(1, p_chunk_size - p_overlap);

    FOR rec IN
        SELECT
            product_id,
            product_name,
            description,
            product_type,
            price,
            color,
            material,
            wellness_features,
            metadata
        FROM avotangi_catalog
        WHERE p_product_id IS NULL OR product_id = p_product_id
    LOOP
        DELETE FROM catalog_chunks WHERE product_id = rec.product_id;

        -- Aggregate available UK sizes
        SELECT string_agg(ps.size_label, ', ' ORDER BY ps.size_label::int)
        INTO v_sizes_text
        FROM product_sizes ps
        WHERE ps.product_id = rec.product_id
          AND ps.size_system = 'UK'
          AND ps.in_stock = true;

        -- Aggregate collection names
        SELECT string_agg(c.name, ', ')
        INTO v_collections_text
        FROM product_collections pc
        JOIN collections c ON c.collection_id = pc.collection_id
        WHERE pc.product_id = rec.product_id
          AND c.active = true;

        -- Aggregate styling tips (first 2)
        SELECT string_agg(st.tip_text, ' | ')
        INTO v_styling_text
        FROM (
            SELECT tip_text FROM styling_tips
            WHERE product_id = rec.product_id
            ORDER BY created_at LIMIT 2
        ) st;

        -- Care instruction (first one)
        SELECT care_instruction INTO v_care_text
        FROM product_care
        WHERE product_id = rec.product_id
        LIMIT 1;

        -- Main image URL
        SELECT image_url INTO v_main_image
        FROM product_images
        WHERE product_id = rec.product_id
          AND image_type = 'main'
        ORDER BY display_order LIMIT 1;

        -- Image count
        SELECT 'Images available: ' || COUNT(*)::text
        INTO v_images_text
        FROM product_images
        WHERE product_id = rec.product_id;

        v_text := concat_ws(
            E'\n\n',
            'Product: ' || coalesce(rec.product_name, ''),
            'Type: ' || coalesce(rec.product_type, ''),
            'Price: ' || coalesce(rec.price::TEXT, ''),
            'Color: ' || coalesce(rec.color, ''),
            'Material: ' || coalesce(rec.material, ''),
            'Description: ' || coalesce(rec.description, ''),
            'Wellness Features: ' || coalesce(rec.wellness_features, ''),
            CASE WHEN v_sizes_text IS NOT NULL
                THEN 'Available UK Sizes: ' || v_sizes_text ELSE NULL END,
            CASE WHEN v_collections_text IS NOT NULL
                THEN 'Collections: ' || v_collections_text ELSE NULL END,
            CASE WHEN v_styling_text IS NOT NULL
                THEN 'Styling Tips: ' || v_styling_text ELSE NULL END,
            CASE WHEN v_care_text IS NOT NULL
                THEN 'Care: ' || v_care_text ELSE NULL END,
            CASE WHEN v_main_image IS NOT NULL
                THEN 'Main Image: ' || v_main_image ELSE NULL END,
            coalesce(v_images_text, ''),
            'Metadata: ' || coalesce(rec.metadata::TEXT, '{}')
        );

        v_text := regexp_replace(v_text, '\\s+', ' ', 'g');
        v_tokens := regexp_split_to_array(trim(v_text), '\\s+');
        v_total := coalesce(array_length(v_tokens, 1), 0);

        IF v_total = 0 THEN
            CONTINUE;
        END IF;

        v_start := 1;
        v_idx := 0;

        WHILE v_start <= v_total LOOP
            v_end := LEAST(v_start + p_chunk_size - 1, v_total);
            v_chunk_text := array_to_string(v_tokens[v_start:v_end], ' ');

            INSERT INTO catalog_chunks (
                product_id,
                chunk_index,
                chunk_text,
                token_estimate,
                metadata
            )
            VALUES (
                rec.product_id,
                v_idx,
                v_chunk_text,
                GREATEST(1, v_end - v_start + 1),
                jsonb_build_object(
                    'source', 'avotangi_catalog',
                    'product_name', rec.product_name,
                    'product_type', rec.product_type,
                    'color', rec.color,
                    'has_images', (v_main_image IS NOT NULL),
                    'main_image_url', coalesce(v_main_image, '')
                )
            );

            v_changed := v_changed + 1;

            EXIT WHEN v_end >= v_total;
            v_start := v_start + v_step;
            v_idx := v_idx + 1;
        END LOOP;
    END LOOP;

    RETURN v_changed;
END;
$$ LANGUAGE plpgsql;

-- Function to extract color from message history (last 5 messages)
CREATE OR REPLACE FUNCTION get_last_color_mentioned(p_phone_number VARCHAR)
RETURNS VARCHAR AS $$
DECLARE
    v_color VARCHAR(50);
    v_messages JSONB;
BEGIN
    SELECT message_history INTO v_messages
    FROM user_sessions
    WHERE phone_number = p_phone_number;
    
    -- Extract color from last 5 messages
    -- This is a simplified example - you'd want more sophisticated NLP here
    SELECT value INTO v_color
    FROM jsonb_array_elements(v_messages)
    WHERE jsonb_extract_path_text(value, 'color') IS NOT NULL
    ORDER BY jsonb_extract_path_text(value, 'timestamp') DESC
    LIMIT 1;
    
    RETURN v_color;
END;
$$ LANGUAGE plpgsql;

-- Function to cleanup expired sessions
CREATE OR REPLACE FUNCTION cleanup_expired_sessions()
RETURNS INTEGER AS $$
DECLARE
    deleted_count INTEGER;
BEGIN
    DELETE FROM user_sessions
    WHERE expires_at < NOW();
    
    GET DIAGNOSTICS deleted_count = ROW_COUNT;
    RETURN deleted_count;
END;
$$ LANGUAGE plpgsql;

-- Schedule cleanup job (requires pg_cron extension)
-- SELECT cron.schedule('cleanup-expired-sessions', '0 2 * * *', 'SELECT cleanup_expired_sessions();');
