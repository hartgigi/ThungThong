import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/apple_theme.dart';
import '../widgets/apple_card.dart';

/// Dialog สำหรับตั้งรหัสผ่านใหม่
Future<String?> showSetPasswordDialog(BuildContext context) async {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _SetPasswordDialog(),
  );
}

/// Dialog สำหรับยืนยันรหัสผ่าน
Future<String?> showVerifyPasswordDialog(BuildContext context) async {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _VerifyPasswordDialog(),
  );
}

/// StatefulWidget สำหรับตั้งรหัสผ่าน
class _SetPasswordDialog extends StatefulWidget {
  @override
  State<_SetPasswordDialog> createState() => _SetPasswordDialogState();
}

class _SetPasswordDialogState extends State<_SetPasswordDialog> {
  late final TextEditingController _passwordController;
  late final TextEditingController _confirmPasswordController;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _passwordController = TextEditingController();
    _confirmPasswordController = TextEditingController();
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _handleCancel() {
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  void _handleConfirm() {
    if (!mounted) return;

    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (password.isEmpty) {
      setState(() {
        _errorMessage = 'กรุณากรอกรหัสผ่าน';
      });
      return;
    }

    if (password.length < 6) {
      setState(() {
        _errorMessage = 'รหัสผ่านต้องมี 6 หลัก';
      });
      return;
    }

    if (password != confirmPassword) {
      setState(() {
        _errorMessage = 'รหัสผ่านไม่ตรงกัน';
      });
      return;
    }

    if (mounted) {
      Navigator.of(context).pop(password);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: SingleChildScrollView(
        child: AppleCard(
          padding: const EdgeInsets.all(AppleTheme.spacingXL),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppleTheme.posAccent.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(AppleTheme.radiusL),
                    ),
                    child: Icon(
                      Icons.lock_rounded,
                      color: AppleTheme.posAccent,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: AppleTheme.spacingM),
                  Expanded(
                    child: Text(
                      'ตั้งรหัสผ่าน',
                      style: AppleTheme.title2.copyWith(
                        color: AppleTheme.label,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppleTheme.spacingL),
              Text(
                'กรุณาตั้งรหัสผ่านตัวเลขเพื่อป้องกันการเข้าถึงข้อมูลรายได้',
                style: AppleTheme.body.copyWith(
                  color: AppleTheme.secondaryLabel,
                ),
              ),
              const SizedBox(height: AppleTheme.spacingL),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                style: AppleTheme.headline.copyWith(
                  color: AppleTheme.label,
                  letterSpacing: 8,
                ),
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  labelText: 'รหัสผ่าน (ตัวเลข 6 หลัก)',
                  labelStyle: AppleTheme.subheadline.copyWith(
                    color: AppleTheme.secondaryLabel,
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: AppleTheme.tertiaryLabel,
                    ),
                    onPressed: () {
                      if (mounted) {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      }
                    },
                  ),
                  filled: true,
                  fillColor: AppleTheme.tertiarySystemBackground,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccentLight.withOpacity(0.5),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccentLight.withOpacity(0.5),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccent,
                      width: 2,
                    ),
                  ),
                  errorText: _errorMessage,
                  errorStyle: AppleTheme.caption1.copyWith(
                    color: AppleTheme.systemRed,
                  ),
                ),
                onChanged: (_) {
                  if (_errorMessage != null && mounted) {
                    setState(() {
                      _errorMessage = null;
                    });
                  }
                },
              ),
              const SizedBox(height: AppleTheme.spacingL),
              TextField(
                controller: _confirmPasswordController,
                obscureText: _obscureConfirmPassword,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                style: AppleTheme.headline.copyWith(
                  color: AppleTheme.label,
                  letterSpacing: 8,
                ),
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  labelText: 'ยืนยันรหัสผ่าน',
                  labelStyle: AppleTheme.subheadline.copyWith(
                    color: AppleTheme.secondaryLabel,
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureConfirmPassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: AppleTheme.tertiaryLabel,
                    ),
                    onPressed: () {
                      if (mounted) {
                        setState(() {
                          _obscureConfirmPassword = !_obscureConfirmPassword;
                        });
                      }
                    },
                  ),
                  filled: true,
                  fillColor: AppleTheme.tertiarySystemBackground,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccentLight.withOpacity(0.5),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccentLight.withOpacity(0.5),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccent,
                      width: 2,
                    ),
                  ),
                ),
                onChanged: (_) {
                  if (_errorMessage != null && mounted) {
                    setState(() {
                      _errorMessage = null;
                    });
                  }
                },
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: AppleTheme.spacingS),
                Text(
                  _errorMessage!,
                  style: AppleTheme.caption1.copyWith(
                    color: AppleTheme.systemRed,
                  ),
                ),
              ],
              const SizedBox(height: AppleTheme.spacingXL),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _handleCancel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppleTheme.label,
                        side: BorderSide(
                          color: AppleTheme.posAccentLight.withOpacity(0.5),
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: AppleTheme.spacingM,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                        ),
                      ),
                      child: const Text('ยกเลิก'),
                    ),
                  ),
                  const SizedBox(width: AppleTheme.spacingM),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _handleConfirm,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppleTheme.posAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          vertical: AppleTheme.spacingM,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                        ),
                        elevation: 0,
                      ),
                      child: const Text('ยืนยัน'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// StatefulWidget สำหรับยืนยันรหัสผ่าน
class _VerifyPasswordDialog extends StatefulWidget {
  @override
  State<_VerifyPasswordDialog> createState() => _VerifyPasswordDialogState();
}

class _VerifyPasswordDialogState extends State<_VerifyPasswordDialog> {
  late final TextEditingController _passwordController;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _passwordController = TextEditingController();
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  void _handleCancel() {
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  void _handleConfirm() {
    if (!mounted) return;

    final password = _passwordController.text;

    if (password.isEmpty) {
      setState(() {
        _errorMessage = 'กรุณากรอกรหัสผ่าน';
      });
      return;
    }

    if (password.length < 6) {
      setState(() {
        _errorMessage = 'รหัสผ่านต้องมี 6 หลัก';
      });
      return;
    }

    if (mounted) {
      Navigator.of(context).pop(password);
    }
  }

  void _handleSubmitted(String value) {
    if (value.length == 6 && mounted) {
      _handleConfirm();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: SingleChildScrollView(
        child: AppleCard(
          padding: const EdgeInsets.all(AppleTheme.spacingXL),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppleTheme.posAccent.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(AppleTheme.radiusL),
                    ),
                    child: Icon(
                      Icons.lock_rounded,
                      color: AppleTheme.posAccent,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: AppleTheme.spacingM),
                  Expanded(
                    child: Text(
                      'ยืนยันรหัสผ่าน',
                      style: AppleTheme.title2.copyWith(
                        color: AppleTheme.label,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppleTheme.spacingL),
              Text(
                'กรุณากรอกรหัสผ่านเพื่อเข้าดูข้อมูลรายได้',
                style: AppleTheme.body.copyWith(
                  color: AppleTheme.secondaryLabel,
                ),
              ),
              const SizedBox(height: AppleTheme.spacingL),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                autofocus: true,
                style: AppleTheme.headline.copyWith(
                  color: AppleTheme.label,
                  letterSpacing: 8,
                ),
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  labelText: 'รหัสผ่าน',
                  labelStyle: AppleTheme.subheadline.copyWith(
                    color: AppleTheme.secondaryLabel,
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: AppleTheme.tertiaryLabel,
                    ),
                    onPressed: () {
                      if (mounted) {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      }
                    },
                  ),
                  filled: true,
                  fillColor: AppleTheme.tertiarySystemBackground,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccentLight.withOpacity(0.5),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccentLight.withOpacity(0.5),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccent,
                      width: 2,
                    ),
                  ),
                  errorText: _errorMessage,
                  errorStyle: AppleTheme.caption1.copyWith(
                    color: AppleTheme.systemRed,
                  ),
                ),
                onChanged: (_) {
                  if (_errorMessage != null && mounted) {
                    setState(() {
                      _errorMessage = null;
                    });
                  }
                },
                onSubmitted: _handleSubmitted,
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: AppleTheme.spacingS),
                Text(
                  _errorMessage!,
                  style: AppleTheme.caption1.copyWith(
                    color: AppleTheme.systemRed,
                  ),
                ),
              ],
              const SizedBox(height: AppleTheme.spacingXL),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _handleCancel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppleTheme.label,
                        side: BorderSide(
                          color: AppleTheme.posAccentLight.withOpacity(0.5),
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: AppleTheme.spacingM,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                        ),
                      ),
                      child: const Text('ยกเลิก'),
                    ),
                  ),
                  const SizedBox(width: AppleTheme.spacingM),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _handleConfirm,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppleTheme.posAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          vertical: AppleTheme.spacingM,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                        ),
                        elevation: 0,
                      ),
                      child: const Text('ยืนยัน'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
