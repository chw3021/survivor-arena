// node --test tools/check_web_update.cjs
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const { test } = require('node:test');
const { runInNewContext } = require('node:vm');
const source = readFileSync(join(__dirname, '../site/update.js'), 'utf8');
const current = '1700000000000-aaaa';
const next = '1700000000001-bbbb';
const tick = () => new Promise(resolve => setImmediate(resolve));

function browser(page) {
  const events = {};
  const calls = [];
  const redirects = [];
  const location = new URL('https://example.test/arena/play.html?ref=test&v=old#run');
  location.replace = url => redirects.push(url);
  const state = { version: next, ready: true, quits: 0 };
  const on = (key, fn) => { events[key] = fn; };
  const window = { addEventListener: on };
  const document = {
    currentScript: { dataset: { page, build: current } },
    querySelector: () => ({}), addEventListener: on
  };
  runInNewContext(source, {
    window, document, location, URL, AbortController, setTimeout, clearTimeout,
    engine: { requestQuit() { state.quits++; } },
    history: { replaceState(_, __, url) { location.href = url.href; } },
    setInterval(fn) { events.timer = fn; },
    async fetch(url, options) {
      calls.push(String(url));
      assert.equal(options.cache, 'no-store');
      if (options.method === 'HEAD') return { ok: state.ready };
      return { ok: true, text: () => 'cache-bust=' + state.version + '\n' };
    }
  });
  return { events, calls, redirects, window, document, state };
}

test('an old bookmark uses the new bundle and preserves the query and hash', async () => {
  const b = browser('launch');
  await tick();
  assert.match(b.calls[0], /BUILD_ID\.txt\?t=\d+/);
  assert.equal(b.redirects[0].href, 'https://example.test/arena/index-' + next + '.html?ref=test&v=' + next + '#run');
});

test('a late update cannot reload a run, even on tab restore', async () => {
  const b = browser('game');
  assert.equal(b.calls.length, 0);
  b.window.arenaSetLanding(true);
  b.window.arenaSetLanding(false);
  await tick();
  b.events.pageshow({ persisted: true });
  await b.events.timer();
  assert.equal(b.redirects.length, 0);
  b.window.arenaSetLanding(true);
  await tick();
  assert.equal(b.state.quits, 1);
  assert.equal(b.redirects.length, 0);
  b.window.arenaOnExit();
  assert.equal(b.redirects.length, 1);
});

test('cached, incomplete and malformed releases never replace a working game', async () => {
  const b = browser('game');
  b.state.version = current;
  b.window.arenaSetLanding(true);
  await tick();
  for (const version of ['1690000000000-aaaa', 'bad data', next]) {
    b.state.version = version;
    b.state.ready = version !== next;
    await b.events.timer();
  }
  assert.equal(b.redirects.length, 0);
  b.document.hidden = true;
  b.state.ready = true;
  await b.events.timer();
  assert.equal(b.redirects.length, 0);
  b.document.hidden = false;
  await b.events.visibilitychange();
  assert.equal(b.state.quits, 1);
  b.window.arenaOnExit();
  assert.equal(b.redirects.length, 1);
  await b.events.timer();
  assert.equal(b.redirects.length, 1);
});

test('an old hub updates without manual reload', async () => {
  const b = browser('hub');
  await tick();
  assert.equal(b.redirects[0].pathname, '/arena/index.html');
  assert.equal(b.redirects[0].searchParams.get('v'), next);
});
