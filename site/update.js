// Inlined at build time so a cached entry page can still find the current release.
(() => {
  const { page, build } = document.currentScript.dataset;
  const launch = page === 'launch';
  const game = page === 'game';
  let safe = !game;
  let busy = false;
  let navigating = false;
  let afterExit = null;
  let lastCheck = 0;

  function target(path, version) {
    const url = new URL(path, location.href);
    url.search = location.search;
    url.searchParams.set('v', version);
    url.hash = location.hash;
    return url;
  }

  if (game) {
    // Reloads, bookmarks and shared links must always go through the stable launcher.
    history.replaceState(history.state, '', target('./play.html', build));
    window.arenaBuild = build;
    window.arenaOnExit = () => {
      if (afterExit) location.replace(afterExit);
    };
    window.arenaSetLanding = visible => {
      safe = visible;
      if (visible) check();
    };
  }

  async function check() {
    if (!safe || document.hidden || busy || navigating) return;
    busy = true;
    lastCheck = Date.now();
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 10000);
    try {
      const response = await fetch('./BUILD_ID.txt?t=' + lastCheck, {
        cache: 'no-store', signal: controller.signal
      });
      if (!response.ok) throw new Error('Version unavailable');
      const match = /^cache-bust=(\d{13}-[a-f0-9]+)$/m.exec(await response.text());
      if (!match) throw new Error('Invalid version');
      const latest = match[1];
      // Ignore an older CDN response. Even a rollback is packaged with a new timestamp.
      if (!launch && latest <= build) return;
      const url = target(page === 'hub' ? './index.html' : './index-' + latest + '.html', latest);
      if (page === 'hub' && url.href === location.href) return;
      // A manifest can reach the edge before the new HTML does.
      const ready = await fetch(url, { method: 'HEAD', cache: 'no-store', signal: controller.signal });
      if (!ready.ok) throw new Error('Release not ready');
      // The player may have started a run or opened settings during either request.
      if (!safe || document.hidden) return;
      navigating = true;
      if (game) {
        // The engine waits for pending saves and the final filesystem sync.
        afterExit = url;
        engine.requestQuit();
      } else {
        location.replace(url);
      }
    } catch {
      if (launch) {
        document.querySelector('[role=status]').textContent =
          '최신 버전에 연결할 수 없어요. 잠시 후 자동으로 다시 시도할게요.';
      }
    } finally {
      clearTimeout(timeout);
      busy = false;
    }
  }

  window.addEventListener('online', check);
  window.addEventListener('pageshow', event => {
    if (event.persisted) {
      navigating = false;
      check();
    }
  });
  document.addEventListener('visibilitychange', check);
  window.addEventListener('focus', () => {
    if (Date.now() - lastCheck > 5000) check();
  });
  setInterval(check, launch ? 5000 : 60000);
  check();
})();
