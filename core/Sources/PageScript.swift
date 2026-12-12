// Builds the document-start user script that blocks SPA routes and hides UI elements.
import Foundation

public enum PageScript {
  public static func source(for site: Site) -> String {
    let config = siteConfig(for: site)
    let quotaSnippet = site == .instagram ? instagramQuotaScript() : ""
    return """
      (function() {
        if (window.__cleanfeedInstalled) { return; }
        window.__cleanfeedInstalled = true;
        var hostSuffix = \(config.hostSuffixLiteral);
        var pathRules = \(config.pathRegexArrayLiteral);
        var apiPaths = \(config.apiPathLiteral);
        var bodyMarkers = \(config.bodyMarkersArrayLiteral);
        var cssText = \(config.cssLiteral);
        var selectorList = \(config.domSelectorLiteral);
        var openAppPattern = "^(open app|open in app|open instagram|open youtube|" +
          "get the app|use the app|use the instagram app|open in the app)$";
        var openAppText = new RegExp(openAppPattern, "i");
        var activeVideo = null;
        var shouldKeepPlaying = false;
        var onRouteChanged = function() {};
        var isQuotaBlockedRequest = function() { return false; };

        try {
          Object.defineProperty(document, "hidden", {
            get: function() { return false; },
            configurable: true
          });
          Object.defineProperty(document, "visibilityState", {
            get: function() { return "visible"; },
            configurable: true
          });
        } catch (_) {}

        function stopVisibilityEvent(event) {
          event.stopImmediatePropagation();
        }
        document.addEventListener("visibilitychange", stopVisibilityEvent, true);
        document.addEventListener("webkitvisibilitychange", stopVisibilityEvent, true);
        window.addEventListener("visibilitychange", stopVisibilityEvent, true);
        window.addEventListener("webkitvisibilitychange", stopVisibilityEvent, true);

        document.addEventListener("play", function(event) {
          var target = event.target;
          if (target && target.tagName === "VIDEO") {
            activeVideo = target;
            shouldKeepPlaying = true;
          }
        }, true);

        document.addEventListener("pause", function(event) {
          if (event.target === activeVideo && document.hasFocus()) {
            shouldKeepPlaying = false;
          }
        }, true);

        window.__cleanfeedResumeBackground = function() {
          if (shouldKeepPlaying && activeVideo && activeVideo.paused) {
            var playPromise = activeVideo.play();
            if (playPromise && playPromise.catch) {
              playPromise.catch(function() {});
            }
          }
        };

        function matchesHost(hostname) {
          var lower = (hostname || "").toLowerCase();
          return lower === hostSuffix || lower.endsWith("." + hostSuffix);
        }

        function parseURL(raw) {
          try {
            return new URL(String(raw), window.location.href);
          } catch (_) {
            return null;
          }
        }

        function resolveFetchURL(input) {
          if (typeof input === "string") { return input; }
          if (typeof URL !== "undefined" && input instanceof URL) { return input.href; }
          if (input && typeof input.url === "string") { return input.url; }
          return "";
        }

        function extractBodyText(body) {
          if (typeof body === "string") { return body; }
          if (typeof URLSearchParams !== "undefined" && body instanceof URLSearchParams) {
            return body.toString();
          }
          if (typeof FormData !== "undefined" && body instanceof FormData) {
            var parts = [];
            body.forEach(function(value, key) {
              parts.push(String(key) + "=" + String(value));
            });
            return parts.join("&");
          }
          return null;
        }

        function isExternalAppURL(parsed) {
          var proto = (parsed.protocol || "").toLowerCase();
          if (
            proto !== "http:" &&
            proto !== "https:" &&
            proto !== "about:" &&
            proto !== "blob:" &&
            proto !== "data:"
          ) {
            return true;
          }
          var host = (parsed.hostname || "").toLowerCase();
          return host === "apps.apple.com" || host === "itunes.apple.com";
        }

        function isBlockedURL(raw) {
          var parsed = parseURL(raw);
          if (!parsed) { return false; }
          if (isExternalAppURL(parsed)) { return true; }
          if (!matchesHost(parsed.hostname)) { return false; }
          var p = parsed.pathname.toLowerCase();
          for (var i = 0; i < pathRules.length; i++) {
            if (pathRules[i].test(p)) { return true; }
          }
          return false;
        }

        function isBlockedAPIPath(rawUrl) {
          var parsed = parseURL(rawUrl);
          if (!parsed || !matchesHost(parsed.hostname)) { return false; }
          var p = parsed.pathname.toLowerCase().replace(/\\/+$/, "");
          for (var i = 0; i < apiPaths.length; i++) {
            if (p === apiPaths[i]) { return true; }
          }
          return false;
        }

        function hasBlockedMarker(bodyText) {
          if (typeof bodyText !== "string" || !bodyText) { return false; }
          var lower = bodyText.toLowerCase();
          for (var j = 0; j < bodyMarkers.length; j++) {
            if (lower.indexOf(bodyMarkers[j]) !== -1) { return true; }
          }
          return false;
        }

        function isBlockedBody(rawUrl, body) {
          if (!isBlockedAPIPath(rawUrl)) { return false; }
          return hasBlockedMarker(extractBodyText(body));
        }

        function emptyJSONResponse() {
          return new Response("{}", {
            status: 200,
            headers: { "Content-Type": "application/json" }
          });
        }

        function injectStyle() {
          if (document.getElementById("cleanfeed-style")) { return; }
          var target = document.head || document.documentElement;
          if (!target) { return; }
          var style = document.createElement("style");
          style.id = "cleanfeed-style";
          style.textContent = cssText;
          target.appendChild(style);
        }

        function hideOpenAppPrompts() {
          var controls = document.querySelectorAll("a, button");
          for (var i = 0; i < controls.length; i++) {
            var el = controls[i];
            if (el.style.display === "none") { continue; }
            var label = (el.textContent || "").replace(/\\s+/g, " ").trim();
            if (!openAppText.test(label)) { continue; }
            el.style.setProperty("display", "none", "important");
            var parent = el.parentElement;
            if (parent && parent.style.display !== "none") {
              var hasMain = parent.querySelector("main, nav, input, form, article, video");
              if (!hasMain) {
                var rect = parent.getBoundingClientRect();
                if (rect.height > 0 && rect.height <= 90) {
                  parent.style.setProperty("display", "none", "important");
                }
              }
            }
          }
        }

        function hideDynamicElements() {
          injectStyle();
          if (selectorList) {
            var nodes = document.querySelectorAll(selectorList);
            for (var i = 0; i < nodes.length; i++) {
              if (nodes[i].style.display !== "none") {
                nodes[i].style.setProperty("display", "none", "important");
              }
            }
          }
          hideOpenAppPrompts();
        }

        function guardLocation() {
          if (isBlockedURL(window.location.href)) {
            window.location.replace("/");
          }
        }

        var origPush = history.pushState;
        history.pushState = function(state, title, url) {
          if (url && isBlockedURL(url)) {
            return;
          }
          var out = origPush.apply(this, arguments);
          onRouteChanged();
          return out;
        };

        var origReplace = history.replaceState;
        history.replaceState = function(state, title, url) {
          if (url && isBlockedURL(url)) {
            return;
          }
          var out = origReplace.apply(this, arguments);
          onRouteChanged();
          return out;
        };

        window.addEventListener("popstate", function() {
          guardLocation();
          onRouteChanged();
        });

        document.addEventListener("click", function(event) {
          var el = event.target && event.target.closest ? event.target.closest("a[href]") : null;
          if (!el) { return; }
          var href = el.getAttribute("href");
          if (href && isBlockedURL(href)) {
            event.preventDefault();
            event.stopPropagation();
          }
        }, true);

        var origFetch = window.fetch;
        if (typeof origFetch === "function") {
          window.fetch = function(input, init) {
            var url = resolveFetchURL(input);
            var body = init ? init.body : null;
            if (isBlockedURL(url) || isBlockedBody(url, body) || isQuotaBlockedRequest(url, body)) {
              return Promise.resolve(emptyJSONResponse());
            }
            if (
              typeof Request !== "undefined" &&
              input instanceof Request &&
              (!init || init.body === undefined) &&
              isBlockedAPIPath(url)
            ) {
              var args = arguments;
              var self = this;
              return input.clone().text().then(function(text) {
                if (hasBlockedMarker(text) || isQuotaBlockedRequest(url, text)) {
                  return emptyJSONResponse();
                }
                return origFetch.apply(self, args);
              }, function() {
                return origFetch.apply(self, args);
              });
            }
            return origFetch.apply(this, arguments);
          };
        }

        var origOpen = XMLHttpRequest.prototype.open;
        XMLHttpRequest.prototype.open = function(method, url) {
          this.__cleanfeedUrl = url;
          return origOpen.apply(this, arguments);
        };

        var origSend = XMLHttpRequest.prototype.send;
        XMLHttpRequest.prototype.send = function(body) {
          var targetUrl = this.__cleanfeedUrl || "";
          if (
            isBlockedURL(targetUrl) ||
            isBlockedBody(targetUrl, body) ||
            isQuotaBlockedRequest(targetUrl, body)
          ) {
            try {
              Object.defineProperty(this, "readyState", { value: 4, configurable: true });
              Object.defineProperty(this, "status", { value: 200, configurable: true });
              Object.defineProperty(this, "responseText", { value: "{}", configurable: true });
              Object.defineProperty(this, "response", { value: "{}", configurable: true });
            } catch (_) {}
            this.dispatchEvent(new Event("readystatechange"));
            this.dispatchEvent(new ProgressEvent("load"));
            this.dispatchEvent(new ProgressEvent("loadend"));
            return;
          }
          return origSend.apply(this, arguments);
        };

      \(quotaSnippet)
        guardLocation();
        injectStyle();
        if (document.documentElement) {
          var observer = new MutationObserver(hideDynamicElements);
          observer.observe(document.documentElement, { childList: true, subtree: true });
        }
        document.addEventListener("DOMContentLoaded", function() {
          hideDynamicElements();
          onRouteChanged();
        });
      })();
      """
  }

