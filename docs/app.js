/* Frogo URL Ads iOS Docs — Zero-dependency client-side interactivity */
(() => {
  'use strict';

  // 1. Two-state dark/light color-scheme toggle (matches modern-web-guidance)
  const metaScheme = document.querySelector('meta[name="color-scheme"]');
  const themeToggle = document.getElementById('theme-toggle');
  const systemDarkQuery = window.matchMedia('(prefers-color-scheme: dark)');

  function getSystemScheme() {
    return systemDarkQuery.matches ? 'dark' : 'light';
  }

  function applyStoredScheme(value) {
    if (!metaScheme) return;
    metaScheme.content = value === 'light' || value === 'dark' ? value : 'light dark';
  }

  if (themeToggle && metaScheme) {
    themeToggle.addEventListener('click', () => {
      const current =
        metaScheme.content === 'light' || metaScheme.content === 'dark'
          ? metaScheme.content
          : getSystemScheme();
      const target = current === 'dark' ? 'light' : 'dark';
      const system = getSystemScheme();

      try {
        if (target === system) {
          localStorage.removeItem('color-scheme');
          applyStoredScheme('light dark');
        } else {
          localStorage.setItem('color-scheme', target);
          applyStoredScheme(target);
        }
      } catch {
        applyStoredScheme(target === system ? 'light dark' : target);
      }
    });

    window.addEventListener('storage', (event) => {
      if (event.key === 'color-scheme') {
        applyStoredScheme(event.newValue);
      }
    });
  }

  // 2. Scrollspy (scroll-target-group + IntersectionObserver fallback + aria-current)
  const tocLinks = Array.from(document.querySelectorAll('.toc-nav a[href^="#"]'));
  const sections = Array.from(document.querySelectorAll('main section[id]'));

  function setActiveLink(id) {
    tocLinks.forEach((link) => {
      const active = link.getAttribute('href') === `#${id}`;
      link.classList.toggle('target-current', active);
      link.setAttribute('aria-current', active ? 'true' : 'false');
    });
  }

  if (CSS.supports('scroll-target-group: auto')) {
    const syncAriaCurrent = () => {
      const current = document.querySelector('.sidebar .toc-nav a:target-current');
      if (!current) return;
      const href = current.getAttribute('href');
      if (href && href.startsWith('#')) {
        setActiveLink(href.slice(1));
      }
    };
    syncAriaCurrent();
    document.addEventListener('scrollend', syncAriaCurrent);
  } else if ('IntersectionObserver' in window && sections.length > 0) {
    const observer = new IntersectionObserver(
      (entries) => {
        const visible = entries.filter((entry) => entry.isIntersecting);
        if (visible.length === 0) return;
        visible.sort((a, b) => a.boundingClientRect.top - b.boundingClientRect.top);
        setActiveLink(visible[0].target.id);
      },
      { rootMargin: '-20% 0px -65% 0px', threshold: 0 }
    );
    sections.forEach((section) => observer.observe(section));
  }

  // 3. Mobile Navigation Drawer (<dialog> + scroll-snap + fallbacks)
  const drawer = document.getElementById('nav-drawer');
  const openDrawerBtn = document.getElementById('drawer-open');
  const closeDrawerBtn = document.getElementById('drawer-close');

  if (drawer && openDrawerBtn && closeDrawerBtn) {
    const scroller = drawer.querySelector('.Drawer-scroller');
    const sheet = drawer.querySelector('.Drawer-sheet');

    if (scroller && sheet) {
      if (!CSS.supports('animation-timeline: scroll()')) {
        scroller.addEventListener('scroll', () => {
          const width = sheet.offsetWidth || 1;
          const ratio = Math.max(0, Math.min(1, 1 - scroller.scrollLeft / width));
          drawer.style.setProperty('--drawer-backdrop', String(ratio));
        });
      }

      async function openDrawer() {
        drawer.showModal();
        if (!CSS.supports('scroll-initial-target', 'nearest')) {
          scroller.scrollTo({ left: scroller.offsetWidth, behavior: 'instant' });
          await new Promise((resolve) =>
            requestAnimationFrame(() => requestAnimationFrame(resolve))
          );
        }
        scroller.scrollTo({ left: 0, behavior: 'auto' });
      }

      function closeDrawer() {
        scroller.scrollTo({ left: scroller.offsetWidth, behavior: 'auto' });
      }

      if ('IntersectionObserver' in window) {
        const visibleThreshold = Math.max(0.001, 1 / Math.max(window.innerWidth, 1));
        const drawerObserver = new IntersectionObserver(
          (entries) => {
            const entry = entries[entries.length - 1];
            if (!entry) return;
            if (entry.intersectionRatio < visibleThreshold && drawer.open) {
              drawer.close();
              openDrawerBtn.setAttribute('aria-expanded', 'false');
            }
            if (entry.intersectionRatio === 1 && drawer.open) {
              openDrawerBtn.setAttribute('aria-expanded', 'true');
            }
          },
          { root: drawer, threshold: [visibleThreshold, 1] }
        );
        drawerObserver.observe(sheet);
      }

      openDrawerBtn.addEventListener('click', openDrawer);
      closeDrawerBtn.addEventListener('click', closeDrawer);
      drawer.addEventListener('click', (event) => {
        if (!sheet.contains(event.target)) {
          closeDrawer();
        }
      });
      drawer.addEventListener('cancel', (event) => {
        if (event.cancelable) {
          event.preventDefault();
          closeDrawer();
        }
      });

      drawer.querySelectorAll('a[href^="#"]').forEach((link) => {
        link.addEventListener('click', () => {
          closeDrawer();
        });
      });
    }
  }

  // 4. Sidebar search filter
  document.querySelectorAll('[data-nav-search]').forEach((input) => {
    const scope = input.closest('.sidebar, .Drawer-sheet');
    if (!scope) return;
    const links = Array.from(scope.querySelectorAll('.toc-nav a'));
    const groups = Array.from(scope.querySelectorAll('.nav-group'));
    const emptyMsg = scope.querySelector('.search-empty');

    input.addEventListener('input', () => {
      const query = input.value.trim().toLowerCase();
      let visibleCount = 0;

      links.forEach((link) => {
        const text = (link.textContent || '').toLowerCase();
        const keywords = (link.getAttribute('data-keywords') || '').toLowerCase();
        const matched = !query || text.includes(query) || keywords.includes(query);
        link.classList.toggle('filtered-out', !matched);
        if (matched) visibleCount += 1;
      });

      groups.forEach((group) => {
        const hasVisible = group.querySelector('a:not(.filtered-out)') !== null;
        group.hidden = !hasVisible;
      });

      if (emptyMsg) {
        emptyMsg.classList.toggle('visible', visibleCount === 0);
      }
    });
  });

  // 5. Accessible tabs (keyboard ArrowLeft / ArrowRight / Home / End)
  document.querySelectorAll('[data-tabs]').forEach((tabRoot) => {
    const tabs = Array.from(tabRoot.querySelectorAll('[role="tab"]'));
    const panels = Array.from(tabRoot.querySelectorAll('[role="tabpanel"]'));

    function selectTab(targetTab, focus = false) {
      const targetPanelId = targetTab.getAttribute('aria-controls');
      tabs.forEach((tab) => {
        const isSelected = tab === targetTab;
        tab.setAttribute('aria-selected', isSelected ? 'true' : 'false');
        tab.setAttribute('tabindex', isSelected ? '0' : '-1');
      });
      panels.forEach((panel) => {
        panel.hidden = panel.id !== targetPanelId;
      });
      if (focus) targetTab.focus();
    }

    tabs.forEach((tab, index) => {
      tab.addEventListener('click', () => selectTab(tab));
      tab.addEventListener('keydown', (event) => {
        if (event.key === 'ArrowRight') {
          event.preventDefault();
          selectTab(tabs[(index + 1) % tabs.length], true);
        } else if (event.key === 'ArrowLeft') {
          event.preventDefault();
          selectTab(tabs[(index - 1 + tabs.length) % tabs.length], true);
        } else if (event.key === 'Home') {
          event.preventDefault();
          selectTab(tabs[0], true);
        } else if (event.key === 'End') {
          event.preventDefault();
          selectTab(tabs[tabs.length - 1], true);
        }
      });
    });
  });

  // 6. Copy-to-clipboard code buttons
  document.querySelectorAll('.copy-btn').forEach((btn) => {
    btn.addEventListener('click', async () => {
      const codeEl = btn.closest('.code-block')?.querySelector('pre code');
      if (!codeEl) return;
      const text = codeEl.textContent || '';
      try {
        await navigator.clipboard.writeText(text);
        btn.textContent = 'Copied';
        btn.classList.add('copied');
        setTimeout(() => {
          btn.textContent = 'Copy';
          btn.classList.remove('copied');
        }, 1600);
      } catch {
        btn.textContent = 'Select & Copy';
        setTimeout(() => {
          btn.textContent = 'Copy';
        }, 1600);
      }
    });
  });

  // 7. Interactive URL Sanitizer & Platform Detector (mirrors UrlSanitizer.swift & AffiliatePlatform.swift)
  const sandboxForm = document.getElementById('sanitizer-sandbox');
  if (sandboxForm) {
    const urlInput = document.getElementById('sb-url');
    const allowHttpInput = document.getElementById('sb-allow-http');
    const allowedInput = document.getElementById('sb-allowed');
    const blockedInput = document.getElementById('sb-blocked');
    const useAllDomainsBtn = document.getElementById('sb-use-all');
    const outputEl = document.getElementById('sb-output');

    const MAX_URL_LENGTH = 2048;
    const BLOCKED_EXTENSIONS = [
      '.apk', '.xapk', '.apks', '.aab', '.dex', '.jar',
      '.zip', '.exe', '.msi', '.dmg', '.sh', '.bat',
      '.ipa', '.mobileconfig'
    ];
    const IMAGE_EXTENSIONS = ['.png', '.jpg', '.jpeg', '.webp', '.gif', '.bmp', '.avif'];
    const NO_FETCH_DOMAINS = [
      'youtube.com', 'youtu.be', 'youtube-nocookie.com',
      'tokopedia.com', 'tokopedia.link', 'tiktok.com'
    ];
    const PLATFORM_DOMAINS = {
      SHOPEE: ['s.shopee.co.id', 'shopee.co.id', 'shp.ee', 'shopee.com', 'img.susercontent.com'],
      TIKTOK: ['vt.tiktok.com', 'vm.tiktok.com', 'tiktok.com', 'shop.tiktok.com', 'shop-id.tokopedia.com', 'vt.tokopedia.com', 'tokopedia.com'],
      PLAY_STORE: ['play.google.com', 'play-lh.googleusercontent.com'],
      YOUTUBE: ['youtube.com', 'youtu.be', 'm.youtube.com', 'i.ytimg.com', 'yt3.googleusercontent.com', 'yt3.ggpht.com'],
      TIKTOK_ACCOUNT: ['tiktok.com', 'www.tiktok.com', 'm.tiktok.com', 'tiktokcdn.com'],
      INSTAGRAM: ['instagram.com', 'instagr.am', 'cdninstagram.com', 'fbcdn.net'],
      X: ['x.com', 'twitter.com', 't.co', 'pbs.twimg.com'],
      LYNK_ID: ['lynk.id', 'cdn.lynk.id', 'assets.lynk.id', 'cdn.lynkid.my.id'],
      TOKOPEDIA: ['tokopedia.com', 'tokopedia.link', 'images.tokopedia.net'],
      TIKTOK_PRODUCT: ['tiktok.com', 'shop-id.tokopedia.com', 'vt.tokopedia.com', 'ibyteimg.com']
    };
    const ALL_DOMAINS = Array.from(new Set(Object.values(PLATFORM_DOMAINS).flat())).sort();
    const RESERVED_TOKPED = new Set([
      'about', 'affiliate', 'blog', 'cart', 'careers', 'categories', 'deals', 'discovery', 'feed',
      'find', 'help', 'login', 'now', 'official-store', 'order-list', 'p', 'play', 'privacy', 'promo',
      'register', 'rekomendasi', 's', 'search', 'terms', 'top-up', 'wishlist'
    ]);
    const TOKPED_TABS = new Set(['product', 'review', 'etalase', 'info', 'feed']);

    function normalizeDomain(raw) {
      let cleaned = raw.trim().toLowerCase();
      if (cleaned.startsWith('*.')) cleaned = cleaned.slice(2);
      cleaned = cleaned.replace(/^\.+|\.+$/g, '');
      return cleaned;
    }

    function parseDomainList(raw) {
      return raw
        .split(/[,\s]+/)
        .map(normalizeDomain)
        .filter(Boolean);
    }

    function matchesDomain(host, domain) {
      const h = host.trim().toLowerCase().replace(/\.+$/, '');
      const d = normalizeDomain(domain);
      if (!h || !d) return false;
      return h === d || h.endsWith(`.${d}`);
    }

    function pathSegments(parsed) {
      return parsed.pathname.split('/').map((s) => s.trim()).filter(Boolean);
    }

    function detectPlatform(parsed, host) {
      const segs = pathSegments(parsed);
      const lowerSegs = segs.map((s) => s.toLowerCase());
      if (PLATFORM_DOMAINS.SHOPEE.some((d) => matchesDomain(host, d))) return 'SHOPEE';
      if (PLATFORM_DOMAINS.PLAY_STORE.some((d) => matchesDomain(host, d))) return 'PLAY_STORE';
      if (PLATFORM_DOMAINS.YOUTUBE.some((d) => matchesDomain(host, d))) return 'YOUTUBE';
      if (PLATFORM_DOMAINS.INSTAGRAM.some((d) => matchesDomain(host, d))) return 'INSTAGRAM';
      if (PLATFORM_DOMAINS.X.some((d) => matchesDomain(host, d))) return 'X';
      if (PLATFORM_DOMAINS.LYNK_ID.some((d) => matchesDomain(host, d))) return 'LYNK_ID';
      if (matchesDomain(host, 'tiktok.com') && !/^(vt|vm|shop)\./.test(host) && segs.length === 1 && segs[0].startsWith('@') && segs[0].length > 1) {
        return 'TIKTOK_ACCOUNT';
      }
      if (matchesDomain(host, 'vt.tokopedia.com')) return 'TIKTOK_PRODUCT';
      if ((matchesDomain(host, 'tiktok.com') || matchesDomain(host, 'shop-id.tokopedia.com')) && !segs[0]?.startsWith('@')) {
        const pdpIdx = lowerSegs.indexOf('pdp');
        const viewIdx = lowerSegs.indexOf('view');
        if ((pdpIdx >= 0 && pdpIdx <= 1 && lowerSegs.length > pdpIdx + 1) ||
            (viewIdx >= 0 && viewIdx <= 1 && lowerSegs.length > viewIdx + 2 && lowerSegs[viewIdx + 1] === 'product')) {
          return 'TIKTOK_PRODUCT';
        }
      }
      if (!matchesDomain(host, 'shop-id.tokopedia.com') && !matchesDomain(host, 'vt.tokopedia.com') &&
          (matchesDomain(host, 'tokopedia.com') || matchesDomain(host, 'tokopedia.link'))) {
        if ((host === 'tokopedia.com' || host === 'www.tokopedia.com' || host === 'm.tokopedia.com') &&
            segs.length > 0 && !RESERVED_TOKPED.has(lowerSegs[0]) &&
            (segs.length === 1 || TOKPED_TABS.has(lowerSegs[1]))) {
          return 'TOKOPEDIA_STORE';
        }
        return 'TOKOPEDIA';
      }
      if (PLATFORM_DOMAINS.TIKTOK.some((d) => matchesDomain(host, d))) return 'TIKTOK';
      return 'OTHER';
    }

    function extractTikTokVideoId(parsed, host) {
      if (!matchesDomain(host, 'tiktok.com')) return null;
      const segs = pathSegments(parsed);
      if (segs.length >= 3 && segs[0].startsWith('@') && segs[1] === 'video' && /^[0-9]{8,24}$/.test(segs[2])) {
        return segs[2];
      }
      return null;
    }

    function hasRawAuthorityAtSign(str) {
      const schemeIdx = str.indexOf('://');
      if (schemeIdx === -1) return false;
      const rest = str.slice(schemeIdx + 3);
      const match = rest.match(/[/?#]/);
      const authority = match ? rest.slice(0, match.index) : rest;
      return authority.includes('@');
    }

    function evaluate() {
      const raw = urlInput.value;
      const allowHttp = allowHttpInput.checked;
      const allowed = parseDomainList(allowedInput.value);
      const blocked = parseDomainList(blockedInput.value);

      function renderResult(isValid, headline, rows) {
        outputEl.className = `sandbox-output ${isValid ? 'valid' : 'invalid'}`;
        outputEl.replaceChildren();

        const status = document.createElement('div');
        status.className = 'sandbox-status';
        status.textContent = headline;
        outputEl.appendChild(status);

        const dl = document.createElement('dl');
        dl.className = 'sandbox-kv';
        rows.forEach(([k, v]) => {
          const dt = document.createElement('dt');
          dt.textContent = k;
          const dd = document.createElement('dd');
          dd.textContent = v;
          dl.appendChild(dt);
          dl.appendChild(dd);
        });
        outputEl.appendChild(dl);
      }

      if ([...raw].some((ch) => { const c = ch.charCodeAt(0); return c <= 0x1f || c === 0x7f; })) {
        return renderResult(false, 'Rejected', [['Reason', 'URL contains prohibited control characters']]);
      }

      const trimmed = raw.trim();
      if (!trimmed) return renderResult(false, 'Rejected', [['Reason', 'URL is blank']]);
      if (trimmed.length > MAX_URL_LENGTH) {
        return renderResult(false, 'Rejected', [['Reason', `URL exceeds maximum length of ${MAX_URL_LENGTH} characters`]]);
      }
      if (trimmed.startsWith('//')) {
        return renderResult(false, 'Rejected', [['Reason', 'Protocol-relative URLs are not allowed']]);
      }
      if (/\s/.test(trimmed)) {
        return renderResult(false, 'Rejected', [['Reason', 'URL contains unencoded whitespace']]);
      }

      const schemeMatch = trimmed.match(/^([a-zA-Z][a-zA-Z0-9+.-]*):/);
      if (!schemeMatch) {
        return renderResult(false, 'Rejected', [['Reason', 'Missing URL scheme']]);
      }
      const scheme = schemeMatch[1].toLowerCase();
      if (scheme !== 'https' && !(allowHttp && scheme === 'http')) {
        return renderResult(false, 'Rejected', [['Reason', `Disallowed URL scheme: ${scheme}`]]);
      }

      let parsed;
      try {
        parsed = new URL(trimmed);
      } catch {
        return renderResult(false, 'Rejected', [['Reason', 'Malformed URL']]);
      }

      if (parsed.username || parsed.password || hasRawAuthorityAtSign(trimmed)) {
        return renderResult(false, 'Rejected', [['Reason', 'URL userinfo credentials are not allowed']]);
      }

      const host = parsed.hostname.toLowerCase().replace(/\.+$/, '');
      if (!host) {
        return renderResult(false, 'Rejected', [['Reason', 'URL host is missing']]);
      }

      if (blocked.some((d) => matchesDomain(host, d))) {
        return renderResult(false, 'Rejected', [['Reason', `Host '${host}' is blocked by blockedDomains policy`]]);
      }

      if (allowed.length > 0 && !allowed.some((d) => matchesDomain(host, d))) {
        return renderResult(false, 'Rejected', [['Reason', `Host '${host}' is not permitted by allowedDomains policy`]]);
      }

      const normalized = scheme + trimmed.slice(schemeMatch[1].length);
      const lowerPath = parsed.pathname.toLowerCase();
      const isBlockedDl = BLOCKED_EXTENSIONS.some((ext) => lowerPath.endsWith(ext));
      if (isBlockedDl) {
        return renderResult(false, 'Blocked Download', [
          ['Normalized URL', `${parsed.protocol}//${parsed.host}${parsed.pathname}`],
          ['Reason', 'Prohibited executable/archive/profile download extension']
        ]);
      }

      const platform = detectPlatform(parsed, host);
      const tikTokVid = extractTikTokVideoId(parsed, host);
      const isImage = IMAGE_EXTENSIONS.some((ext) => lowerPath.endsWith(ext));
      const noFetch = NO_FETCH_DOMAINS.some((d) => matchesDomain(host, d));

      const surface = tikTokVid
        ? `TikTok Embed Player (videoId: ${tikTokVid})`
        : platform !== 'OTHER'
          ? `Native Affiliate Card (${platform})`
          : isImage
            ? 'Image Stage (JS disabled)'
            : 'Hardened WKWebView';

      renderResult(true, 'Accepted', [
        ['Normalized URL', normalized],
        ['Redacted Log', `${scheme}://${parsed.hostname}${parsed.pathname}`],
        ['Detected Platform', platform],
        ['Render Surface', surface],
        ['OpenGraph Fetch', noFetch ? 'Prohibited (uses developer metadata)' : 'Allowed (bounded <head> slice)']
      ]);
    }

    [urlInput, allowHttpInput, allowedInput, blockedInput].forEach((el) => {
      el.addEventListener('input', evaluate);
      el.addEventListener('change', evaluate);
    });

    if (useAllDomainsBtn) {
      useAllDomainsBtn.addEventListener('click', () => {
        allowedInput.value = ALL_DOMAINS.join(', ');
        evaluate();
      });
    }

    sandboxForm.querySelectorAll('[data-preset-url]').forEach((chip) => {
      chip.addEventListener('click', () => {
        urlInput.value = chip.getAttribute('data-preset-url') || '';
        evaluate();
      });
    });

    evaluate();
  }
})();
