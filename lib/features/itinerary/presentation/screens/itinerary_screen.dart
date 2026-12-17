import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';

import '../../data/models/activity_model.dart';
import '../../data/repositories/itinerary_repository.dart';

import '../widgets/activity_card.dart';

// ======================================================
// ITINERARY SCREEN
// ======================================================

class ItineraryScreen extends StatefulWidget {
  final String tripId;
  final String tripName;
  final DateTime startDate;
  final DateTime endDate;

  const ItineraryScreen({
    super.key,
    required this.tripId,
    required this.tripName,
    required this.startDate,
    required this.endDate,
  });

  @override
  State<ItineraryScreen> createState() => _ItineraryScreenState();
}

class _ItineraryScreenState extends State<ItineraryScreen> {
  final ItineraryRepository _repository = ItineraryRepository.instance;

  int _selectedDay = 1;
  bool _isLoading = true;
  bool _loadError = false;

  // ====================================================
  // LOAD ACTIVITIES WHEN SCREEN OPENS
  // ====================================================

  @override
  void initState() {
    super.initState();
    _initializeActivities();
  }

  Future<void> _initializeActivities() async {
    try {
      await _repository.loadActivities(widget.tripId);

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _loadError = false;
      });
    } catch (error, stackTrace) {
      debugPrint('ITINERARY SCREEN LOAD ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _loadError = true;
      });
    }
  }

  // ====================================================
  // RETRY LOADING
  // ====================================================

  void _retryLoading() {
    setState(() {
      _isLoading = true;
      _loadError = false;
    });

    _initializeActivities();
  }

  // ====================================================
  // NUMBER OF TRIP DAYS
  // ====================================================

  int get _dayCount {
    final days = widget.endDate.difference(widget.startDate).inDays + 1;

    return days < 1 ? 1 : days;
  }

  // ====================================================
  // ADD / EDIT ACTIVITY
  // ====================================================

  Future<void> _showActivityDialog({ActivityModel? activity}) async {
    if (_isLoading || _loadError) return;

    final result = await showDialog<_ActivityFormData>(
      context: context,
      builder: (_) {
        return _ActivityFormDialog(
          initialDay: _selectedDay,
          dayCount: _dayCount,
          activity: activity,
        );
      },
    );

    if (!mounted || result == null) return;

    try {
      if (activity == null) {
        _repository.addActivity(
          tripId: widget.tripId,
          dayNumber: result.dayNumber,
          title: result.title,
          location: result.location,
          startTime: result.startTime,
          description: result.description,
        );

        setState(() {
          _selectedDay = result.dayNumber;
        });

        _showMessage('تمت إضافة النشاط بنجاح');
      } else {
        final success = _repository.updateActivity(
          tripId: widget.tripId,
          activityId: activity.id,
          dayNumber: result.dayNumber,
          title: result.title,
          location: result.location,
          startTime: result.startTime,
          description: result.description,
        );

        if (success) {
          setState(() {
            _selectedDay = result.dayNumber;
          });

          _showMessage('تم تعديل النشاط بنجاح');
        }
      }
    } on ArgumentError catch (error) {
      _showMessage(error.message.toString());
    }
  }

  // ====================================================
  // DELETE ACTIVITY
  // ====================================================

  Future<void> _deleteActivity(ActivityModel activity) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('حذف النشاط'),
          content: Text('هل تريد حذف النشاط "${activity.title}"؟'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('حذف', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final success = _repository.deleteActivity(
      tripId: widget.tripId,
      activityId: activity.id,
    );

    if (success) {
      _showMessage('تم حذف النشاط بنجاح');
    }
  }

  // ====================================================
  // TOGGLE COMPLETION
  // ====================================================

  void _toggleCompletion(ActivityModel activity) {
    _repository.toggleActivityCompletion(
      tripId: widget.tripId,
      activityId: activity.id,
    );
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
  // TRIP HEADER
  // ====================================================

  Widget _buildTripHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.calendar_month, color: Colors.white, size: 35),

          const SizedBox(height: 13),

          const Text(
            'خطط لكل يوم من رحلتك',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),

          const SizedBox(height: 5),

          Text(
            widget.tripName,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 10),

          Row(
            children: [
              const Icon(Icons.event, color: Colors.white70, size: 17),

              const SizedBox(width: 7),

              Expanded(
                child: Text(
                  '${DateFormatter.format(widget.startDate)} - '
                  '${DateFormatter.format(widget.endDate)}',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ====================================================
  // STATISTICS
  // ====================================================

  Widget _buildStatistics() {
    return AnimatedBuilder(
      animation: _repository,
      builder: (context, child) {
        final total = _repository.getActivityCount(widget.tripId);

        final completed = _repository.getCompletedCount(widget.tripId);

        final pending = _repository.getPendingCount(widget.tripId);

        return Row(
          children: [
            _buildStatItem(
              title: 'الأنشطة',
              count: total,
              icon: Icons.event_note,
              color: AppColors.primary,
            ),

            const SizedBox(width: 10),

            _buildStatItem(
              title: 'مكتملة',
              count: completed,
              icon: Icons.check_circle_outline,
              color: Colors.green,
            ),

            const SizedBox(width: 10),

            _buildStatItem(
              title: 'متبقية',
              count: pending,
              icon: Icons.schedule,
              color: Colors.orange,
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatItem({
    required String title,
    required int count,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 23),

            const SizedBox(height: 7),

            Text(
              '$count',
              style: const TextStyle(
                color: AppColors.dark,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),

            const SizedBox(height: 4),

            Text(
              title,
              style: const TextStyle(color: AppColors.grey, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  // ====================================================
  // DAY SELECTOR
  // ====================================================

  Widget _buildDaySelector() {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _dayCount,
        separatorBuilder: (_, index) {
          return const SizedBox(width: 8);
        },
        itemBuilder: (context, index) {
          final day = index + 1;
          final selected = _selectedDay == day;

          return ChoiceChip(
            selected: selected,
            label: Text('اليوم $day'),
            selectedColor: AppColors.primary,
            backgroundColor: Colors.white,
            labelStyle: TextStyle(
              color: selected ? Colors.white : AppColors.dark,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
            side: BorderSide(
              color: selected ? AppColors.primary : AppColors.border,
            ),
            onSelected: (value) {
              if (!value) return;

              setState(() {
                _selectedDay = day;
              });
            },
          );
        },
      ),
    );
  }

  // ====================================================
  // SELECTED DAY INFORMATION
  // ====================================================

  Widget _buildSelectedDayHeader() {
    final date = widget.startDate.add(Duration(days: _selectedDay - 1));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'أنشطة اليوم $_selectedDay',
          style: const TextStyle(
            color: AppColors.dark,
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          DateFormatter.format(date),
          style: const TextStyle(color: AppColors.grey, fontSize: 12),
        ),
      ],
    );
  }
  // ====================================================
  // EMPTY DAY
  // ====================================================

  Widget _buildEmptyDay() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 35, horizontal: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.event_available_outlined,
              color: AppColors.primary,
              size: 65,
            ),

            const SizedBox(height: 13),

            const Text(
              'لا توجد أنشطة لهذا اليوم',
              style: TextStyle(
                color: AppColors.dark,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),

            const SizedBox(height: 7),

            const Text(
              'أضف نشاطك الأول وابدأ بتنظيم يومك.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.grey, fontSize: 12),
            ),

            const SizedBox(height: 15),

            ElevatedButton.icon(
              onPressed: () => _showActivityDialog(),
              icon: const Icon(Icons.add),
              label: const Text('إضافة نشاط'),
            ),
          ],
        ),
      ),
    );
  }

  // ====================================================
  // ACTIVITIES LIST
  // ====================================================

  Widget _buildActivitiesList(List<ActivityModel> activities) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: activities.map((activity) {
        return ActivityCard(
          activity: activity,

          onEdit: () {
            _showActivityDialog(activity: activity);
          },

          onDelete: () {
            _deleteActivity(activity);
          },

          onToggleCompleted: () {
            _toggleCompletion(activity);
          },
        );
      }).toList(),
    );
  }

  // ====================================================
  // ACTIVITIES CONTENT
  // ====================================================

  Widget _buildActivitiesContent() {
    return AnimatedBuilder(
      animation: _repository,
      builder: (context, child) {
        final activities = _repository.getActivitiesByDay(
          tripId: widget.tripId,
          dayNumber: _selectedDay,
        );

        if (activities.isEmpty) {
          return _buildEmptyDay();
        }

        return _buildActivitiesList(activities);
      },
    );
  }

  // ====================================================
  // MAIN SCREEN
  // ====================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(title: const Text('جدول الرحلة')),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isLoading || _loadError
            ? null
            : () => _showActivityDialog(),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('إضافة نشاط'),
      ),

      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadError
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 45),
                  const SizedBox(height: 12),
                  const Text('تعذر تحميل أنشطة الرحلة'),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _retryLoading,
                    icon: const Icon(Icons.refresh),
                    label: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 100),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Trip Header
                  _buildTripHeader(),

                  const SizedBox(height: 16),

                  // Statistics
                  _buildStatistics(),

                  const SizedBox(height: 20),

                  // Day Selection Title
                  const Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'اختر يوم الرحلة',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.dark,
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Days
                  _buildDaySelector(),

                  const SizedBox(height: 17),

                  // Selected Day
                  _buildSelectedDayHeader(),

                  const SizedBox(height: 15),

                  // Activities
                  _buildActivitiesContent(),
                ],
              ),
            ),
    );
  }
}

