// Stands between the app and OpenWeather, so that the API key and the address of
// the feedback script never ship inside the app. See README.md.
//
// Anyone can find this address by taking the app apart, so it only does what the
// app needs, and trusts nothing it is sent.

const OPEN_WEATHER = 'https://pro.openweathermap.org';

const place = (query) => {
  const lat = coordinate(query.get('lat'), 90);
  const lon = coordinate(query.get('lon'), 180);
  return lat === null || lon === null ? null : { lat, lon };
};

const placeIn = (extra) => (query) => {
  const at = place(query);
  return at && { ...at, ...extra };
};

// What the app may ask for, and how each query is made. Units and limits are
// decided here, so nobody can ask for more.
const ROUTES = {
  '/data/3.0/onecall': placeIn({ units: 'metric' }),
  '/data/2.5/forecast/hourly': placeIn({ units: 'metric' }),
  '/data/2.5/air_pollution/forecast': placeIn({}),
  '/data/2.5/weather': placeIn({ units: 'metric' }),
  '/geo/1.0/reverse': placeIn({ limit: '1' }),
  '/geo/1.0/direct': (query) => {
    const q = (query.get('q') ?? '').trim();
    return q && q.length <= 100 ? { q, limit: '5' } : null;
  },
};

// A message and a screenshot, with room to spare.
const MAX_FEEDBACK_BYTES = 3_000_000;

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const isFeedback = url.pathname === '/feedback';
    if (!isFeedback && !Object.hasOwn(ROUTES, url.pathname)) return only(404);
    if (request.method !== (isFeedback ? 'POST' : 'GET')) return only(405);

    const { success } = await env.LIMITER.limit({ key: sender(request) });
    if (!success) return only(429);

    try {
      return isFeedback
        ? await sendFeedback(request, env)
        : await getWeather(url, env);
    } catch {
      // Never logged: the error can hold the address, and so a secret.
      return only(502);
    }
  },
};

async function getWeather(url, env) {
  const query = ROUTES[url.pathname](url.searchParams);
  if (!query) return only(400);

  const target = new URL(url.pathname, OPEN_WEATHER);
  target.search = new URLSearchParams({ ...query, appid: env.OPENWEATHER_KEY });
  const answer = await fetch(target);
  // The app only needs to know what kind of failure it was.
  return answer.ok ? json(answer.body) : only(answer.status);
}

async function sendFeedback(request, env) {
  if (!env.FEEDBACK_URL) return only(503);
  // Checked before reading it, and again because the header can lie.
  if (Number(request.headers.get('content-length')) > MAX_FEEDBACK_BYTES) {
    return only(413);
  }
  const body = await request.arrayBuffer();
  if (body.byteLength > MAX_FEEDBACK_BYTES) return only(413);

  // Apps Script can't read headers, so the secret goes in the address.
  const target = new URL(env.FEEDBACK_URL);
  target.searchParams.set('secret', env.FEEDBACK_SECRET);
  const answer = await fetch(target, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body,
  });
  // Google answers with a web page when the script itself fails.
  return json(JSON.stringify(await answer.json()));
}

function coordinate(text, max) {
  if (!text || !/^-?\d+(\.\d+)?(e-?\d+)?$/i.test(text)) return null;
  return Math.abs(Number(text)) <= max ? text : null;
}

// One home or phone gets a whole block of IPv6 addresses, so those count as one.
function sender(request) {
  const ip = request.headers.get('cf-connecting-ip') ?? '';
  return ip.includes(':') ? ip.split(':').slice(0, 4).join(':') : ip;
}

function json(body) {
  return new Response(body, {
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'no-store',
    },
  });
}

function only(status) {
  return new Response(null, { status, headers: { 'cache-control': 'no-store' } });
}
