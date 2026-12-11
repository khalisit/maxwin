import 'dart:async';
import 'dart:io' show Platform;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

const String kAppName = 'MaxWin';
const String kAppUrl = 'https://api.maxwiniq.com';
const Color kBrandColor = Color(0xFF0B1F3A);
const Color kAccentColor = Color(0xFF1E88E5);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isAndroid) {
    await InAppWebViewController.setWebContentsDebuggingEnabled(false);
  }

  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.white,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarContrastEnforced: false,
      systemStatusBarContrastEnforced: false,
    ),
  );

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  runApp(const MaxWinApp());
}

class MaxWinApp extends StatelessWidget {
  const MaxWinApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kAppName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: kAccentColor,
          brightness: Brightness.light,
          primary: kBrandColor,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
      ),
      home: const AppShell(),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  InAppWebViewController? _controller;
  PullToRefreshController? _pullToRefreshController;

  bool _booting = true;
  bool _pageLoading = true;
  bool _hasError = false;
  bool _isOffline = false;
  double _progress = 0;
  String? _errorMessage;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pullToRefreshController = PullToRefreshController(
      settings: PullToRefreshSettings(
        color: kAccentColor,
        backgroundColor: Colors.white,
      ),
      onRefresh: () async {
        if (_controller != null) {
          await _controller!.reload();
        }
      },
    );
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await _checkConnectivity();
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final offline = results.every((r) => r == ConnectivityResult.none);
      if (offline != _isOffline && mounted) {
        setState(() => _isOffline = offline);
        if (!offline && _hasError) {
          _reload();
        }
      }
    });

    // Brief branded splash so launch feels native, not like opening a browser.
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (mounted) {
      setState(() => _booting = false);
    }
  }

  Future<void> _checkConnectivity() async {
    final results = await Connectivity().checkConnectivity();
    _isOffline = results.every((r) => r == ConnectivityResult.none);
  }

  InAppWebViewSettings _settings() {
    return InAppWebViewSettings(
      javaScriptEnabled: true,
      domStorageEnabled: true,
      databaseEnabled: true,
      cacheEnabled: true,
      // ignore: deprecated_member_use
      clearCache: false,
      mediaPlaybackRequiresUserGesture: false,
      allowsInlineMediaPlayback: true,
      javaScriptCanOpenWindowsAutomatically: true,
      supportMultipleWindows: false,
      useShouldOverrideUrlLoading: true,
      thirdPartyCookiesEnabled: true,
      sharedCookiesEnabled: Platform.isIOS,
      allowsBackForwardNavigationGestures: true,
      disableHorizontalScroll: false,
      disableVerticalScroll: false,
      verticalScrollBarEnabled: false,
      horizontalScrollBarEnabled: false,
      disableDefaultErrorPage: true,
      transparentBackground: false,
      useHybridComposition: true,
      mixedContentMode: MixedContentMode.MIXED_CONTENT_COMPATIBILITY_MODE,
      allowContentAccess: true,
      allowFileAccess: true,
      geolocationEnabled: false,
      supportZoom: false,
      builtInZoomControls: false,
      displayZoomControls: false,
      overScrollMode: OverScrollMode.NEVER,
      preferredContentMode: UserPreferredContentMode.MOBILE,
      applicationNameForUserAgent: ' MaxWinApp',
    );
  }

  Future<void> _reload() async {
    await _checkConnectivity();
    if (_isOffline) {
      if (mounted) {
        setState(() {
          _hasError = true;
          _errorMessage = 'هیچ پەیوەندییەکی ئینتەرنێت نییە';
          _pageLoading = false;
        });
      }
      await _pullToRefreshController?.endRefreshing();
      return;
    }

    setState(() {
      _hasError = false;
      _errorMessage = null;
      _pageLoading = true;
      _progress = 0;
    });

    await _controller?.loadUrl(urlRequest: URLRequest(url: WebUri(kAppUrl)));
  }

  Future<void> _openExternal(Uri uri) async {
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<bool> _handleBack() async {
    if (_controller != null && await _controller!.canGoBack()) {
      await _controller!.goBack();
      return false;
    }
    return true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkConnectivity();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connectivitySub?.cancel();
    _pullToRefreshController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldExit = await _handleBack();
        if (shouldExit && context.mounted) {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        // White top status inset only; bottom stays edge-to-edge.
        body: SafeArea(
          top: true,
          bottom: false,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (!_booting) _buildWebLayer(),
              if (_booting || (_pageLoading && !_hasError && !_isOffline))
                _buildLoadingOverlay(),
              if (!_booting && (_hasError || _isOffline)) _buildErrorOverlay(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWebLayer() {
    return InAppWebView(
      initialUrlRequest: URLRequest(url: WebUri(kAppUrl)),
      initialSettings: _settings(),
      pullToRefreshController: _pullToRefreshController,
      onWebViewCreated: (controller) {
        _controller = controller;
      },
      onLoadStart: (controller, url) {
        if (!mounted) return;
        setState(() {
          _pageLoading = true;
          _hasError = false;
          _errorMessage = null;
        });
      },
      onProgressChanged: (controller, progress) {
        if (!mounted) return;
        setState(() => _progress = progress / 100);
        if (progress >= 100) {
          _pullToRefreshController?.endRefreshing();
        }
      },
      onLoadStop: (controller, url) async {
        await _pullToRefreshController?.endRefreshing();
        if (!mounted) return;
        setState(() {
          _pageLoading = false;
          _progress = 1;
        });
      },
      onReceivedError: (controller, request, error) async {
        await _pullToRefreshController?.endRefreshing();
        if (request.isForMainFrame == true && mounted) {
          setState(() {
            _hasError = true;
            _pageLoading = false;
            _errorMessage = error.description;
          });
        }
      },
      onReceivedHttpError: (controller, request, response) async {
        final code = response.statusCode ?? 0;
        if (request.isForMainFrame == true && code >= 500 && mounted) {
          setState(() {
            _hasError = true;
            _pageLoading = false;
            _errorMessage = 'هەڵەی سێرڤەر ($code)';
          });
        }
      },
      shouldOverrideUrlLoading: (controller, action) async {
        final uri = action.request.url;
        if (uri == null) return NavigationActionPolicy.ALLOW;

        final scheme = uri.scheme.toLowerCase();
        if (scheme == 'mailto' ||
            scheme == 'tel' ||
            scheme == 'sms' ||
            scheme == 'whatsapp' ||
            scheme == 'intent') {
          await _openExternal(Uri.parse(uri.toString()));
          return NavigationActionPolicy.CANCEL;
        }

        if (scheme == 'http' || scheme == 'https') {
          // Keep http(s) navigation in-app so login/payment flows stay seamless.
          return NavigationActionPolicy.ALLOW;
        }

        await _openExternal(Uri.parse(uri.toString()));
        return NavigationActionPolicy.CANCEL;
      },
      onPermissionRequest: (controller, request) async {
        final allowed = request.resources
            .where(
              (r) =>
                  r != PermissionResourceType.MICROPHONE &&
                  r != PermissionResourceType.CAMERA_AND_MICROPHONE,
            )
            .toList();
        if (allowed.contains(PermissionResourceType.CAMERA)) {
          try {
            final status = await Permission.camera.request();
            if (!status.isGranted) {
              allowed.remove(PermissionResourceType.CAMERA);
            }
          } catch (_) {
            allowed.remove(PermissionResourceType.CAMERA);
          }
        }
        return PermissionResponse(
          resources: allowed,
          action: allowed.isEmpty
              ? PermissionResponseAction.DENY
              : PermissionResponseAction.GRANT,
        );
      },
      onGeolocationPermissionsShowPrompt: (controller, origin) async {
        return GeolocationPermissionShowPromptResponse(
          origin: origin,
          allow: false,
          retain: true,
        );
      },
    );
  }

  Widget _buildLoadingOverlay() {
    return ColoredBox(
      color: Colors.white,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: Image.asset(
                'assets/images/logo.png',
                width: 112,
                height: 112,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 28),
            const Text(
              kAppName,
              style: TextStyle(
                color: Color(0xFF1A1A1A),
                fontSize: 28,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: 160,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: _booting ? null : (_progress > 0 ? _progress : null),
                  minHeight: 4,
                  backgroundColor: const Color(0xFFE8E8E8),
                  color: const Color(0xFFE53935),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorOverlay() {
    return ColoredBox(
      color: kBrandColor,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Image.asset(
                  'assets/images/logo.png',
                  width: 88,
                  height: 88,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                _isOffline ? 'ئۆفلاینیت' : 'نەتوانرا بکرێتەوە',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _isOffline
                    ? 'تکایە پەیوەندی ئینتەرنێت بپشکنە و دووبارە هەوڵ بدە.'
                    : (_errorMessage ?? 'هەڵەیەک ڕوویدا. دووبارە هەوڵ بدە.'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 28),
              FilledButton(
                onPressed: _reload,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: kBrandColor,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'دووبارە هەوڵ بدە',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
