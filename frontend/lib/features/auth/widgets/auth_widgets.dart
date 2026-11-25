/// CAPTCHA field (handout §7).
///
/// The image comes from the server and the answer is checked there too -
/// deleting this widget in the browser changes nothing.
library;

import "dart:async";
import "dart:typed_data";

import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/network/api_client.dart";
import "../../../core/network/auth_repository.dart";
import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";

/// The current CAPTCHA challenge (id + image) for a form.
class CaptchaState {
  const CaptchaState({
    required this.id,
    required this.imageBytes,
    this.error,
  });

  final String id;
  final List<int> imageBytes;

  /// Why no challenge could be loaded. Shown instead of the image, so a
  /// broken CAPTCHA never fails silently.
  final String? error;

  bool get isBroken => error != null;
}

class CaptchaController extends StateNotifier<CaptchaState?> {
  CaptchaController() : super(null) {
    refresh();
  }

  AuthRepository get _repo => AuthRepository(ApiClient.instance);

  /// Ask the server for a new image (a new code after every attempt).
  Future<void> refresh() async {
    try {
      final challenge = await _repo.captcha();
      if (!mounted) return;
      state = CaptchaState(
        id: challenge.id,
        imageBytes: challenge.imageBytes,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      state = CaptchaState(id: "", imageBytes: const [], error: e.message);
    } catch (_) {
      if (!mounted) return;
      state = const CaptchaState(
        id: "",
        imageBytes: [],
        error: "Couldn't reach the server for a CAPTCHA.",
      );
    }
  }
}

final captchaControllerProvider =
    StateNotifierProvider<CaptchaController, CaptchaState?>(
        (ref) => CaptchaController());

/// Image + refresh button. The typed answer lives in the form.
class CaptchaImage extends ConsumerWidget {
  const CaptchaImage({super.key, this.height = 44});

  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final challenge = ref.watch(captchaControllerProvider);
    return Row(
      children: [
        Container(
          height: height,
          width: height * 2.9,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppRadius.field),
            border: Border.all(color: AppColors.line),
          ),
          child: (challenge == null || challenge.imageBytes.isEmpty)
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      challenge?.error ?? "",
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 10.5,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                          color: AppColors.errorInk),
                    ),
                  ),
                )
              : Image.memory(
                  Uint8List.fromList(challenge.imageBytes),
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Center(
                    child: Icon(Icons.image_not_supported_outlined,
                        size: 18, color: AppColors.muted),
                  ),
                ),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: "New CAPTCHA",
          child: InkWell(
            onTap: () =>
                ref.read(captchaControllerProvider.notifier).refresh(),
            borderRadius: BorderRadius.circular(AppRadius.field),
            child: Container(
              height: height,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppRadius.field),
                border: Border.all(color: AppColors.line),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.refresh_rounded, size: 16, color: AppColors.inkSoft),
                  SizedBox(width: 6),
                  Text("Refresh",
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.inkSoft)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The six-digit OTP input (register / log-in / reset).
///
/// Six drawn boxes with ONE real [TextField] stretched invisibly on top of
/// them. Typing, pasting, backspace and screen readers behave exactly like
/// a normal field, while the customer sees six separate cells with the
/// next empty one highlighted. Keeping a single field also keeps
/// [controller] the single source of truth for the code.
class OtpField extends StatefulWidget {
  const OtpField({
    super.key,
    required this.controller,
    this.helper,
    this.onCompleted,
  });

  final TextEditingController controller;
  final String? helper;
  final ValueChanged<String>? onCompleted;

  @override
  State<OtpField> createState() => _OtpFieldState();
}

class _OtpFieldState extends State<OtpField> {
  static const int _length = 6;

  void _onChanged(String value) {
    setState(() {});            // repaint the boxes as characters arrive
    if (value.length == _length) {
      widget.onCompleted?.call(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.controller.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("6-digit code",
            style: GoogleFonts.plusJakartaSans(
                fontSize: 13.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        SizedBox(
          height: 56,
          child: Stack(
            children: [
              Row(
                children: [
                  for (var i = 0; i < _length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(child: _box(i, text)),
                  ],
                ],
              ),
              // The real input: invisible, on top, covering every box.
              Positioned.fill(
                child: TextField(
                  controller: widget.controller,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(_length),
                  ],
                  showCursor: false,
                  style: const TextStyle(color: Colors.transparent, fontSize: 1),
                  decoration: const InputDecoration(
                    // Kept (invisibly) so the single field still carries a
                    // label for tests and screen readers; the six boxes
                    // above are what the customer actually sees.
                    hintText: "000000",
                    hintStyle:
                        TextStyle(color: Colors.transparent, fontSize: 1),
                    counterText: "",
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                  onChanged: _onChanged,
                ),
              ),
            ],
          ),
        ),
        if (widget.helper != null) ...[
          const SizedBox(height: 6),
          Text(widget.helper!,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12, color: AppColors.muted)),
        ],
      ],
    );
  }

  /// One cell. The next empty cell is highlighted, so the customer can see
  /// where the next digit goes without a visible caret.
  Widget _box(int index, String text) {
    final filled = index < text.length;
    final active = index == text.length || (text.length == _length && index == _length - 1);
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active ? AppColors.brand : AppColors.line,
          width: active ? 1.6 : 1,
        ),
      ),
      child: Text(
        filled ? text[index] : "",
        style: GoogleFonts.plusJakartaSans(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: AppColors.ink,
        ),
      ),
    );
  }
}

