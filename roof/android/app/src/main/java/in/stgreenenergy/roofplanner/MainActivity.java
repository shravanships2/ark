/* ST Green Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
package in.stgreenenergy.roofplanner;

import android.Manifest;
import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.ClipData;
import android.content.Intent;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.net.Uri;
import android.os.Bundle;
import android.util.Base64;
import android.util.Log;
import android.view.ViewGroup;
import android.view.WindowManager;
import android.webkit.ConsoleMessage;
import android.webkit.JavascriptInterface;
import android.webkit.PermissionRequest;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.Toast;

import java.io.ByteArrayInputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;

/**
 * The whole app is the set of pages in assets/www (the same pages run in a browser). This activity
 * shows them full screen and gives them what a page cannot do by itself on a phone:
 * the camera for the height tool, a file picker, sharing a file or a text to another app,
 * opening WhatsApp or Maps, a picture shared from another app, and the Back button.
 * The pages are served from inside the app at https://appassets.androidplatform.net/www/, an
 * address that never leaves the phone, so the page has a secure origin and its own storage.
 */
public class MainActivity extends Activity {
    private static final String TAG = "RoofPlanner";
    private static final String HOST = "appassets.androidplatform.net";
    private static final String BASE = "https://" + HOST + "/";
    private static final int REQ_FILE = 11;
    private static final int REQ_CAMERA = 12;

