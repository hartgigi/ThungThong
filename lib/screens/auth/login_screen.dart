import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../theme/apple_theme.dart';
import 'register_screen.dart';
import 'role_selection_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleEmailLogin() async {
    if (_formKey.currentState!.validate()) {
      // แสดง loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('กำลังเข้าสู่ระบบ...'),
                ],
              ),
            ),
          ),
        ),
      );

      try {
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        await authProvider.signInWithEmail(
          _emailController.text.trim(),
          _passwordController.text,
        );

        if (mounted) {
          Navigator.of(context).pop(); // ปิด loading dialog
          
          final user = authProvider.user;
          if (user != null) {
            Navigator.of(context).pushReplacementNamed('/home');
          } else {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (context) => const RoleSelectionScreen(),
              ),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          Navigator.of(context).pop(); // ปิด loading dialog
          
          // แสดง error message ที่เข้าใจง่าย
          String errorMessage = 'เกิดข้อผิดพลาดในการเข้าสู่ระบบ';
          final errorStr = e.toString().toLowerCase();
          
          if (errorStr.contains('network') || errorStr.contains('timeout')) {
            errorMessage = 'การเชื่อมต่อช้าหรือขาดหาย กรุณาตรวจสอบอินเทอร์เน็ต';
          } else if (errorStr.contains('user-not-found') || errorStr.contains('wrong-password')) {
            errorMessage = 'อีเมลหรือรหัสผ่านไม่ถูกต้อง';
          } else if (errorStr.contains('invalid-email')) {
            errorMessage = 'รูปแบบอีเมลไม่ถูกต้อง';
          } else if (errorStr.contains('too-many-requests')) {
            errorMessage = 'มีการพยายามเข้าสู่ระบบมากเกินไป กรุณารอสักครู่';
          }
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMessage),
              backgroundColor: AppleTheme.systemRed,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppleTheme.radiusM),
              ),
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    }
  }

  Future<void> _handleGoogleLogin() async {
    // แสดง loading indicator
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('กำลังเข้าสู่ระบบด้วย Google...'),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      await authProvider.signInWithGoogle();

      if (mounted) {
        Navigator.of(context).pop(); // ปิด loading dialog
        
        final user = authProvider.user;
        if (user != null) {
          Navigator.of(context).pushReplacementNamed('/home');
        } else {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => const RoleSelectionScreen(),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(); // ปิด loading dialog
        
        // แสดง error message ที่เข้าใจง่าย
        String errorMessage = 'เกิดข้อผิดพลาดในการเข้าสู่ระบบ';
        final errorStr = e.toString().toLowerCase();
        
        if (errorStr.contains('network') || errorStr.contains('timeout')) {
          errorMessage = 'การเชื่อมต่อช้าหรือขาดหาย กรุณาตรวจสอบอินเทอร์เน็ต';
        } else if (errorStr.contains('sign_in_canceled') || errorStr.contains('cancelled')) {
          return; // User cancelled - ไม่ต้องแสดง error
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: AppleTheme.systemRed,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppleTheme.radiusM),
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppleTheme.systemBackground,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppleTheme.spacingXL,
              vertical: AppleTheme.spacingXXL,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo/Icon Section
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: AppleTheme.primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(AppleTheme.radiusL),
                    ),
                    child: const Icon(
                      Icons.restaurant_menu,
                      size: 40,
                      color: AppleTheme.primaryColor,
                    ),
                  ),
                  const SizedBox(height: AppleTheme.spacingXL),

                  // Title
                  Text(
                    'ยินดีต้อนรับ',
                    style: AppleTheme.largeTitle.copyWith(
                      color: AppleTheme.label,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppleTheme.spacingS),

                  // Subtitle
                  Text(
                    'เข้าสู่ระบบเพื่อเริ่มต้นใช้งาน',
                    style: AppleTheme.body.copyWith(
                      color: AppleTheme.secondaryLabel,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppleTheme.spacingXXXL),

                  // Email Field
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    style: AppleTheme.body.copyWith(color: AppleTheme.label),
                    decoration: InputDecoration(
                      labelText: 'อีเมล',
                      hintText: 'กรอกอีเมลของคุณ',
                      prefixIcon: const Icon(
                        Icons.email_outlined,
                        color: AppleTheme.secondaryLabel,
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'กรุณากรอกอีเมล';
                      }
                      if (!value.contains('@')) {
                        return 'รูปแบบอีเมลไม่ถูกต้อง';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppleTheme.spacingM),

                  // Password Field
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _handleEmailLogin(),
                    style: AppleTheme.body.copyWith(color: AppleTheme.label),
                    decoration: InputDecoration(
                      labelText: 'รหัสผ่าน',
                      hintText: 'กรอกรหัสผ่านของคุณ',
                      prefixIcon: const Icon(
                        Icons.lock_outlined,
                        color: AppleTheme.secondaryLabel,
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: AppleTheme.secondaryLabel,
                        ),
                        onPressed: () {
                          setState(() {
                            _obscurePassword = !_obscurePassword;
                          });
                        },
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'กรุณากรอกรหัสผ่าน';
                      }
                      if (value.length < 6) {
                        return 'รหัสผ่านต้องมีอย่างน้อย 6 ตัวอักษร';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppleTheme.spacingXL),

                  // Login Button
                  Consumer<AuthProvider>(
                    builder: (context, authProvider, _) {
                      return ElevatedButton(
                        onPressed: authProvider.isLoading
                            ? null
                            : _handleEmailLogin,
                        child: authProvider.isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('เข้าสู่ระบบ'),
                      );
                    },
                  ),

                  // Google Sign In (Mobile only)
                  if (!kIsWeb) ...[
                    const SizedBox(height: AppleTheme.spacingL),
                    Row(
                      children: [
                        Expanded(
                          child: Divider(
                            color: AppleTheme.separator,
                            thickness: 0.5,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppleTheme.spacingM,
                          ),
                          child: Text(
                            'หรือ',
                            style: AppleTheme.footnote.copyWith(
                              color: AppleTheme.tertiaryLabel,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Divider(
                            color: AppleTheme.separator,
                            thickness: 0.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppleTheme.spacingL),
                    OutlinedButton.icon(
                      onPressed: _handleGoogleLogin,
                      icon: const Icon(Icons.g_mobiledata, size: 24),
                      label: const Text('เข้าสู่ระบบด้วย Google'),
                    ),
                  ] else ...[
                    const SizedBox(height: AppleTheme.spacingL),
                    Container(
                      padding: const EdgeInsets.all(AppleTheme.spacingM),
                      decoration: BoxDecoration(
                        color: AppleTheme.tertiarySystemBackground,
                        borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                      ),
                      child: Text(
                        'หากสแกนผ่านเว็บ โปรดเข้าสู่ระบบด้วยอีเมล/รหัสผ่านที่สมัครไว้ในแอพ',
                        style: AppleTheme.footnote.copyWith(
                          color: AppleTheme.secondaryLabel,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],

                  const SizedBox(height: AppleTheme.spacingXL),

                  // Register Link
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'ยังไม่มีบัญชี? ',
                        style: AppleTheme.body.copyWith(
                          color: AppleTheme.secondaryLabel,
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => const RegisterScreen(),
                            ),
                          );
                        },
                        child: const Text('สมัครสมาชิก'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
