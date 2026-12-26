import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';

import worker from '../src/worker.js';

const realFetch = globalThis.fetch;
let sent;
let answer;
let keys;
let allowed;

const env = {
  OPENWEATHER_KEY: 'weather-key',
  FEEDBACK_URL: 'https://script.example/exec',
  FEEDBACK_SECRET: 'script-secret',
  LIMITER: {
    async limit({ key }) {
      keys.push(key);
      return { success: allowed };
    },
  },
};

beforeEach(() => {
  sent = [];
  keys = [];
  allowed = true;
  answer = () => Response.json({ ok: true });
  globalThis.fetch = async (url, options) => {
    sent.push({ url: new URL(url), ...options });
    return answer();
  };
});
afterEach(() => (globalThis.fetch = realFetch));

const ask = (path, options = {}, over = {}) =>
  worker.fetch(
    new Request(`https://proxy.example${path}`, {
      ...options,
      headers: { 'cf-connecting-ip': '1.2.3.4', ...options.headers },
    }),
    { ...env, ...over },
  );
const post = (body, over) => ask('/feedback', { method: 'POST', body }, over);

test('passes on each request the app makes, with the key', async () => {
  const at = 'lat=6.5&lon=-3.4';
  for (const [path, query] of [
    [`/data/3.0/onecall?${at}`, `${at}&units=metric`],
    [`/data/2.5/forecast/hourly?${at}`, `${at}&units=metric`],
    [`/data/2.5/air_pollution/forecast?${at}`, at],
    [`/data/2.5/weather?${at}`, `${at}&units=metric`],
    [`/geo/1.0/reverse?${at}`, `${at}&limit=1`],
    ['/geo/1.0/direct?q=S%C3%A3o+Paulo', 'q=S%C3%A3o+Paulo&limit=5'],
  ]) {
    const response = await ask(path);
    assert.equal(response.status, 200, path);
    assert.deepEqual(await response.json(), { ok: true });
    assert.equal(
      sent.pop().url.href,
      `https://pro.openweathermap.org${path.split('?')[0]}?${query}&appid=weather-key`,
    );
  }
});

test('refuses anything else, without asking OpenWeather', async () => {
  for (const [path, status, options] of [
    ['/', 404],
    ['/data/2.5/forecast/daily?lat=1&lon=1', 404],
    ['/toString', 404],
    ['/data/2.5/weather', 400],
    ['/data/2.5/weather?lat=91&lon=1', 400],
    ['/data/2.5/weather?lat=1&lon=1%26appid%3Dx', 400],
    ['/geo/1.0/direct?q=%20', 400],
    [`/geo/1.0/direct?q=${'a'.repeat(101)}`, 400],
    ['/data/2.5/weather?lat=1&lon=1', 405, { method: 'POST' }],
    ['/feedback', 405],
  ]) {
    assert.equal((await ask(path, options)).status, status, path);
  }
  assert.equal(sent.length, 0);
});

test('drops what the app would not send', async () => {
  await ask('/geo/1.0/direct?q=Lagos&limit=50&appid=other');
  assert.equal(sent[0].url.search, '?q=Lagos&limit=5&appid=weather-key');
});

test('takes coordinates the way Dart writes them', async () => {
  assert.equal((await ask('/data/2.5/weather?lat=1e-7&lon=-0.0')).status, 200);
});

test('passes on what went wrong, but not the message', async () => {
  for (const status of [401, 404, 429, 500]) {
    answer = () => new Response('weather-key', { status });
    const response = await ask('/data/2.5/weather?lat=1&lon=1');
    assert.equal(response.status, status);
    assert.equal(await response.text(), '');
  }
  answer = () => {
    throw new Error('weather-key');
  };
  const response = await ask('/data/2.5/weather?lat=1&lon=1');
  assert.equal(response.status, 502);
  assert.equal(await response.text(), '');
});

test('limits each internet address', async () => {
  allowed = false;
  assert.equal((await ask('/data/2.5/weather?lat=1&lon=1')).status, 429);
  assert.equal((await post('{}')).status, 429);
  assert.equal(sent.length, 0);
  assert.deepEqual(keys, ['1.2.3.4', '1.2.3.4']);

  await ask('/data/2.5/weather?lat=1&lon=1', {
    headers: { 'cf-connecting-ip': '2001:db8:1:2:aaaa::1' },
  });
  assert.equal(keys.pop(), '2001:db8:1:2');
});

test('hands feedback to the script with the secret', async () => {
  const response = await post('{"message":"Hi"}');
  assert.deepEqual(await response.json(), { ok: true });
  assert.equal(
    sent[0].url.href,
    'https://script.example/exec?secret=script-secret',
  );
  assert.equal(new TextDecoder().decode(sent[0].body), '{"message":"Hi"}');
});

test('refuses feedback that is too big, or that nobody receives', async () => {
  assert.equal((await post('a'.repeat(3_000_001))).status, 413);
  assert.equal((await post('{}', { FEEDBACK_URL: undefined })).status, 503);
  assert.equal(sent.length, 0);

  answer = () => new Response('<html>');
  assert.equal((await post('{}')).status, 502);
});
