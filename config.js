// ========================================
// Configuration File
// ========================================
// Supabase 연결 정보 (공개용 키라 Git에 올려도 안전하다. 보안은 서버 쪽 잠금이 맡는다)

const CONFIG = {
    SUPABASE: {
        // 공개해도 안전한 Publishable 키만 넣는다 (Secret/service_role 키는 절대 넣지 않는다)
        URL: 'https://suavaupmzhjzoqqwprqs.supabase.co',
        PUBLISHABLE_KEY: 'sb_publishable_rjAg4GSYeIspF7YZDzlisw_PpQU-VSK'
    },
    IMAGE: {
        MAX_SIZE: 200 * 1024, // 200KB
        MAX_WIDTH: 1200,
        MAX_HEIGHT: 1200,
        QUALITY: 0.8,
        OUTPUT_TYPE: 'image/webp'
    },
    AUDIO: {
        MAX_MUSIC_SIZE: 5 * 1024 * 1024, // 5MB
        MAX_EFFECT_SIZE: 1024 * 1024 // 1MB
    },
    ORNAMENT_TYPES: {
        'star': '⭐',
        'snowman': '⛄',
        'gift': '🎁',
        'bauble': '🔴',
        'candy-cane': '🍭',
        'bell': '🔔',
        'snowflake': '❄️'
    },
    FONTS: [
        'Nanum Pen Script',
        'Cute Font',
        'Gamja Flower',
        'Sunflower',
        'Jua'
    ],
    ANIMATIONS: {
        TEXT: ['fade-in', 'typing', 'sparkle', 'slide-in-left', 'slide-in-right', 'bounce'],
        CARD: ['snow', 'stars', 'snowflakes', 'lights', 'spinning-snow', 'none']
    },
    DEFAULT_STICKERS: [
        { id: 'default_1', name: '루돌프', path: 'image/Christmas1.png' },
        { id: 'default_2', name: '산타', path: 'image/Christmas2.png' },
        { id: 'default_3', name: '핫초코', path: 'image/Christmas3.png' },
        { id: 'default_4', name: '겨우살이', path: 'image/Christmas4.png' }
    ],
    CUSTOM_STICKER: {
        MAX_SIZE: 2 * 1024 * 1024, // 2MB
        MAX_WIDTH: 1200,
        MAX_HEIGHT: 1200,
        QUALITY: 0.7,
        OUTPUT_TYPE: 'image/webp'
    }
};
