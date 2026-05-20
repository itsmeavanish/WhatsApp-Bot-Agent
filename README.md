# Avotangi WhatsApp Bot - Technical Execution Manifest

This repository contains the complete technical implementation for the Avotangi WhatsApp Bot, including n8n workflows, RAG configuration, voice processing scripts, and session management.

## 📁 Project Structure

```
LearnMind/
├── TECHNICAL_EXECUTION_MANIFEST.md    # Main documentation
├── README.md                          # This file
├── n8n/
│   ├── workflows/
│   │   └── whatsapp_bot.json         # Complete n8n workflow
│   └── nodes/
│       └── secure_media_download.json # Media download node config
├── scripts/
│   └── whatsapp_voice_converter.sh   # FFmpeg voice conversion script
├── config/
│   ├── shopify_query.graphql         # Shopify Storefront API queries
│   ├── rag_config.json               # RAG/embedding configuration
│   └── claude_desktop_config.json    # Claude Desktop MCP config
└── database/
    ├── session_schema.sql            # PostgreSQL schema
    └── session_manager.js            # Session management logic
```

## 🚀 Quick Start

### 1. Prerequisites

- n8n instance (self-hosted or cloud)
- PostgreSQL database with pgvector extension
- FFmpeg installed on n8n server
- OpenAI API key
- Meta WhatsApp Business API credentials
- Shopify Storefront API access token

### 2. Database Setup

```bash
# Connect to PostgreSQL
psql -U postgres -d avotangi_bot

# Run schema
\i database/session_schema.sql
```

### 3. Environment Variables

Set these in your n8n instance:

```env
META_WHATSAPP_TOKEN=your_meta_token
OPENAI_API_KEY=your_openai_key
SHOPIFY_STORE_NAME=your_store_name
SHOPIFY_STOREFRONT_TOKEN=your_storefront_token
DB_HOST=localhost
DB_PORT=5432
DB_NAME=avotangi_bot
DB_USER=postgres
DB_PASSWORD=your_password
```

### 4. Import n8n Workflow

1. Open your n8n instance
2. Go to Workflows → Import from File
3. Select `n8n/workflows/whatsapp_bot.json`
4. Configure credentials for:
   - OpenAI API
   - PostgreSQL
   - HTTP Request nodes

### 5. Configure FFmpeg Script

Make the script executable:

```bash
chmod +x scripts/whatsapp_voice_converter.sh
```

Ensure FFmpeg is installed:

```bash
ffmpeg -version
```

### 6. Claude Desktop Integration

Copy `config/claude_desktop_config.json` to your Claude Desktop config location:

**macOS**: `~/Library/Application Support/Claude/claude_desktop_config.json`  
**Windows**: `%APPDATA%\Claude\claude_desktop_config.json`

Update the `N8N_API_URL` and `X-N8N-API-KEY` values.

## 🔧 Key Components

### 1. Secure Media Download

The workflow includes a secure HTTP Request node that downloads media from Meta's API using the media ID and Bearer token, ensuring binary data is properly handled before AI vision processing.

### 2. RAG & Vector Search

- **Embedding Model**: `text-embedding-3-small` (1536 dimensions)
- **Similarity**: Cosine similarity search
- **Vector Store**: PostgreSQL with pgvector extension
- **Prompt Injection**: System prompt steers conversations back to Avotangi footwear

### 3. Voice Processing

The FFmpeg script converts TTS output to WhatsApp's native voice note format:
- Codec: libopus
- Bitrate: 64k
- Format: OGG container
- VBR: Enabled

### 4. Shopify Integration

GraphQL queries filter products by:
- `productType: "shoes"`
- `available: true`
- Retrieves `wellness_features` metafield for orthopedic benefits

### 5. Session Management

PostgreSQL-based session management that:
- Stores message history (last 10 messages)
- Extracts context (colors, styles) from last 5 messages
- Remembers user preferences
- Auto-expires after 24 hours

## 📝 Usage Examples

### Session Manager (Node.js)

```javascript
const SessionManager = require('./database/session_manager');

const sessionManager = new SessionManager({
    host: process.env.DB_HOST,
    database: process.env.DB_NAME,
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
});

// Add a message
await sessionManager.addMessage('+1234567890', {
    text: 'I love red shoes',
    type: 'text',
});

// Get context
const context = await sessionManager.getContext('+1234567890');
console.log(context.lastColor); // 'red'
```

### FFmpeg Script

```bash
./scripts/whatsapp_voice_converter.sh input.mp3 output.ogg
```

## 🔐 Security Notes

- Never commit API keys or tokens to version control
- Use environment variables for all sensitive credentials
- Rotate API keys regularly
- Enable SSL/TLS for database connections
- Use n8n's credential management system

## 🐛 Troubleshooting

### FFmpeg not found
- Ensure FFmpeg is installed and in PATH
- Check n8n Execute Command node has proper permissions

### Vector search slow
- Adjust `ivfflat` index lists parameter
- Consider using HNSW index for larger catalogs

### Session not persisting
- Check PostgreSQL connection
- Verify table schema matches `session_schema.sql`
- Check TTL/expiration settings

## 📚 Additional Resources

- [n8n Documentation](https://docs.n8n.io/)
- [Meta WhatsApp Business API](https://developers.facebook.com/docs/whatsapp)
- [Shopify Storefront API](https://shopify.dev/docs/api/storefront)
- [OpenAI Embeddings](https://platform.openai.com/docs/guides/embeddings)
- [pgvector Documentation](https://github.com/pgvector/pgvector)

## 📄 License

[Your License Here]

## 👥 Contributors

[Your Team Here]
