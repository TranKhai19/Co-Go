import 'dart:async';
import 'dart:ui';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

// Import bảng màu chung của game theo Clean Architecture
import '../../../core/constants/game_colors.dart';
// Import cấu hình Supabase Client
import '../../../core/config/supabase_client.dart';
// Import màn hình điều hướng chính sau khi đăng nhập thành công
import '../../../main.dart';

/// Màn hình Đăng Nhập dành cho sinh viên Duy Tân - Dự án "Cò Go DTU"
/// Đáp ứng chuẩn User Story US-02:
/// - Validation bắt buộc email đuôi '@dtu.edu.vn'
/// - Toggle ẩn/hiện mật khẩu
/// - Hiệu ứng Loading & chống spam click
/// - Card Glassmorphism, Animation linh vật Cò DTU tỏa hào quang
/// - Chuyển cảnh Slide & Fade mượt mà sang MainNavigationScreen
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
  StreamSubscription<AuthState>? _authSubscription;

  // Animation controller cho hiệu ứng Cò DTU nhịp thở & vòng hào quang radar
  late final AnimationController _pulseController;
  late final Animation<double> _pulseScaleAnimation;
  late final Animation<double> _glowAnimation;

  // Regex kiểm tra định dạng email sinh viên DTU (ví dụ: abc@dtu.edu.vn)
  final RegExp _dtuEmailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@(dtu\.edu\.vn|duytan\.edu\.vn)$',
    caseSensitive: false,
  );

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);

    _pulseScaleAnimation = Tween<double>(begin: 0.96, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOutSine),
    );

    _glowAnimation = Tween<double>(begin: 0.35, end: 0.85).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOutSine),
    );

    // Lắng nghe trạng thái đăng nhập từ Google OAuth Callback
    _authSubscription = SupabaseService.client?.auth.onAuthStateChange.listen((data) {
      final session = data.session;
      if (session != null && mounted) {
        final email = session.user.email ?? '';
        if (!_dtuEmailRegex.hasMatch(email)) {
          SupabaseService.client?.auth.signOut();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              backgroundColor: GameColors.warningRed,
              content: Text('Tài khoản "$email" không thuộc Duy Tân. Vui lòng dùng @dtu.edu.vn!'),
            ),
          );
          return;
        }

        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            transitionDuration: const Duration(milliseconds: 700),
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
    _pulseController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  /// Đăng nhập trực tiếp bằng Google Workspace DTU (@dtu.edu.vn)
  Future<void> _handleGoogleSignIn() async {
    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    HapticFeedback.mediumImpact();

    try {
      final supabase = SupabaseService.client;
      if (supabase == null) {
        throw Exception('Chưa kết nối Supabase server.');
      }

      await supabase.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: kIsWeb ? null : 'cogo://login-callback',
        authScreenLaunchMode: LaunchMode.externalApplication,
        queryParams: {
          'prompt': 'select_account',
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: GameColors.surface,
          margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: GameColors.warningRed.withOpacity(0.6)),
          ),
          content: Text('Lỗi kết nối Google DTU: $e'),
        ),
      );
    }
  }

  /// Xử lý logic đăng nhập qua Supabase Auth (kèm Graceful Fallback khi offline/demo)
  Future<void> _handleLogin() async {
    // Ẩn bàn phím ảo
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
        // Gọi signInWithPassword qua Supabase Auth
        final response = await supabase.auth.signInWithPassword(
          email: email,
          password: password,
        );

        if (response.session == null) {
          throw const AuthException('Không thể khởi tạo phiên đăng nhập.');
        }
      } else {
        // Fallback: Chế độ Standalone/Demo khi chưa cấu hình Supabase Anon Key
        isDemoMode = true;
        await Future.delayed(const Duration(milliseconds: 1200));
      }

      if (!mounted) return;

      setState(() => _isLoading = false);

      // Thông báo đăng nhập thành công
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: GameColors.surface,
          margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: GameColors.dtuPrimary.withOpacity(0.5),
              width: 1,
            ),
          ),
          content: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: GameColors.dtuPrimary.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  color: Colors.greenAccent,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isDemoMode
                          ? 'Đăng nhập thành công (Demo DTU)'
                          : 'Đăng nhập thành công!',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      'Chào mừng thợ săn Cò DTU: $email',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.7),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 2),
        ),
      );

      // Chuyển cảnh mượt mà kết hợp Slide & Fade sang MainNavigationScreen
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 700),
          reverseTransitionDuration: const Duration(milliseconds: 500),
          pageBuilder: (context, animation, secondaryAnimation) {
            return const MainNavigationScreen();
          },
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curvedAnimation = CurvedAnimation(
              parent: animation,
              curve: Curves.easeInOutCubicEmphasized,
            );

            return FadeTransition(
              opacity: curvedAnimation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.0, 0.12),
                  end: Offset.zero,
                ).animate(curvedAnimation),
                child: child,
              ),
            );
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
          backgroundColor: GameColors.surface,
          margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: GameColors.warningRed.withOpacity(0.6),
              width: 1.2,
            ),
          ),
          content: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: GameColors.warningRed.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.error_outline_rounded,
                  color: GameColors.warningRed,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Xác thực thất bại',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      errorMessage,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.85),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      HapticFeedback.heavyImpact();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: GameColors.surface,
          margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: GameColors.warningRed.withOpacity(0.6),
              width: 1.2,
            ),
          ),
          content: Row(
            children: [
              Icon(
                Icons.wifi_off_rounded,
                color: GameColors.warningRed,
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Lỗi kết nối máy chủ xác thực: $e',
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  /// Tiện ích hỗ trợ sinh viên nhanh chóng thêm đuôi @dtu.edu.vn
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
      backgroundColor: GameColors.background,
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Stack(
          children: [
            // 1. Nền không gian Gaming kết hợp Radar Geolocation ẩn hiện
            Positioned.fill(
              child: CustomPaint(
                painter: _GameAuraBackgroundPainter(
                  primaryColor: GameColors.dtuPrimary,
                  secondaryColor: GameColors.dtuSecondary,
                ),
              ),
            ),

            // 2. Nội dung chính bọc trong SingleChildScrollView chống tràn phím ảo
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 10),

                        // Header: Mascot Cò DTU với Glowing Pulse Aura
                        _buildMascotHeader(),

                        const SizedBox(height: 28),

                        // Glassmorphism Card: Form Đăng Nhập
                        _buildGlassLoginForm(),

                        const SizedBox(height: 24),

                        // Footer thông tin bảo mật & bản quyền trường DTU
                        _buildFooter(),

                        const SizedBox(height: 16),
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

  /// Header chứa Logo & Mascot Cò DTU phát sáng
  Widget _buildMascotHeader() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        return Column(
          children: [
            // Vòng tròn hào quang linh vật Cò
            Stack(
              alignment: Alignment.center,
              children: [
                // Vòng hào quang ngoài cùng
                Transform.scale(
                  scale: _pulseScaleAnimation.value * 1.15,
                  child: Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          GameColors.dtuPrimary.withOpacity(_glowAnimation.value * 0.45),
                          GameColors.dtuSecondary.withOpacity(_glowAnimation.value * 0.2),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),

                // Vòng radar tọa độ GPS
                Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: GameColors.dtuSecondary.withOpacity(0.35),
                      width: 1.5,
                    ),
                  ),
                ),

                // Huy hiệu Mascot Cò DTU trung tâm
                Transform.scale(
                  scale: _pulseScaleAnimation.value,
                  child: Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          GameColors.dtuPrimary,
                          GameColors.dtuPrimary.withOpacity(0.85),
                          const Color(0xFF5A000E),
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: GameColors.dtuPrimary.withOpacity(0.6),
                          blurRadius: 18,
                          spreadRadius: 2,
                          offset: const Offset(0, 4),
                        ),
                      ],
                      border: Border.all(
                        color: Colors.white.withOpacity(0.25),
                        width: 2,
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Cánh chim Cò sải cánh cách điệu kết hợp icon GPS
                        const Icon(
                          Icons.flight_takeoff_rounded,
                          color: Colors.white,
                          size: 34,
                        ),
                        Positioned(
                          bottom: 10,
                          right: 14,
                          child: Icon(
                            Icons.location_on_rounded,
                            color: GameColors.dtuSecondary,
                            size: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Tựa đề Game Cò Go DTU
            ShaderMask(
              shaderCallback: (bounds) {
                return LinearGradient(
                  colors: [
                    Colors.white,
                    GameColors.dtuSecondary,
                    Colors.white,
                  ],
                ).createShader(bounds);
              },
              child: const Text(
                'CÒ GO DTU',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 3.5,
                  color: Colors.white,
                ),
              ),
            ),

            const SizedBox(height: 6),

            // Tagline truyền cảm hứng cho sinh viên DTU
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.explore_rounded,
                  size: 14,
                  color: GameColors.dtuSecondary.withOpacity(0.85),
                ),
                const SizedBox(width: 6),
                Text(
                  'Bản đồ săn Cò & Khám phá Giảng đường Duy Tân',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withOpacity(0.75),
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  /// Khối Form Card thiết kế phong cách Kính Mờ (Glassmorphism)
  Widget _buildGlassLoginForm() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            color: GameColors.surface.withOpacity(0.68),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withOpacity(0.12),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.35),
                blurRadius: 28,
                spreadRadius: 2,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Tiêu đề Form
                Row(
                  children: [
                    Container(
                      width: 4,
                      height: 18,
                      decoration: BoxDecoration(
                        color: GameColors.dtuPrimary,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Đăng Nhập Sinh Viên',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Sử dụng tài khoản email do trường Duy Tân cấp (@dtu.edu.vn)',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withOpacity(0.6),
                    height: 1.35,
                  ),
                ),

                const SizedBox(height: 18),

                // Nút Đăng nhập 1-chạm Google Workspace DTU
                _buildGoogleSignInButton(),

                const SizedBox(height: 18),

                // Dòng phân cách "HOẶC"
                Row(
                  children: [
                    Expanded(child: Divider(color: Colors.white.withOpacity(0.15))),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        'HOẶC DÙNG MẬT KHẨU',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withOpacity(0.4),
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    Expanded(child: Divider(color: Colors.white.withOpacity(0.15))),
                  ],
                ),

                const SizedBox(height: 16),

                // 1. Trường nhập Email Sinh viên
                _buildEmailField(),

                const SizedBox(height: 16),

                // 2. Trường nhập Mật khẩu
                _buildPasswordField(),

                const SizedBox(height: 12),

                // Tiện ích: Quên mật khẩu & Ghi nhớ
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      _showForgotPasswordDialog(context);
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Quên mật khẩu myDTU?',
                      style: TextStyle(
                        color: GameColors.dtuSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 22),

                // 3. Nút Đăng nhập Gaming Gradient
                _buildSubmitButton(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Ô nhập Email với Validation chặt chẽ đuôi @duytan.edu.vn
  Widget _buildEmailField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
          ),
          onFieldSubmitted: (_) {
            FocusScope.of(context).requestFocus(_passwordFocusNode);
          },
          validator: (value) {
            final email = value?.trim() ?? '';
            if (email.isEmpty) {
              return 'Vui lòng nhập email sinh viên Duy Tân';
            }
            if (!_dtuEmailRegex.hasMatch(email)) {
              return 'Bắt buộc dùng email DTU có đuôi @dtu.edu.vn';
            }
            return null;
          },
          decoration: InputDecoration(
            labelText: 'Email sinh viên Duy Tân',
            hintText: 'abc@dtu.edu.vn',
            labelStyle: TextStyle(
              color: Colors.white.withOpacity(0.7),
              fontSize: 13.5,
            ),
            hintStyle: TextStyle(
              color: Colors.white.withOpacity(0.28),
              fontSize: 13.5,
            ),
            prefixIcon: Container(
              margin: const EdgeInsets.only(left: 12, right: 10),
              child: Icon(
                Icons.school_rounded,
                color: GameColors.dtuPrimary,
                size: 22,
              ),
            ),
            prefixIconConstraints: const BoxConstraints(minWidth: 46),
            suffixIcon: IconButton(
              tooltip: 'Gợi ý nhanh @dtu.edu.vn',
              icon: Icon(
                Icons.alternate_email_rounded,
                color: GameColors.dtuSecondary.withOpacity(0.8),
                size: 20,
              ),
              onPressed: _quickAppendDtuDomain,
            ),
            filled: true,
            fillColor: Colors.black.withOpacity(0.35),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: Colors.white.withOpacity(0.15),
                width: 1.0,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: GameColors.dtuPrimary,
                width: 1.8,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: GameColors.warningRed,
                width: 1.4,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: GameColors.warningRed,
                width: 1.8,
              ),
            ),
            errorStyle: TextStyle(
              color: GameColors.warningRed,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  /// Ô nhập Mật khẩu kèm nút Toggle Ẩn/Hiện
  Widget _buildPasswordField() {
    return TextFormField(
      controller: _passwordController,
      focusNode: _passwordFocusNode,
      obscureText: _isPasswordObscured,
      textInputAction: TextInputAction.done,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
      ),
      onFieldSubmitted: (_) => _handleLogin(),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Vui lòng nhập mật khẩu';
        }
        if (value.trim().length < 6) {
          return 'Mật khẩu phải có từ 6 ký tự trở lên';
        }
        return null;
      },
      decoration: InputDecoration(
        labelText: 'Mật khẩu',
        hintText: '••••••••',
        labelStyle: TextStyle(
          color: Colors.white.withOpacity(0.7),
          fontSize: 13.5,
        ),
        hintStyle: TextStyle(
          color: Colors.white.withOpacity(0.28),
          fontSize: 14,
        ),
        prefixIcon: Container(
          margin: const EdgeInsets.only(left: 12, right: 10),
          child: Icon(
            Icons.lock_outline_rounded,
            color: GameColors.dtuPrimary,
            size: 22,
          ),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 46),
        suffixIcon: IconButton(
          icon: Icon(
            _isPasswordObscured
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            color: Colors.white.withOpacity(0.6),
            size: 20,
          ),
          onPressed: () {
            setState(() {
              _isPasswordObscured = !_isPasswordObscured;
            });
            HapticFeedback.selectionClick();
          },
        ),
        filled: true,
        fillColor: Colors.black.withOpacity(0.35),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: Colors.white.withOpacity(0.15),
            width: 1.0,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: GameColors.dtuPrimary,
            width: 1.8,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: GameColors.warningRed,
            width: 1.4,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: GameColors.warningRed,
            width: 1.8,
          ),
        ),
        errorStyle: TextStyle(
          color: GameColors.warningRed,
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  /// Nút bấm Đăng nhập hiển thị Animation Loading khi đang xử lý
  Widget _buildSubmitButton() {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: _isLoading
              ? [
                  GameColors.dtuPrimary.withOpacity(0.6),
                  GameColors.dtuSecondary.withOpacity(0.4),
                ]
              : [
                  GameColors.dtuPrimary,
                  const Color(0xFFC02626),
                  GameColors.dtuSecondary,
                ],
        ),
        boxShadow: _isLoading
            ? []
            : [
                BoxShadow(
                  color: GameColors.dtuPrimary.withOpacity(0.45),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _isLoading ? null : _handleLogin,
          splashColor: Colors.white.withOpacity(0.2),
          highlightColor: Colors.white.withOpacity(0.1),
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: _isLoading
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        ),
                        SizedBox(width: 12),
                        Text(
                          'Đang kết nối cổng DTU...',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Text(
                          'VÀO GAME SĂN CÒ',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                        ),
                        SizedBox(width: 8),
                        Icon(
                          Icons.arrow_forward_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  /// Nút Đăng nhập 1-chạm bằng Google Workspace DTU (@dtu.edu.vn)
  Widget _buildGoogleSignInButton() {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _isLoading ? null : _handleGoogleSignIn,
          splashColor: Colors.grey.withOpacity(0.2),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Biểu tượng chữ G nhiều màu chuẩn phong cách Google
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.grey.shade300, width: 1),
                  ),
                  child: const Center(
                    child: Text(
                      'G',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF4285F4),
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                const Flexible(
                  child: Text(
                    'Đăng nhập với Google DTU',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Color(0xFF1F1F1F),
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Footer bản quyền & thông tin hỗ trợ
  Widget _buildFooter() {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.verified_user_outlined,
              size: 14,
              color: Colors.white.withOpacity(0.5),
            ),
            const SizedBox(width: 6),
            Text(
              'Cổng xác thực bảo mật tài khoản Đại học Duy Tân',
              style: TextStyle(
                fontSize: 11.5,
                color: Colors.white.withOpacity(0.5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Phiên bản Cò Go v1.0.0 • DTU Campus Đà Nẵng',
          style: TextStyle(
            fontSize: 11,
            color: Colors.white.withOpacity(0.35),
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }

  /// Hộp thoại trợ giúp khi sinh viên quên mật khẩu myDTU
  void _showForgotPasswordDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: AlertDialog(
          backgroundColor: GameColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: GameColors.dtuPrimary.withOpacity(0.3),
              width: 1,
            ),
          ),
          title: Row(
            children: [
              Icon(Icons.info_outline_rounded, color: GameColors.dtuSecondary, size: 24),
              const SizedBox(width: 10),
              const Text(
                'Khôi phục mật khẩu',
                style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: Text(
            'Hệ thống game sử dụng chung tài khoản với Cổng thông tin Đào tạo myDTU. '
            'Nếu bạn quên mật khẩu, vui lòng truy cập mydtu.duytan.edu.vn hoặc liên hệ Trung tâm Công nghệ Thông tin DTU để được cấp lại.',
            style: TextStyle(
              color: Colors.white.withOpacity(0.8),
              fontSize: 13.5,
              height: 1.45,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Đã hiểu',
                style: TextStyle(
                  color: GameColors.dtuSecondary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// CustomPainter tạo không gian nền bản đồ địa lý & hào quang radar DTU
class _GameAuraBackgroundPainter extends CustomPainter {
  final Color primaryColor;
  final Color secondaryColor;

  _GameAuraBackgroundPainter({
    required this.primaryColor,
    required this.secondaryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Vẽ quầng hào quang màu đỏ DTU ở góc trên và góc dưới
    final topAuraPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.0, -0.65),
        radius: 0.75,
        colors: [
          primaryColor.withOpacity(0.28),
          primaryColor.withOpacity(0.08),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), topAuraPaint);

    final bottomAuraPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.7, 0.85),
        radius: 0.65,
        colors: [
          secondaryColor.withOpacity(0.16),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bottomAuraPaint);

    // 2. Vẽ các vòng tọa độ radar geofencing mờ tinh tế tượng trưng cho game định vị
    final center = Offset(size.width * 0.5, size.height * 0.26);
    final radarPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.white.withOpacity(0.04);

    canvas.drawCircle(center, 90, radarPaint);
    canvas.drawCircle(center, 160, radarPaint);
    canvas.drawCircle(center, 240, radarPaint);
  }

  @override
  bool shouldRepaint(covariant _GameAuraBackgroundPainter oldDelegate) {
    return oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryColor != secondaryColor;
  }
}
