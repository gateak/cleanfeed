// Builds the document-start user script that blocks SPA routes and hides UI elements.
import Foundation

public enum PageScript {
  public static func source(for site: Site) -> String {
    let config = siteConfig(for: site)
    let backgroundSnippet = site == .youtube ? youtubeBackgroundPlayScript() : ""
    let budgetSnippet = site == .instagram ? instagramFeedBudgetScript() : ""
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
        var onRouteChanged = function() {};
        var isBudgetBlockedRequest = function() { return false; };
        var domTimer = null;

      \(backgroundSnippet)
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

        function extractOperationTarget(bodyText) {
          var match = /(?:^|&)fb_api_req_friendly_name=([^&]+)/i.exec(bodyText);
          if (match && match[1]) {
            try {
              return decodeURIComponent(match[1].replace(/\\+/g, " ")).toLowerCase();
            } catch (_) {
              return match[1].toLowerCase();
            }
          }
          var trimmed = bodyText.trim();
          if (trimmed.charAt(0) === "{") {
            try {
              var parsed = JSON.parse(trimmed);
              if (parsed && typeof parsed.operationName === "string") {
                return parsed.operationName.toLowerCase();
              }
            } catch (_) {}
          }
          return bodyText.toLowerCase();
        }

        function hasBlockedMarker(bodyText) {
          if (typeof bodyText !== "string" || !bodyText) { return false; }
          var target = extractOperationTarget(bodyText);
          for (var j = 0; j < bodyMarkers.length; j++) {
            if (target.indexOf(bodyMarkers[j]) !== -1) { return true; }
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

        function runDomPass() {
          domTimer = null;
          hideDynamicElements();
          onRouteChanged();
        }

        function scheduleDomPass() {
          if (domTimer !== null) { return; }
          domTimer = setTimeout(runDomPass, 150);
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
          scheduleDomPass();
          return out;
        };

        var origReplace = history.replaceState;
        history.replaceState = function(state, title, url) {
          if (url && isBlockedURL(url)) {
            return;
          }
          var out = origReplace.apply(this, arguments);
          onRouteChanged();
          scheduleDomPass();
          return out;
        };

        window.addEventListener("popstate", function() {
          guardLocation();
          onRouteChanged();
          scheduleDomPass();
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
            if (isBlockedURL(url) || isBlockedBody(url, body) || isBudgetBlockedRequest(url, body)) {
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
                if (hasBlockedMarker(text) || isBudgetBlockedRequest(url, text)) {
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
            isBudgetBlockedRequest(targetUrl, body)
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

      \(budgetSnippet)
        guardLocation();
        injectStyle();
        if (document.documentElement) {
          var observer = new MutationObserver(scheduleDomPass);
          observer.observe(document.documentElement, { childList: true, subtree: true });
        }
        document.addEventListener("DOMContentLoaded", runDomPass);
      })();
      """
  }

  private static func youtubeBackgroundPlayScript() -> String {
    """
        var activeVideo = null;
        var shouldKeepPlaying = false;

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
    """
  }

  private static func instagramFeedBudgetScript() -> String {
    let defaultAllow = Int(FeedBudget.instagramAllowSeconds)
    return """
          var budgetState = {
            usedSeconds: 0,
            allowSeconds: \(defaultAllow),
            remainingSeconds: \(defaultAllow),
            locked: false,
            unlockInSeconds: 0,
            updatedAt: Date.now()
          };
          var budgetFeedPathPattern = /^\\/api\\/v1\\/(feed\\/timeline|discover\\/topical_explore)/i;
          var budgetMarkers = ["feedtimeline", "polarisfeed", "exploregrid", "topical_explore"];
          var budgetUiActive = false;
          var countdownTimer = null;

          function isHomeFeedPath(pathname) {
            var p = (pathname || "/").replace(/\\/+$/, "") || "/";
            return p === "/";
          }

          function isExplorePath(pathname) {
            return /^\\/explore(\\/|$)/i.test(pathname || "");
          }

          function searchInput() {
            return document.querySelector("input[type=\\"search\\"], input[placeholder*=\\"Search\\" i]");
          }

          function hasSearchQuery() {
            var input = searchInput();
            return Boolean(input && input.value && input.value.trim().length > 0);
          }

          function isSearchFocused() {
            var input = searchInput();
            return Boolean(input && document.activeElement === input);
          }

          function isOnCountedFeed() {
            var p = window.location.pathname;
            if (isHomeFeedPath(p)) { return true; }
            if (isExplorePath(p)) { return !hasSearchQuery() && !isSearchFocused(); }
            return false;
          }

          function isOnLockedExplore() {
            return isExplorePath(window.location.pathname) && !hasSearchQuery();
          }

          function formatUnlockDelay() {
            var elapsed = (Date.now() - budgetState.updatedAt) / 1000;
            var left = Math.max(0, budgetState.unlockInSeconds - elapsed);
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

          function ensureBudgetNotice(host) {
            var el = document.getElementById("cleanfeed-budget-notice");
            if (el) {
              if (el.parentElement !== host) { host.appendChild(el); }
              return el;
            }
            el = document.createElement("div");
            el.id = "cleanfeed-budget-notice";
            el.style.cssText = [
              "margin:24px auto",
              "max-width:340px",
              "padding:24px 20px",
              "border-radius:16px",
              "color-scheme:light dark",
              "background:Canvas",
              "color:CanvasText",
              "border:1px solid rgba(128,128,128,0.28)",
              "font-family:-apple-system,BlinkMacSystemFont,sans-serif",
              "text-align:center"
            ].join(";");
            var title = document.createElement("h2");
            title.textContent = "Feed paused";
            title.style.cssText = "font-size:20px;font-weight:700;margin:0 0 8px 0;";
            var summary = document.createElement("p");
            summary.id = "cleanfeed-budget-summary";
            summary.style.cssText = "font-size:15px;margin:0 0 8px 0;line-height:1.4;";
            var hint = document.createElement("p");
            hint.textContent = "Search, profiles, Stories, and Messages stay open.";
            hint.style.cssText = "font-size:14px;opacity:0.7;margin:0;line-height:1.4;";
            el.appendChild(title);
            el.appendChild(summary);
            el.appendChild(hint);
            host.appendChild(el);
            return el;
          }

          function restoreBudgetHiddenElements() {
            var hidden = document.querySelectorAll("[data-cleanfeed-budget-hidden=\\"1\\"]");
            for (var i = 0; i < hidden.length; i++) {
              hidden[i].removeAttribute("data-cleanfeed-budget-hidden");
              hidden[i].style.removeProperty("display");
            }
          }

          function hideWithBudgetFlag(nodes) {
            for (var i = 0; i < nodes.length; i++) {
              var node = nodes[i];
              if (node.getAttribute("data-cleanfeed-budget-hidden") !== "1") {
                node.setAttribute("data-cleanfeed-budget-hidden", "1");
                node.style.setProperty("display", "none", "important");
              }
            }
          }

          function pauseFeedVideos(selector) {
            var videos = document.querySelectorAll(selector);
            for (var i = 0; i < videos.length; i++) {
              if (!videos[i].paused) {
                videos[i].pause();
              }
            }
          }

          function syncFeedBudgetUI() {
            var p = window.location.pathname;
            var shouldHideHome = budgetState.locked && isHomeFeedPath(p);
            var shouldHideExplore = budgetState.locked && isOnLockedExplore();

            if (!shouldHideHome && !shouldHideExplore) {
              if (!budgetUiActive) { return; }
              budgetUiActive = false;
              restoreBudgetHiddenElements();
              var existingNotice = document.getElementById("cleanfeed-budget-notice");
              if (existingNotice) { existingNotice.remove(); }
              if (countdownTimer) {
                clearInterval(countdownTimer);
                countdownTimer = null;
              }
              return;
            }

            budgetUiActive = true;
            if (shouldHideHome) {
              pauseFeedVideos("main article video");
              hideWithBudgetFlag(document.querySelectorAll("main article"));
            } else if (shouldHideExplore) {
              pauseFeedVideos("main video");
              var gridLinks = document.querySelectorAll("main a[href^=\\"/p/\\"], main a[href^=\\"/reel/\\"]");
              hideWithBudgetFlag(gridLinks);
            }

            var host = document.querySelector("main") || document.body;
            if (!host) { return; }
            ensureBudgetNotice(host);
            var summary = document.getElementById("cleanfeed-budget-summary");
            if (summary) {
              summary.textContent = "10 min feed limit used. Unlocks in " + formatUnlockDelay() + ".";
            }
            if (!countdownTimer) {
              countdownTimer = setInterval(syncFeedBudgetUI, 15000);
            }
          }

          window.__cleanfeedSetBudget = function(state) {
            if (!state) { return; }
            budgetState = {
              usedSeconds: Number(state.usedSeconds || 0),
              allowSeconds: Number(state.allowSeconds || \(defaultAllow)),
              remainingSeconds: Number(state.remainingSeconds || 0),
              locked: Boolean(state.locked),
              unlockInSeconds: Number(state.unlockInSeconds || 0),
              updatedAt: Date.now()
            };
            syncFeedBudgetUI();
          };

          setInterval(function() {
            if (budgetState.locked || !document.hasFocus()) { return; }
            if (!isOnCountedFeed()) { return; }
            try {
              var h = window.webkit && window.webkit.messageHandlers;
              if (h && h.cleanfeedBudget) {
                h.cleanfeedBudget.postMessage({ seconds: 5 });
              }
            } catch (_) {}
          }, 5000);

          isBudgetBlockedRequest = function(rawUrl, body) {
            if (!budgetState.locked) { return false; }
            var p = window.location.pathname;
            if (!isHomeFeedPath(p) && !isOnLockedExplore()) { return false; }
            var parsed = parseURL(rawUrl);
            if (!parsed || !matchesHost(parsed.hostname)) { return false; }
            if (budgetFeedPathPattern.test(parsed.pathname)) { return true; }
            var text = extractBodyText(body);
            if (!text || !isBlockedAPIPath(rawUrl)) { return false; }
            var target = extractOperationTarget(text);
            for (var i = 0; i < budgetMarkers.length; i++) {
              if (target.indexOf(budgetMarkers[i]) !== -1) { return true; }
            }
            return false;
          };

          function applyReelLockStyles(el) {
            el.setAttribute("data-cleanfeed-reel-lock", "1");
            if (el.style.overflowY !== "hidden") {
              el.style.setProperty("overflow-y", "hidden", "important");
              el.style.setProperty("overscroll-behavior", "none", "important");
              el.style.setProperty("touch-action", "pan-x", "important");
            }
          }

          function lockReelScrollers() {
            var path = window.location.pathname;
            if (/^\\/stories(\\/|$)/i.test(path)) { return; }
            var isReelOrDirect = /^\\/(direct|reels?)(\\/|$)/i.test(path);
            var dialogs = document.querySelectorAll("div[role=\\"dialog\\"]");
            for (var i = 0; i < dialogs.length; i++) {
              var dialog = dialogs[i];
              if (
                !dialog.querySelector("video") ||
                dialog.querySelector("form, input, textarea, [contenteditable]")
              ) {
                continue;
              }
              var inner = dialog.querySelectorAll("div, section, main");
              for (var j = 0; j < inner.length; j++) {
                var box = inner[j];
                if (box.getAttribute("data-cleanfeed-reel-lock") === "1") { continue; }
                if (box.querySelector("form, input, textarea, [contenteditable]")) { continue; }
                var snap = window.getComputedStyle(box).scrollSnapType || "";
                var isVerticalSnap = /^(y|block)\\b/i.test(snap);
                if (isVerticalSnap || (isReelOrDirect && box.scrollHeight > box.clientHeight + 20)) {
                  dialog.setAttribute("data-cleanfeed-reel-lock", "1");
                  applyReelLockStyles(box);
                }
              }
            }
          }

          function isInsideLockedReel(target) {
            if (!target || !target.closest) { return false; }
            if (target.closest("form, textarea, input, [contenteditable]")) { return false; }
            return Boolean(target.closest("[data-cleanfeed-reel-lock=\\"1\\"]"));
          }

          function stopReelScroll(event) {
            if (isInsideLockedReel(event.target)) {
              event.preventDefault();
              event.stopPropagation();
            }
          }

          document.addEventListener("touchmove", stopReelScroll, { passive: false, capture: true });
          document.addEventListener("wheel", stopReelScroll, { passive: false, capture: true });
          document.addEventListener("input", function(event) {
            if (event.target && event.target.tagName === "INPUT") {
              syncFeedBudgetUI();
            }
          }, true);

          onRouteChanged = function() {
            syncFeedBudgetUI();
            lockReelScrollers();
          };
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
    let inputZoomFix =
      "input[type=\"text\"],input[type=\"search\"],textarea{font-size:16px!important;}"
    let overscrollFix = "html,body{overscroll-behavior-x:none;}"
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
        cssLiteral: jsonString("\(css){display:none!important;}\(inputZoomFix)\(overscrollFix)"),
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
        cssLiteral: jsonString("\(css){display:none!important;}\(inputZoomFix)\(overscrollFix)"),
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