  private static func instagramQuotaScript() -> String {
    """
        var quotaState = {
          viewedCount: 0,
          limit: \(PostQuota.instagramDailyLimit),
          locked: false,
          unlockInSeconds: 0,
          updatedAt: Date.now()
        };
        var seenPosts = {};
        var pendingTimers = {};
        var observedArticles = typeof WeakSet !== "undefined" ? new WeakSet() : null;
        var exemptPattern = /^\\/(direct|stories|accounts|challenge|oauth)(\\/|$)/i;
        var directPostPattern = /^\\/(?:[^\\/]+\\/)?(?:p|tv)\\/([^\\/]+)/i;
        var quotaFeedPathPattern = /^\\/api\\/v1\\/(feed\\/timeline|discover\\/topical_explore)/i;
        var quotaMarkers = ["feedtimeline", "polarisfeed", "exploregrid", "topical_explore"];
        var skipAuthorPattern = /^\\/(p|tv|explore|reels?|stories|direct|accounts)(\\/|$)/i;
        var articleObserver = null;
        var countdownTimer = null;

        function isQuotaExemptPath(pathname) {
          return exemptPattern.test(pathname || "");
        }

        function postQuotaEvent(postId) {
          if (!postId || seenPosts[postId]) { return; }
          seenPosts[postId] = true;
          try {
            var h = window.webkit && window.webkit.messageHandlers;
            if (h && h.cleanfeedQuota) {
              h.cleanfeedQuota.postMessage({ id: postId });
            }
          } catch (_) {}
        }

        function formatUnlockDelay() {
          var elapsed = (Date.now() - quotaState.updatedAt) / 1000;
          var left = Math.max(0, quotaState.unlockInSeconds - elapsed);
          var totalMinutes = Math.max(1, Math.ceil(left / 60));
          var hours = Math.floor(totalMinutes / 60);
          var minutes = totalMinutes % 60;
          if (hours <= 0) {
            return minutes + " min";
          }
          if (minutes === 0) {
            return hours + " hr";
          }
          return hours + " hr " + minutes + " min";
        }

        function ensureLockOverlay() {
          var el = document.getElementById("cleanfeed-quota-lock");
          if (el) { return el; }
          var host = document.body || document.documentElement;
          if (!host) { return null; }
          el = document.createElement("div");
          el.id = "cleanfeed-quota-lock";
          el.style.cssText = [
            "position:fixed",
            "inset:0",
            "z-index:2147483647",
            "display:flex",
            "align-items:center",
            "justify-content:center",
            "padding:24px",
            "color-scheme:light dark",
            "background:Canvas",
            "color:CanvasText",
            "font-family:-apple-system,BlinkMacSystemFont,sans-serif",
            "text-align:center"
          ].join(";");
          var card = document.createElement("div");
          card.style.cssText = "max-width:320px;width:100%;";
          var title = document.createElement("h1");
          title.textContent = "Daily limit reached";
          title.style.cssText = "font-size:22px;font-weight:700;margin:0 0 10px 0;";
          var summary = document.createElement("p");
          summary.id = "cleanfeed-quota-summary";
          summary.style.cssText = "font-size:15px;opacity:0.75;margin:0 0 8px 0;line-height:1.4;";
          var countdown = document.createElement("p");
          countdown.id = "cleanfeed-quota-timer";
          countdown.style.cssText = "font-size:15px;font-weight:600;margin:0 0 22px 0;";
          var link = document.createElement("a");
          link.href = "/direct/inbox/";
          link.textContent = "Open Messages";
          link.style.cssText = [
            "display:inline-block",
            "padding:12px 22px",
            "border-radius:999px",
            "background:CanvasText",
            "color:Canvas",
            "font-size:15px",
            "font-weight:600",
            "text-decoration:none"
          ].join(";");
          card.appendChild(title);
          card.appendChild(summary);
          card.appendChild(countdown);
          card.appendChild(link);
          el.appendChild(card);
          host.appendChild(el);
          return el;
        }

        function pauseActiveMedia() {
          var videos = document.querySelectorAll("video");
          for (var i = 0; i < videos.length; i++) {
            if (!videos[i].paused) {
              videos[i].pause();
            }
          }
        }

        function syncQuotaOverlay() {
          var existing = document.getElementById("cleanfeed-quota-lock");
          var shouldLock = quotaState.locked && !isQuotaExemptPath(window.location.pathname);
          if (!shouldLock) {
            if (existing) { existing.remove(); }
            if (countdownTimer) {
              clearInterval(countdownTimer);
              countdownTimer = null;
            }
            return;
          }
          pauseActiveMedia();
          var overlay = ensureLockOverlay();
          if (!overlay) { return; }
          var summary = document.getElementById("cleanfeed-quota-summary");
          var timerEl = document.getElementById("cleanfeed-quota-timer");
          if (summary) {
            summary.textContent = quotaState.viewedCount + " of " + quotaState.limit +
              " posts viewed in the last 24 hours.";
          }
          if (timerEl) {
            timerEl.textContent = "Unlocks in " + formatUnlockDelay();
          }
          if (!countdownTimer) {
            countdownTimer = setInterval(syncQuotaOverlay, 15000);
          }
        }

        window.__cleanfeedSetQuota = function(state) {
          if (!state) { return; }
          quotaState = {
            viewedCount: Number(state.viewedCount || 0),
            limit: Number(state.limit || \(PostQuota.instagramDailyLimit)),
            locked: Boolean(state.locked),
            unlockInSeconds: Number(state.unlockInSeconds || 0),
            updatedAt: Date.now()
          };
          syncQuotaOverlay();
        };

        isQuotaBlockedRequest = function(rawUrl, body) {
          if (!quotaState.locked || isQuotaExemptPath(window.location.pathname)) { return false; }
          var parsed = parseURL(rawUrl);
          if (!parsed || !matchesHost(parsed.hostname)) { return false; }
          if (quotaFeedPathPattern.test(parsed.pathname)) { return true; }
          var text = extractBodyText(body);
          if (!text || !isBlockedAPIPath(rawUrl)) { return false; }
          var lower = text.toLowerCase();
          for (var i = 0; i < quotaMarkers.length; i++) {
            if (lower.indexOf(quotaMarkers[i]) !== -1) { return true; }
          }
          return false;
        };

        function extractPostId(article) {
          var postLink = article.querySelector("a[href*=\\"/p/\\"], a[href*=\\"/tv/\\"]");
          if (postLink) {
            var parsedLink = parseURL(postLink.getAttribute("href"));
            if (parsedLink) {
              return parsedLink.pathname.toLowerCase().replace(/\\/+$/, "");
            }
          }
          var timeEl = article.querySelector("time[datetime]");
          var dt = timeEl ? (timeEl.getAttribute("datetime") || "") : "";
          var links = article.querySelectorAll("a[href^=\\"/\\"]");
          for (var i = 0; i < links.length; i++) {
            var href = links[i].getAttribute("href") || "";
            if (!skipAuthorPattern.test(href) && dt) {
              return href.toLowerCase().replace(/\\/+$/, "") + "@" + dt;
            }
          }
          var media = article.querySelector("img[src], video[src]");
          if (media) {
            var parsedMedia = parseURL(media.getAttribute("src"));
            if (parsedMedia) {
              return parsedMedia.pathname;
            }
          }
          return "";
        }

        function ensureArticleObserver() {
          if (articleObserver || typeof IntersectionObserver !== "function") { return; }
          articleObserver = new IntersectionObserver(function(entries) {
            if (quotaState.locked || isQuotaExemptPath(window.location.pathname)) { return; }
            for (var i = 0; i < entries.length; i++) {
              var entry = entries[i];
              var postId = extractPostId(entry.target);
              if (!postId || seenPosts[postId]) { continue; }
              if (entry.isIntersecting && entry.intersectionRatio >= 0.5) {
                if (!pendingTimers[postId]) {
                  pendingTimers[postId] = setTimeout((function(id) {
                    return function() {
                      delete pendingTimers[id];
                      if (!quotaState.locked && !isQuotaExemptPath(window.location.pathname)) {
                        postQuotaEvent(id);
                      }
                    };
                  })(postId), 500);
                }
              } else if (pendingTimers[postId]) {
                clearTimeout(pendingTimers[postId]);
                delete pendingTimers[postId];
              }
            }
          }, { threshold: 0.5 });
        }

        function scanArticles() {
          if (quotaState.locked || isQuotaExemptPath(window.location.pathname)) { return; }
          ensureArticleObserver();
          if (!articleObserver) { return; }
          var articles = document.querySelectorAll("article");
          for (var i = 0; i < articles.length; i++) {
            var article = articles[i];
            if (observedArticles && observedArticles.has(article)) { continue; }
            if (observedArticles) { observedArticles.add(article); }
            articleObserver.observe(article);
          }
        }

        function countDirectPostIfNeeded() {
          var p = window.location.pathname;
          if (isQuotaExemptPath(p)) { return; }
          var match = directPostPattern.exec(p);
          if (match && match[1]) {
            postQuotaEvent("/p/" + match[1].toLowerCase());
          }
        }

        function applyReelLockStyles(el) {
          el.setAttribute("data-cleanfeed-reel-lock", "1");
          if (el.style.overflowY !== "hidden") {
            el.style.setProperty("overflow-y", "hidden", "important");
            el.style.setProperty("overscroll-behavior", "none", "important");
            el.style.setProperty("touch-action", "pan-x", "important");
          }
        }

        function lockReelScrollers() {
          if (/^\\/stories(\\/|$)/i.test(window.location.pathname)) { return; }
          var dialogs = document.querySelectorAll("div[role=\\"dialog\\"]");
          for (var i = 0; i < dialogs.length; i++) {
            var dialog = dialogs[i];
            if (!dialog.querySelector("video")) { continue; }
            dialog.setAttribute("data-cleanfeed-reel-lock", "1");
            var inner = dialog.querySelectorAll("div, section, main");
            for (var j = 0; j < inner.length; j++) {
              var box = inner[j];
              if (box.querySelector("form, textarea, input")) { continue; }
              if (box.scrollHeight > box.clientHeight + 20) {
                applyReelLockStyles(box);
              }
            }
          }
          var containers = document.querySelectorAll("div, section, main");
          for (var k = 0; k < containers.length; k++) {
            var node = containers[k];
            if (node.getAttribute("data-cleanfeed-reel-lock") === "1") { continue; }
            if (!node.querySelector("video")) { continue; }
            var snap = window.getComputedStyle(node).scrollSnapType || "";
            if (snap.indexOf("y") !== -1) {
              applyReelLockStyles(node);
            }
          }
        }

        function isInsideLockedReel(target) {
          if (!target || !target.closest) { return false; }
          if (target.closest("form, textarea, input, [contenteditable]")) { return false; }
          if (target.closest("[data-cleanfeed-reel-lock=\\"1\\"]")) { return true; }
          var dialog = target.closest("div[role=\\"dialog\\"]");
          return Boolean(dialog && dialog.querySelector("video"));
        }

        function stopReelScroll(event) {
          if (isInsideLockedReel(event.target)) {
            event.preventDefault();
            event.stopPropagation();
          }
        }

        document.addEventListener("touchmove", stopReelScroll, { passive: false, capture: true });
        document.addEventListener("wheel", stopReelScroll, { passive: false, capture: true });

        onRouteChanged = function() {
          syncQuotaOverlay();
          countDirectPostIfNeeded();
          scanArticles();
          lockReelScrollers();
        };

        if (document.documentElement) {
          var quotaDomObserver = new MutationObserver(function() {
            scanArticles();
            lockReelScrollers();
          });
          quotaDomObserver.observe(document.documentElement, { childList: true, subtree: true });
        }
        onRouteChanged();
    """
  }

