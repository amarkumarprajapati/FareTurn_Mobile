import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/widgets/bus_connect_logo.dart';
import '../../ride/data/connect_api.dart';
import '../../ride/support_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.api, this.register = false});

  final ConnectApi api;
  final bool register;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  static const _phoneHint = MethodChannel('bus_connect/phone_hint');
  final _nameController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _mobileController = TextEditingController();
  final _passwordController = TextEditingController();

  late final AnimationController _introController;
  late final Animation<double> _logoFade;
  late final Animation<double> _logoScale;
  late final Animation<Offset> _headerSlide;
  late final Animation<double> _cardFade;
  late final Animation<Offset> _cardSlide;
  late final Animation<double> _footerFade;

  bool _obscurePassword = true;
  bool _submitting = false;
  bool _hasSubmitted = false;
  bool _primaryPressed = false;
  bool _mobileValid = false;
  String? _error;

  bool get _supportsPhoneHint =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    );
    _logoFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.0, 0.48, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(begin: 0.84, end: 1.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.0, 0.56, curve: Curves.easeOutBack),
      ),
    );
    _headerSlide = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.12, 0.62, curve: Curves.easeOutCubic),
      ),
    );
    _cardFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.22, 0.82, curve: Curves.easeOut),
    );
    _cardSlide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.22, 0.9, curve: Curves.easeOutCubic),
      ),
    );
    _footerFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.45, 1.0, curve: Curves.easeOut),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _introController.value = 1.0;
      } else {
        _introController.forward();
      }
      if (!widget.register && _supportsPhoneHint) {
        _choosePhoneNumber();
      }
    });
  }

  Future<void> _choosePhoneNumber() async {
    try {
      final number = await _phoneHint.invokeMethod<String>('choosePhoneNumber');
      if (!mounted || number == null || _mobileController.text.isNotEmpty) {
        return;
      }
      final normalized = number.replaceAll(RegExp(r'[^+0-9]'), '');
      if (RegExp(r'^\+[1-9][0-9]{7,14}$|^[0-9]{10}$').hasMatch(normalized)) {
        _mobileController.text = normalized;
        setState(
          () => _mobileValid = Validators.strictMobileNumber(normalized) == null,
        );
      }
    } on PlatformException {
      // Optional phone hint.
    } on MissingPluginException {
      // Optional phone hint.
    }
  }

  Future<void> _openRegistration() async {
    HapticFeedback.selectionClick();
    final number = await context.push<String>('/register');
    if (!mounted || number == null) return;
    _mobileController.text = number;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Account created. Sign in to continue.')),
    );
  }

  @override
  void dispose() {
    _introController.dispose();
    _nameController.dispose();
    _mobileController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    HapticFeedback.lightImpact();
    setState(() => _hasSubmitted = true);
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });
    final phone = _mobileController.text.trim();
    final password = _passwordController.text;
    try {
      if (widget.register) {
        await widget.api.register(_nameController.text.trim(), phone, password);
        if (!mounted) return;
        if (context.canPop()) {
          context.pop(phone);
        } else {
          context.go('/');
        }
      } else {
        await widget.api.login(phone, password);
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ConnectError
              ? error.message
              : 'Unable to complete your request.',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  InputDecoration _field(
    String label,
    String hint,
    IconData icon, {
    Widget? suffix,
  }) {
    const idleBorder = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: AppColors.border, width: 1.1),
    );
    const focusBorder = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: AppColors.primary, width: 1.7),
    );
    const errorBorder = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: AppColors.danger, width: 1.2),
    );
    const focusErrorBorder = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: AppColors.danger, width: 1.7),
    );

    return InputDecoration(
      labelText: label,
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 14),
      floatingLabelBehavior: FloatingLabelBehavior.always,
      labelStyle: const TextStyle(
        color: AppColors.textSecondary,
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
      floatingLabelStyle: WidgetStateTextStyle.resolveWith((states) {
        if (states.contains(WidgetState.error)) {
          return const TextStyle(
            color: AppColors.danger,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          );
        }
        if (states.contains(WidgetState.focused)) {
          return const TextStyle(
            color: AppColors.primaryBright,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          );
        }
        return const TextStyle(
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        );
      }),
      errorStyle: const TextStyle(
        color: AppColors.danger,
        fontSize: 12,
        height: 1.25,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      prefixIcon: Padding(
        padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: AppColors.primaryBright),
        ),
      ),
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.surfaceAlt,
      border: idleBorder,
      enabledBorder: idleBorder,
      focusedBorder: focusBorder,
      errorBorder: errorBorder,
      focusedErrorBorder: focusErrorBorder,
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final errorText =
        _error ??
        (!_submitting && !widget.register ? widget.api.startupError : null);
    final sizeDur = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // Smooth dark linear base + custom vector transit backdrop (no banding, no images)
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF0E1526),
                    Color(0xFF080D18),
                    Color(0xFF060911),
                  ],
                ),
              ),
            ),
          ),
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _TransitBackdropPainter()),
            ),
          ),
          SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 28).clamp(
                        0,
                        double.infinity,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Brand header with clean smooth ambient halo behind the badge
                        FadeTransition(
                          opacity: _logoFade,
                          child: ScaleTransition(
                            scale: _logoScale,
                            child: const BusConnectLogo(size: 64),
                          ),
                        ),
                        const SizedBox(height: 14),
                        FadeTransition(
                          opacity: _logoFade,
                          child: SlideTransition(
                            position: _headerSlide,
                            child: RichText(
                              textAlign: TextAlign.center,
                              text: const TextSpan(
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.6,
                                  color: AppColors.textPrimary,
                                ),
                                children: [
                                  TextSpan(text: 'Fare'),
                                  TextSpan(
                                    text: 'Turn',
                                    style: TextStyle(
                                      color: AppColors.primaryBright,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Crisp elevated card with subtle top-edge sheen & smooth slide-in
                        FadeTransition(
                          opacity: _cardFade,
                          child: SlideTransition(
                            position: _cardSlide,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                22,
                                20,
                                20,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: const Color(0xFF1F2D47),
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x70000000),
                                    blurRadius: 34,
                                    offset: Offset(0, 16),
                                  ),
                                ],
                              ),
                              child: AutofillGroup(
                                child: Form(
                                  key: _formKey,
                                  autovalidateMode: _hasSubmitted
                                      ? AutovalidateMode.onUserInteraction
                                      : AutovalidateMode.disabled,
                                  child: AnimatedSize(
                                    duration: sizeDur,
                                    curve: Curves.easeOutCubic,
                                    alignment: Alignment.topCenter,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Text(
                                          widget.register
                                              ? 'Create account'
                                              : 'Login',
                                          style: const TextStyle(
                                            color: AppColors.textPrimary,
                                            fontSize: 22,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.4,
                                          ),
                                        ),
                                        const SizedBox(height: 20),

                                        if (widget.register) ...[
                                          TextFormField(
                                            controller: _nameController,
                                            style: const TextStyle(
                                              color: AppColors.textPrimary,
                                              fontSize: 15,
                                            ),
                                            textInputAction:
                                                TextInputAction.next,
                                            textCapitalization:
                                                TextCapitalization.words,
                                            autofillHints: const [
                                              AutofillHints.name,
                                            ],
                                            validator: (name) =>
                                                Validators.displayName(
                                                  name,
                                                  label: 'Full name',
                                                ),
                                            decoration: _field(
                                              'Full name',
                                              'Enter your full name',
                                              Icons.person_outline_rounded,
                                            ),
                                          ),
                                          const SizedBox(height: 14),
                                        ],

                                        TextFormField(
                                          controller: _mobileController,
                                          style: const TextStyle(
                                            color: AppColors.textPrimary,
                                            fontSize: 15,
                                            letterSpacing: 0.3,
                                          ),
                                          keyboardType: TextInputType.phone,
                                          textInputAction: TextInputAction.next,
                                          autofillHints: const [
                                            AutofillHints.telephoneNumber,
                                          ],
                                          inputFormatters: [
                                            FilteringTextInputFormatter.allow(
                                              RegExp(r'[+0-9]'),
                                            ),
                                            _LeadingPlusFormatter(),
                                            LengthLimitingTextInputFormatter(16),
                                          ],
                                          onChanged: (val) {
                                            final valid =
                                                Validators.strictMobileNumber(
                                                  val,
                                                ) ==
                                                null;
                                            if (valid != _mobileValid) {
                                              setState(
                                                () => _mobileValid = valid,
                                              );
                                            }
                                          },
                                          validator:
                                              Validators.strictMobileNumber,
                                          decoration: _field(
                                            'Mobile Number',
                                            '10-digit mobile number',
                                            Icons.smartphone_rounded,
                                            suffix: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (_mobileValid)
                                                  const Padding(
                                                    padding: EdgeInsets.only(
                                                      right: 4,
                                                    ),
                                                    child: Icon(
                                                      Icons
                                                          .check_circle_rounded,
                                                      size: 19,
                                                      color: AppColors.success,
                                                    ),
                                                  ),
                                                if (_supportsPhoneHint)
                                                  IconButton(
                                                    tooltip:
                                                        'Choose a phone number',
                                                    color: AppColors
                                                        .textSecondary,
                                                    onPressed: () {
                                                      HapticFeedback.selectionClick();
                                                      _choosePhoneNumber();
                                                    },
                                                    icon: const Icon(
                                                      Icons.sim_card_outlined,
                                                      size: 20,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 14),

                                        TextFormField(
                                          controller: _passwordController,
                                          style: const TextStyle(
                                            color: AppColors.textPrimary,
                                            fontSize: 15,
                                          ),
                                          obscureText: _obscurePassword,
                                          textInputAction: TextInputAction.done,
                                          autofillHints: const [
                                            AutofillHints.password,
                                          ],
                                          validator: Validators.accountPassword,
                                          onFieldSubmitted: (_) => _submit(),
                                          decoration: _field(
                                            'Password',
                                            'Enter your password',
                                            Icons.lock_outline_rounded,
                                            suffix: IconButton(
                                              tooltip: _obscurePassword
                                                  ? 'Show password'
                                                  : 'Hide password',
                                              color: AppColors.textSecondary,
                                              icon: AnimatedSwitcher(
                                                duration: sizeDur,
                                                transitionBuilder:
                                                    (child, anim) =>
                                                        ScaleTransition(
                                                          scale: anim,
                                                          child: child,
                                                        ),
                                                child: Icon(
                                                  _obscurePassword
                                                      ? Icons
                                                            .visibility_off_outlined
                                                      : Icons
                                                            .visibility_outlined,
                                                  key: ValueKey(
                                                    _obscurePassword,
                                                  ),
                                                  size: 20,
                                                ),
                                              ),
                                              onPressed: () {
                                                HapticFeedback.selectionClick();
                                                setState(
                                                  () => _obscurePassword =
                                                      !_obscurePassword,
                                                );
                                              },
                                            ),
                                          ),
                                        ),

                                        if (errorText != null) ...[
                                          const SizedBox(height: 14),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 10,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.dangerBg,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: const Color(0xFF7F1D1D),
                                              ),
                                            ),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Icon(
                                                  Icons.error_outline_rounded,
                                                  size: 18,
                                                  color: AppColors.danger,
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    errorText,
                                                    style: const TextStyle(
                                                      color: AppColors.danger,
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],

                                        const SizedBox(height: 20),

                                        // Springy primary button press
                                        Listener(
                                          onPointerDown: (_) {
                                            if (!_submitting) {
                                              setState(
                                                () => _primaryPressed = true,
                                              );
                                            }
                                          },
                                          onPointerUp: (_) => setState(
                                            () => _primaryPressed = false,
                                          ),
                                          onPointerCancel: (_) => setState(
                                            () => _primaryPressed = false,
                                          ),
                                          child: AnimatedScale(
                                            scale: _primaryPressed ? 0.97 : 1.0,
                                            duration: reduceMotion
                                                ? Duration.zero
                                                : const Duration(
                                                    milliseconds: 120,
                                                  ),
                                            curve: Curves.easeOutCubic,
                                            child: ElevatedButton(
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    AppColors.primary,
                                                foregroundColor:
                                                    AppColors.onPrimary,
                                                disabledBackgroundColor:
                                                    AppColors.primary
                                                        .withValues(alpha: 0.6),
                                                disabledForegroundColor:
                                                    AppColors.onPrimary,
                                                elevation: 0,
                                                minimumSize:
                                                    const Size.fromHeight(52),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                ),
                                                textStyle: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 16,
                                                ),
                                              ),
                                              onPressed: _submitting
                                                  ? null
                                                  : _submit,
                                              child: AnimatedSwitcher(
                                                duration: reduceMotion
                                                    ? Duration.zero
                                                    : const Duration(
                                                        milliseconds: 180,
                                                      ),
                                                child: _submitting
                                                    ? Row(
                                                        key: const ValueKey(
                                                          'submitting',
                                                        ),
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          if (!reduceMotion)
                                                            const Padding(
                                                              padding:
                                                                  EdgeInsets.only(
                                                                    right: 10,
                                                                  ),
                                                              child: SizedBox.square(
                                                                dimension: 17,
                                                                child: CircularProgressIndicator(
                                                                  strokeWidth:
                                                                      2.2,
                                                                  color: AppColors
                                                                      .onPrimary,
                                                                ),
                                                              ),
                                                            ),
                                                          Text(
                                                            widget.register
                                                                ? 'Creating account…'
                                                                : 'Signing in…',
                                                          ),
                                                        ],
                                                      )
                                                    : Text(
                                                        widget.register
                                                            ? 'Create account'
                                                            : 'Sign in',
                                                        key: const ValueKey(
                                                          'ready',
                                                        ),
                                                      ),
                                              ),
                                            ),
                                          ),
                                        ),

                                        const SizedBox(height: 10),

                                        OutlinedButton(
                                          style: OutlinedButton.styleFrom(
                                            backgroundColor:
                                                AppColors.surfaceAlt,
                                            foregroundColor:
                                                AppColors.textPrimary,
                                            minimumSize: const Size.fromHeight(
                                              46,
                                            ),
                                            side: const BorderSide(
                                              color: AppColors.border,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                            textStyle: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14.5,
                                            ),
                                          ),
                                          onPressed: _submitting
                                              ? null
                                              : widget.register
                                              ? () {
                                                  HapticFeedback.selectionClick();
                                                  if (context.canPop()) {
                                                    context.pop();
                                                  } else {
                                                    context.go('/');
                                                  }
                                                }
                                              : _openRegistration,
                                          child: Text(
                                            widget.register
                                                ? 'Back to sign in'
                                                : 'Create an account',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        FadeTransition(
                          opacity: _footerFade,
                          child: Center(
                            child: TextButton.icon(
                              onPressed: _submitting
                                  ? null
                                  : () {
                                      HapticFeedback.selectionClick();
                                      SupportScreen.show(context, widget.api);
                                    },
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.primaryBright,
                                textStyle: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              icon: const Icon(
                                Icons.help_outline_rounded,
                                size: 17,
                              ),
                              label: const Text('Need help?'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        ],
      ),
    );
  }
}

class _TransitBackdropPainter extends CustomPainter {
  const _TransitBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Subtle geometric dot grid
    final dotPaint = Paint()..style = PaintingStyle.fill;
    const spacing = 30.0;
    for (double y = spacing * 0.5; y < size.height; y += spacing) {
      for (double x = spacing * 0.5; x < size.width; x += spacing) {
        final nx = (x / size.width - 0.5).abs();
        final ny = (y / size.height - 0.5).abs();
        final edgeFade = (1.0 - (nx * 1.1 + ny * 0.9)).clamp(0.0, 1.0);
        if (edgeFade <= 0.05) continue;
        dotPaint.color = const Color(0xFF94A3B8)
            .withValues(alpha: 0.065 * edgeFade);
        canvas.drawCircle(Offset(x, y), 1.15, dotPaint);
      }
    }

    // 2. Delicate top curved route arc
    final topRoute = Path()
      ..moveTo(-20, size.height * 0.14)
      ..cubicTo(
        size.width * 0.25,
        size.height * 0.03,
        size.width * 0.68,
        size.height * 0.24,
        size.width + 24,
        size.height * 0.08,
      );
    final routePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = const Color(0xFFF5B700).withValues(alpha: 0.14);
    _drawDashedPath(canvas, topRoute, routePaint, 7, 7);

    // 3. Delicate bottom route arc
    final bottomRoute = Path()
      ..moveTo(-20, size.height * 0.88)
      ..cubicTo(
        size.width * 0.28,
        size.height * 0.78,
        size.width * 0.72,
        size.height * 0.98,
        size.width + 24,
        size.height * 0.82,
      );
    final bottomPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = const Color(0xFF64748B).withValues(alpha: 0.18);
    _drawDashedPath(canvas, bottomRoute, bottomPaint, 6, 8);

    // 4. Subtle amber route stop nodes
    final stops = [
      Offset(size.width * 0.16, size.height * 0.095),
      Offset(size.width * 0.86, size.height * 0.125),
      Offset(size.width * 0.14, size.height * 0.84),
      Offset(size.width * 0.84, size.height * 0.88),
    ];
    final haloPaint = Paint()
      ..color = const Color(0xFFF5B700).withValues(alpha: 0.14);
    final nodePaint = Paint()
      ..color = const Color(0xFFF5B700).withValues(alpha: 0.55);
    for (final pt in stops) {
      canvas.drawCircle(pt, 9, haloPaint);
      canvas.drawCircle(pt, 2.8, nodePaint);
    }
  }

  void _drawDashedPath(
    Canvas canvas,
    Path source,
    Paint paint,
    double dash,
    double gap,
  ) {
    for (final metric in source.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final end = (distance + dash).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Allows '+' only as the very first character.
class _LeadingPlusFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (!text.contains('+')) return newValue;
    final hasLeadingPlus = text.startsWith('+');
    final digitsOnly = text.replaceAll('+', '');
    final cleaned = hasLeadingPlus ? '+$digitsOnly' : digitsOnly;
    final delta = text.length - cleaned.length;
    final offset = (newValue.selection.baseOffset - delta).clamp(
      0,
      cleaned.length,
    );
    return TextEditingValue(
      text: cleaned,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
