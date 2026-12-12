/**
 * خادم وسيط (Backend Proxy) جاهز للنشر على Cloudflare Workers.
 *
 * الفائدة:
 * - يخفي مفتاح GEMINI_API_KEY على الخادم تماماً ولا يُضمّنه أبداً في ملف APK/IPA.
 * - يتيح إضافة Rate Limiting ومصادقة مستخدمين مستقبلاً.
 *
 * خطوات النشر السريع:
 * 1. wrangler secret put GEMINI_API_KEY
 * 2. wrangler deploy
 * 3. شغّل التطبيق بـ:
 *    flutter run --dart-define=GEMINI_PROXY_URL=https://your-worker.workers.dev
 */
export default {
  async fetch(request, env) {
    if (request.method !== 'POST') {
      return new Response('Method Not Allowed', { status: 405 });
    }

    const url = new URL(request.url);
    const model = env.GEMINI_MODEL || 'gemini-2.5-flash';
    const isStream = url.pathname.endsWith('/stream');

    const upstream = isStream
      ? `https://generativelanguage.googleapis.com/v1beta/models/${model}:streamGenerateContent?alt=sse&key=${env.GEMINI_API_KEY}`
      : `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${env.GEMINI_API_KEY}`;

    const upstreamRes = await fetch(upstream, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: request.body,
    });

    return new Response(upstreamRes.body, {
      status: upstreamRes.status,
      headers: {
        'Content-Type': isStream ? 'text/event-stream' : 'application/json',
      },
    });
  },
};
