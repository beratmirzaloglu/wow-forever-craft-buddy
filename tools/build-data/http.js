// HTTP GET for the script that reads wago.tools (forever-tables.js). Each attempt has a time limit; a network error (ECONNRESET, ETIMEDOUT, socket hang up,
// ...) or an HTTP 5xx or 429 is tried again up to 4 times, after 2, 4, 8 and 16 s (longer when a 429 or 503 names a
// Retry-After, up to 60 s). Every retry is logged with its URL. Any other answer (a 200, a 404) comes back as is, for
// the caller to judge; a request that still fails after the last retry throws, its message naming the URL.
//
//   const { get } = require("./http.js");
//   const { status, body } = await get(url, { timeout: 60000 });   // body: Buffer
//
// HTTPS_PROXY is honoured (a CONNECT tunnel), as in cloud sessions. No dependencies besides Node itself.
"use strict";
const http = require("http");
const https = require("https");
const tls = require("tls");

const DELAYS = [2000, 4000, 8000, 16000]; // before retry 1, 2, 3, 4
const TIMEOUT = 120000; // per attempt: a listfile search on wago.tools alone can take 30 to 40 s
const MAX_WAIT = 60000; // the longest Retry-After honoured
const HEADERS = { "User-Agent": "craftbuddy-build-data" };

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// Worth another try: the network, the server (5xx) or its rate limit (429). Never a 404 or another 4xx.
const retryable = (status) => status === undefined || status === 429 || status >= 500;

// HTTPS_PROXY, unless NO_PROXY names the host (or a domain it is in).
function proxyFor(host) {
  const proxy = process.env.HTTPS_PROXY || process.env.https_proxy;
  if (!proxy) return null;
  const skip = (process.env.NO_PROXY || process.env.no_proxy || "").split(",").map((s) => s.trim().replace(/^\*/, ""));
  return skip.some((n) => n && (n === host || (n.startsWith(".") ? host.endsWith(n) : host.endsWith("." + n)))) ? null : proxy;
}

// One attempt: { status, headers, body }, or an Error (with .code, and .status for a refused proxy tunnel).
function once(url, timeout) {
  return new Promise((resolve, reject) => {
    let req, tunnel, done = false;
    const finish = (fn, value) => {
      if (done) return;
      done = true;
      clearTimeout(timer);
      fn(value);
    };
    const fail = (e) => finish(reject, e);
    const timer = setTimeout(() => {
      const e = Object.assign(new Error(`no answer in ${timeout / 1000} s`), { code: "ETIMEDOUT" });
      fail(e);
      if (req) req.destroy(e);
      if (tunnel) tunnel.destroy();
    }, timeout);
    const onResponse = (res) => {
      const chunks = [];
      res.on("data", (c) => chunks.push(c));
      res.on("end", () => {
        finish(resolve, { status: res.statusCode, headers: res.headers, body: Buffer.concat(chunks) });
        if (tunnel) tunnel.destroy(); // the tunnel's socket would keep Node running
      });
      res.on("error", fail); // the connection dropped in the middle of the body ("aborted", ECONNRESET)
    };

    const proxy = proxyFor(new URL(url).hostname);
    if (!proxy) {
      req = https.get(url, { headers: HEADERS }, onResponse).on("error", fail);
      return;
    }
    // Through the proxy: CONNECT host:443, then TLS over that socket.
    const u = new URL(url), p = new URL(proxy);
    const target = u.hostname + ":" + (u.port || 443);
    req = http.request({ host: p.hostname, port: p.port || 80, method: "CONNECT", path: target, headers: { host: target } });
    req.on("connect", (res, socket) => {
      if (res.statusCode !== 200) {
        socket.destroy();
        return fail(Object.assign(new Error("proxy CONNECT -> " + res.statusCode), { code: "EPROXY", status: res.statusCode }));
      }
      tunnel = tls.connect({ socket, servername: u.hostname }).on("error", fail);
      // No agent: with one (even agent: false) Node ignores createConnection and dials the host itself.
      req = https.get(url, { headers: HEADERS, createConnection: () => tunnel }, onResponse).on("error", fail);
    });
    req.on("error", fail).end();
  });
}

// GET with retries (see the top). opts.timeout: the limit of one attempt in ms (default 120 s).
async function get(url, opts) {
  const timeout = (opts && opts.timeout) || TIMEOUT;
  for (let attempt = 0; ; attempt++) {
    let why, code, status, wait = DELAYS[attempt];
    try {
      const r = await once(url, timeout);
      if (!retryable(r.status)) return r;
      status = r.status;
      code = "EHTTP";
      why = "HTTP " + r.status;
      const after = Number(r.headers["retry-after"]);
      if (after > 0 && wait !== undefined) wait = Math.max(wait, Math.min(after * 1000, MAX_WAIT));
    } catch (e) {
      if (!retryable(e.status)) throw Object.assign(e, { message: `${url}: ${e.message}`, url });
      status = e.status;
      code = e.code;
      why = e.code && e.message.indexOf(e.code) < 0 ? `${e.code}: ${e.message}` : e.message;
    }
    if (attempt >= DELAYS.length) {
      throw Object.assign(new Error(`${url}: ${why} (${attempt + 1} tries)`), { url, status, code });
    }
    console.warn(`retry ${attempt + 1}/${DELAYS.length} in ${wait / 1000} s (${why}): ${url}`);
    await sleep(wait);
  }
}

module.exports = { get };
