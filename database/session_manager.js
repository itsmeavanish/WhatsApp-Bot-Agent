/**
 * Session Management Logic for WhatsApp Bot
 * Handles PostgreSQL session storage and context extraction
 * Ensures bot remembers user's dress color from five messages ago
 */

const { Pool } = require('pg');

class SessionManager {
    constructor(config) {
        this.pool = new Pool({
            host: config.host || process.env.DB_HOST,
            port: config.port || process.env.DB_PORT || 5432,
            database: config.database || process.env.DB_NAME,
            user: config.user || process.env.DB_USER,
            password: config.password || process.env.DB_PASSWORD,
            max: 20,
            idleTimeoutMillis: 30000,
            connectionTimeoutMillis: 2000,
        });
    }

    /**
     * Get or create user session
     * @param {string} phoneNumber - WhatsApp phone number
     * @returns {Promise<Object>} Session data
     */
    async getSession(phoneNumber) {
        const query = `
            SELECT * FROM user_sessions 
            WHERE phone_number = $1 
            AND expires_at > NOW()
        `;
        
        const result = await this.pool.query(query, [phoneNumber]);
        
        if (result.rows.length === 0) {
            return await this.createSession(phoneNumber);
        }
        
        return result.rows[0];
    }

    /**
     * Create new user session
     * @param {string} phoneNumber - WhatsApp phone number
     * @returns {Promise<Object>} New session data
     */
    async createSession(phoneNumber) {
        const query = `
            INSERT INTO user_sessions (phone_number, context, message_history)
            VALUES ($1, '{}'::jsonb, '[]'::jsonb)
            RETURNING *
        `;
        
        const result = await this.pool.query(query, [phoneNumber]);
        return result.rows[0];
    }

    /**
     * Add message to session history
     * @param {string} phoneNumber - WhatsApp phone number
     * @param {Object} message - Message object
     * @returns {Promise<void>}
     */
    async addMessage(phoneNumber, message) {
        const session = await this.getSession(phoneNumber);
        const messageHistory = session.message_history || [];
        
        // Keep only last 10 messages (configurable)
        const MAX_HISTORY = 10;
        const updatedHistory = [
            ...messageHistory.slice(-MAX_HISTORY + 1),
            {
                ...message,
                timestamp: new Date().toISOString(),
            }
        ];
        
        // Extract context from message
        const context = await this.extractContext(updatedHistory);
        
        const updateQuery = `
            UPDATE user_sessions
            SET message_history = $1::jsonb,
                context = $2::jsonb,
                last_color_mentioned = $3,
                updated_at = NOW(),
                expires_at = NOW() + INTERVAL '24 hours'
            WHERE phone_number = $4
        `;
        
        await this.pool.query(updateQuery, [
            JSON.stringify(updatedHistory),
            JSON.stringify(context),
            context.lastColor,
            phoneNumber
        ]);
    }

    /**
     * Extract context from message history (last 5 messages)
     * Extracts color, style, preferences, etc.
     * @param {Array} messageHistory - Array of message objects
     * @returns {Promise<Object>} Extracted context
     */
    async extractContext(messageHistory) {
        const context = {
            lastColor: null,
            lastOutfitStyle: null,
            preferences: {},
            mentionedColors: [],
            mentionedStyles: [],
        };
        
        // Get last 5 messages for context extraction
        const recentMessages = messageHistory.slice(-5);
        
        // Simple color extraction (in production, use NLP/AI)
        const colorKeywords = [
            'red', 'blue', 'green', 'yellow', 'black', 'white', 'gray', 'grey',
            'brown', 'pink', 'purple', 'orange', 'navy', 'beige', 'tan', 'maroon',
            'burgundy', 'cream', 'ivory', 'khaki', 'olive', 'teal', 'turquoise'
        ];
        
        const styleKeywords = [
            'casual', 'formal', 'sporty', 'elegant', 'classic', 'modern',
            'vintage', 'minimalist', 'bohemian', 'professional', 'athletic'
        ];
        
        for (const message of recentMessages) {
            const text = (message.text || message.content || '').toLowerCase();
            
            // Extract colors
            for (const color of colorKeywords) {
                if (text.includes(color) && !context.mentionedColors.includes(color)) {
                    context.mentionedColors.push(color);
                    if (!context.lastColor) {
                        context.lastColor = color;
                    }
                }
            }
            
            // Extract styles
            for (const style of styleKeywords) {
                if (text.includes(style) && !context.mentionedStyles.includes(style)) {
                    context.mentionedStyles.push(style);
                    if (!context.lastOutfitStyle) {
                        context.lastOutfitStyle = style;
                    }
                }
            }
        }
        
        // Get the most recent color (from 5 messages ago perspective)
        if (context.mentionedColors.length > 0) {
            context.lastColor = context.mentionedColors[context.mentionedColors.length - 1];
        }
        
        return context;
    }