    private WebView web;
    private ValueCallback<Uri[]> fileCallback;
    private PermissionRequest pendingPermission;
    private volatile String sharedImage = "";

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        buildWeb();
        takeIntent(getIntent());
        // a check run can open a page by name: adb shell am start ... --es path "index.html?demo=1"
        String path = getIntent() != null ? getIntent().getStringExtra("path") : null;
        if (path == null || !path.matches("[A-Za-z0-9_.?=&%-]+")) path = "index.html";
        web.loadUrl(BASE + "www/" + path);
    }

    /* The screen that shows the pages. Made again if the phone ever closes the page's own process. */
    private void buildWeb() {
        web = new WebView(this);
        web.setBackgroundColor(Color.rgb(242, 242, 247));
        setContentView(web);

        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setDatabaseEnabled(true);
        s.setMediaPlaybackRequiresUserGesture(false);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setSupportZoom(false);
        s.setBuiltInZoomControls(false);
        s.setDisplayZoomControls(false);
        s.setTextZoom(100); // the layout is made for the phone; the system font size must not break it
        web.setOverScrollMode(WebView.OVER_SCROLL_NEVER);
        web.setVerticalScrollBarEnabled(false);
        web.setHorizontalScrollBarEnabled(false);
        web.addJavascriptInterface(new Bridge(), "RoofNative");

        web.setWebViewClient(new WebViewClient() {
            @Override
            public WebResourceResponse shouldInterceptRequest(WebView view, WebResourceRequest request) {
                Uri u = request.getUrl();
                if (u == null || !HOST.equals(u.getHost())) return null;
                return serve(u.getPath());
            }

            @Override
            public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                Uri u = request.getUrl();
                if (u != null && HOST.equals(u.getHost())) return false;
                if (u != null) openExternal(u.toString());
                return true;
            }

            // The page runs in a process of its own. If the phone closes it (short of memory) or it
            // stops, the app does not go down with it: the page is started again. Plans are saved
            // on every change, so nothing is lost. (Android 8 and later call this.)
            @Override
            public boolean onRenderProcessGone(WebView view, RenderProcessGoneDetail detail) {
                Log.e(TAG, "the page's process is gone; starting the page again");
                restartWeb();
                return true;
            }
        });

        web.setWebChromeClient(new WebChromeClient() {
            @Override
            public void onPermissionRequest(final PermissionRequest request) {
                runOnUiThread(new Runnable() {
                    @Override
                    public void run() {
                        handlePermission(request);
                    }
                });
            }

            @Override
            public boolean onShowFileChooser(WebView view, ValueCallback<Uri[]> callback, FileChooserParams params) {
                if (fileCallback != null) fileCallback.onReceiveValue(null);
                fileCallback = callback;
                Intent pick = new Intent(Intent.ACTION_GET_CONTENT);
                pick.addCategory(Intent.CATEGORY_OPENABLE);
                String type = "*/*";
                String[] types = params != null ? params.getAcceptTypes() : null;
                if (types != null && types.length > 0 && types[0] != null && types[0].contains("/")) type = types[0];
                pick.setType(type);
                try {
                    startActivityForResult(Intent.createChooser(pick, "Choose a file"), REQ_FILE);
                } catch (ActivityNotFoundException e) {
                    fileCallback = null;
                    callback.onReceiveValue(null);
                }
                return true;
            }

            @Override
            public boolean onConsoleMessage(ConsoleMessage m) {
                Log.i(TAG, m.message() + " (" + m.sourceId() + ":" + m.lineNumber() + ")");
                return true;
            }
        });

    }

    private void restartWeb() {
        if (web != null) {
            ViewGroup parent = (ViewGroup) web.getParent();
            if (parent != null) parent.removeView(web);
            web.destroy();
            web = null;
        }
        fileCallback = null;
        pendingPermission = null;
        buildWeb();
        web.loadUrl(BASE + "www/index.html");
        Toast.makeText(this, "Roof Planner started again. Your plans are saved.", Toast.LENGTH_LONG).show();
    }

    /* ---- the pages, served from inside the app ---- */

    private WebResourceResponse serve(String path) {
        try {
            if (path == null || path.contains("..")) return notFound();
            if (path.startsWith("/shared/")) {
                File f = new File(ShareProvider.folder(this), new File(path).getName());
                if (!f.isFile()) return notFound();
                return ok(mime(path), new FileInputStream(f));
            }
            String p = path.startsWith("/") ? path.substring(1) : path;
            if (p.isEmpty() || p.endsWith("/")) p = p + "index.html";
            return ok(mime(p), getAssets().open(p));
        } catch (IOException e) {
            return notFound();
        }
    }

    private static WebResourceResponse ok(String mime, InputStream in) {
        Map<String, String> headers = new HashMap<String, String>();
        headers.put("Cache-Control", "no-cache");
        headers.put("Access-Control-Allow-Origin", "*");
        boolean text = mime.startsWith("text/") || mime.equals("application/javascript") || mime.equals("application/json")
                || mime.equals("image/svg+xml") || mime.equals("application/manifest+json");
        return new WebResourceResponse(mime, text ? "utf-8" : null, 200, "OK", headers, in);
    }

    private static WebResourceResponse notFound() {
        return new WebResourceResponse("text/plain", "utf-8", 404, "Not Found", new HashMap<String, String>(),
                new ByteArrayInputStream(new byte[0]));
    }

    private static String mime(String path) {
        String p = path.toLowerCase(Locale.ROOT);
        int q = p.indexOf('?');
        if (q >= 0) p = p.substring(0, q);
        if (p.endsWith(".html")) return "text/html";
        if (p.endsWith(".js") || p.endsWith(".mjs")) return "application/javascript";
        if (p.endsWith(".css")) return "text/css";
        if (p.endsWith(".json")) return "application/json";
        if (p.endsWith(".png")) return "image/png";
        if (p.endsWith(".jpg") || p.endsWith(".jpeg")) return "image/jpeg";
        if (p.endsWith(".webp")) return "image/webp";
        if (p.endsWith(".svg")) return "image/svg+xml";
        if (p.endsWith(".ttf")) return "font/ttf";
        if (p.endsWith(".woff2")) return "font/woff2";
        if (p.endsWith(".ico")) return "image/x-icon";
        if (p.endsWith(".webmanifest")) return "application/manifest+json";
        if (p.endsWith(".txt")) return "text/plain";
        return "application/octet-stream";
    }

    /* ---- the camera, for the height tool ---- */

    private void handlePermission(PermissionRequest request) {
        boolean camera = false;
        for (String r : request.getResources()) {
            if (PermissionRequest.RESOURCE_VIDEO_CAPTURE.equals(r)) camera = true;
        }
        if (!camera) {
            request.deny();
            return;
        }
        if (checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) {
            request.grant(new String[] { PermissionRequest.RESOURCE_VIDEO_CAPTURE });
        } else {
            if (pendingPermission != null) pendingPermission.deny();
            pendingPermission = request;
            requestPermissions(new String[] { Manifest.permission.CAMERA }, REQ_CAMERA);
        }
    }

    @Override
    public void onRequestPermissionsResult(int code, String[] permissions, int[] results) {
        super.onRequestPermissionsResult(code, permissions, results);
        if (code != REQ_CAMERA || pendingPermission == null) return;
        if (results.length > 0 && results[0] == PackageManager.PERMISSION_GRANTED) {
            pendingPermission.grant(new String[] { PermissionRequest.RESOURCE_VIDEO_CAPTURE });
        } else {
            pendingPermission.deny();
        }
        pendingPermission = null;
    }

    /* ---- the file picker ---- */

    @Override
    protected void onActivityResult(int code, int result, Intent data) {
        super.onActivityResult(code, result, data);
        if (code != REQ_FILE || fileCallback == null) return;
        Uri[] out = null;
        if (result == RESULT_OK && data != null) {
            if (data.getData() != null) {
                out = new Uri[] { data.getData() };
            } else if (data.getClipData() != null) {
                ClipData clip = data.getClipData();
                out = new Uri[clip.getItemCount()];
                for (int i = 0; i < out.length; i++) out[i] = clip.getItemAt(i).getUri();
            }
        }
        fileCallback.onReceiveValue(out);
        fileCallback = null;
    }

    /* ---- a picture shared to the app from another app ---- */

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        if (takeIntent(intent) && web != null) {
            web.evaluateJavascript("window.RoofApp&&RoofApp.sharedImage&&RoofApp.sharedImage()", null);
        }
    }

    private boolean takeIntent(Intent intent) {
        if (intent == null || !Intent.ACTION_SEND.equals(intent.getAction())) return false;
        Uri uri = null;
        try {
            Object extra = intent.getExtras() != null ? intent.getExtras().get(Intent.EXTRA_STREAM) : null;
            if (extra instanceof Uri) uri = (Uri) extra;
        } catch (RuntimeException e) {
            Log.e(TAG, "shared picture", e);
        }
        if (uri == null) return false;
        String type = intent.getType();
        String name = "in-" + System.currentTimeMillis() + ("image/png".equals(type) ? ".png" : ".jpg");
        File dir = ShareProvider.folder(this);
        if (!dir.isDirectory() && !dir.mkdirs()) return false;
        InputStream in = null;
        OutputStream out = null;
        try {
            in = getContentResolver().openInputStream(uri);
            if (in == null) return false;
            out = new FileOutputStream(new File(dir, name));
            byte[] buf = new byte[65536];
            int n;
            while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
            sharedImage = BASE + "shared/" + name;
            return true;
        } catch (Exception e) {
            Log.e(TAG, "shared picture", e);
            return false;
        } finally {
            try { if (in != null) in.close(); } catch (IOException ignored) { }
            try { if (out != null) out.close(); } catch (IOException ignored) { }
        }
    }

    /* ---- other apps ---- */

    private void openExternal(String url) {
        try {
            Intent view = new Intent(Intent.ACTION_VIEW, Uri.parse(url));
            view.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            startActivity(view);
        } catch (Exception e) {
            Log.e(TAG, "cannot open " + url, e);
        }
    }

    private void startChooser(Intent send) {
        try {
            startActivity(Intent.createChooser(send, "Send with"));
        } catch (Exception e) {
            Log.e(TAG, "cannot share", e);
        }
    }

    /* ---- Back: the page decides (close a sheet, leave a tool); at its first screen the app steps back ---- */

    @Override
    public void onBackPressed() {
        if (web == null) {
            super.onBackPressed();
            return;
        }
        web.evaluateJavascript(
                "(function(){try{return !!(window.RoofApp&&RoofApp.back&&RoofApp.back())}catch(e){return false}})()",
                new ValueCallback<String>() {
                    @Override
                    public void onReceiveValue(String value) {
                        if (!"true".equals(value)) moveTaskToBack(true);
                    }
                });
    }

    @Override
    protected void onPause() {
        super.onPause();
        if (web != null) {
            web.evaluateJavascript("window.RoofApp&&RoofApp.pause&&RoofApp.pause()", null);
            web.onPause();
        }
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (web != null) {
            web.onResume();
            web.evaluateJavascript("window.RoofApp&&RoofApp.resume&&RoofApp.resume()", null);
        }
    }

    @Override
    protected void onDestroy() {
        if (web != null) {
            web.destroy();
            web = null;
        }
        super.onDestroy();
    }

    /* ---- what the pages can ask the phone for: window.RoofNative ---- */

    private class Bridge {
        /** "5.0.0 (12)": the version and the build number. */
        @JavascriptInterface
        public String version() {
            try {
                PackageInfo info = getPackageManager().getPackageInfo(getPackageName(), 0);
                return info.versionName + " (" + info.versionCode + ")";
            } catch (Exception e) {
                return "";
            }
        }

        /** Sends a text to another app (WhatsApp and the rest of the share sheet). */
        @JavascriptInterface
        public void shareText(final String text) {
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    Intent send = new Intent(Intent.ACTION_SEND);
                    send.setType("text/plain");
                    send.putExtra(Intent.EXTRA_TEXT, text == null ? "" : text);
                    startChooser(send);
                }
            });
        }

        /** Sends a file (given as base64) to another app, with a caption when the app takes one. */
        @JavascriptInterface
        public boolean shareFile(String name, final String mime, String base64, final String text) {
            try {
                File dir = ShareProvider.folder(MainActivity.this);
                if (!dir.isDirectory() && !dir.mkdirs()) return false;
                String safe = (name == null || name.isEmpty() ? "file" : name).replaceAll("[^A-Za-z0-9._ -]", "_");
                File file = new File(dir, safe);
                FileOutputStream out = new FileOutputStream(file);
                try {
                    out.write(Base64.decode(base64, Base64.DEFAULT));
                } finally {
                    out.close();
                }
                final Uri uri = ShareProvider.uriFor(MainActivity.this, file);
                runOnUiThread(new Runnable() {
                    @Override
                    public void run() {
                        Intent send = new Intent(Intent.ACTION_SEND);
                        send.setType(mime == null || mime.isEmpty() ? "application/octet-stream" : mime);
                        send.putExtra(Intent.EXTRA_STREAM, uri);
                        if (text != null && !text.isEmpty()) send.putExtra(Intent.EXTRA_TEXT, text);
                        send.setClipData(ClipData.newRawUri("", uri));
                        send.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
                        startChooser(send);
                    }
                });
                return true;
            } catch (Exception e) {
                Log.e(TAG, "shareFile", e);
                return false;
            }
        }

        /** Opens a link in the app that handles it: WhatsApp (wa.me), Maps (geo:), the browser. */
        @JavascriptInterface
        public void openUrl(final String url) {
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    openExternal(url);
                }
            });
        }

        /** The address of a picture another app shared to this one, once; empty when there is none. */
        @JavascriptInterface
        public String takeSharedImage() {
            String s = sharedImage;
            sharedImage = "";
            return s;
        }

        /** Keeps the screen on while a tool needs it (the height tool, the sun playing). */
        @JavascriptInterface
        public void keepAwake(final boolean on) {
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    if (on) getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
                    else getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
                }
            });
        }

        /** Has the phone a camera this app may use? */
        /* a short buzz under the finger when a block clicks into place */
        @JavascriptInterface
        public void vibrate(int ms) {
            try {
                android.os.Vibrator v = (android.os.Vibrator) getSystemService(VIBRATOR_SERVICE);
                if (v == null || !v.hasVibrator()) return;
                int t = Math.max(1, Math.min(ms, 60));
                if (android.os.Build.VERSION.SDK_INT >= 26) v.vibrate(android.os.VibrationEffect.createOneShot(t, android.os.VibrationEffect.DEFAULT_AMPLITUDE));
                else v.vibrate(t);
            } catch (Exception e) {
                // no motor, or not allowed: nothing to do
            }
        }

        @JavascriptInterface
        public boolean hasCamera() {
            return getPackageManager().hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY);
        }
    }
}