/// "Resend code" with a countdown, used by log-in, registration and
/// password reset.
///
/// The cooldown comes from the server (60 seconds), so the countdown can
/// never disagree with the rule the server actually enforces. The button
/// comes back the moment the timer runs out - which is the same moment
/// the previous code expires.
class AuthResendControl extends StatefulWidget {
  const AuthResendControl({
    super.key,
    required this.onResend,
    this.cooldownSeconds = 60,
    this.hint = "Sent to the email on your account.",
    this.label = "Resend code",
  });

  /// Asks the server for a fresh code.
  final Future<void> Function() onResend;

  /// How long the server makes the customer wait between codes.
  final int cooldownSeconds;

  final String hint;

  /// The link text when the countdown is not running.
  final String label;

  @override
  State<AuthResendControl> createState() => _AuthResendControlState();
}

class _AuthResendControlState extends State<AuthResendControl> {
  int _secondsLeft = 0;
  bool _busy = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // The code has just been sent, so the customer cannot ask for another
    // one yet - the countdown starts straight away.
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    _timer?.cancel();
    setState(() => _secondsLeft = widget.cooldownSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_secondsLeft > 0) _secondsLeft -= 1;
      });
      if (_secondsLeft <= 0) timer.cancel();
    });
  }

  /// 58 -> "0:58". The code lifetime and the resend cooldown are both 60 s,
  /// so this one countdown is the honest "when does the code die" clock and
  /// the button reappears exactly when it reaches 0:00.
  static String _clock(int seconds) =>
      "${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, "0")}";

  Future<void> _resend() async {
    if (_busy || _secondsLeft > 0) return;
    setState(() => _busy = true);
    try {
      await widget.onResend();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _start();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final waiting = _secondsLeft > 0;
    return Row(
      children: [
        const Icon(Icons.mail_outline_rounded, size: 15, color: AppColors.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.hint,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5, color: AppColors.muted),
              ),
              // The code lives exactly as long as the cooldown, so this
              // line answers "how long do I still have to type it?".
              const SizedBox(height: 4),
              Text(
                waiting
                    ? "Code expires in ${_clock(_secondsLeft)}"
                    : "That code has expired - send a new one.",
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: waiting ? AppColors.muted : AppColors.brand,
                ),
              ),
            ],
          ),
        ),
        if (waiting)
          Text("Resend in ${_secondsLeft}s",
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.muted))
        else
          GestureDetector(
            onTap: _resend,
            child: Text(
              _busy ? "Sending…" : widget.label,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _busy ? AppColors.muted : AppColors.brand),
            ),
          ),
      ],
    );
  }
}

/// The code, shown on screen because no email will ever arrive.
///
/// The server only echoes the code back when no SMTP server is configured
/// and the deployment is not production - so this panel appears in the
/// demo and never in a real deployment. Without it the two-step log-in
/// simply cannot be finished on a laptop with no mail account.
class AuthDevCodePanel extends StatelessWidget {
  const AuthDevCodePanel({
    super.key,
    required this.code,
    required this.controller,
    this.email,
  });

  final String code;

  /// The 6-digit field, so "Use this code" can fill it in.
  final TextEditingController controller;

  /// The masked address the code was "sent" to.
  final String? email;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.brandSoft,
        borderRadius: BorderRadius.circular(AppRadius.field),
        border: Border.all(color: AppColors.brandLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.developer_mode_rounded,
                  size: 15, color: AppColors.brand),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  "No mail server configured",
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.brand),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            email == null
                ? "Your code is below - use it to finish signing in."
                : "Your code for $email is below - use it to finish signing in.",
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12, color: AppColors.inkSoft, height: 1.45),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppRadius.field),
                  border: Border.all(color: AppColors.brandLine),
                ),
                child: Text(
                  code,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 6,
                    color: AppColors.brand,
                  ),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  controller.text = code;
                  controller.selection = TextSelection(
                    baseOffset: 0,
                    extentOffset: code.length,
                  );
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    color: AppColors.brand,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: const Text(
                    "Use this code",
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
