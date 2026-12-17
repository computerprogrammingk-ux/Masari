import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/repositories/auth_repository.dart';
import '../../../home/presentation/screens/home_screen.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isLoading = false;
  bool _hidePassword = true;
  bool _hideConfirmPassword = true;

  final AuthRepository _authRepository = AuthRepository.instance;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // ====================================================
  // SHOW MESSAGE
  // ====================================================

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
      );
  }

  // ====================================================
  // REGISTER
  // ====================================================

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
    });

    try {
      final success = await _authRepository.register(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      if (!mounted) return;

      if (!success) {
        _showMessage(
          'يوجد حساب مسجل بالفعل على هذا الجهاز أو البيانات غير صحيحة.',
        );

        setState(() {
          _isLoading = false;
        });

        return;
      }

      _showMessage('تم إنشاء حسابك بنجاح');

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (route) => false,
      );
    } catch (error, stackTrace) {
      debugPrint('REGISTER ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage('تعذر إنشاء الحساب. حاول مرة أخرى.');
    }
  }

  // ====================================================
  // TEXT FIELD DECORATION
  // ====================================================

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: AppColors.primary),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.red),
      ),
    );
  }

  // ====================================================
  // NAME FIELD
  // ====================================================

  Widget _buildNameField() {
    return TextFormField(
      controller: _nameController,
      textDirection: TextDirection.rtl,
      textInputAction: TextInputAction.next,
      keyboardType: TextInputType.name,
      decoration: _inputDecoration(
        label: 'الاسم الكامل',
        icon: Icons.person_outline,
      ),
      validator: (value) {
        final name = value?.trim() ?? '';

        if (name.isEmpty) {
          return 'أدخل اسمك الكامل';
        }

        if (name.length < 2) {
          return 'الاسم يجب أن يحتوي على حرفين على الأقل';
        }

        return null;
      },
    );
  }

  // ====================================================
  // EMAIL FIELD
  // ====================================================

  Widget _buildEmailField() {
    return TextFormField(
      controller: _emailController,
      keyboardType: TextInputType.emailAddress,
      textDirection: TextDirection.ltr,
      textInputAction: TextInputAction.next,
      autocorrect: false,
      decoration: _inputDecoration(
        label: 'البريد الإلكتروني',
        icon: Icons.email_outlined,
      ),
      validator: (value) {
        final email = value?.trim() ?? '';

        if (email.isEmpty) {
          return 'أدخل البريد الإلكتروني';
        }

        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
          return 'أدخل بريدًا إلكترونيًا صحيحًا';
        }

        return null;
      },
    );
  }

  // ====================================================
  // PASSWORD FIELD
  // ====================================================

  Widget _buildPasswordField() {
    return TextFormField(
      controller: _passwordController,
      obscureText: _hidePassword,
      textInputAction: TextInputAction.next,
      decoration: _inputDecoration(
        label: 'كلمة المرور',
        icon: Icons.lock_outline,
        suffixIcon: IconButton(
          onPressed: () {
            setState(() {
              _hidePassword = !_hidePassword;
            });
          },
          icon: Icon(
            _hidePassword
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
        ),
      ),
      validator: (value) {
        final password = value ?? '';

        if (password.isEmpty) {
          return 'أدخل كلمة المرور';
        }

        if (password.length < 8) {
          return 'كلمة المرور يجب أن تكون 8 أحرف على الأقل';
        }

        return null;
      },
    );
  }

  // ====================================================
  // CONFIRM PASSWORD FIELD
  // ====================================================

  Widget _buildConfirmPasswordField() {
    return TextFormField(
      controller: _confirmPasswordController,
      obscureText: _hideConfirmPassword,
      textInputAction: TextInputAction.done,
      onFieldSubmitted: (_) {
        if (!_isLoading) _register();
      },
      decoration: _inputDecoration(
        label: 'تأكيد كلمة المرور',
        icon: Icons.lock_reset_outlined,
        suffixIcon: IconButton(
          onPressed: () {
            setState(() {
              _hideConfirmPassword = !_hideConfirmPassword;
            });
          },
          icon: Icon(
            _hideConfirmPassword
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
        ),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'أعد إدخال كلمة المرور';
        }

        if (value != _passwordController.text) {
          return 'كلمتا المرور غير متطابقتين';
        }

        return null;
      },
    );
  }

  // ====================================================
  // REGISTER BUTTON
  // ====================================================

  Widget _buildRegisterButton() {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: ElevatedButton(
        onPressed: _isLoading ? null : _register,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 2,
        ),
        child: _isLoading
            ? const SizedBox(
                width: 23,
                height: 23,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.5,
                ),
              )
            : const Text(
                'إنشاء الحساب',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
      ),
    );
  }

  // ====================================================
  // LOGIN LINK
  // ====================================================

  Widget _buildLoginLink() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text(
          'لديك حساب بالفعل؟',
          style: TextStyle(color: AppColors.grey, fontSize: 13),
        ),
        TextButton(
          onPressed: _isLoading
              ? null
              : () {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  );
                },
          child: const Text(
            'تسجيل الدخول',
            style: TextStyle(
              color: AppColors.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
  // ====================================================
  // BUILD
  // ====================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.dark,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'إنشاء حساب جديد',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 15),

                // Logo
                Center(
                  child: Container(
                    width: 82,
                    height: 82,
                    decoration: BoxDecoration(
                      color: AppColors.lightTeal,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.explore,
                      color: AppColors.primary,
                      size: 48,
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                const Text(
                  'انضم إلى مساري',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.dark,
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 8),

                const Text(
                  'أنشئ حسابك وابدأ بتنظيم رحلاتك',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.grey, fontSize: 14),
                ),

                const SizedBox(height: 32),

                _buildNameField(),

                const SizedBox(height: 17),

                _buildEmailField(),

                const SizedBox(height: 17),

                _buildPasswordField(),

                const SizedBox(height: 17),

                _buildConfirmPasswordField(),

                const SizedBox(height: 12),

                const Text(
                  'يجب أن تتكون كلمة المرور من 8 أحرف على الأقل.',
                  textDirection: TextDirection.rtl,
                  style: TextStyle(color: AppColors.grey, fontSize: 12),
                ),

                const SizedBox(height: 25),

                _buildRegisterButton(),

                const SizedBox(height: 12),

                _buildLoginLink(),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
