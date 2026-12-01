{{flutter_js}}
{{flutter_build_config}}

// Load CanvasKit from this app's own server. The default is www.gstatic.com,
// which the Content-Security-Policy in index.html blocks (blank white page).
_flutter.loader.load({
  config: {
    canvasKitBaseUrl: "canvaskit/",
  },
});
