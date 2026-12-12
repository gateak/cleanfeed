// Builds the document-start user script that blocks SPA routes and hides UI elements.
import Foundation

public enum PageScript {
  public static func source(for site: Site) -> String {
    let config = siteConfig(for: site)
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
          return origPush.apply(this, arguments);
        };

        var origReplace = history.replaceState;
        history.replaceState = function(state, title, url) {
          if (url && isBlockedURL(url)) {
            return;
          }
          return origReplace.apply(this, arguments);
        };

        window.addEventListener("popstate", guardLocation);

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
            if (isBlockedURL(url) || isBlockedBody(url, body)) {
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
                if (hasBlockedMarker(text)) {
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
          if (isBlockedURL(targetUrl) || isBlockedBody(targetUrl, body)) {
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

        guardLocation();
        injectStyle();
        if (document.documentElement) {
          var observer = new MutationObserver(hideDynamicElements);
          observer.observe(document.documentElement, { childList: true, subtree: true });
        }
        document.addEventListener("DOMContentLoaded", hideDynamicElements);
      })();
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
