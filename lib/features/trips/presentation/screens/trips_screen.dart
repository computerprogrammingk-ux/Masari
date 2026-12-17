import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';

import '../../data/models/trip_model.dart';
import '../../data/repositories/trip_repository.dart';

import '../widgets/trip_card.dart';

import 'create_trip_screen.dart';
import 'trip_details_screen.dart';

// =====================================================
// TRIPS SCREEN
// =====================================================

class TripsScreen extends StatefulWidget {
  const TripsScreen({super.key});

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  final TripRepository _repository = TripRepository.instance;

  // =====================================================
  // SHOW MESSAGE
  // =====================================================

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  // =====================================================
  // CREATE NEW TRIP
  // =====================================================

  Future<void> _createTrip() async {
    final Trip? newTrip = await Navigator.push<Trip>(
      context,
      MaterialPageRoute(builder: (_) => const CreateTripScreen()),
    );

    if (!mounted || newTrip == null) return;

    _repository.addTrip(newTrip);

    _showMessage('تمت إضافة الرحلة بنجاح');
  }

  // =====================================================
  // OPEN TRIP DETAILS
  // =====================================================

  void _openTripDetails(Trip trip) {
    debugPrint('MASARI: OPENING DETAILS: ${trip.name}');

    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => TripDetailsScreen(trip: trip)),
    );
  }

  // =====================================================
  // EDIT TRIP DETAILS
  // =====================================================

  Future<void> _editTrip(Trip trip) async {
    final updatedTrip = await showDialog<Trip>(
      context: context,
      builder: (_) => _EditTripDialog(trip: trip),
    );

    if (!mounted || updatedTrip == null) return;

    final success = await _repository.updateTrip(updatedTrip);

    if (!mounted) return;

    _showMessage(
      success ? 'تم تعديل بيانات الرحلة بنجاح' : 'تعذر تعديل بيانات الرحلة',
    );
  }

  // =====================================================
  // DELETE TRIP
  // =====================================================

  Future<void> _deleteTrip(Trip trip) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'حذف الرحلة',
            style: TextStyle(
              color: AppColors.dark,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            'هل أنت متأكد من حذف "${trip.name}"؟\n\n'
            'سيتم حذف الرحلة ومصروفاتها ومشاركيها وأنشطتها ووجهاتها المرتبطة بها. '
            'لا يمكن التراجع عن هذا الإجراء.',
            textAlign: TextAlign.right,
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text(
                'إلغاء',
                style: TextStyle(color: AppColors.grey),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('حذف الرحلة'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final success = await _repository.deleteTrip(trip);

    if (!mounted) return;

    _showMessage(
      success
          ? 'تم حذف الرحلة وبياناتها المرتبطة بنجاح'
          : 'تعذر حذف الرحلة. لم يتم تأكيد الحذف',
    );
  }

  // =====================================================
  // TRIP OPTIONS
  // =====================================================

  Widget _buildTripOptions(Trip trip) {
    return PopupMenuButton<String>(
      tooltip: 'خيارات الرحلة',
      icon: const Icon(Icons.more_vert, color: AppColors.grey),
      onSelected: (value) {
        if (value == 'edit') {
          _editTrip(trip);
        } else if (value == 'delete') {
          _deleteTrip(trip);
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem<String>(
          value: 'edit',
          child: Row(
            children: [
              Icon(Icons.edit_outlined, color: AppColors.primary, size: 21),
              SizedBox(width: 10),
              Text('تعديل بيانات الرحلة'),
            ],
          ),
        ),
        const PopupMenuItem<String>(
          value: 'delete',
          child: Row(
            children: [
              Icon(Icons.delete_outline, color: Colors.red, size: 21),
              SizedBox(width: 10),
              Text('حذف الرحلة', style: TextStyle(color: Colors.red)),
            ],
          ),
        ),
      ],
    );
  }

  // =====================================================
  // EMPTY TRIPS VIEW
  // =====================================================

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.luggage_outlined,
              color: AppColors.primary,
              size: 80,
            ),

            const SizedBox(height: 18),

            const Text(
              'لا توجد رحلات حتى الآن',
              style: TextStyle(
                color: AppColors.dark,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),

            const SizedBox(height: 9),

            const Text(
              'ابدأ بإنشاء رحلتك الأولى واستمتع بالتخطيط.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.grey, fontSize: 13),
            ),

            const SizedBox(height: 25),

            ElevatedButton.icon(
              onPressed: _createTrip,
              icon: const Icon(Icons.add),
              label: const Text('إنشاء رحلة جديدة'),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================================
  // TRIPS LIST
  // =====================================================

  Widget _buildTripsList(List<Trip> trips) {
    return ListView.separated(
      padding: const EdgeInsets.all(18),
      itemCount: trips.length,
      separatorBuilder: (context, index) {
        return const SizedBox(height: 14);
      },
      itemBuilder: (context, index) {
        final Trip trip = trips[index];

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: TripCard(
                trip: trip,
                onTap: () {
                  debugPrint('MASARI: TRIP CARD PRESSED: ${trip.name}');

                  _openTripDetails(trip);
                },
              ),
            ),

            const SizedBox(width: 2),

            _buildTripOptions(trip),
          ],
        );
      },
    );
  }

  // =====================================================
  // MAIN SCREEN
  // =====================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'رحلاتي',
          style: TextStyle(
            color: AppColors.dark,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _createTrip,
            tooltip: 'إنشاء رحلة جديدة',
            icon: const Icon(
              Icons.add_circle_outline,
              color: AppColors.primary,
              size: 27,
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),

      body: AnimatedBuilder(
        animation: _repository,
        builder: (context, child) {
          final List<Trip> trips = _repository.trips;

          if (trips.isEmpty) {
            return _buildEmptyState();
          }

          return _buildTripsList(trips);
        },
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createTrip,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text(
          'رحلة جديدة',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

// =====================================================
// EDIT TRIP DETAILS DIALOG
// =====================================================

class _EditTripDialog extends StatefulWidget {
  final Trip trip;

  const _EditTripDialog({required this.trip});

  @override
  State<_EditTripDialog> createState() => _EditTripDialogState();
}

class _EditTripDialogState extends State<_EditTripDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _destinationController;
  late final TextEditingController _participantsController;
  late final TextEditingController _budgetController;
  late final TextEditingController _notesController;

  late DateTime _startDate;
  late DateTime _endDate;

  @override
  void initState() {
    super.initState();

    final trip = widget.trip;

    _nameController = TextEditingController(text: trip.name);
    _destinationController = TextEditingController(text: trip.destination);
    _participantsController = TextEditingController(
      text: trip.participants.toString(),
    );
    _budgetController = TextEditingController(
      text: trip.budget?.toString() ?? '',
    );
    _notesController = TextEditingController(text: trip.notes);

    _startDate = trip.startDate;
    _endDate = trip.endDate;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _destinationController.dispose();
    _participantsController.dispose();
    _budgetController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'اختر تاريخ بداية الرحلة',
      cancelText: 'إلغاء',
      confirmText: 'اختيار',
    );

    if (picked == null || !mounted) return;

    setState(() {
      _startDate = picked;
      if (_endDate.isBefore(_startDate)) {
        _endDate = _startDate;
      }
    });
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate.isBefore(_startDate) ? _startDate : _endDate,
      firstDate: _startDate,
      lastDate: DateTime(2100),
      helpText: 'اختر تاريخ نهاية الرحلة',
      cancelText: 'إلغاء',
      confirmText: 'اختيار',
    );

    if (picked == null || !mounted) return;

    setState(() => _endDate = picked);
  }

  Widget _dateField({
    required String label,
    required DateTime date,
    required VoidCallback onPressed,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.dark,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 7),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: onPressed,
            icon: const Icon(Icons.calendar_month_outlined, size: 18),
            label: Text(_formatDate(date)),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: BorderSide(color: AppColors.border),
              padding: const EdgeInsets.symmetric(vertical: 13),
            ),
          ),
        ),
      ],
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    if (_endDate.isBefore(_startDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تاريخ نهاية الرحلة يجب ألا يسبق تاريخ بدايتها'),
        ),
      );
      return;
    }

    final budgetText = _budgetController.text.trim();
    final budget = budgetText.isEmpty ? null : double.parse(budgetText);

    final updatedTrip = Trip(
      // Keep the exact same identifier so the existing cloud row is updated.
      persistentId: widget.trip.id,
      name: _nameController.text.trim(),
      destination: _destinationController.text.trim(),
      startDate: _startDate,
      endDate: _endDate,
      budget: budget,
      participants: int.parse(_participantsController.text.trim()),
      notes: _notesController.text.trim(),
    );

    Navigator.pop(context, updatedTrip);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text(
        'تعديل بيانات الرحلة',
        textAlign: TextAlign.right,
        style: TextStyle(color: AppColors.dark, fontWeight: FontWeight.bold),
      ),
      content: SizedBox(
        width: 420,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.58,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: _nameController,
                    textDirection: TextDirection.rtl,
                    maxLength: 50,
                    decoration: const InputDecoration(
                      labelText: 'اسم الرحلة',
                      prefixIcon: Icon(Icons.luggage_outlined),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'أدخل اسم الرحلة';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _destinationController,
                    textDirection: TextDirection.rtl,
                    decoration: const InputDecoration(
                      labelText: 'الوجهة',
                      prefixIcon: Icon(Icons.location_on_outlined),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'أدخل وجهة الرحلة';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  _dateField(
                    label: 'تاريخ البداية',
                    date: _startDate,
                    onPressed: _pickStartDate,
                  ),
                  const SizedBox(height: 12),
                  _dateField(
                    label: 'تاريخ النهاية',
                    date: _endDate,
                    onPressed: _pickEndDate,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _budgetController,
                    textDirection: TextDirection.ltr,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'الميزانية (اتركها فارغة عند عدم تحديدها)',
                      prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final text = value?.trim() ?? '';
                      if (text.isEmpty) return null;
                      final amount = double.tryParse(text);
                      if (amount == null || amount < 0) {
                        return 'أدخل ميزانية صحيحة';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _participantsController,
                    textDirection: TextDirection.ltr,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'عدد المشاركين',
                      prefixIcon: Icon(Icons.groups_outlined),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final count = int.tryParse(value?.trim() ?? '');
                      if (count == null || count < 1) {
                        return 'أدخل عددًا صحيحًا لا يقل عن 1';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _notesController,
                    textDirection: TextDirection.rtl,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'ملاحظات الرحلة',
                      prefixIcon: Icon(Icons.notes_outlined),
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء', style: TextStyle(color: AppColors.grey)),
        ),
        ElevatedButton(
          onPressed: _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          child: const Text('حفظ التعديلات'),
        ),
      ],
    );
  }
}
