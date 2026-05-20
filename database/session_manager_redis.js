/**
 * Redis Session Management Logic for WhatsApp Bot
 * Alternative to PostgreSQL implementation
 * Handles Redis session storage and context extraction
 * Ensures bot remembers user's dress color from five messages ago
 */

const Redis = require('ioredis');

class RedisSessionManager {
    constructor(config) {
        this.redis = new Redis({
            host: config.host || process.env.REDIS_HOST || 'localhost',
            port: config.port || process.env.REDIS_PORT || 6379,
            password: config.password || process.env.REDIS_PASSWORD,
            db: config.db || process.env.REDIS_DB || 0,
            retryStrategy: (times) => {
                const delay = Math.min(times * 50, 2000);
                return delay;
            },
        });
        
        this.ttl = config.ttl || parseInt(process.env.SESSION_TTL) || 86400; // 24 hours default
        this.maxHistory = config.maxHistory || 10;
    }

    /**
     * Get session key for phone number
     * @param {string} phoneNumber - WhatsApp phone number
     * @returns {string} Redis key
     */
    getSessionKey(phoneNumber) {
        return `whatsapp:${phoneNumber}`;
    }

    /**
     * Get or create user session
     * @param {string} phoneNumber - WhatsApp phone number
     * @returns {Promise<Object>} Session data
     */
    async getSession(phoneNumber) {
        const key = this.getSessionKey(phoneNumber);
        const data = await this.redis.get(key);
        
        if (!data) {
            return await this.createSession(phoneNumber);
        }
        
        return JSON.parse(data);
    }

    /**
     * Create new user session
     * @param {string} phoneNumber - WhatsApp phone number
     * @returns {Promise<Object>} New session data
     */
    async createSession(phoneNumber) {
        const key = this.getSessionKey(phoneNumber);
        const session = {
            phoneNumber,
            context: {},
            messageHistory: [],
            preferences: {},
            createdAt: new Date().toISOString(),
        };
        
        await this.redis.setex(key, this.ttl, JSON.stringify(session));
        return session;
    }

    /**
     * Add message to session history
     * @param {string} phoneNumber - WhatsApp phone number
     * @param {Object} message - Message object
     * @returns {Promise<void>}
     */
    async addMessage(phoneNumber, message) {
        const session = await this.getSession(phoneNumber);
        const messageHistory = session.messageHistory || [];
        
        // Keep only last N messages
        const updatedHistory = [
            ...messageHistory.slice(-this.maxHistory + 1),
            {
                ...message,
                timestamp: new Date().toISOString(),
            }
        ];
        
        // Extract context from message
        const context = this.extractContext(updatedHistory);
        
        // Update session
        session.messageHistory = updatedHistory;
        session.context = context;
        session.lastColor = context.lastColor;
        session.lastOutfitStyle = context.lastOutfitStyle;
        session.updatedAt = new Date().toISOString();
        
        const key = this.getSessionKey(phoneNumber);
        await this.redis.setex(key, this.ttl, JSON.stringify(session));
    }