    /**
     * Get context for AI prompt
     * @param {string} phoneNumber - WhatsApp phone number
     * @returns {Promise<Object>} Context object
     */
    async getContext(phoneNumber) {
        const session = await this.getSession(phoneNumber);
        return {
            ...session.context,
            lastColor: session.last_color_mentioned,
            lastOutfitStyle: session.last_outfit_style,
            preferences: session.preferences,
            recentMessages: session.message_history.slice(-5),
        };
    }

    /**
     * Update user preferences
     * @param {string} phoneNumber - WhatsApp phone number
     * @param {Object} preferences - Preferences object
     * @returns {Promise<void>}
     */
    async updatePreferences(phoneNumber, preferences) {
        const session = await this.getSession(phoneNumber);
        const updatedPreferences = {
            ...session.preferences,
            ...preferences,
        };
        
        const query = `
            UPDATE user_sessions
            SET preferences = $1::jsonb,
                updated_at = NOW()
            WHERE phone_number = $2
        `;
        
        await this.pool.query(query, [JSON.stringify(updatedPreferences), phoneNumber]);
    }

    /**
     * Cleanup expired sessions
     * @returns {Promise<number>} Number of deleted sessions
     */
    async cleanupExpiredSessions() {
        const query = `
            DELETE FROM user_sessions
            WHERE expires_at < NOW()
        `;
        
        const result = await this.pool.query(query);
        return result.rowCount;
    }

    /**
     * Close database connection pool
     */
    async close() {
        await this.pool.end();
    }
}

// Redis alternative implementation (commented out)
/*
const Redis = require('ioredis');

class RedisSessionManager {
    constructor(config) {
        this.redis = new Redis({
            host: config.host || process.env.REDIS_HOST,
            port: config.port || process.env.REDIS_PORT || 6379,
            password: config.password || process.env.REDIS_PASSWORD,
            db: config.db || 0,
        });
        this.ttl = config.ttl || 86400; // 24 hours
    }

    async getSession(phoneNumber) {
        const key = `whatsapp:${phoneNumber}`;
        const data = await this.redis.get(key);
        return data ? JSON.parse(data) : await this.createSession(phoneNumber);
    }

    async createSession(phoneNumber) {
        const key = `whatsapp:${phoneNumber}`;
        const session = {
            phoneNumber,
            context: {},
            messageHistory: [],
            createdAt: new Date().toISOString(),
        };
        await this.redis.setex(key, this.ttl, JSON.stringify(session));
        return session;
    }

    async addMessage(phoneNumber, message) {
        const session = await this.getSession(phoneNumber);
        const MAX_HISTORY = 10;
        
        session.messageHistory = [
            ...session.messageHistory.slice(-MAX_HISTORY + 1),
            { ...message, timestamp: new Date().toISOString() }
        ];
        
        session.context = await this.extractContext(session.messageHistory);
        
        const key = `whatsapp:${phoneNumber}`;
        await this.redis.setex(key, this.ttl, JSON.stringify(session));
    }

    async extractContext(messageHistory) {
        // Same implementation as PostgreSQL version
        // ... (reuse the same logic)
    }

    async getContext(phoneNumber) {
        const session = await this.getSession(phoneNumber);
        return {
            ...session.context,
            recentMessages: session.messageHistory.slice(-5),
        };
    }
}
*/

module.exports = SessionManager;
