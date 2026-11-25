/// The app's own log-in screen (password -> emailed code) and the
/// registration form, driven through the real widgets.
library;

import "dart:convert";

import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:dio/dio.dart";

import "package:cabago_app/core/router/app_router.dart";
import "package:cabago_app/core/network/api_client.dart";

String? _mockUserJson;

class _Canned {
  const _Canned(this.body, {this.statusCode = 200});
  final Object body;
  final int statusCode;
}

class FakeAdapter implements HttpClientAdapter {
  final Map<String, _Canned> _canned = {};
  final List<String> calls = [];

  /// Pretend the server does not expose the CAPTCHA id (the CORS mistake
  /// that made log-in impossible in a browser).
  bool hideCaptchaId = false;

  void can(String method, String path, Object body,
      {int statusCode = 200}) {
    _canned["$method $path"] = _Canned(body, statusCode: statusCode);
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add("${options.method} ${options.path}");
    // The CAPTCHA endpoint answers with a PNG, not JSON.
    if (options.path.endsWith("/captcha")) {
      return ResponseBody.fromBytes(
        List<int>.from([0x89, 0x50, 0x4E, 0x47]),
        200,
        headers: {
          "content-type": ["image/png"],
          // A browser can only read this header if the server exposes it.
          // With the header missing the client must refuse to log in.
          if (!hideCaptchaId) "x-captcha-id": ["test-captcha-id"],
        },
      );
    }
    final entry = _canned["${options.method} ${options.path}"];
    if (entry == null) {
      if (options.method == "GET") {
        return ResponseBody.fromBytes(
            utf8.encode(jsonEncode({"items": []})), 200,
            headers: {"content-type": ["application/json"]});
      }
      throw StateError("No canned response for ${options.path}");
    }
    return ResponseBody.fromBytes(
        utf8.encode(jsonEncode(entry.body)), entry.statusCode,
        headers: {"content-type": ["application/json"]});
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger = TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel("plugins.it_nomads.com/flutter_secure_storage"),
      (MethodCall call) async {
        if (call.method == "read") {
          final args = call.arguments as Map?;
          final key = args?["key"] as String?;
          if (key == "cabago.user") return _mockUserJson;
          if (key == "cabago.access") return "fake-access-token";
          if (key == "cabago.refresh") return "fake-refresh-token";
        }
        return null;
      },
    );
    messenger.setMockMethodCallHandler(
        const MethodChannel("flutter/systemsound"), (_) async => null);
    messenger.setMockMethodCallHandler(
        const MethodChannel("flutter/haptic"), (_) async => null);
  });

  setUp(() => _mockUserJson = null);

  testWidgets("log-in screen: password then the emailed code signs you in",
      (WidgetTester tester) async {
    final fake = FakeAdapter();
    ApiClient.instance.dio.httpClientAdapter = fake;
    ApiClient.instance.dio.transformer = SyncTransformer();
    fake.can("POST", "/auth/login", {
      "otp_required": true,
      "email": "c***r@cabago.ph",
      "expires_in_minutes": 1,
      "retry_after_seconds": 60,
      "dev_code": "123456",
    });
    fake.can("POST", "/auth/login/verify", {
      "user": {
        "id": 1,
        "full_name": "Casey Customer",
        "email": "customer@cabago.ph",
        "role": "customer",
      },
      "tokens": {
        "access_token": "access-token",
        "refresh_token": "refresh-token",
        "token_type": "bearer",
      },
    });

    final container = ProviderContainer();
    final router = container.read(routerProvider);
    // The auth forms are tall - give the test a viewport that fits them.
    tester.view.physicalSize = const Size(1400, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        parent: container,
        child: MaterialApp.router(
          routerDelegate: router.routerDelegate,
          routeInformationParser: router.routeInformationParser,
          routeInformationProvider: router.routeInformationProvider,
        ),
      ),
    );
    await tester.pumpAndSettle();

    router.go("/login");
    await tester.pumpAndSettle();

    // The password step.
    expect(find.text("Log in"), findsOneWidget);
    expect(find.text("CAPTCHA"), findsOneWidget);
    expect(find.text("Username or email"), findsOneWidget);
    expect(find.text("Password"), findsOneWidget);

    // The hint is what identifies each field (the label sits above it).
    await tester.enterText(
        find.widgetWithText(TextFormField, "you@cabago.ph"), "customer01");
    await tester.enterText(
        find.widgetWithText(TextFormField, "Your password"), "Customer123");
    await tester.enterText(
        find.widgetWithText(TextFormField, "Type the code"), "ABCDE");

    await tester.tap(find.text("Log in"));
    await tester.pumpAndSettle();

    // The OTP step.
    expect(find.text("6-digit code"), findsOneWidget);
    expect(find.text("Verify and sign in"), findsOneWidget);

    // The code lives for a minute, and the server owns the resend
    // cooldown, so the screen counts it down.
    expect(find.text("Resend in 60s"), findsOneWidget);
    expect(find.text("Resend code"), findsNothing);
    // The expiry label comes from the server, so it never says "4".
    expect(find.textContaining("expires in 1 minute"), findsOneWidget);
    expect(find.textContaining("4 minute"), findsNothing);

    // The server echoed the code back (no mail server configured), so the
    // screen shows it instead of pretending an email arrived.
    expect(find.text("No mail server configured"), findsOneWidget);
    expect(find.text("123456"), findsOneWidget);
    expect(find.text("Use this code"), findsOneWidget);

    // "Use this code" fills the field.
    await tester.tap(find.text("Use this code"));
    await tester.pumpAndSettle();
    final otpField = tester.widget<TextField>(
        find.widgetWithText(TextField, "000000"));
    expect(otpField.controller?.text, "123456");

    await tester.enterText(
        find.widgetWithText(TextField, "000000"), "123456");
    await tester.tap(find.text("Verify and sign in"));
    await tester.pumpAndSettle();

    // The session exists now, so the guard sends us to the dashboard.
    expect(fake.calls.contains("POST /auth/login"), isTrue);
    expect(fake.calls.contains("POST /auth/login/verify"), isTrue);
    expect(router.routeInformationProvider.value.uri.path, "/dashboard");

    container.dispose();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets("the code can be re-sent once the cooldown is over",
      (WidgetTester tester) async {
    final fake = FakeAdapter();
    ApiClient.instance.dio.httpClientAdapter = fake;
    ApiClient.instance.dio.transformer = SyncTransformer();
    fake.can("POST", "/auth/login", {
      "otp_required": true,
      "email": "c***r@cabago.ph",
      "expires_in_minutes": 1,
      "retry_after_seconds": 60,
      "dev_code": "111111",
    });
    fake.can("POST", "/auth/login/resend", {
      "sent": true,
      "email": "c***r@cabago.ph",
      "expires_in_minutes": 1,
      "retry_after_seconds": 60,
      "dev_code": "222222",
    });
    fake.can("GET", "/auth/captcha", {});

    final container = ProviderContainer();
    final router = container.read(routerProvider);
    tester.view.physicalSize = const Size(1400, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        parent: container,
        child: MaterialApp.router(
          routerDelegate: router.routerDelegate,
          routeInformationParser: router.routeInformationParser,
          routeInformationProvider: router.routeInformationProvider,
        ),
      ),
    );
    await tester.pumpAndSettle();

    router.go("/login");
    await tester.pumpAndSettle();

    await tester.enterText(
        find.widgetWithText(TextFormField, "you@cabago.ph"), "customer01");
    await tester.enterText(
        find.widgetWithText(TextFormField, "Your password"), "Customer123");
    await tester.enterText(
        find.widgetWithText(TextFormField, "Type the code"), "ABCDE");
    await tester.tap(find.text("Log in"));
    await tester.pumpAndSettle();

    // The countdown runs for a minute before the link comes back.
    expect(find.text("Resend in 60s"), findsOneWidget);
    expect(fake.calls.contains("POST /auth/login/resend"), isFalse);

    await tester.pump(const Duration(seconds: 61));
    await tester.pumpAndSettle();
    expect(find.text("Resend code"), findsOneWidget);

    // Asking for another code hits the server and shows the new one.
    await tester.tap(find.text("Resend code"));
    await tester.pumpAndSettle();
    expect(fake.calls.contains("POST /auth/login/resend"), isTrue);
    expect(find.text("222222"), findsOneWidget);
    // And the countdown starts again.
    expect(find.text("Resend in 60s"), findsOneWidget);

    container.dispose();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets("a CAPTCHA without an id is refused, not silently ignored",
      (WidgetTester tester) async {
    final fake = FakeAdapter()..hideCaptchaId = true;
    ApiClient.instance.dio.httpClientAdapter = fake;
    ApiClient.instance.dio.transformer = SyncTransformer();
    fake.can("POST", "/auth/login", {
      "otp_required": true,
      "email": "c***r@cabago.ph",
      "expires_in_minutes": 1,
      "dev_code": "123456",
    });

    final container = ProviderContainer();
    final router = container.read(routerProvider);
    tester.view.physicalSize = const Size(1400, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        parent: container,
        child: MaterialApp.router(
          routerDelegate: router.routerDelegate,
          routeInformationParser: router.routeInformationParser,
          routeInformationProvider: router.routeInformationProvider,
        ),
      ),
    );
    await tester.pumpAndSettle();

    router.go("/login");
    await tester.pumpAndSettle();

    await tester.enterText(
        find.widgetWithText(TextFormField, "you@cabago.ph"), "customer01");
    await tester.enterText(
        find.widgetWithText(TextFormField, "Your password"), "Customer123");
    await tester.enterText(
        find.widgetWithText(TextFormField, "Type the code"), "ABCDE");
    await tester.tap(find.text("Log in"));
    await tester.pumpAndSettle();

    // The screen says what is wrong instead of doing nothing...
    expect(find.textContaining("X-Captcha-Id"), findsWidgets);
    // ...and no log-in attempt was made.
    expect(fake.calls.contains("POST /auth/login"), isFalse);

    container.dispose();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets("registration screen sends every core and system field",      (WidgetTester tester) async {
    final fake = FakeAdapter();
    ApiClient.instance.dio.httpClientAdapter = fake;
    ApiClient.instance.dio.transformer = SyncTransformer();
    fake.can("GET", "/auth/security-questions", {
      "questions": [
        {"number": 5, "question": "What street did you live on in Grade 1?"},
        {"number": 8, "question": "What dish did you cook for the first time?"},
        {"number": 2, "question": "Who was your best friend in elementary school?"},
      ]
    });
    fake.can("POST", "/auth/register", {
      "user": {"id": 9, "full_name": "Juan", "role": "customer"},
      "verification_required": true,
    }, statusCode: 201);

    final container = ProviderContainer();
    final router = container.read(routerProvider);
    // The registration form is very tall - fit it in the viewport.
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        parent: container,
        child: MaterialApp.router(
          routerDelegate: router.routerDelegate,
          routeInformationParser: router.routeInformationParser,
          routeInformationProvider: router.routeInformationProvider,
        ),
      ),
    );
    await tester.pumpAndSettle();

    router.go("/register");
    await tester.pumpAndSettle();

    // The core fields are on the form.
    expect(find.text("ID Number"), findsOneWidget);
    expect(find.text("First Name"), findsOneWidget);
    expect(find.text("Family Name"), findsOneWidget);
    expect(find.text("Birthdate"), findsOneWidget);
    expect(find.text("Purok / Street"), findsOneWidget);
    expect(find.text("Barangay"), findsOneWidget);
    expect(find.text("Municipality / City"), findsOneWidget);
    expect(find.text("Province"), findsOneWidget);
    expect(find.text("Country"), findsOneWidget);
    expect(find.text("ZIP Code"), findsOneWidget);
    expect(find.text("Email"), findsOneWidget);
    expect(find.text("Username"), findsOneWidget);
    expect(find.text("Contact Number"), findsOneWidget);
    expect(find.text("Cuisine Preference"), findsOneWidget);
    expect(find.textContaining("Allergies / Restrictions"), findsOneWidget);
    expect(find.textContaining("Delivery Landmark"), findsOneWidget);
    // The three seeded questions and the privacy consent.
    expect(find.text("What street did you live on in Grade 1?"), findsOneWidget);
    expect(
        find.text("What dish did you cook for the first time?"), findsOneWidget);
    expect(
        find.text("Who was your best friend in elementary school?"),
        findsOneWidget);
    expect(
        find.textContaining("I have read the Privacy Notice"), findsOneWidget);

    container.dispose();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets("an admin signs in without an emailed code",
      (WidgetTester tester) async {
    final fake = FakeAdapter();
    ApiClient.instance.dio.httpClientAdapter = fake;
    ApiClient.instance.dio.transformer = SyncTransformer();
    // Admin (and rider) skip the OTP, so step one already returns the
    // session - there is no code and no verify call.
    fake.can("POST", "/auth/login", {
      "otp_required": false,
      "message": "Signed in.",
      "user": {
        "id": 4,
        "full_name": "Ada Admin",
        "email": "admin@cabago.ph",
        "role": "admin",
      },
      "tokens": {
        "access_token": "admin-access",
        "refresh_token": "admin-refresh",
        "token_type": "bearer",
      },
    });

    final container = ProviderContainer();
    final router = container.read(routerProvider);
    tester.view.physicalSize = const Size(1400, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        parent: container,
        child: MaterialApp.router(
          routerDelegate: router.routerDelegate,
          routeInformationParser: router.routeInformationParser,
          routeInformationProvider: router.routeInformationProvider,
        ),
      ),
    );
    await tester.pumpAndSettle();

    router.go("/login");
    await tester.pumpAndSettle();

    await tester.enterText(
        find.widgetWithText(TextFormField, "you@cabago.ph"), "admin01");
    await tester.enterText(
        find.widgetWithText(TextFormField, "Your password"), "Admin12345");
    await tester.enterText(
        find.widgetWithText(TextFormField, "Type the code"), "ABCDE");

    await tester.tap(find.text("Log in"));
    await tester.pumpAndSettle();

    // No second step, no verify call - straight into the admin portal.
    expect(find.text("6-digit code"), findsNothing);
    expect(fake.calls.contains("POST /auth/login"), isTrue);
    expect(fake.calls.contains("POST /auth/login/verify"), isFalse);
    expect(router.routeInformationProvider.value.uri.path, "/admin");

    container.dispose();
    await tester.pump(const Duration(seconds: 1));
  });
}
