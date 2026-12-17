import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_colors.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const String _tripUpdatesKey = 'masari_notify_trip_updates';
  static const String _itineraryKey = 'masari_notify_itinerary';
  static const String _generalKey = 'masari_notify_general';

  bool _tripUpdates = true;
  bool _itineraryReminders = true;
  bool _generalNotifications = true;
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      if (!mounted) return;

      setState(() {
        _tripUpdates = prefs.getBool(_tripUpdatesKey) ?? true;
        _itineraryReminders = prefs.getBool(_itineraryKey) ?? true;
        _generalNotifications = prefs.getBool(_generalKey) ?? true;
        _isLoading = false;
        _hasError = false;
      });
    } catch (error, stackTrace) {
      debugPrint('NOTIFICATIONS PREFERENCES LOAD ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _hasError = true;
      });
    }
  }

  Future<void> _savePreference({
    required String key,
    required bool value,
    required void Function() updateValue,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, value);

      if (!mounted) return;
      setState(updateValue);
    } catch (error) {
      debugPrint('NOTIFICATION PREFERENCE SAVE ERROR: $error');
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('تعذر حفظ إعداد الإشعار. حاول مرة أخرى.'),
          ),
        );
    }
  }

  Widget _buildPreferenceTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.border),
      ),
      child: SwitchListTile(
        value: value,
        onChanged: onChanged,
        activeThumbColor: AppColors.primary,
        secondary: Icon(icon, color: AppColors.primary),
        title: Text(
          title,
          style: const TextStyle(
            color: AppColors.dark,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(color: AppColors.grey, fontSize: 12),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 30),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.notifications_none_rounded,
            size: 58,
            color: AppColors.primary,
          ),
          SizedBox(height: 12),
          Text(
            'لا توجد إشعارات حاليًا',
            style: TextStyle(
              color: AppColors.dark,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 7),
          Text(
            'ستظهر هنا التنبيهات والتحديثات عندما يضيف التطبيق إشعارات جديدة.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.grey, fontSize: 13, height: 1.6),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('الإشعارات'),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: AppColors.dark,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _hasError
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('تعذر تحميل إعدادات الإشعارات'),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: _loadPreferences,
                    child: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(18),
              children: [
                const Text(
                  'صندوق الإشعارات',
                  style: TextStyle(
                    color: AppColors.dark,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 13),
                _buildEmptyState(),
                const SizedBox(height: 25),
                const Text(
                  'تفضيلات الإشعارات',
                  style: TextStyle(
                    color: AppColors.dark,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                _buildPreferenceTile(
                  icon: Icons.luggage_outlined,
                  title: 'تحديثات الرحلات',
                  subtitle: 'التنبيهات المتعلقة برحلاتك',
                  value: _tripUpdates,
                  onChanged: (value) => _savePreference(
                    key: _tripUpdatesKey,
                    value: value,
                    updateValue: () => _tripUpdates = value,
                  ),
                ),
                _buildPreferenceTile(
                  icon: Icons.calendar_month_outlined,
                  title: 'تذكيرات الجدول',
                  subtitle: 'التذكير بالأنشطة والمواعيد',
                  value: _itineraryReminders,
                  onChanged: (value) => _savePreference(
                    key: _itineraryKey,
                    value: value,
                    updateValue: () => _itineraryReminders = value,
                  ),
                ),
                _buildPreferenceTile(
                  icon: Icons.notifications_active_outlined,
                  title: 'الإشعارات العامة',
                  subtitle: 'التنبيهات العامة للتطبيق',
                  value: _generalNotifications,
                  onChanged: (value) => _savePreference(
                    key: _generalKey,
                    value: value,
                    updateValue: () => _generalNotifications = value,
                  ),
                ),
              ],
            ),
    );
  }
}