// ======================================================
// ACTIVITY FORM DATA
// ======================================================

class _ActivityFormData {
  final int dayNumber;
  final String title;
  final String location;
  final String startTime;
  final String description;

  const _ActivityFormData({
    required this.dayNumber,
    required this.title,
    required this.location,
    required this.startTime,
    required this.description,
  });
}

// ======================================================
// ACTIVITY FORM DIALOG
// ======================================================

class _ActivityFormDialog extends StatefulWidget {
  final int initialDay;
  final int dayCount;
  final ActivityModel? activity;

  const _ActivityFormDialog({
    required this.initialDay,
    required this.dayCount,
    this.activity,
  });

  @override
  State<_ActivityFormDialog> createState() => _ActivityFormDialogState();
}

class _ActivityFormDialogState extends State<_ActivityFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleController;
  late final TextEditingController _locationController;
  late final TextEditingController _descriptionController;

  late int _dayNumber;
  late String _startTime;

  // ====================================================
  // INITIALIZATION
  // ====================================================

  @override
  void initState() {
    super.initState();

    _titleController = TextEditingController(
      text: widget.activity?.title ?? '',
    );

    _locationController = TextEditingController(
      text: widget.activity?.location ?? '',
    );

    _descriptionController = TextEditingController(
      text: widget.activity?.description ?? '',
    );

    _dayNumber = (widget.activity?.dayNumber ?? widget.initialDay)
        .clamp(1, widget.dayCount)
        .toInt();

    _startTime = widget.activity?.startTime ?? '09:00';
  }

  // ====================================================
  // DISPOSE CONTROLLERS
  // ====================================================

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _descriptionController.dispose();

    super.dispose();
  }

  // ====================================================
  // SELECT ACTIVITY TIME
  // ====================================================

  Future<void> _selectTime() async {
    final parts = _startTime.split(':');

    final initialTime = TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 9,
      minute: int.tryParse(parts[1]) ?? 0,
    );

    final selected = await showTimePicker(
      context: context,
      initialTime: initialTime,
      helpText: 'اختر وقت النشاط',
      cancelText: 'إلغاء',
      confirmText: 'تأكيد',
    );

    if (selected == null || !mounted) return;

    setState(() {
      _startTime =
          '${selected.hour.toString().padLeft(2, '0')}:'
          '${selected.minute.toString().padLeft(2, '0')}';
    });
  }

  // ====================================================
  // SUBMIT FORM
  // ====================================================

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    Navigator.of(context).pop(
      _ActivityFormData(
        dayNumber: _dayNumber,
        title: _titleController.text.trim(),
        location: _locationController.text.trim(),
        startTime: _startTime,
        description: _descriptionController.text.trim(),
      ),
    );
  }

  // ====================================================
  // FORM UI
  // ====================================================

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.activity != null;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),

      title: Text(
        isEditing ? 'تعديل النشاط' : 'إضافة نشاط جديد',
        style: const TextStyle(
          color: AppColors.dark,
          fontWeight: FontWeight.bold,
        ),
      ),

      content: Form(
        key: _formKey,

        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Day Selection
              DropdownButtonFormField<int>(
                initialValue: _dayNumber,

                decoration: const InputDecoration(
                  labelText: 'يوم الرحلة',
                  prefixIcon: Icon(Icons.calendar_today),
                  border: OutlineInputBorder(),
                ),

                items: List.generate(widget.dayCount, (index) {
                  final day = index + 1;

                  return DropdownMenuItem<int>(
                    value: day,
                    child: Text('اليوم $day'),
                  );
                }),

                onChanged: (value) {
                  if (value == null) return;

                  setState(() {
                    _dayNumber = value;
                  });
                },
              ),

              const SizedBox(height: 14),

              // Activity Title
              TextFormField(
                controller: _titleController,
                textInputAction: TextInputAction.next,

                decoration: const InputDecoration(
                  labelText: 'اسم النشاط',
                  hintText: 'مثلاً: زيارة المتحف',
                  prefixIcon: Icon(Icons.event_note),
                  border: OutlineInputBorder(),
                ),

                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'يرجى إدخال اسم النشاط';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 14),

              // Location
              TextFormField(
                controller: _locationController,
                textInputAction: TextInputAction.next,

                decoration: const InputDecoration(
                  labelText: 'الموقع',
                  hintText: 'مثلاً: المتحف الوطني',
                  prefixIcon: Icon(Icons.location_on_outlined),
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 14),

              // Time
              InkWell(
                onTap: _selectTime,
                borderRadius: BorderRadius.circular(8),

                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'وقت النشاط',
                    prefixIcon: Icon(Icons.access_time),
                    border: OutlineInputBorder(),
                  ),

                  child: Text(
                    _startTime,
                    style: const TextStyle(
                      color: AppColors.dark,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Description
              TextFormField(
                controller: _descriptionController,
                maxLines: 3,

                decoration: const InputDecoration(
                  labelText: 'الوصف',
                  hintText: 'اكتب تفاصيل النشاط...',
                  prefixIcon: Icon(Icons.description_outlined),
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
      ),

      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
          },

          child: const Text('إلغاء', style: TextStyle(color: Colors.grey)),
        ),

        ElevatedButton(
          onPressed: _submit,

          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),

          child: Text(isEditing ? 'حفظ التعديلات' : 'إضافة النشاط'),
        ),
      ],
    );
  }
}
