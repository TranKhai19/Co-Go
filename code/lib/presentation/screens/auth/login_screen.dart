import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/game_colors.dart';
import '../../../core/config/supabase_client.dart';
import '../../../logic/providers/online_presence_provider.dart';
import '../../../main.dart';
import '../../widgets/ui_kit.dart';

/// Màn hình Đăng Nhập phong cách sáng mới - Dự án "Cò Go DTU"
/// Đáp ứng chuẩn User Story US-02:
/// - Validation bắt buộc email đuôi '@dtu.edu.vn' hoặc '@duytan.edu.vn'
/// - Toggle ẩn/hiện mật khẩu
/// - Hiệu ứng Loading & chống spam click
/// - Thiết kế mới theo Design System sáng, hiện đại, mascot Cò DTU
/// - Đăng nhập Google DTU một chạm
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocusNode = FocusNode();

  bool _isPasswordObscured = true;
  bool _isLoading = false;
  bool _hasNavigated = false;
  StreamSubscription<AuthState>? _authSubscription;

  late final AnimationController _floatController;
  late final Animation<double> _floatAnimation;

  final RegExp _dtuEmailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@(dtu\.edu\.vn|duytan\.edu\.vn)$',
    caseSensitive: false,
  );

  bool _isAllowedEmail(String email) {
    final lower = email.trim().toLowerCase();
    if (lower == 'tdk1902@gmail.com' || lower == 'tranduykhai@dtu.edu.vn') return true;
    return _dtuEmailRegex.hasMatch(lower);
  }

  @override
  void initState() {
    super.initState();
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);

    _floatAnimation = Tween<double>(begin: -6.0, end: 6.0).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOutSine),
    );

    _authSubscription = SupabaseService.client?.auth.onAuthStateChange.listen((data) {
      final session = data.session;
      if (session != null && mounted) {
        final email = session.user.email ?? '';
        if (!_isAllowedEmail(email)) {
          SupabaseService.client?.auth.signOut();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              backgroundColor: GameColors.warningRed,
              content: Text('Tài khoản "$email" không thuộc Duy Tân hoặc Admin. Vui lòng dùng @dtu.edu.vn!'),
            ),
          );
          return;
        }

        if (_hasNavigated) return;
        _hasNavigated = true;
        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            transitionDuration: const Duration(milliseconds: 600),
            pageBuilder: (_, __, ___) => const MainNavigationScreen(),
            transitionsBuilder: (_, animation, __, child) =>
                FadeTransition(opacity: animation, child: child),
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _floatController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  Future<void> _handleGoogleSignIn() async {
    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    HapticFeedback.mediumImpact();

    try {
      final supabase = SupabaseService.client;
      if (supabase == null) {
        throw Exception('Chưa kết nối Supabase server.');
      }

      final redirectUrl = kIsWeb
          ? '${Uri.base.origin}/'
          : 'cogo://login-callback';

      final launched = await supabase.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: redirectUrl,
        authScreenLaunchMode: kIsWeb
            ? LaunchMode.platformDefault
            : LaunchMode.externalApplication,
        queryParams: {
          'prompt': 'select_account',
        },
      );
      if (mounted && (!launched || !kIsWeb)) {
        // Trên mobile trình duyệt mở ngoài app; reset _isLoading để nếu user hủy không bị kẹt nút
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: GameColors.text,
          content: Text('Lỗi kết nối Google DTU: $e'),
        ),
      );
    }
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      HapticFeedback.lightImpact();
      return;
    }

    setState(() => _isLoading = true);
    HapticFeedback.mediumImpact();

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    bool isDemoMode = false;

    try {
      final supabase = SupabaseService.client;
      if (supabase != null) {
        final response = await supabase.auth.signInWithPassword(
          email: email,
          password: password,
        );

        if (response.session == null) {
          throw const AuthException('Không thể khởi tạo phiên đăng nhập.');
        }
      } else {
        isDemoMode = true;
        await Future.delayed(const Duration(milliseconds: 1000));
      }

      if (!mounted) return;
      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: GameColors.text,
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: GameColors.success, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isDemoMode
                      ? 'Đăng nhập thành công (Demo DTU)'
                      : 'Đăng nhập thành công! Chào mừng bạn.',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 2),
        ),
      );

      if (_hasNavigated) return;
      _hasNavigated = true;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 600),
          pageBuilder: (context, animation, secondaryAnimation) =>
              const MainNavigationScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
        ),
      );
    } on AuthException catch (authError) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      HapticFeedback.heavyImpact();

      String errorMessage = authError.message;
      if (errorMessage.toLowerCase().contains('invalid login credentials')) {
        errorMessage = 'Email hoặc mật khẩu không chính xác!';
      } else if (errorMessage.toLowerCase().contains('email not confirmed')) {
        errorMessage = 'Email chưa được xác nhận qua hòm thư sinh viên!';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: GameColors.warningRed,
          content: Text(errorMessage),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: GameColors.warningRed,
          content: Text('Lỗi kết nối máy chủ xác thực: $e'),
        ),
      );
    }
  }

  void _quickAppendDtuDomain() {
    final currentText = _emailController.text.trim();
    if (!currentText.contains('@')) {
      _emailController.text = '$currentText@dtu.edu.vn';
      _emailController.selection = TextSelection.fromPosition(
        TextPosition(offset: _emailController.text.length),
      );
      HapticFeedback.selectionClick();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GameColors.bg,
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Stack(
          children: [
            // Top Campus Background Image with soft gradient fade
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 320,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Image.asset(
                      'assets/images/bg/campus.jpg',
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, -0.4),
                      errorBuilder: (_, __, ___) => Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF2B6CD9), Color(0xFF5BA4F5)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.1),
                            Colors.white.withValues(alpha: 0.6),
                            GameColors.bg,
                          ],
                          stops: const [0.0, 0.65, 1.0],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Mascot & Header
                        _buildHeader(),

                        const SizedBox(height: 20),

                        // Login Form Card
                        _buildFormCard(),

                        const SizedBox(height: 24),

                        // Footer
                        _buildFooter(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        AnimatedBuilder(
          animation: _floatController,
          builder: (context, child) {
            return Transform.translate(
              offset: Offset(0, _floatAnimation.value),
              child: Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  color: Colors.white,
                  boxShadow: GameColors.softShadow(0.12),
                  border: Border.all(color: Colors.white, width: 3),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(23),
                  child: Image.asset(
                    'assets/images/logo/co_go_logo_square.png',
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => ClipOval(
                      child: Image.asset(
                        'assets/images/mascot/co_mascot.png',
                        fit: BoxFit.cover,
                        alignment: const Alignment(0, -0.6),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: GameColors.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'CÒ GO',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'DTU',
              style: TextStyle(
                color: GameColors.primary,
                fontWeight: FontWeight.w900,
                fontSize: 22,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Khám phá DTU • Săn Cò • Nhận quà thật',
          style: TextStyle(
            fontSize: 13,
            color: GameColors.textMuted,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 12),
        Consumer(
          builder: (context, ref, _) {
            final presence = ref.watch(onlinePresenceProvider);
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: const Color(0xFF10B981).withValues(alpha: 0.35),
                  width: 1.2,
                ),
                boxShadow: GameColors.softShadow(0.06),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF10B981).withValues(alpha: 0.5),
                          blurRadius: 4,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${presence.count} sinh viên đang online',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF065F46),
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildFormCard() {
    return AppCard(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Đăng nhập sinh viên',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: GameColors.text,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Dùng tài khoản email Duy Tân (@dtu.edu.vn)',
              style: TextStyle(
                fontSize: 12.5,
                color: GameColors.textMuted,
              ),
            ),
            const SizedBox(height: 18),

            // Google DTU Sign In
            _buildGoogleButton(),

            const SizedBox(height: 18),

            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    'HOẶC DÙNG MẬT KHẨU',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: GameColors.textHint,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const Expanded(child: Divider()),
              ],
            ),

            const SizedBox(height: 16),

            // Email Field
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              style: const TextStyle(fontSize: 14.5, color: GameColors.text),
              onFieldSubmitted: (_) {
                FocusScope.of(context).requestFocus(_passwordFocusNode);
              },
              validator: (value) {
                final email = value?.trim() ?? '';
                if (email.isEmpty) {
                  return 'Vui lòng nhập email sinh viên Duy Tân';
                }
                if (!_isAllowedEmail(email)) {
                  return 'Bắt buộc dùng email DTU (@dtu.edu.vn) hoặc tài khoản Admin';
                }
                return null;
              },
              decoration: InputDecoration(
                labelText: 'Email sinh viên',
                hintText: 'mssv@dtu.edu.vn',
                prefixIcon: const Icon(Icons.school_rounded, color: GameColors.primary, size: 20),
                suffixIcon: IconButton(
                  tooltip: 'Thêm nhanh @dtu.edu.vn',
                  icon: const Icon(Icons.alternate_email_rounded, color: GameColors.secondary, size: 18),
                  onPressed: _quickAppendDtuDomain,
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Password Field
            TextFormField(
              controller: _passwordController,
              focusNode: _passwordFocusNode,
              obscureText: _isPasswordObscured,
              textInputAction: TextInputAction.done,
              style: const TextStyle(fontSize: 14.5, color: GameColors.text),
              onFieldSubmitted: (_) => _handleLogin(),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Vui lòng nhập mật khẩu';
                }
                if (value.trim().length < 6) {
                  return 'Mật khẩu phải từ 6 ký tự trở lên';
                }
                return null;
              },
              decoration: InputDecoration(
                labelText: 'Mật khẩu',
                hintText: '••••••••',
                prefixIcon: const Icon(Icons.lock_outline_rounded, color: GameColors.primary, size: 20),
                suffixIcon: IconButton(
                  icon: Icon(
                    _isPasswordObscured
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: GameColors.textMuted,
                    size: 20,
                  ),
                  onPressed: () {
                    setState(() => _isPasswordObscured = !_isPasswordObscured);
                    HapticFeedback.selectionClick();
                  },
                ),
              ),
            ),

            const SizedBox(height: 8),

            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => _showForgotPasswordDialog(context),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Quên mật khẩu myDTU?',
                  style: TextStyle(
                    color: GameColors.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Submit Button
            PrimaryButton(
              label: 'VÀO GAME SĂN CÒ',
              icon: Icons.play_arrow_rounded,
              loading: _isLoading,
              onPressed: _handleLogin,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGoogleButton() {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: GameColors.border),
        boxShadow: GameColors.softShadow(0.04),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: _isLoading ? null : _handleGoogleSignIn,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.grey.shade300, width: 1),
                  ),
                  child: const Center(
                    child: Text(
                      'G',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF4285F4),
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  'Đăng nhập với Google DTU',
                  style: TextStyle(
                    color: GameColors.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFooter() {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(Icons.verified_user_outlined, size: 14, color: GameColors.textMuted),
            SizedBox(width: 6),
            Text(
              'Cổng xác thực Đại học Duy Tân (DTU)',
              style: TextStyle(fontSize: 12, color: GameColors.textMuted),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Phiên bản Cò Go v1.0 • DTU Campus Đà Nẵng',
          style: TextStyle(fontSize: 11, color: GameColors.textHint),
        ),
      ],
    );
  }

  void _showForgotPasswordDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Khôi phục mật khẩu'),
        content: const Text(
          'Hệ thống game sử dụng chung tài khoản với Cổng thông tin myDTU. '
          'Nếu bạn quên mật khẩu, vui lòng truy cập mydtu.duytan.edu.vn hoặc liên hệ Trung tâm CNTT trường DTU.',
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Đã hiểu'),
          ),
        ],
      ),
    );
  }
}
