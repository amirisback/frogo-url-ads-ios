/* ==========================================================================
   Frogo URL Ads iOS (v1.0.0) Documentation Interactivity
   Pure vanilla ES2020 — mirrors frogo-url-ads-android GitHub Pages
   ========================================================================== */

(() => {
  "use strict";

  const THEME_STORAGE_KEY = "urlads-ios-docs-theme";
  const htmlEl = document.documentElement;
  const colorSchemeMeta = document.querySelector('meta[name="color-scheme"]');
  const liveAnnouncer = document.getElementById("a11y-announcer");
  const copyToast = document.getElementById("copy-toast");
  let toastTimer = null;

  function announce(message) {
    if (!liveAnnouncer) return;
    liveAnnouncer.textContent = "";
    window.requestAnimationFrame(() => {
      liveAnnouncer.textContent = message;
    });
  }

  function showToast(message) {
    if (!copyToast) return;
    copyToast.textContent = message;
    copyToast.classList.add("is-visible");
    window.clearTimeout(toastTimer);
    toastTimer = window.setTimeout(() => {
      copyToast.classList.remove("is-visible");
    }, 1800);
  }

  /* ------------------------------------------------------------------------
     1. Theme Persistence (Dark Default + Light Mode Toggle)
     ------------------------------------------------------------------------ */
  const themeToggle = document.getElementById("theme-toggle");

  function applyTheme(theme, persist) {
    const resolved = theme === "light" ? "light" : "dark";
    htmlEl.dataset.theme = resolved;
    if (colorSchemeMeta) {
      colorSchemeMeta.content = resolved;
    }
    if (themeToggle) {
      const isLight = resolved === "light";
      themeToggle.setAttribute("aria-pressed", String(isLight));
      themeToggle.setAttribute(
        "aria-label",
        isLight ? "Switch to dark theme" : "Switch to light theme"
      );
      themeToggle.title = isLight ? "Switch to dark theme" : "Switch to light theme";
    }
    if (persist) {
      try {
        window.localStorage.setItem(THEME_STORAGE_KEY, resolved);
      } catch (_) {
        // Ignore storage restrictions
      }
    }
  }

  applyTheme(htmlEl.dataset.theme || "dark", false);

  if (themeToggle) {
    themeToggle.addEventListener("click", () => {
      const next = htmlEl.dataset.theme === "light" ? "dark" : "light";
      applyTheme(next, true);
      announce(`Switched to ${next} theme`);
    });
  }

  window.addEventListener("storage", (event) => {
    if (event.key === THEME_STORAGE_KEY && event.newValue) {
      applyTheme(event.newValue, false);
    }
  });

  /* ------------------------------------------------------------------------
     2. Mobile Navigation Drawer
     ------------------------------------------------------------------------ */
  const sidebar = document.getElementById("docs-sidebar");
  const drawerScrim = document.getElementById("drawer-scrim");
  const drawerOpenBtn = document.getElementById("mobile-menu-btn");
  const drawerCloseBtn = document.getElementById("drawer-close-btn");

  function setDrawerOpen(open) {
    if (!sidebar || !drawerScrim) return;
    sidebar.classList.toggle("is-open", open);
    drawerScrim.classList.toggle("is-open", open);
    document.body.classList.toggle("drawer-open", open);
    if (drawerOpenBtn) {
      drawerOpenBtn.setAttribute("aria-expanded", String(open));
    }
    if (open && drawerCloseBtn) {
      drawerCloseBtn.focus();
    } else if (!open && drawerOpenBtn && window.innerWidth < 1024) {
      drawerOpenBtn.focus();
    }
  }

  if (drawerOpenBtn) {
    drawerOpenBtn.addEventListener("click", () => {
      const isOpen = sidebar && sidebar.classList.contains("is-open");
      setDrawerOpen(!isOpen);
    });
  }
  if (drawerCloseBtn) {
    drawerCloseBtn.addEventListener("click", () => setDrawerOpen(false));
  }
  if (drawerScrim) {
    drawerScrim.addEventListener("click", () => setDrawerOpen(false));
  }

  document.querySelectorAll(".toc-link").forEach((link) => {
    link.addEventListener("click", () => {
      if (sidebar && sidebar.classList.contains("is-open")) {
        setDrawerOpen(false);
      }
    });
  });

  document.addEventListener("keydown", (event) => {
    if (event.key === "Escape" && sidebar && sidebar.classList.contains("is-open")) {
      setDrawerOpen(false);
    }
  });

  /* ------------------------------------------------------------------------
     3. IntersectionObserver Scroll-Spy for Sidebar TOC
     ------------------------------------------------------------------------ */
  const tocLinks = Array.from(document.querySelectorAll(".toc-link[href^='#']"));
  const sectionMap = new Map();
  tocLinks.forEach((link) => {
    const id = link.getAttribute("href").slice(1);
    const section = document.getElementById(id);
    if (section) sectionMap.set(section, link);
  });

  function setActiveToc(activeLink) {
    tocLinks.forEach((link) => {
      if (link === activeLink) {
        link.setAttribute("aria-current", "true");
      } else {
        link.removeAttribute("aria-current");
      }
    });
  }

  if ("IntersectionObserver" in window && sectionMap.size > 0) {
    const observer = new IntersectionObserver(
      (entries) => {
        const visible = entries
          .filter((entry) => entry.isIntersecting)
          .sort((a, b) => a.boundingClientRect.top - b.boundingClientRect.top);
        if (visible.length > 0) {
          const link = sectionMap.get(visible[0].target);
          if (link) setActiveToc(link);
        }
      },
      { rootMargin: "-80px 0px -65% 0px", threshold: 0.01 }
    );
    sectionMap.forEach((_, section) => observer.observe(section));
  }

  /* ------------------------------------------------------------------------
     4. Accessible WAI-ARIA Code Switcher Tabs
     ------------------------------------------------------------------------ */
  document.querySelectorAll("[data-tabs]").forEach((container) => {
    const tabs = Array.from(container.querySelectorAll('[role="tab"]'));
    const panels = Array.from(container.querySelectorAll('[role="tabpanel"]'));

    function activateTab(targetTab, focusTab) {
      tabs.forEach((tab) => {
        const selected = tab === targetTab;
        tab.setAttribute("aria-selected", String(selected));
        tab.tabIndex = selected ? 0 : -1;
      });
      const targetPanelId = targetTab.getAttribute("aria-controls");
      panels.forEach((panel) => {
        panel.hidden = panel.id !== targetPanelId;
      });
      if (focusTab) targetTab.focus();
    }

    tabs.forEach((tab, index) => {
      tab.addEventListener("click", () => activateTab(tab, false));
      tab.addEventListener("keydown", (event) => {
        let nextIndex = null;
        if (event.key === "ArrowRight") nextIndex = (index + 1) % tabs.length;
        else if (event.key === "ArrowLeft") nextIndex = (index - 1 + tabs.length) % tabs.length;
        else if (event.key === "Home") nextIndex = 0;
        else if (event.key === "End") nextIndex = tabs.length - 1;

        if (nextIndex !== null) {
          event.preventDefault();
          activateTab(tabs[nextIndex], true);
        }
      });
    });
  });

  /* ------------------------------------------------------------------------
     5. Copy-to-Clipboard with file:// Fallback
     ------------------------------------------------------------------------ */
  async function copyTextToClipboard(text) {
    if (navigator.clipboard && window.isSecureContext) {
      try {
        await navigator.clipboard.writeText(text);
        return true;
      } catch (_) {
        // Fall through to textarea fallback
      }
    }
    const textarea = document.createElement("textarea");
    textarea.value = text;
    textarea.setAttribute("readonly", "");
    textarea.style.position = "fixed";
    textarea.style.top = "-9999px";
    document.body.appendChild(textarea);
    textarea.select();
    let ok = false;
    try {
      ok = document.execCommand("copy");
    } catch (_) {
      ok = false;
    }
    document.body.removeChild(textarea);
    return ok;
  }

  function resolveCopyPayload(button) {
    if (button.dataset.copyText) return button.dataset.copyText;
    if (button.dataset.copyTarget) {
      const target = document.getElementById(button.dataset.copyTarget);
      return target ? target.textContent.trim() : "";
    }
    const shell = button.closest(".code-shell");
    if (shell) {
      const activePanel = shell.querySelector('[role="tabpanel"]:not([hidden]) code');
      return activePanel ? activePanel.textContent.trim() : "";
    }
    const miniWrap = button.closest(".mini-code-wrap");
    if (miniWrap) {
      const code = miniWrap.querySelector("code");
      return code ? code.textContent.trim() : "";
    }
    return "";
  }

  document.addEventListener("click", async (event) => {
    const button = event.target.closest("[data-copy-btn]");
    if (!button) return;
    const text = resolveCopyPayload(button);
    if (!text) return;

    const copied = await copyTextToClipboard(text);
    if (!copied) return;

    const labelEl = button.querySelector(".copy-label");
    if (!button.dataset.originalLabel) {
      button.dataset.originalLabel = (labelEl ? labelEl.textContent : button.textContent) || "Copy";
    }
    const original = button.dataset.originalLabel;
    button.classList.add("is-copied");
    if (labelEl) {
      labelEl.textContent = "Copied";
    } else {
      button.textContent = "Copied";
    }
    announce("Code copied to clipboard");
    showToast("Copied to clipboard");

    window.clearTimeout(button._copyTimer);
    button._copyTimer = window.setTimeout(() => {
      button.classList.remove("is-copied");
      if (labelEl) {
        labelEl.textContent = original;
      } else {
        button.textContent = original;
      }
    }, 1800);
  });

  /* ------------------------------------------------------------------------
     6. Showcase Category Filter & Native <dialog> Lightbox
     ------------------------------------------------------------------------ */
  const showcaseFilterButtons = Array.from(document.querySelectorAll("[data-showcase-filter]"));
  const showcaseCards = Array.from(document.querySelectorAll(".showcase-card"));

  function getVisibleShowcaseCards() {
    return showcaseCards.filter((card) => !card.hidden);
  }

  showcaseFilterButtons.forEach((btn) => {
    btn.addEventListener("click", () => {
      const filter = btn.dataset.showcaseFilter;
      showcaseFilterButtons.forEach((b) =>
        b.setAttribute("aria-pressed", String(b === btn))
      );
      showcaseCards.forEach((card) => {
        const match = filter === "all" || card.dataset.category === filter;
        card.hidden = !match;
      });
      const count = getVisibleShowcaseCards().length;
      announce(`Showing ${count} showcase previews`);
    });
  });

  const lightbox = document.getElementById("showcase-lightbox");
  const lightboxScreen = document.getElementById("lightbox-screen");
  const lightboxTitle = document.getElementById("lightbox-title");
  const lightboxTag = document.getElementById("lightbox-tag");
  const lightboxCaption = document.getElementById("lightbox-caption");
  const lightboxSnippet = document.getElementById("lightbox-snippet");
  const lightboxCounter = document.getElementById("lightbox-counter");
  const lightboxPrev = document.getElementById("lightbox-prev");
  const lightboxNext = document.getElementById("lightbox-next");
  const lightboxClose = document.getElementById("lightbox-close");

  let activeLightboxIndex = 0;

  function renderLightboxCard(index) {
    const visibleCards = getVisibleShowcaseCards();
    if (visibleCards.length === 0) return;
    activeLightboxIndex = (index + visibleCards.length) % visibleCards.length;
    const card = visibleCards[activeLightboxIndex];
    const mock = card.querySelector(".phone-screen .ios-mock");
    const title = card.querySelector(".showcase-title");
    const tag = card.querySelector(".showcase-tag");
    const caption = card.querySelector(".showcase-caption");
    const code = card.querySelector(".mini-code-wrap code");

    if (lightboxScreen && mock) {
      lightboxScreen.replaceChildren(mock.cloneNode(true));
    }
    if (lightboxTitle && title) lightboxTitle.textContent = title.textContent;
    if (lightboxTag && tag) lightboxTag.textContent = tag.textContent;
    if (lightboxCaption && caption) lightboxCaption.textContent = caption.textContent;
    if (lightboxSnippet && code) lightboxSnippet.textContent = code.textContent.trim();
    if (lightboxCounter) {
      lightboxCounter.textContent = `${activeLightboxIndex + 1} / ${visibleCards.length}`;
    }
  }

  showcaseCards.forEach((card) => {
    const trigger = card.querySelector(".phone-trigger");
    if (!trigger || !lightbox) return;
    trigger.addEventListener("click", () => {
      const visibleCards = getVisibleShowcaseCards();
      const idx = visibleCards.indexOf(card);
      renderLightboxCard(idx >= 0 ? idx : 0);
      if (typeof lightbox.showModal === "function") {
        lightbox.showModal();
      } else {
        lightbox.setAttribute("open", "");
      }
    });
  });

  if (lightboxPrev) {
    lightboxPrev.addEventListener("click", () => renderLightboxCard(activeLightboxIndex - 1));
  }
  if (lightboxNext) {
    lightboxNext.addEventListener("click", () => renderLightboxCard(activeLightboxIndex + 1));
  }
  if (lightboxClose && lightbox) {
    lightboxClose.addEventListener("click", () => lightbox.close());
  }

  if (lightbox) {
    lightbox.addEventListener("keydown", (event) => {
      if (event.key === "ArrowLeft") {
        event.preventDefault();
        renderLightboxCard(activeLightboxIndex - 1);
      } else if (event.key === "ArrowRight") {
        event.preventDefault();
        renderLightboxCard(activeLightboxIndex + 1);
      }
    });

    if (!("closedBy" in HTMLDialogElement.prototype)) {
      const isOutside = (e) => {
        const rect = lightbox.getBoundingClientRect();
        return (
          e.clientX < rect.left ||
          e.clientX > rect.right ||
          e.clientY < rect.top ||
          e.clientY > rect.bottom
        );
      };
      let pressedOutside = false;
      lightbox.addEventListener("pointerdown", (e) => {
        pressedOutside = isOutside(e);
      });
      lightbox.addEventListener("pointerup", (e) => {
        if (pressedOutside && isOutside(e)) {
          lightbox.close();
        }
      });
    }
  }

  /* ------------------------------------------------------------------------
     7. Live API Reference Search & Scope Filtering
     ------------------------------------------------------------------------ */
  const apiSearchInput = document.getElementById("api-search-input");
  const apiClearBtn = document.getElementById("api-search-clear");
  const apiCountEl = document.getElementById("api-result-count");
  const apiEmptyEl = document.getElementById("api-empty-state");
  const apiEmptyQueryEl = document.getElementById("api-empty-query");
  const apiResetBtn = document.getElementById("api-reset-btn");
  const apiScopeButtons = Array.from(document.querySelectorAll("[data-api-scope]"));
  const apiGroups = Array.from(document.querySelectorAll("[data-api-group]"));
  const apiRows = Array.from(document.querySelectorAll("[data-api-group] tbody tr"));
  const headerSearchTrigger = document.getElementById("header-search-trigger");

  let activeApiScope = "all";

  function filterApiReference() {
    const query = (apiSearchInput ? apiSearchInput.value : "").trim().toLowerCase();
    if (apiClearBtn) {
      apiClearBtn.hidden = query.length === 0;
    }

    let visibleRowCount = 0;
    apiGroups.forEach((group) => {
      const groupName = group.dataset.apiGroup;
      const scopeMatch = activeApiScope === "all" || activeApiScope === groupName;
      let groupVisibleRows = 0;

      group.querySelectorAll("tbody tr").forEach((row) => {
        const textMatch = query === "" || row.textContent.toLowerCase().includes(query);
        const show = scopeMatch && textMatch;
        row.hidden = !show;
        if (show) {
          groupVisibleRows += 1;
          visibleRowCount += 1;
        }
      });

      group.hidden = !scopeMatch || groupVisibleRows === 0;
    });

    if (apiCountEl) {
      apiCountEl.textContent = `Showing ${visibleRowCount} of ${apiRows.length} entries`;
    }
    if (apiEmptyEl) {
      apiEmptyEl.hidden = visibleRowCount > 0;
      if (apiEmptyQueryEl) {
        apiEmptyQueryEl.textContent = apiSearchInput ? apiSearchInput.value.trim() : "";
      }
    }
  }

  if (apiSearchInput) {
    apiSearchInput.addEventListener("input", filterApiReference);
  }

  if (apiClearBtn) {
    apiClearBtn.addEventListener("click", () => {
      if (apiSearchInput) {
        apiSearchInput.value = "";
        apiSearchInput.focus();
      }
      filterApiReference();
    });
  }

  apiScopeButtons.forEach((btn) => {
    btn.addEventListener("click", () => {
      activeApiScope = btn.dataset.apiScope;
      apiScopeButtons.forEach((b) => b.setAttribute("aria-pressed", String(b === btn)));
      filterApiReference();
    });
  });

  if (apiResetBtn) {
    apiResetBtn.addEventListener("click", () => {
      activeApiScope = "all";
      apiScopeButtons.forEach((b) =>
        b.setAttribute("aria-pressed", String(b.dataset.apiScope === "all"))
      );
      if (apiSearchInput) {
        apiSearchInput.value = "";
        apiSearchInput.focus();
      }
      filterApiReference();
    });
  }

  function focusApiSearch() {
    const apiSection = document.getElementById("api-reference");
    if (apiSection) {
      apiSection.scrollIntoView({ behavior: "smooth", block: "start" });
    }
    if (apiSearchInput) {
      window.setTimeout(() => apiSearchInput.focus({ preventScroll: true }), 220);
    }
  }

  if (headerSearchTrigger) {
    headerSearchTrigger.addEventListener("click", focusApiSearch);
  }

  document.addEventListener("keydown", (event) => {
    if (
      event.key === "/" &&
      !event.ctrlKey &&
      !event.metaKey &&
      !event.altKey &&
      !["INPUT", "TEXTAREA", "SELECT"].includes(document.activeElement?.tagName || "")
    ) {
      event.preventDefault();
      focusApiSearch();
    }
  });

  filterApiReference();

  /* ------------------------------------------------------------------------
     8. Live URL Sanitizer & Platform Detector (mirrors UrlSanitizer.swift)
     ------------------------------------------------------------------------ */
  const sandbox = document.getElementById("sanitizer-sandbox");
  if (sandbox) {
    const urlInput = document.getElementById("sb-url");
    const allowHttpInput = document.getElementById("sb-allow-http");
    const allowedInput = document.getElementById("sb-allowed");
    const blockedInput = document.getElementById("sb-blocked");
    const useAllBtn = document.getElementById("sb-use-all");
    const outputEl = document.getElementById("sb-output");

    const MAX_URL_LENGTH = 2048;
    const BLOCKED_EXT = [
      ".apk", ".xapk", ".apks", ".aab", ".dex", ".jar",
      ".zip", ".exe", ".msi", ".dmg", ".sh", ".bat",
      ".ipa", ".mobileconfig"
    ];
    const IMAGE_EXT = [".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".avif"];
    const NO_FETCH = [
      "youtube.com", "youtu.be", "youtube-nocookie.com",
      "tokopedia.com", "tokopedia.link", "tiktok.com"
    ];
    const PLATFORM_DOMAINS = {
      SHOPEE: ["s.shopee.co.id", "shopee.co.id", "shp.ee", "shopee.com", "img.susercontent.com"],
      TIKTOK: ["vt.tiktok.com", "vm.tiktok.com", "tiktok.com", "shop.tiktok.com", "shop-id.tokopedia.com", "vt.tokopedia.com", "tokopedia.com"],
      PLAY_STORE: ["play.google.com", "play-lh.googleusercontent.com"],
      YOUTUBE: ["youtube.com", "youtu.be", "m.youtube.com", "i.ytimg.com", "yt3.googleusercontent.com", "yt3.ggpht.com"],
      TIKTOK_ACCOUNT: ["tiktok.com", "www.tiktok.com", "m.tiktok.com", "tiktokcdn.com"],
      INSTAGRAM: ["instagram.com", "instagr.am", "cdninstagram.com", "fbcdn.net"],
      X: ["x.com", "twitter.com", "t.co", "pbs.twimg.com"],
      LYNK_ID: ["lynk.id", "cdn.lynk.id", "assets.lynk.id", "cdn.lynkid.my.id"],
      TOKOPEDIA: ["tokopedia.com", "tokopedia.link", "images.tokopedia.net"],
      TIKTOK_PRODUCT: ["tiktok.com", "shop-id.tokopedia.com", "vt.tokopedia.com", "ibyteimg.com"]
    };
    const ALL_DOMAINS = Array.from(new Set(Object.values(PLATFORM_DOMAINS).flat())).sort();
    const RESERVED_TOKPED = new Set([
      "about", "affiliate", "blog", "cart", "careers", "categories", "deals", "discovery", "feed",
      "find", "help", "login", "now", "official-store", "order-list", "p", "play", "privacy", "promo",
      "register", "rekomendasi", "s", "search", "terms", "top-up", "wishlist"
    ]);
    const TOKPED_TABS = new Set(["product", "review", "etalase", "info", "feed"]);

    function normalizeDomain(raw) {
      let cleaned = raw.trim().toLowerCase();
      if (cleaned.startsWith("*.")) cleaned = cleaned.slice(2);
      return cleaned.replace(/^\.+|\.+$/g, "");
    }

    function parseDomainList(raw) {
      return raw.split(/[,\s]+/).map(normalizeDomain).filter(Boolean);
    }

    function matchesDomain(host, domain) {
      const h = host.trim().toLowerCase().replace(/\.+$/, "");
      const d = normalizeDomain(domain);
      return Boolean(h && d && (h === d || h.endsWith(`.${d}`)));
    }

    function pathSegments(parsed) {
      return parsed.pathname.split("/").map((s) => s.trim()).filter(Boolean);
    }

    function detectPlatform(parsed, host) {
      const segs = pathSegments(parsed);
      const lower = segs.map((s) => s.toLowerCase());
      if (PLATFORM_DOMAINS.SHOPEE.some((d) => matchesDomain(host, d))) return "shopee";
      if (PLATFORM_DOMAINS.PLAY_STORE.some((d) => matchesDomain(host, d))) return "playStore";
      if (PLATFORM_DOMAINS.YOUTUBE.some((d) => matchesDomain(host, d))) return "youtube";
      if (PLATFORM_DOMAINS.INSTAGRAM.some((d) => matchesDomain(host, d))) return "instagram";
      if (PLATFORM_DOMAINS.X.some((d) => matchesDomain(host, d))) return "x";
      if (PLATFORM_DOMAINS.LYNK_ID.some((d) => matchesDomain(host, d))) return "lynkId";
      if (matchesDomain(host, "tiktok.com") && !/^(vt|vm|shop)\./.test(host) && segs.length === 1 && segs[0].startsWith("@") && segs[0].length > 1) {
        return "tiktokAccount";
      }
      if (matchesDomain(host, "vt.tokopedia.com")) return "tiktokProduct";
      if ((matchesDomain(host, "tiktok.com") || matchesDomain(host, "shop-id.tokopedia.com")) && !segs[0]?.startsWith("@")) {
        const pdpIdx = lower.indexOf("pdp");
        const viewIdx = lower.indexOf("view");
        if ((pdpIdx >= 0 && pdpIdx <= 1 && lower.length > pdpIdx + 1) ||
            (viewIdx >= 0 && viewIdx <= 1 && lower.length > viewIdx + 2 && lower[viewIdx + 1] === "product")) {
          return "tiktokProduct";
        }
      }
      if (!matchesDomain(host, "shop-id.tokopedia.com") && !matchesDomain(host, "vt.tokopedia.com") &&
          (matchesDomain(host, "tokopedia.com") || matchesDomain(host, "tokopedia.link"))) {
        if ((host === "tokopedia.com" || host === "www.tokopedia.com" || host === "m.tokopedia.com") &&
            segs.length > 0 && !RESERVED_TOKPED.has(lower[0]) &&
            (segs.length === 1 || TOKPED_TABS.has(lower[1]))) {
          return "tokopediaStore";
        }
        return "tokopedia";
      }
      if (PLATFORM_DOMAINS.TIKTOK.some((d) => matchesDomain(host, d))) return "tiktok";
      return "other";
    }

    function extractTikTokVideoId(parsed, host) {
      if (!matchesDomain(host, "tiktok.com")) return null;
      const segs = pathSegments(parsed);
      if (segs.length >= 3 && segs[0].startsWith("@") && segs[1] === "video" && /^[0-9]{8,24}$/.test(segs[2])) {
        return segs[2];
      }
      return null;
    }

    function hasRawAuthorityAtSign(str) {
      const idx = str.indexOf("://");
      if (idx === -1) return false;
      const rest = str.slice(idx + 3);
      const end = rest.search(/[/?#]/);
      return (end === -1 ? rest : rest.slice(0, end)).includes("@");
    }

    function renderResult(valid, headline, rows) {
      outputEl.className = `sanitizer-output ${valid ? "is-valid" : "is-invalid"}`;
      outputEl.replaceChildren();
      const status = document.createElement("div");
      status.className = "sanitizer-status";
      status.textContent = headline;
      outputEl.appendChild(status);
      const dl = document.createElement("dl");
      dl.className = "sanitizer-kv";
      rows.forEach(([k, v]) => {
        const dt = document.createElement("dt");
        dt.textContent = k;
        const dd = document.createElement("dd");
        dd.textContent = v;
        dl.appendChild(dt);
        dl.appendChild(dd);
      });
      outputEl.appendChild(dl);
    }

    function evaluate() {
      const raw = urlInput.value;
      const allowHttp = allowHttpInput.checked;
      const allowed = parseDomainList(allowedInput.value);
      const blocked = parseDomainList(blockedInput.value);

      if ([...raw].some((ch) => { const c = ch.charCodeAt(0); return c <= 0x1f || c === 0x7f; })) {
        return renderResult(false, "Rejected", [["Reason", "URL contains prohibited control characters"]]);
      }
      const trimmed = raw.trim();
      if (!trimmed) return renderResult(false, "Rejected", [["Reason", "URL is blank"]]);
      if (trimmed.length > MAX_URL_LENGTH) {
        return renderResult(false, "Rejected", [["Reason", `URL exceeds maximum length of ${MAX_URL_LENGTH}`]]);
      }
      if (trimmed.startsWith("//")) {
        return renderResult(false, "Rejected", [["Reason", "Protocol-relative URLs are not allowed"]]);
      }
      if (/\s/.test(trimmed)) {
        return renderResult(false, "Rejected", [["Reason", "URL contains unencoded whitespace"]]);
      }
      const schemeMatch = trimmed.match(/^([a-zA-Z][a-zA-Z0-9+.-]*):/);
      if (!schemeMatch) return renderResult(false, "Rejected", [["Reason", "Missing URL scheme"]]);
      const scheme = schemeMatch[1].toLowerCase();
      if (scheme !== "https" && !(allowHttp && scheme === "http")) {
        return renderResult(false, "Rejected", [["Reason", `Disallowed URL scheme: ${scheme}`]]);
      }
      let parsed;
      try {
        parsed = new URL(trimmed);
      } catch {
        return renderResult(false, "Rejected", [["Reason", "Malformed URL"]]);
      }
      if (parsed.username || parsed.password || hasRawAuthorityAtSign(trimmed)) {
        return renderResult(false, "Rejected", [["Reason", "URL userinfo credentials are not allowed"]]);
      }
      const host = parsed.hostname.toLowerCase().replace(/\.+$/, "");
      if (!host) return renderResult(false, "Rejected", [["Reason", "URL host is missing"]]);
      if (blocked.some((d) => matchesDomain(host, d))) {
        return renderResult(false, "Rejected", [["Reason", `Host '${host}' is blocked by blockedDomains policy`]]);
      }
      if (allowed.length > 0 && !allowed.some((d) => matchesDomain(host, d))) {
        return renderResult(false, "Rejected", [["Reason", `Host '${host}' is not permitted by allowedDomains policy`]]);
      }
      const lowerPath = parsed.pathname.toLowerCase();
      if (BLOCKED_EXT.some((ext) => lowerPath.endsWith(ext))) {
        return renderResult(false, "Blocked Download", [
          ["Redacted URL", `${scheme}://${parsed.hostname}${parsed.pathname}`],
          ["Reason", "Prohibited executable/archive/profile download extension"]
        ]);
      }
      const platform = detectPlatform(parsed, host);
      const videoId = extractTikTokVideoId(parsed, host);
      const isImage = IMAGE_EXT.some((ext) => lowerPath.endsWith(ext));
      const noFetch = NO_FETCH.some((d) => matchesDomain(host, d));
      const surface = videoId
        ? `TikTokEmbedPlayer (videoId: ${videoId})`
        : platform !== "other"
          ? `AffiliateCardView (.${platform})`
          : isImage
            ? "ImageHtmlWrapper (JS disabled)"
            : "HardenedWebViewController";

      renderResult(true, "Accepted", [
        ["Normalized URL", scheme + trimmed.slice(schemeMatch[1].length)],
        ["Redacted Log", `${scheme}://${parsed.hostname}${parsed.pathname}`],
        ["AffiliatePlatform", `.${platform}`],
        ["Render Surface", surface],
        ["OpenGraph Fetch", noFetch ? "Prohibited (developer-supplied metadata)" : "Allowed (bounded <head> slice)"]
      ]);
    }

    [urlInput, allowHttpInput, allowedInput, blockedInput].forEach((el) => {
      el.addEventListener("input", evaluate);
      el.addEventListener("change", evaluate);
    });
    if (useAllBtn) {
      useAllBtn.addEventListener("click", () => {
        allowedInput.value = ALL_DOMAINS.join(", ");
        evaluate();
      });
    }
    sandbox.querySelectorAll("[data-preset-url]").forEach((chip) => {
      chip.addEventListener("click", () => {
        urlInput.value = chip.getAttribute("data-preset-url") || "";
        evaluate();
      });
    });
    evaluate();
  }
})();
