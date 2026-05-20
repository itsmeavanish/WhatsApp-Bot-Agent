# Project Guidelines

## Code Style
- Use Node.js CommonJS modules and class-based services with `async/await` (see `database/session_manager.js`, `database/session_manager_redis.js`).
- Keep SQL parameterized (`$1`, `$2`, ...) and avoid string-concatenated queries (see `database/session_manager.js`).
- Preserve existing session behavior: bounded history, context extraction from recent messages, and 24h expiry refresh.
- In n8n JSON, keep expression format `={{ ... }}` and preserve payload-normalization guards used in workflow Code nodes.

## Architecture
- Core runtime is Docker Compose with three services: `postgres` (pgvector), `ollama`, and `n8n` (`docker-compose.yml`).
- Database setup is split:
  - `database/init.sql`: extension/bootstrap setup.
  - `database/session_schema.sql`: session tables, catalog vector schema, indexes/triggers.
- n8n workflow variants exist under `n8n/workflows/`:
  - `whatsapp_bot.json` (base/OpenAI-oriented flow)
  - `whatsapp_bot_FIXED_PARAMS.json` and `whatsapp_bot_fixed.json` (repair/migration variants)
- Check embedding-dimension consistency before changing RAG logic (`vector(1536)` vs workflows/scripts using `768`).

## Build and Test
- Install deps: `npm install`
- Bring stack up: `docker compose up -d`
- Check n8n health (PowerShell): `Invoke-WebRequest http://localhost:5678/healthz -UseBasicParsing`
- Run webhook smoke test (PowerShell): `./scripts/test_webhook.ps1`
- Populate catalog embeddings (PowerShell): `./scripts/populate_catalog_with_embeddings.ps1`
- There is no automated test suite yet; `npm test` intentionally fails in `package.json`. Use runbooks/checklists for validation (`SETUP_RUNBOOK.md`, `PRODUCTION_READY.md`, `WEBHOOK_SETUP.md`).

## Project Conventions
- Never hardcode secrets; use `.env` based on `env.example`.
- Prefer updating the primary workflow first (`n8n/workflows/whatsapp_bot.json`) and mirror only required changes into fixed variants.
- Keep operational scripts PowerShell-first for Windows users (`scripts/*.ps1`).
- Keep DB migrations/schema changes aligned across `database/init.sql`, `database/session_schema.sql`, and workflow SQL nodes.

## Integration Points
- Meta WhatsApp Cloud API webhook path is `/webhook/whatsapp-incoming`; method may differ per workflow variant.
- Shopify Storefront GraphQL query lives in `config/shopify_query.graphql` and is consumed by workflow nodes.
- AI providers can differ by workflow: OpenAI (base), Groq + Ollama embeddings (fixed params).
- Session storage supports PostgreSQL default and Redis alternative (`database/session_manager_redis.js`).

## Security
- Keep all credentials in environment variables (`META_WHATSAPP_TOKEN`, `OPENAI_API_KEY`, `GROQ_API_KEY`, `SHOPIFY_STOREFRONT_TOKEN`, DB creds).
- Treat default compose credentials as placeholders; replace before non-local use (`docker-compose.yml`).
- Ensure webhook exposure is HTTPS and verify tokens are consistent with setup docs (`WEBHOOK_SETUP.md`).
- Do not commit exported workflow files that contain real tokens, URLs, or IDs.