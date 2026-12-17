import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/cloud_migration_service.dart';
import '../../../auth/data/repositories/auth_repository.dart';
import '../../../auth/presentation/screens/login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const String _nameKey = 'masari_profile_name';
  static const String _emailKey = 'masari_profile_email';
  static const String _imageKey = 'masari_profile_image';

  final ImagePicker _imagePicker = ImagePicker();

  String _name = 'مستخدم مساري';
  String _email = '';
  String? _imagePath;

  bool _isLoading = true;
  bool _isPickingImage = false;
  bool _isMigrating = false;

  // ====================================================
  // INITIALIZATION
  // ====================================================

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  // ====================================================
  // LOAD PROFILE
  // ====================================================

  Future<void> _loadProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final savedName = prefs.getString(_nameKey);
      final savedEmail = prefs.getString(_emailKey);
      final savedImage = prefs.getString(_imageKey);

      String? validImage;

      if (savedImage != null && await File(savedImage).exists()) {
        validImage = savedImage;
      } else if (savedImage != null) {
        await prefs.remove(_imageKey);
      }

      if (!mounted) return;

      setState(() {
        _name = savedName ?? 'مستخدم مساري';
        _email = savedEmail ?? '';
        _imagePath = validImage;
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('PROFILE LOAD ERROR: $error');

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });
    }
  }

  // ====================================================
  // SAVE PROFILE
  // ====================================================

  Future<void> _saveProfile({
    required String name,
    required String email,
  }) async {
    try {
      await AuthRepository.instance.updateProfile(name: name, email: email);

      if (!mounted) return;

      setState(() {
        _name = name.trim();
        _email = email.trim().toLowerCase();
      });

      _showMessage('تم حفظ بيانات الملف الشخصي');
    } catch (error) {
      debugPrint('PROFILE SAVE ERROR: $error');

      if (mounted) {
        _showMessage('تعذر حفظ البيانات، حاول مرة أخرى');
      }
    }
  }

  // ====================================================
  // PICK PROFILE IMAGE
  // ====================================================

  Future<void> _pickProfileImage() async {
    if (_isPickingImage) return;

    setState(() {
      _isPickingImage = true;
    });

    try {
      final pickedFile = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1200,
      );

      if (pickedFile == null) return;

      final directory = await getApplicationDocumentsDirectory();

      final extension = p.extension(pickedFile.path).isEmpty
          ? '.jpg'
          : p.extension(pickedFile.path);

      final newPath = p.join(directory.path, 'masari_profile_photo$extension');

      await File(pickedFile.path).copy(newPath);

      final prefs = await SharedPreferences.getInstance();
      final oldPath = prefs.getString(_imageKey);

      await prefs.setString(_imageKey, newPath);

      if (oldPath != null &&
          oldPath != newPath &&
          await File(oldPath).exists()) {
        try {
          await File(oldPath).delete();
        } catch (error) {
          debugPrint('OLD PROFILE IMAGE DELETE ERROR: $error');
        }
      }

      if (!mounted) return;

      setState(() {
        _imagePath = newPath;
      });

      _showMessage('تم تحديث الصورة الشخصية بنجاح');
    } catch (error) {
      debugPrint('PROFILE IMAGE ERROR: $error');

      if (mounted) {
        _showMessage('تعذر اختيار الصورة، حاول مرة أخرى');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isPickingImage = false;
        });
      }
    }
  }

  // ====================================================
  // REMOVE PROFILE IMAGE
  // ====================================================

  Future<void> _removeProfileImage() async {
    if (_imagePath == null) return;

    try {
      final oldPath = _imagePath!;

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_imageKey);

      if (await File(oldPath).exists()) {
        await File(oldPath).delete();
      }

      if (!mounted) return;

      setState(() {
        _imagePath = null;
      });

      _showMessage('تم حذف الصورة الشخصية');
    } catch (error) {
      debugPrint('REMOVE PROFILE IMAGE ERROR: $error');

      if (mounted) {
        _showMessage('تعذر حذف الصورة');
      }
    }
  }

  // ====================================================
  // PHOTO OPTIONS
  // ====================================================

  void _showPhotoOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'الصورة الشخصية',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.dark,
                  ),
                ),

                const SizedBox(height: 15),

                ListTile(
                  leading: const Icon(
                    Icons.photo_library_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('اختيار صورة من المعرض'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _pickProfileImage();
                  },
                ),

                if (_imagePath != null)
                  ListTile(
                    leading: const Icon(
                      Icons.delete_outline,
                      color: Colors.red,
                    ),
                    title: const Text('حذف الصورة'),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _removeProfileImage();
                    },
                  ),

                ListTile(
                  leading: const Icon(Icons.close),
                  title: const Text('إلغاء'),
                  onTap: () => Navigator.pop(sheetContext),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ====================================================
  // EDIT PROFILE
  // ====================================================

  Future<void> _editProfile() async {
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) {
        return _EditProfileDialog(initialName: _name, initialEmail: _email);
      },
    );

    if (result == null || !mounted) return;

    await _saveProfile(name: result['name']!, email: result['email']!);
  }

  // ====================================================
  // CHANGE PASSWORD
  // ====================================================

  Future<void> _changePassword() async {
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );

    if (result == null || !mounted) return;

    try {
      final success = await AuthRepository.instance.changePassword(
        currentPassword: result['current']!,
        newPassword: result['new']!,
      );

      if (!mounted) return;

      _showMessage(
        success
            ? 'تم تغيير كلمة المرور بنجاح'
            : 'كلمة المرور الحالية غير صحيحة أو كلمة المرور الجديدة غير صالحة',
      );
    } catch (error) {
      debugPrint('CHANGE PASSWORD ERROR: $error');

      if (mounted) {
        _showMessage('تعذر تغيير كلمة المرور');
      }
    }
  }

  // ====================================================
  // NOTIFICATION SETTINGS
  // ====================================================

  Future<void> _showNotificationSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      if (!mounted) return;

      bool tripUpdates = prefs.getBool('masari_notify_trip_updates') ?? true;
      bool itineraryReminders =
          prefs.getBool('masari_notify_itinerary') ?? true;
      bool generalNotifications =
          prefs.getBool('masari_notify_general') ?? true;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                title: const Text(
                  'إعدادات الإشعارات',
                  style: TextStyle(
                    color: AppColors.dark,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('تحديثات الرحلات'),
                      subtitle: const Text('التنبيهات المتعلقة برحلاتك'),
                      value: tripUpdates,
                      activeThumbColor: AppColors.primary,
                      onChanged: (value) async {
                        setDialogState(() => tripUpdates = value);
                        await prefs.setBool(
                          'masari_notify_trip_updates',
                          value,
                        );
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('تذكيرات الجدول'),
                      subtitle: const Text('تذكيرك بالأنشطة والمواعيد'),
                      value: itineraryReminders,
                      activeThumbColor: AppColors.primary,
                      onChanged: (value) async {
                        setDialogState(() => itineraryReminders = value);
                        await prefs.setBool('masari_notify_itinerary', value);
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('الإشعارات العامة'),
                      subtitle: const Text('التنبيهات العامة للتطبيق'),
                      value: generalNotifications,
                      activeThumbColor: AppColors.primary,
                      onChanged: (value) async {
                        setDialogState(() => generalNotifications = value);
                        await prefs.setBool('masari_notify_general', value);
                      },
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text(
                      'تم',
                      style: TextStyle(color: AppColors.primary),
                    ),
                  ),
                ],
              );
            },
          );
        },
      );
    } catch (error) {
      debugPrint('NOTIFICATION SETTINGS ERROR: $error');

      if (mounted) {
        _showMessage('تعذر تحميل إعدادات الإشعارات');
      }
    }
  }

  // ====================================================
  // COPY LOCAL DATA TO SUPABASE
  // ====================================================

  Future<void> _syncLocalDataToCloud() async {
    if (_isMigrating) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          title: const Text('نسخ بيانات الرحلات إلى السحابة'),
          content: const Text(
            'سيتم نسخ الرحلات والبيانات التابعة لها من هذا الهاتف إلى حسابك في Supabase. '
            'لن يتم حذف أو تعديل أي بيانات محلية. تأكد من تسجيل الدخول بالحساب الصحيح.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('بدء النسخ'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isMigrating = true);

    try {
      final report = await CloudMigrationService.instance
          .syncLocalDatabaseToCloud();

      if (!mounted) return;

      const arabicNames = <String, String>{
        'trips': 'الرحلات',
        'participants': 'المشاركون',
        'destinations': 'الوجهات',
        'activities': 'الأنشطة والجدول',
        'expenses': 'المصروفات',
      };

      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: Colors.white,
            title: const Text('نتيجة نسخ البيانات'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('تم نسخ ${report.totalMigrated} سجل إلى حسابك السحابي.'),
                  const SizedBox(height: 14),
                  ...report.migratedCounts.entries.map((entry) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(arabicNames[entry.key] ?? entry.key),
                          ),
                          Text(
                            entry.value.toString(),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    );
                  }),
                  if (report.missingTables.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'جداول محلية غير موجودة:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      report.missingTables
                          .map((name) => arabicNames[name] ?? name)
                          .join('، '),
                    ),
                  ],
                  if (report.skippedOrphanRows.values.any(
                    (count) => count > 0,
                  )) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'سجلات تم تجاوزها لعدم ارتباطها برحلة منقولة:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    ...report.skippedOrphanRows.entries
                        .where((entry) => entry.value > 0)
                        .map(
                          (entry) => Text(
                            '${arabicNames[entry.key] ?? entry.key}: ${entry.value}',
                          ),
                        ),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    'تبقى جميع البيانات الأصلية محفوظة على الهاتف.',
                    style: TextStyle(color: Colors.green),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('حسنًا'),
              ),
            ],
          );
        },
      );
    } catch (error, stackTrace) {
      debugPrint('MASARI CLOUD MIGRATION ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        _showMessage(
          'تعذر إكمال النسخ. بيانات الهاتف لم تتغير؛ يمكنك المحاولة مرة أخرى.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isMigrating = false);
      }
    }
  }

  // ====================================================
  // LOGOUT
  // ====================================================

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('تسجيل الخروج'),
          content: const Text('هل أنت متأكد أنك تريد تسجيل الخروج؟'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(
                'تسجيل الخروج',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      await AuthRepository.instance.logout();

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    } catch (error) {
      debugPrint('LOGOUT ERROR: $error');

      if (mounted) {
        _showMessage('تعذر تسجيل الخروج');
      }
    }
  }

  // ====================================================
  // SHOW MESSAGE
  // ====================================================

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  // ====================================================
  // DEFAULT AVATAR
  // ====================================================

  Widget _buildDefaultAvatar() {
    return const ColoredBox(
      color: AppColors.lightTeal,
      child: Icon(Icons.person, size: 65, color: AppColors.primary),
    );
  }

  // ====================================================
  // PROFILE AVATAR
  // ====================================================

  Widget _buildAvatar() {
    return Stack(
      children: [
        Container(
          width: 116,
          height: 116,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.lightTeal,
            border: Border.all(color: Colors.white, width: 4),
          ),
          child: ClipOval(
            child: _imagePath != null
                ? Image.file(
                    File(_imagePath!),
                    fit: BoxFit.cover,
                    errorBuilder: (_, error, stackTrace) {
                      return _buildDefaultAvatar();
                    },
                  )
                : _buildDefaultAvatar(),
          ),
        ),

        Positioned(
          bottom: 0,
          right: 0,
          child: InkWell(
            onTap: _isPickingImage ? null : _showPhotoOptions,
            borderRadius: BorderRadius.circular(30),
            child: Container(
              width: 37,
              height: 37,
              decoration: BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
              ),
              child: _isPickingImage
                  ? const Padding(
                      padding: EdgeInsets.all(8),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.camera_alt, color: Colors.white, size: 18),
            ),
          ),
        ),
      ],
    );
  }

  // ====================================================
  // PROFILE INFORMATION
  // ====================================================

  Widget _buildProfileInformation() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          _buildAvatar(),

          const SizedBox(height: 15),

          Text(
            _name,
            style: const TextStyle(
              color: AppColors.dark,
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 7),

          Text(
            _email.isEmpty ? 'لم تتم إضافة بريد إلكتروني' : _email,
            textDirection: TextDirection.ltr,
            style: const TextStyle(color: AppColors.grey, fontSize: 13),
          ),

          const SizedBox(height: 18),

          OutlinedButton.icon(
            onPressed: _editProfile,
            icon: const Icon(Icons.edit_outlined),
            label: const Text('تعديل الملف الشخصي'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primary),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ====================================================
  // SETTINGS ITEM
  // ====================================================

  Widget _buildOption({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    Color? iconColor,
    Color? titleColor,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: onTap,
          leading: Icon(icon, color: iconColor ?? AppColors.primary),
          title: Text(
            title,
            style: TextStyle(
              color: titleColor ?? AppColors.dark,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          trailing: const Icon(
            Icons.arrow_forward_ios,
            color: AppColors.grey,
            size: 15,
          ),
        ),
      ),
    );
  }

  // ====================================================
  // BUILD
  // ====================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'الملف الشخصي',
                      style: TextStyle(
                        color: AppColors.dark,
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 20),

                    _buildProfileInformation(),

                    const SizedBox(height: 25),

                    const Text(
                      'إعدادات الحساب',
                      style: TextStyle(
                        color: AppColors.dark,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 13),

                    _buildOption(
                      icon: Icons.camera_alt_outlined,
                      title: 'تغيير الصورة الشخصية',
                      onTap: _showPhotoOptions,
                    ),

                    _buildOption(
                      icon: Icons.person_outline,
                      title: 'تعديل بيانات الحساب',
                      onTap: _editProfile,
                    ),

                    _buildOption(
                      icon: Icons.notifications_active_outlined,
                      title: 'إعدادات الإشعارات',
                      onTap: _showNotificationSettings,
                    ),

                    _buildOption(
                      icon: Icons.cloud_upload_outlined,
                      title: _isMigrating
                          ? 'جارٍ نسخ البيانات إلى السحابة...'
                          : 'نسخ بيانات الرحلات إلى السحابة',
                      onTap: _syncLocalDataToCloud,
                    ),

                    _buildOption(
                      icon: Icons.lock_outline,
                      title: 'تغيير كلمة المرور',
                      onTap: _changePassword,
                    ),

                    _buildOption(
                      icon: Icons.logout_rounded,
                      title: 'تسجيل الخروج',
                      onTap: _logout,
                      iconColor: Colors.red,
                      titleColor: Colors.red,
                    ),

                    const SizedBox(height: 15),

                    Center(
                      child: Text(
                        'مساري - خطط رحلتك واستمتع بها',
                        style: TextStyle(color: AppColors.grey, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

// ======================================================
// EDIT PROFILE DIALOG
// ======================================================

class _EditProfileDialog extends StatefulWidget {
  final String initialName;
  final String initialEmail;

  const _EditProfileDialog({
    required this.initialName,
    required this.initialEmail,
  });

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final _formKey = GlobalKey<FormState>();

  String _name = '';
  String _email = '';

  @override
  void initState() {
    super.initState();

    _name = widget.initialName;
    _email = widget.initialEmail;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'تعديل الملف الشخصي',
        style: TextStyle(color: AppColors.dark, fontWeight: FontWeight.bold),
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: widget.initialName,
                textDirection: TextDirection.rtl,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'الاسم',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'أدخل الاسم';
                  }

                  return null;
                },
                onSaved: (value) {
                  _name = value!.trim();
                },
              ),

              const SizedBox(height: 15),

              TextFormField(
                initialValue: widget.initialEmail,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(
                  labelText: 'البريد الإلكتروني',
                  prefixIcon: Icon(Icons.email_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final email = value?.trim() ?? '';

                  if (email.isEmpty) {
                    return 'أدخل البريد الإلكتروني';
                  }

                  if (!RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(email)) {
                    return 'أدخل بريدًا إلكترونيًا صحيحًا';
                  }

                  return null;
                },
                onSaved: (value) {
                  _email = value!.trim();
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
          },
          child: const Text('إلغاء', style: TextStyle(color: AppColors.grey)),
        ),

        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;

            _formKey.currentState!.save();

            Navigator.pop(context, {'name': _name, 'email': _email});
          },
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}

// ======================================================
// CHANGE PASSWORD DIALOG
// ======================================================

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();

  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _hideCurrent = true;
  bool _hideNew = true;
  bool _hideConfirm = true;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Widget _passwordField({
    required String label,
    required TextEditingController controller,
    required bool obscure,
    required VoidCallback toggle,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      textDirection: TextDirection.rtl,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          onPressed: toggle,
          icon: Icon(obscure ? Icons.visibility_off : Icons.visibility),
        ),
        border: const OutlineInputBorder(),
      ),
      validator: validator,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'تغيير كلمة المرور',
        style: TextStyle(color: AppColors.dark, fontWeight: FontWeight.bold),
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _passwordField(
                label: 'كلمة المرور الحالية',
                controller: _currentController,
                obscure: _hideCurrent,
                toggle: () {
                  setState(() => _hideCurrent = !_hideCurrent);
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'أدخل كلمة المرور الحالية';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 15),
              _passwordField(
                label: 'كلمة المرور الجديدة',
                controller: _newController,
                obscure: _hideNew,
                toggle: () {
                  setState(() => _hideNew = !_hideNew);
                },
                validator: (value) {
                  if (value == null || value.length < 8) {
                    return 'يجب أن تكون 8 أحرف على الأقل';
                  }
                  if (value == _currentController.text) {
                    return 'اختر كلمة مرور مختلفة عن الحالية';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 15),
              _passwordField(
                label: 'تأكيد كلمة المرور الجديدة',
                controller: _confirmController,
                obscure: _hideConfirm,
                toggle: () {
                  setState(() => _hideConfirm = !_hideConfirm);
                },
                validator: (value) {
                  if (value != _newController.text) {
                    return 'كلمتا المرور غير متطابقتين';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء', style: TextStyle(color: AppColors.grey)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;

            Navigator.pop(context, {
              'current': _currentController.text,
              'new': _newController.text,
            });
          },
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}