  private struct SiteConfig {
    let hostSuffixLiteral: String
    let pathRegexArrayLiteral: String
    let apiPathLiteral: String
    let bodyMarkersArrayLiteral: String
    let cssLiteral: String
    let domSelectorLiteral: String
  }

  private static func siteConfig(for site: Site) -> SiteConfig {
    let sharedAppCSS = [
      "a[href^=\"instagram:\"]",
      "a[href^=\"youtube:\"]",
      "a[href^=\"vnd.youtube:\"]",
      "a[href^=\"itms-apps\"]",
      "a[href*=\"apps.apple.com\"]",
      "a[href*=\"itunes.apple.com\"]",
    ]
    switch site {
    case .youtube:
      let css =
        (sharedAppCSS + [
          "ytm-reel-shelf-renderer",
          "ytd-reel-shelf-renderer",
          "ytm-shorts-lockup-view-model",
          "ytm-shorts-lockup-view-model-v2",
          "ytd-rich-section-renderer:has(ytd-reel-shelf-renderer)",
          "ytm-rich-section-renderer:has(ytm-reel-shelf-renderer)",
          "ytm-rich-section-renderer:has(ytm-shorts-lockup-view-model)",
          "ytm-pivot-bar-item-renderer:has(.pivot-shorts)",
          "ytm-pivot-bar-item-renderer[tab-identifier=\"FEshorts\"]",
          "ytd-mini-guide-entry-renderer[aria-label=\"Shorts\"]",
          "a[href^=\"/shorts\"]",
          "a[href*=\"/shorts/\"]",
          "a[href$=\"/shorts\"]",
          "ytm-mealbar-promo-renderer",
          ".mobile-topbar-header-open-app-button",
        ]).joined(separator: ",")
      let selectors = [
        "ytm-reel-shelf-renderer",
        "ytd-reel-shelf-renderer",
        "ytm-shorts-lockup-view-model",
        "ytm-shorts-lockup-view-model-v2",
        "ytm-pivot-bar-item-renderer[tab-identifier=\"FEshorts\"]",
        "a[href^=\"/shorts\"]",
        "a[href*=\"/shorts/\"]",
        "a[href$=\"/shorts\"]",
      ].joined(separator: ",")
      return SiteConfig(
        hostSuffixLiteral: jsonString("youtube.com"),
        pathRegexArrayLiteral: "[/^\\/shorts(\\/|$)/,/^\\/youtubei\\/v1\\/reel(\\/|$)/]",
        apiPathLiteral: jsonStringArray([RoutePolicy.youtubeBrowsePath]),
        bodyMarkersArrayLiteral: jsonStringArray([RoutePolicy.youtubeShortsMarker]),
        cssLiteral: jsonString("\(css){display:none!important;}"),
        domSelectorLiteral: jsonString(selectors)
      )
    case .instagram:
      let css =
        (sharedAppCSS + [
          "a[href=\"/reels/\"]",
          "a[href^=\"/reels/\"]",
          "a[href^=\"/reel/\"]",
          "a[href*=\"/reel/\"]",
          "a[href*=\"/reels/\"]",
          "a[href$=\"/reels\"]",
          "a[href$=\"/reel\"]",
          "[aria-label=\"Reels\"]",
          "[aria-label=\"Open app\"]",
          "[data-testid=\"open-in-app-banner\"]",
        ]).joined(separator: ",")
      let selectors = [
        "a[href=\"/reels/\"]",
        "a[href^=\"/reels/\"]",
        "a[href^=\"/reel/\"]",
        "a[href*=\"/reel/\"]",
        "a[href*=\"/reels/\"]",
        "a[href$=\"/reels\"]",
        "a[href$=\"/reel\"]",
        "[aria-label=\"Reels\"]",
      ].joined(separator: ",")
      let igRegexes = [
        "/^\\/reels?(\\/|$)/",
        "/^\\/[^\\/]+\\/reels?(\\/|$)/",
        "/^\\/api\\/v1\\/clips(\\/|$)/",
      ].joined(separator: ",")
      return SiteConfig(
        hostSuffixLiteral: jsonString("instagram.com"),
        pathRegexArrayLiteral: "[\(igRegexes)]",
        apiPathLiteral: jsonStringArray(RoutePolicy.instagramGraphQLPaths),
        bodyMarkersArrayLiteral: jsonStringArray(RoutePolicy.instagramGraphQLMarkers),
        cssLiteral: jsonString("\(css){display:none!important;}"),
        domSelectorLiteral: jsonString(selectors)
      )
    }
  }

  private static func jsonString(_ value: String) -> String {
    let encoded = try? JSONEncoder().encode([value])
    guard let data = encoded,
      let arrayText = String(data: data, encoding: .utf8),
      arrayText.count >= 2
    else {
      return "\"\""
    }
    return String(arrayText.dropFirst().dropLast())
  }

  private static func jsonStringArray(_ values: [String]) -> String {
    let encoded = try? JSONEncoder().encode(values)
    guard let data = encoded, let arrayText = String(data: data, encoding: .utf8) else {
      return "[]"
    }
    return arrayText
  }
}