    /**
     * Extract context from message history (last 5 messages)
     * Extracts color, style, preferences, etc.
     * @param {Array} messageHistory - Array of message objects
     * @returns {Object} Extracted context
     */
    extractContext(messageHistory) {
        const context = {
            lastColor: null,
            lastOutfitStyle: null,
            preferences: {},
            mentionedColors: [],
            mentionedStyles: [],
        };
        
        // Get last 5 messages for context extraction
        const recentMessages = messageHistory.slice(-5);
        
        // Color keywords
        const colorKeywords = [
            'red', 'blue', 'green', 'yellow', 'black', 'white', 'gray', 'grey',
            'brown', 'pink', 'purple', 'orange', 'navy', 'beige', 'tan', 'maroon',
            'burgundy', 'cream', 'ivory', 'khaki', 'olive', 'teal', 'turquoise',
            'coral', 'salmon', 'lavender', 'mint', 'peach', 'gold', 'silver'
        ];
        
        // Style keywords
        const styleKeywords = [
            'casual', 'formal', 'sporty', 'elegant', 'classic', 'modern',
            'vintage', 'minimalist', 'bohemian', 'professional', 'athletic',
            'trendy', 'sophisticated', 'chic', 'edgy', 'romantic', 'preppy'
        ];
        
        for (const message of recentMessages) {
            const text = (message.text || message.content || '').toLowerCase();
            
            // Extract colors
            for (const color of colorKeywords) {
                if (text.includes(color) && !context.mentionedColors.includes(color)) {
                    context.mentionedColors.push(color);
                }
            }
            
            // Extract styles
            for (const style of styleKeywords) {
                if (text.includes(style) && !context.mentionedStyles.includes(style)) {
                    context.mentionedStyles.push(style);
                }
            }
        }
        
        // Get the most recent color (from 5 messages ago perspective)
        // This ensures we remember colors mentioned earlier in the conversation
        if (context.mentionedColors.length > 0) {
            // Get color from 5 messages ago if available, otherwise most recent
            const fiveMessagesAgoIndex = Math.max(0, context.mentionedColors.length - 5);
            context.lastColor = context.mentionedColors[fiveMessagesAgoIndex] || 
                               context.mentionedColors[context.mentionedColors.length - 1];
        }
        
        // Get most recent style
        if (context.mentionedStyles.length > 0) {
            context.lastOutfitStyle = context.mentionedStyles[context.mentionedStyles.length - 1];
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
            lastColor: session.lastColor,
            lastOutfitStyle: session.lastOutfitStyle,
            preferences: session.preferences || {},
            recentMessages: (session.messageHistory || []).slice(-5),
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
        session.preferences = {
            ...session.preferences,
            ...preferences,
        };
        
        const key = this.getSessionKey(phoneNumber);
        await this.redis.setex(key, this.ttl, JSON.stringify(session));
    }

    /**
     * Get message history
     * @param {string} phoneNumber - WhatsApp phone number
     * @param {number} limit - Number of messages to retrieve
     * @returns {Promise<Array>} Message history
     */
    async getMessageHistory(phoneNumber, limit = 10) {
        const session = await this.getSession(phoneNumber);
        return (session.messageHistory || []).slice(-limit);
    }

    /**
     * Clear session
     * @param {string} phoneNumber - WhatsApp phone number
     * @returns {Promise<void>}
     */
    async clearSession(phoneNumber) {
        const key = this.getSessionKey(phoneNumber);
        await this.redis.del(key);
    }

    /**
     * Extend session TTL
     * @param {string} phoneNumber - WhatsApp phone number
     * @param {number} ttl - New TTL in seconds
     * @returns {Promise<void>}
     */
    async extendSession(phoneNumber, ttl = null) {
        const key = this.getSessionKey(phoneNumber);
        await this.redis.expire(key, ttl || this.ttl);
    }

    /**
     * Get all active sessions (for debugging/admin)
     * @returns {Promise<Array>} Array of phone numbers with active sessions
     */
    async getAllActiveSessions() {
        const keys = await this.redis.keys('whatsapp:*');
        return keys.map(key => key.replace('whatsapp:', ''));
    }

    /**
     * Cleanup expired sessions (Redis handles this automatically, but useful for manual cleanup)
     * @returns {Promise<number>} Number of sessions checked
     */
    async cleanupExpiredSessions() {
        const keys = await this.redis.keys('whatsapp:*');
        let cleaned = 0;
        
        for (const key of keys) {
            const ttl = await this.redis.ttl(key);
            if (ttl === -1) {
                // Key exists but has no expiration, set one
                await this.redis.expire(key, this.ttl);
            } else if (ttl === -2) {
                // Key doesn't exist, skip
                continue;
            }
            cleaned++;
        }
        
        return cleaned;
    }

    /**
     * Close Redis connection
     */
    async close() {
        await this.redis.quit();
    }
}

module.exports = RedisSessionManager;
