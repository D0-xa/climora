# Proxy

A small [Cloudflare Worker](https://developers.cloudflare.com/workers/) between
the app and OpenWeather. It holds the API key and the address of the
[feedback script](../feedback/README.md), so neither ships inside the app.

## Setting it up

You need a free Cloudflare account, an OpenWeather key and Node 22. Run these in
this folder. The secrets are typed at a prompt, so they never end up in a file.

```bash
npx wrangler@4.158.0 login
npx wrangler@4.158.0 deploy
npx wrangler@4.158.0 secret put OPENWEATHER_KEY
```

`deploy` prints the proxy's address. Put it in `.env` at the root of the
repository:

```
PROXY_URL=https://climora.<your account>.workers.dev
```

For the feedback form, set up the [script](../feedback/README.md) and add its two
secrets. Without them the app can't send feedback, and says so.

```bash
npx wrangler@4.158.0 secret put FEEDBACK_URL
npx wrangler@4.158.0 secret put FEEDBACK_SECRET
```

## Working on it

`npm test` runs the tests, which need no packages. After a change, run `deploy`
again. The secrets are kept.

## What it does and doesn't do

- It answers only the requests that the app makes, and decides the units and
  limits itself.
- It allows 120 requests a minute from one internet address, counted roughly.
- It keeps no logs, because they would hold the places people look at.
- It hides the key, but anyone who takes the app apart can find this address and
  ask it for weather. Set a daily limit on your OpenWeather account to cap the
  cost.
