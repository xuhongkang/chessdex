(function () {
  if (window.__chessdexBridge) return;
  window.__chessdexBridge = true;

  // The site page is never on screen; sites that pause while "hidden" would
  // stop playing the game the app is showing.
  try {
    Object.defineProperty(Document.prototype, 'hidden', { get: () => false, configurable: true });
    Object.defineProperty(Document.prototype, 'visibilityState', { get: () => 'visible', configurable: true });
    window.addEventListener('visibilitychange', (e) => e.stopImmediatePropagation(), true);
  } catch (_) {}

  // The app plays its own sounds; the site page stays silent. Web Audio
  // sources are cut loose as they start, so graphs built before the bridge
  // loaded are silenced too.
  try {
    const AS = window.AudioScheduledSourceNode;
    if (AS && AS.prototype.start) {
      const start = AS.prototype.start;
      AS.prototype.start = function (...args) {
        try {
          this.disconnect();
        } catch (_) {}
        return start.apply(this, args);
      };
    }
    const play = HTMLMediaElement.prototype.play;
    HTMLMediaElement.prototype.play = function (...args) {
      this.muted = true;
      return play.apply(this, args);
    };
  } catch (_) {}
  const muteSite = () => {
    document.querySelectorAll('audio, video').forEach((m) => {
      m.muted = true;
    });
  };

  const post = (payload) => {
    try {
      if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
        window.flutter_inappwebview.callHandler('chessdex', payload);
      }
    } catch (e) {
      console.warn('chessdex post failed', e);
    }
  };

  const qs = (sel) => {
    if (!sel) return null;
    const parts = String(sel).split(',').map((s) => s.trim()).filter(Boolean);
    for (const p of parts) {
      try {
        const el = document.querySelector(p);
        if (el) return el;
      } catch (_) {}
    }
    return null;
  };

  const qsa = (sel) => {
    if (!sel) return [];
    const parts = String(sel).split(',').map((s) => s.trim()).filter(Boolean);
    const out = [];
    for (const p of parts) {
      try {
        document.querySelectorAll(p).forEach((el) => out.push(el));
      } catch (_) {}
    }
    return out;
  };

  const text = (el) => (el ? (el.innerText || el.textContent || '').trim() : '');

  const isVisible = (el) => !!el && !el.disabled && el.getClientRects().length > 0;

  const visibleMatch = (sel) => qsa(sel).find(isVisible) || null;

  // A full-page bot check ("Just a moment...") in front of the site.
  const isChallenge = () =>
    /just a moment|attention required|verify you are human|checking your browser/i.test(document.title || '') ||
    !!document.querySelector('#challenge-form, #cf-challenge-running, #challenge-stage');

  // A bot check widget on the sign-in form (Lichess and Chess.com both use
  // Turnstile; Chess.com may render it outside the <form>). Solved once a
  // hidden response field has a token.
  const formCheckPending = (form) => {
    for (const scope of form ? [form, document] : [document]) {
      const widget = scope.querySelector('.cf-turnstile, [id^="cf-chl-widget"], iframe[src*="challenges.cloudflare.com"], .h-captcha, .g-recaptcha');
      if (!widget) continue;
      const tokens = scope.querySelectorAll('input[name="cf-turnstile-response"], #turnstile_token, textarea[name="h-captcha-response"], textarea[name="g-recaptcha-response"]');
      return !Array.from(tokens).some((t) => t.value);
    }
    return false;
  };

  // Real form fields only: bot traps are unnamed or zero-sized.
  const isRealField = (el) => {
    if (!isVisible(el)) return false;
    const r = el.getBoundingClientRect();
    return r.width > 4 && r.height > 4 && !!(el.name || el.id || el.autocomplete);
  };

  // Sites built on React/Vue ignore a plain `el.value = x`; go through the
  // native setter so their state sees the input.
  const setValue = (el, value) => {
    el.focus();
    const setter = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set;
    setter.call(el, value);
    el.dispatchEvent(new Event('input', { bubbles: true }));
    el.dispatchEvent(new Event('change', { bubbles: true }));
  };

  const submitButton = (form) => {
    const inForm = (sel) =>
      (form ? Array.from(form.querySelectorAll(sel)) : []).find((b) => b.getClientRects().length > 0);
    return (
      inForm('button.submit, button[type="submit"], input[type="submit"]') ||
      qsa(selectors.loginSubmit).find((b) => b.getClientRects().length > 0) ||
      Array.from(document.querySelectorAll('button')).find(
        (b) => b.getClientRects().length > 0 && /^(log ?in|sign ?in|continue|next)$/i.test(text(b)),
      ) ||
      null
    );
  };

  // Submits through the site's own button, never around it: a disabled
  // button means the site is still checking the device.
  const submitForm = (field) => {
    const btn = submitButton(field.form);
    if (btn) {
      if (btn.disabled) return false;
      btn.click();
      return true;
    }
    if (field.form && field.form.requestSubmit) field.form.requestSubmit();
    return !!field.form;
  };

  const normalizeTc = (s) =>
    String(s || '')
      .toLowerCase()
      .replace(/\s+/g, '')
      .replace(/bullet|blitz|rapid|classical|custom/g, '');

  const extractTcId = (s) => {
    const m = String(s || '').match(/(\d+)\s*\+\s*(\d+)/);
    return m ? `${m[1]}+${m[2]}` : normalizeTc(s);
  };

  const isGameUrl = (url) => {
    try {
      const u = new URL(url, location.origin);
      // Lichess game ids are typically 8 or 12 chars; chess.com /game/...
      if (/chess\.com/i.test(u.hostname)) {
        return /\/game\//.test(u.pathname) || /\/play\/online\/game\//.test(u.pathname);
      }
      return /^\/[a-zA-Z0-9]{8}(\/|$)/.test(u.pathname);
    } catch (_) {
      return false;
    }
  };

  let selectors = {};
  let lastMovesKey = '';
  let lastMovesAt = 0;
  let lastClocksKey = '';
  let lastAuthKey = '';
  let lastUrl = location.href;
  let seeking = false;
  let seekStartedAt = 0;
  let announcedGame = null;
  let announcedSide = null;
  let announcedEnd = null;

  // Lichess games run over the page's own socket. Its board ignores
  // synthetic clicks and its move list uses randomized tag names, so moves
  // are read from and sent over that socket instead of the DOM.
  const isLichess = /lichess\.org$/i.test(location.hostname);

  const lichessGameId = () => {
    if (!isLichess || !document.querySelector('main.round')) return null;
    const m = location.pathname.match(/^\/(?:game\/)?([a-zA-Z0-9]{8})/);
    return m ? m[1] : null;
  };

  const live = {
    sock: null,
    ack: 0,
    queue: [],
    gameId: null,
    sans: [],
    // ply -> san / uci from socket move messages. The export lags ongoing
    // games by a few moves, so these are the only source for the newest plies.
    byPly: {},
    uciByPly: {},
    fen: null,
    fenPly: 0,
    pending: null,
    side: null,
    ended: null,
    syncing: false,
    dirty: false,
    synced: false,
    mismatchSince: 0,
    lastResyncAt: 0,
  };

  // Export moves fill in history; socket moves past them are kept. The
  // export never takes back a ply we already saw on the socket.
  const mergeLive = (exported) => {
    const base = exported ? exported.slice() : live.sans.slice();
    let conflict = false;
    if (exported) {
      for (let i = 0; i < Math.min(exported.length, live.sans.length); i++) {
        if (exported[i] !== live.sans[i]) {
          conflict = true;
          break;
        }
      }
    }
    if (conflict) {
      // A takeback or a fresh game: forget socket plies past the export.
      Object.keys(live.byPly).forEach((p) => {
        if (+p > base.length) {
          delete live.byPly[p];
          delete live.uciByPly[p];
        }
      });
    }
    let p = base.length + 1;
    while (live.byPly[p]) {
      base.push(live.byPly[p]);
      p += 1;
    }
    if (!conflict && live.sans.length > base.length) return live.sans.slice();
    return base;
  };

  // Castling rights guessed from where kings and rooks stand.
  const castlingFrom = (placement) => {
    const rows = String(placement).split('/');
    if (rows.length !== 8) return '-';
    const expand = (r) => r.replace(/\d/g, (n) => '.'.repeat(+n));
    const r8 = expand(rows[0]);
    const r1 = expand(rows[7]);
    let c = '';
    if (r1[4] === 'K' && r1[7] === 'R') c += 'K';
    if (r1[4] === 'K' && r1[0] === 'R') c += 'Q';
    if (r8[4] === 'k' && r8[7] === 'r') c += 'k';
    if (r8[4] === 'k' && r8[0] === 'r') c += 'q';
    return c || '-';
  };

  // Full FEN for the newest socket position, only when the move list
  // hasn't caught up to it yet.
  const liveFen = () => {
    if (!live.fen || live.fenPly <= live.sans.length) return null;
    const placement = String(live.fen).split(' ')[0];
    const turn = live.fenPly % 2 === 1 ? 'b' : 'w';
    return `${placement} ${turn} ${castlingFrom(placement)} - 0 ${Math.floor(live.fenPly / 2) + 1}`;
  };

  const knownPly = () => Math.max(live.sans.length, live.fenPly);

  const myLichessId = () =>
    text(document.querySelector('#user_tag')).split('\n')[0].trim().toLowerCase();

  const endText = (winner, status) => {
    const name = String((status && status.name) || status || '');
    if (name === 'aborted' || name === 'noStart') return 'Game aborted';
    if (!winner) {
      return name === 'stalemate' ? 'Draw by stalemate' : 'Draw';
    }
    const w = winner === 'white' ? 'White' : 'Black';
    const how = {
      mate: 'by checkmate',
      resign: 'by resignation',
      outoftime: 'on time',
      timeout: 'by abandonment',
      cheat: 'by forfeit',
      variantEnd: 'by variant rule',
    }[name];
    return how ? `${w} wins ${how}` : `${w} wins`;
  };

  const sendLive = (msg) => {
    const raw = JSON.stringify(msg);
    if (live.sock && live.sock.readyState === 1) {
      live.sock.send(raw);
    } else {
      live.queue.push(raw);
    }
  };

  const onLiveMessage = (e) => {
    if (typeof e.data !== 'string' || e.data[0] !== '{') return;
    let m;
    try {
      m = JSON.parse(e.data);
    } catch (_) {
      return;
    }
    if (m.t === 'b' && Array.isArray(m.d)) {
      m.d.forEach((d) => onLiveMessage({ data: JSON.stringify(d) }));
      return;
    }
    if (m.t === 'move' && m.d && m.d.san) {
      const ply = +m.d.ply;
      if (ply > 0) {
        live.byPly[ply] = m.d.san;
        if (m.d.uci) live.uciByPly[ply] = m.d.uci;
        if (m.d.fen && ply >= live.fenPly) {
          live.fen = m.d.fen;
          live.fenPly = ply;
        }
        if (live.pending && ply >= live.pending.ply) live.pending = null;
      }
      if (live.syncing) {
        live.dirty = true;
      } else {
        live.sans = mergeLive(null);
        if (ply > live.sans.length) resyncLive();
      }
    } else if (m.t === 'endData' && m.d) {
      live.ended = endText(m.d.winner, m.d.status);
    }
  };

  const adoptSocket = (ws) => {
    ws.__chessdex = true;
    live.sock = ws;
    ws.addEventListener('message', onLiveMessage);
    const pending = live.queue.splice(0);
    setTimeout(() => pending.forEach((raw) => ws.send(raw)), 0);
    // Moves made before we held the socket only show up in the export.
    resyncLive();
  };

  // The page pings every few seconds, which hands us its game socket
  // (and any socket it reconnects with).
  const hookSocket = () => {
    const P = window.WebSocket && WebSocket.prototype;
    if (!P || P.__chessdexHooked) return;
    P.__chessdexHooked = true;
    const send = P.send;
    P.send = function (data) {
      if (!this.__chessdex && /\/play\//.test(this.url || '')) adoptSocket(this);
      return send.call(this, data);
    };
  };

  async function resyncLive() {
    const id = live.gameId;
    if (!id || live.syncing) return;
    live.syncing = true;
    live.dirty = false;
    try {
      const r = await fetch(`/game/export/${id}?moves=true&clocks=false&evals=false&opening=false`, {
        headers: { Accept: 'application/json' },
      });
      const j = await r.json();
      if (live.gameId !== id) return;
      live.sans = mergeLive(String(j.moves || '').split(' ').filter(Boolean));
      live.synced = true;
      live.lastResyncAt = Date.now();
      // Force the next tick to re-post moves even if the list looks the same.
      lastMovesAt = 0;
      lastMovesKey = '';
      // The player's color comes from the game, not the board on screen:
      // the site's board can be flipped by preference or by hand.
      const me = myLichessId();
      const idOf = (p) => (p && p.user && (p.user.id || String(p.user.name || '').toLowerCase())) || '';
      if (me && j.players) {
        if (idOf(j.players.white) === me) live.side = 'white';
        else if (idOf(j.players.black) === me) live.side = 'black';
      }
      if (j.status && !['created', 'started'].includes(j.status)) {
        live.ended = live.ended || endText(j.winner, j.status);
      }
    } catch (e) {
      post({ type: 'error', code: 'resync_failed', message: String(e) });
    } finally {
      live.syncing = false;
    }
    if (live.dirty) resyncLive();
  }

  // Color comes from the game export / player id — never from board
  // orientation (players can flip the board in account settings).
  const lichessSide = () => live.side || null;

  if (isLichess) hookSocket();

  // Chess.com games run on the <wc-chess-board> element, whose `game`
  // object knows the moves, the player's color and the result regardless
  // of how the board is drawn, and accepts moves.
  const isChessCom = /chess\.com$/i.test(location.hostname);
  const cc = { session: 0, ended: false, pending: null };

  const ccGame = () => {
    const b = document.querySelector('wc-chess-board');
    return (b && b.game) || null;
  };

  const ccUser = () => {
    const u = window.context && window.context.user;
    return u && u.id && !u.isGuest ? u : null;
  };

  const ccGameKey = () => {
    if (!isChessCom) return null;
    const g = ccGame();
    if (!g) return null;
    const m = location.pathname.match(/\/game\/(?:live\/|daily\/)?(\d+)/);
    if (m) return m[1];
    // Pages like /play/computer keep their URL; a visible Resign button
    // means a game is running there.
    if (qsa(selectors.resignButton).some(isVisible)) return `${location.pathname}#${cc.session}`;
    return null;
  };

  // Keeps the key through the end of a game (the Resign button goes away)
  // and starts a new one when the page sets up another game.
  const ccTrack = () => {
    const g = ccGame();
    if (!isChessCom || !g) return null;
    const over = !!(g.isGameOver && g.isGameOver());
    if (cc.key && cc.ended && !over) {
      cc.session += 1;
      cc.key = null;
    }
    cc.ended = over;
    const key = ccGameKey();
    if (key && key !== cc.key && !over) cc.key = key;
    return cc.key || null;
  };

  const ccSide = () => {
    const g = ccGame();
    const as = g && g.getPlayingAs ? g.getPlayingAs() : 0;
    return as === 1 ? 'white' : as === 2 ? 'black' : null;
  };

  const ccResult = () => {
    const g = ccGame();
    if (!g || !g.isGameOver || !g.isGameOver()) return null;
    const header = text(document.querySelector('.game-over-modal-header-header, .game-over-header-component'));
    if (/abort/i.test(header)) return 'Game aborted';
    const r = g.getResult ? g.getResult() : '';
    if (r === '1-0') return 'White wins';
    if (r === '0-1') return 'Black wins';
    if (/1\/2/.test(r)) return 'Draw';
    return header || 'Game over';
  };

  // Live games tag clocks by color; bot games mark Black's clock "dark".
  const ccClocks = () => {
    const pick = (sel) => {
      const el = document.querySelector(sel);
      return el ? text(el.querySelector('.clock-time-monospace') || el) : '';
    };
    let white = pick('.clock-component.clock-white, .clock-white');
    let black = pick('.clock-component.clock-black, .clock-black');
    if (!white && !black) {
      document.querySelectorAll('.player-row-component .move-time-time').forEach((el) => {
        const t = text(el.querySelector('.move-time-content') || el);
        if (el.classList.contains('move-time-dark')) black = t;
        else white = t;
      });
    }
    return { white, black };
  };

  const markSeeking = () => {
    seeking = true;
    seekStartedAt = Date.now();
    post({ type: 'searching' });
  };

  window.chessdex = {
    setSelectors(s) {
      selectors = s || {};
      post({ type: 'ready', url: location.href });
    },

    /**
     * Fills and submits the site's login form. Returns { status }:
     * logged_in | challenge (a bot check the player has to pass) | waiting
     * (the site is still checking the device) | missing (form not rendered
     * yet) | step (username accepted, password comes next) | filled
     * (submitted).
     */
    fillLogin(username, password) {
      if (this.isLoggedIn()) return { status: 'logged_in' };
      if (isChallenge()) return { status: 'challenge' };

      const p =
        qsa(selectors.passwordInput).find(isRealField) ||
        Array.from(document.querySelectorAll('input[type="password"]')).find(isRealField) ||
        null;
      let u = qsa(selectors.usernameInput).find(isRealField) || null;
      if (!u) {
        const scope = (p && p.form) || document;
        u =
          Array.from(scope.querySelectorAll('input[autocomplete="username"], input[autocomplete="email"], input[type="email"]')).find(isRealField) ||
          null;
      }
      if (!u && !p) return { status: 'missing' };
      if (u && u.value !== username) setValue(u, username);
      if (!p) {
        return { status: submitForm(u) ? 'step' : 'waiting' };
      }
      if (p.value !== password) setValue(p, password);
      if (formCheckPending(p.form)) return { status: 'challenge' };
      return { status: submitForm(p) ? 'filled' : 'waiting' };
    },

    /** Error text the site shows next to the login form, if any. */
    loginError() {
      const el = Array.from(document.querySelectorAll('[role="alert"], .error, .form-error, .authentication-error, .login-error, .cc-alert-error'))
        .find((e) => isVisible(e) && text(e).length > 3);
      return el ? text(el).slice(0, 200) : null;
    },

    isLoggedIn() {
      // Lichess shows its settings menu to everyone; only a signed-in
      // player gets the #user_tag button in the header.
      if (/lichess\.org$/i.test(location.hostname)) {
        return !!document.querySelector('#user_tag');
      }
      if (isChessCom) {
        if (/\/(login|register|signup)/.test(location.pathname)) return false;
        if (window.context && window.context.user) return !!ccUser();
        return !!document.querySelector('a[href*="/logout"], [data-user-id], .home-username-link, .sidebar-link[href*="/member/"]');
      }
      return !!(qs(selectors.userMenu) || qs(selectors.profileUsername));
    },

    readProfile() {
      let username =
        (ccUser() && ccUser().username) ||
        text(qs(selectors.profileUsername) || qs(selectors.userMenu)) ||
        text(document.querySelector('#user_tag')) ||
        text(document.querySelector('.user-link.ulpt')) ||
        text(document.querySelector('h1 .user-link, h1.user-link, .box .user-link'));

      // URL fallback: /@/username
      if (!username) {
        const m = location.pathname.match(/\/@\/([^/]+)/);
        if (m) username = decodeURIComponent(m[1]);
      }
      if (username) {
        username = username.split('\n')[0].trim().replace(/\s+\d{3,4}\??$/, '').trim();
      }

      const ratings = { blitz: null, bullet: null, rapid: null, classical: null };

      const absorb = (perf, raw) => {
        if (!perf || raw == null) return;
        const cleaned = String(raw).replace(/[^\d]/g, '');
        if (cleaned.length < 3 || cleaned.length > 4) return;
        const n = parseInt(cleaned, 10);
        if (n >= 600 && n <= 3500) ratings[perf] = n;
      };

      // Profile page: links like /@/user/perf/blitz with <rating>1840</rating>
      document.querySelectorAll('a[href*="/perf/"]').forEach((a) => {
        const href = a.getAttribute('href') || '';
        const perfMatch = href.match(/perf\/([a-z]+)/i);
        if (!perfMatch) return;
        const perf = perfMatch[1].toLowerCase();
        const ratingEl =
          a.querySelector('rating') ||
          a.querySelector('.rating') ||
          a.querySelector('strong') ||
          a;
        const body = text(ratingEl);
        // First number in the rating block (ignore game counts later in text)
        const m = body.match(/(\d{3,4})\??/);
        if (m) absorb(perf, m[1]);
      });

      // Sidebar / sub-ratings blocks
      document.querySelectorAll('.sub-ratings a, .side .sub-ratings a, section.sub-ratings a').forEach((a) => {
        const href = a.getAttribute('href') || '';
        const label = text(a.querySelector('h3, .perf, .name')) || text(a);
        const perf =
          ((href.match(/perf\/([a-z]+)/i) || [])[1] ||
            (label.match(/(bullet|blitz|rapid|classical)/i) || [])[1] ||
            '').toLowerCase();
        if (!perf) return;
        const ratingEl = a.querySelector('rating, .rating, strong');
        const m = text(ratingEl || a).match(/(\d{3,4})\??/);
        if (m) absorb(perf, m[1]);
      });

      // Generic heading + following rating pattern on profile
      document.querySelectorAll('h3, .stats h2, .perf').forEach((h) => {
        const label = text(h).toLowerCase();
        const perf = (label.match(/(bullet|blitz|rapid|classical)/) || [])[1];
        if (!perf) return;
        const sibling = h.parentElement ? text(h.parentElement) : text(h);
        const m = sibling.match(/(\d{3,4})\??/);
        if (m && ratings[perf] == null) absorb(perf, m[1]);
      });

      let rating = ratings.blitz || ratings.rapid || ratings.bullet || ratings.classical;
      if (rating == null) {
        const ratingText = text(qs(selectors.ratingBlitz) || qs(selectors.ratingRapid));
        const ratingMatch = ratingText && ratingText.match(/(\d{3,4})/);
        rating = ratingMatch ? parseInt(ratingMatch[1], 10) : null;
      }

      return {
        username: username || null,
        rating,
        ratings,
        rawRating: rating != null ? String(rating) : null,
      };
    },

    /**
     * Start matchmaking. For Lichess, prefer pool buttons `div.lpool[data-id="3+0"]`
     * or hash navigation `#pool/3+0`.
     */
    startSeek(opts) {
      const id = extractTcId(opts && (opts.id || opts.label));
      const minutes = opts && opts.minutes;
      const increment = opts && opts.increment;
      const tcId =
        id && id.includes('+')
          ? id
          : minutes != null && increment != null
            ? `${minutes}+${increment}`
            : id;

      if (/lichess\.org/i.test(location.hostname) && !this.isLoggedIn()) {
        post({
          type: 'error',
          code: 'not_logged_in',
          message: 'Lichess WebView session is not logged in. Sign in again.',
        });
        return { ok: false, via: null, id: tcId };
      }

      // 1) Exact Lichess pool button
      let pool = document.querySelector(`div.lpool[data-id="${tcId}"]`);
      if (!pool) {
        // Any lpool whose clock text matches
        const pools = Array.from(document.querySelectorAll('div.lpool[data-id]'));
        pool = pools.find((el) => {
          const dataId = el.getAttribute('data-id') || '';
          if (dataId === tcId) return true;
          const clock = text(el.querySelector('.clock')) || text(el);
          return extractTcId(clock) === tcId || normalizeTc(clock) === normalizeTc(tcId);
        });
      }
      if (pool) {
        // Clicking an active pool leaves it.
        if (!pool.classList.contains('active')) pool.click();
        markSeeking();
        return { ok: true, via: 'lpool', id: tcId };
      }

      // 2) Lichess hash deep-link (handled by lobby ctrl on load / hash)
      if (/lichess\.org/i.test(location.hostname)) {
        const target = `/#pool/${tcId}`;
        if (location.pathname === '/' || location.pathname === '') {
          location.hash = `pool/${tcId}`;
          // Trigger hash handler if already on lobby
          window.dispatchEvent(new HashChangeEvent('hashchange'));
          // Also try clicking after a short delay if pools render late
          setTimeout(() => {
            const el = document.querySelector(`div.lpool[data-id="${tcId}"]`);
            if (el && !el.classList.contains('active')) el.click();
          }, 400);
          markSeeking();
          return { ok: true, via: 'hash', id: tcId };
        }
        location.href = target;
        markSeeking();
        return { ok: true, via: 'navigate_hash', id: tcId };
      }

      // 3) Generic time-control button scan
      return this.clickTimeControl(tcId);
    },

    clickTimeControl(label) {
      const want = extractTcId(label);
      const buttons = qsa(selectors.timeControlButtons)
        .concat(qsa(selectors.quickPairButtons))
        .concat(Array.from(document.querySelectorAll('div.lpool, button, a, [role="button"]')));

      const seen = new Set();
      for (const b of buttons) {
        if (seen.has(b)) continue;
        seen.add(b);
        const dataId = b.getAttribute && (b.getAttribute('data-id') || b.getAttribute('data-time') || '');
        const t = extractTcId(text(b));
        const clock = extractTcId(text(b.querySelector && b.querySelector('.clock')));
        if (dataId === want || t === want || clock === want || normalizeTc(text(b)).includes(normalizeTc(want))) {
          b.click();
          markSeeking();
          return { ok: true, via: 'generic', id: want };
        }
      }
      post({
        type: 'error',
        code: 'time_control_missing',
        message: 'Time control button not found: ' + label + ' (tried ' + want + ')',
      });
      return { ok: false, via: null, id: want };
    },

    /**
     * Chess.com seek: pick the time control in the New Game panel (opening
     * its menu if needed), then press Start Game. Resolves to { ok, id }.
     */
    async ccSeek(tcId) {
      const wait = (ms) => new Promise((r) => setTimeout(r, ms));
      const [m, inc] = String(tcId).split('+');
      const label = Number(inc || 0) === 0 ? `${m} min` : `${m} + ${inc}`;
      const byText = (re) =>
        Array.from(document.querySelectorAll('button')).find((b) => isVisible(b) && re.test(text(b)));
      const exact = new RegExp(`^${label.replace(/[+]/g, '\\+')}$`);
      let tc = byText(exact);
      if (!tc) {
        const menu = byText(/\((Bullet|Blitz|Rapid|Daily|Classical)\)$/);
        if (menu) menu.click();
        await wait(500);
        tc = byText(exact);
      }
      if (!tc) {
        const more = byText(/^More Time Controls$/i);
        if (more) more.click();
        await wait(500);
        tc = byText(exact);
      }
      if (!tc) return { ok: false, id: tcId, reason: `no button ${label}` };
      tc.click();
      await wait(300);
      const start = byText(/^(Start Game|Play)$/);
      if (!start) return { ok: false, id: tcId, reason: 'no Start Game button' };
      start.click();
      markSeeking();
      return { ok: true, id: tcId };
    },

    cancelSeek() {
      if (isChessCom) {
        const btn =
          qsa(selectors.cancelSeek).find(isVisible) ||
          Array.from(document.querySelectorAll('button')).find((b) => isVisible(b) && /^cancel$/i.test(text(b)));
        if (btn) btn.click();
        seeking = false;
        post({ type: 'seek_cancelled' });
        return !!btn;
      }
      const active = document.querySelector('div.lpool.active');
      if (active) {
        active.click(); // toggle leave pool
        seeking = false;
        post({ type: 'seek_cancelled' });
        return true;
      }
      const btn = qs(selectors.cancelSeek);
      if (btn) btn.click();
      seeking = false;
      post({ type: 'seek_cancelled' });
      return !!btn;
    },

    playUci(uci) {
      if (!uci || uci.length < 4) return false;
      if (lichessGameId()) {
        live.ack += 1;
        sendLive({ t: 'move', d: { u: uci, b: 0, a: live.ack } });
        // Confirmed when the socket echoes this ply; retried from tick().
        live.pending = { uci, ply: knownPly() + 1, at: Date.now(), tries: 1 };
        return true;
      }
      if (ccGameKey()) {
        try {
          const move = { from: uci.slice(0, 2), to: uci.slice(2, 4), userGenerated: true, animate: false };
          if (uci.length > 4) move.promotion = uci[4];
          const g = ccGame();
          const before = g.getHistorySANs ? g.getHistorySANs().length : 0;
          g.move(move);
          cc.pending = { before, at: Date.now() };
          return true;
        } catch (e) {
          post({ type: 'error', code: 'move_failed', message: String(e) });
          return false;
        }
      }
      const from = uci.slice(0, 2);
      const to = uci.slice(2, 4);
      const promo = uci.length > 4 ? uci[4] : null;
      const board = qs(selectors.gameBoard) || document.querySelector('cg-board, .cg-wrap');
      if (!board) {
        post({ type: 'error', code: 'board_missing', message: 'Board not found' });
        return false;
      }

      const clickSquare = (key) => {
        const pieces = qsa(selectors.pieceNodes).concat(Array.from(document.querySelectorAll('cg-board piece, .piece')));
        for (const piece of pieces) {
          const cgKey = piece.getAttribute('cgKey') || piece.dataset.key || piece.dataset.square;
          if (cgKey === key) {
            piece.dispatchEvent(new MouseEvent('mousedown', { bubbles: true }));
            piece.dispatchEvent(new MouseEvent('mouseup', { bubbles: true }));
            piece.click();
            return true;
          }
        }
        for (const piece of pieces) {
          const cls = piece.className || '';
          const m = String(cls).match(/square-(\d{2})/);
          if (m) {
            const n = parseInt(m[1], 10);
            const file = String.fromCharCode('a'.charCodeAt(0) + (Math.floor(n / 10) - 1));
            const rank = String(n % 10);
            if (file + rank === key) {
              piece.click();
              return true;
            }
          }
        }
        const rect = board.getBoundingClientRect();
        const file = key.charCodeAt(0) - 'a'.charCodeAt(0);
        const rank = parseInt(key[1], 10) - 1;
        const orientedBlack = !!(board.closest && board.closest('.orientation-black'));
        const fx = orientedBlack ? 7 - file : file;
        const fy = orientedBlack ? rank : 7 - rank;
        const x = rect.left + ((fx + 0.5) / 8) * rect.width;
        const y = rect.top + ((fy + 0.5) / 8) * rect.height;
        const target = document.elementFromPoint(x, y) || board;
        ['pointerdown', 'mousedown', 'pointerup', 'mouseup', 'click'].forEach((type) => {
          target.dispatchEvent(new MouseEvent(type, { bubbles: true, clientX: x, clientY: y, buttons: 1 }));
        });
        return true;
      };

      clickSquare(from);
      setTimeout(() => {
        clickSquare(to);
        if (promo) {
          setTimeout(() => {
            const promoSel =
              `.promotion piece.${promo === 'q' ? 'queen' : promo === 'r' ? 'rook' : promo === 'b' ? 'bishop' : 'knight'}, [data-cy="promotion-${promo}"]`;
            const el = qs(promoSel);
            if (el) el.click();
          }, 80);
        }
      }, 60);
      return true;
    },

    resign() {
      const btn = qsa(selectors.resignButton).find(isVisible) || qs(selectors.resignButton);
      if (btn) {
        btn.click();
        // Both sites ask to confirm with a second button.
        setTimeout(() => {
          const yes = qsa(selectors.resignConfirm).find(isVisible);
          if (yes) yes.click();
        }, 250);
        return true;
      }
      if (lichessGameId()) {
        sendLive({ t: 'resign' });
        return true;
      }
      return false;
    },

    offerDraw() {
      if (lichessGameId()) {
        sendLive({ t: 'draw-yes' });
        return true;
      }
      const btn = qs(selectors.drawButton);
      if (btn) btn.click();
      return !!btn;
    },

    /** Ratings from the site's public API (resolves to a profile or null). */
    async fetchProfile() {
      if (isChessCom) {
        const u = ccUser();
        if (!u) return null;
        const r = await fetch(`https://api.chess.com/pub/player/${encodeURIComponent(u.username.toLowerCase())}/stats`);
        const j = await r.json();
        const ratings = {};
        for (const perf of ['bullet', 'blitz', 'rapid']) {
          const p = j[`chess_${perf}`];
          if (p && p.last && typeof p.last.rating === 'number') ratings[perf] = p.last.rating;
        }
        return {
          username: u.username,
          rating: ratings.blitz || ratings.rapid || ratings.bullet || null,
          ratings,
        };
      }
      const username = text(document.querySelector('#user_tag')).split('\n')[0].trim();
      if (!username) return null;
      const r = await fetch(`/api/user/${encodeURIComponent(username)}`, {
        headers: { Accept: 'application/json' },
      });
      const j = await r.json();
      const ratings = {};
      for (const perf of ['bullet', 'blitz', 'rapid', 'classical']) {
        const p = j.perfs && j.perfs[perf];
        if (p && typeof p.rating === 'number') ratings[perf] = p.rating;
      }
      return {
        username: j.username || username,
        rating: ratings.blitz || ratings.rapid || ratings.bullet || ratings.classical || null,
        ratings,
      };
    },

    scrapeState() {
      const liId = lichessGameId();
      const ccKey = liId ? null : ccTrack();
      const gameId = liId || ccKey;
      const moves = liId
        ? live.sans.slice()
        : ccKey
          ? ccGame().getHistorySANs().map(String)
          : qsa(selectors.moveListItems).map(text).filter(Boolean);
      // Collapse DOM whitespace so "0\n:\n00" becomes "0:00".
      const normClock = (s) => String(s || '').replace(/\s+/g, '');
      const ccClock = ccKey ? ccClocks() : null;
      const whiteClock = normClock(ccClock ? ccClock.white : text(qs(selectors.clockWhite)));
      const blackClock = normClock(ccClock ? ccClock.black : text(qs(selectors.clockBlack)));
      const boardPresent = !!(qs(selectors.gameBoard) || document.querySelector('cg-board'));
      const roundApp = !!document.querySelector('.round__app, .round');
      const gameOver = liId ? live.ended : ccKey ? ccResult() : text(qs(selectors.gameOver));
      let fen = null;
      try {
        if (ccKey) fen = String(ccGame().getFEN() || '') || null;
        else if (liId) fen = liveFen();
      } catch (_) {}
      const profile = this.readProfile();
      const poolActive = !!document.querySelector('div.lpool.active');
      return {
        url: location.href,
        gameId,
        side: liId ? lichessSide() : ccKey ? ccSide() : null,
        loggedIn: this.isLoggedIn(),
        profile,
        moves,
        fen,
        whiteClock,
        blackClock,
        boardPresent,
        roundApp,
        poolActive,
        gameOver: gameOver || null,
        seeking,
        isGame: isGameUrl(location.href),
      };
    },
  };

  const tick = () => {
    try {
      muteSite();
      const state = window.chessdex.scrapeState();
      const ratingsKey = state.profile && state.profile.ratings
        ? Object.keys(state.profile.ratings)
            .filter((k) => state.profile.ratings[k] != null)
            .map((k) => `${k}:${state.profile.ratings[k]}`)
            .sort()
            .join(',')
        : '';
      const authKey = `${state.loggedIn}|${state.profile && state.profile.username}|${state.profile && state.profile.rating}|${ratingsKey}`;
      if (authKey !== lastAuthKey) {
        lastAuthKey = authKey;
        post({ type: 'auth', loggedIn: state.loggedIn, profile: state.profile });
      }

      // A Lichess pairing reloads into the game page, so announce each game
      // once from wherever the bridge finds it.
      if (state.gameId && state.gameId !== announcedGame) {
        announcedGame = state.gameId;
        announcedSide = null;
        announcedEnd = null;
        seeking = false;
        if (isLichess) {
          live.gameId = state.gameId;
          live.sans = [];
          live.byPly = {};
          live.uciByPly = {};
          live.fen = null;
          live.fenPly = 0;
          live.pending = null;
          live.side = null;
          live.synced = false;
          live.ended = null;
        }
        post({ type: 'match_found', url: state.url, gameId: state.gameId });
        if (isLichess) resyncLive();
      }
      if (state.side && state.side !== announcedSide) {
        announcedSide = state.side;
        post({ type: 'side', white: state.side === 'white' });
      }

      // The running clock shows whose turn it really is. If our move list
      // disagrees, a move slipped past: fetch the game again.
      if (isLichess && state.gameId && !live.ended && !live.syncing) {
        const running = document.querySelector('main.round .rclock.running');
        const runningWhite = running && running.classList.contains('rclock-white');
        const listWhite = knownPly() % 2 === 0;
        if (running && runningWhite !== listWhite) {
          if (!live.mismatchSince) live.mismatchSince = Date.now();
          else if (Date.now() - live.mismatchSince > 1000) {
            live.mismatchSince = 0;
            resyncLive();
          }
        } else {
          live.mismatchSince = 0;
        }
        // Periodic export to fill history; merging never drops newer plies.
        if (Date.now() - (live.lastResyncAt || 0) > 5000) {
          resyncLive();
        }
      }

      // Chess.com: the board's own history must grow with the sent move.
      if (isChessCom && cc.pending) {
        const g = ccGame();
        const len = g && g.getHistorySANs ? g.getHistorySANs().length : 0;
        if (len > cc.pending.before) {
          cc.pending = null;
        } else if (Date.now() - cc.pending.at > 3000) {
          cc.pending = null;
          post({
            type: 'error',
            code: 'move_unconfirmed',
            message: 'Chess.com did not take that move. Try it again.',
          });
        }
      }

      // A sent move the socket hasn't echoed: resend, then give up loudly.
      const pend = isLichess ? live.pending : null;
      if (pend && Date.now() - pend.at > 1500) {
        if (knownPly() >= pend.ply) {
          live.pending = null;
        } else if (pend.tries < 3) {
          live.ack += 1;
          sendLive({ t: 'move', d: { u: pend.uci, b: 0, a: live.ack } });
          pend.tries += 1;
          pend.at = Date.now();
        } else {
          live.pending = null;
          post({
            type: 'error',
            code: 'move_unconfirmed',
            message: 'Lichess did not take that move. Try it again.',
          });
        }
      }

      if (state.url !== lastUrl) {
        lastUrl = state.url;
        post({ type: 'url', url: state.url });
        if (!isLichess && !isChessCom && (state.isGame || state.roundApp)) {
          seeking = false;
          post({ type: 'match_found', url: state.url });
        }
      }

      // Regular sync (not only on change): re-post the site position every
      // 1.5s so a missed socket/DOM event cannot leave the app behind.
      const movesKey = `${state.moves.join('|')}#${state.fen || ''}`;
      const inGame = !!(
        state.gameId &&
        (state.boardPresent || state.roundApp || state.isGame || state.moves.length > 0 || state.fen)
      );
      const repeat = movesKey === lastMovesKey;
      if (inGame && (!repeat || Date.now() - lastMovesAt > 1500)) {
        lastMovesKey = movesKey;
        lastMovesAt = Date.now();
        seeking = false;
        post({ type: 'moves', moves: state.moves, fen: state.fen, url: state.url, repeat });
      }

      const clocksKey = `${state.whiteClock}|${state.blackClock}`;
      if (clocksKey !== lastClocksKey) {
        lastClocksKey = clocksKey;
        post({ type: 'clocks', white: state.whiteClock, black: state.blackClock });
      }

      // Match found: game URL / round UI / board while seeking
      if (!isLichess && !isChessCom && seeking && (state.isGame || state.roundApp || (state.boardPresent && !state.poolActive && Date.now() - seekStartedAt > 800))) {
        seeking = false;
        post({ type: 'match_found', url: state.url });
      }

      if (state.gameOver && state.gameOver !== announcedEnd) {
        announcedEnd = state.gameOver;
        post({ type: 'game_over', result: state.gameOver });
      }
    } catch (e) {
      post({ type: 'error', code: 'scrape_failed', message: String(e) });
    }
  };

  setInterval(tick, 350);

  const obs = new MutationObserver(() => tick());
  const startObs = () => {
    if (document.body) obs.observe(document.body, { childList: true, subtree: true, characterData: true });
  };
  if (document.body) startObs();
  else document.addEventListener('DOMContentLoaded', startObs);

  post({ type: 'bridge_loaded', url: location.href });
})();
