import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/section_title.dart';
import '../../data/models/trip_model.dart';

class CreateTripScreen extends StatefulWidget {
  const CreateTripScreen({super.key});

  @override
  State<CreateTripScreen> createState() => _CreateTripScreenState();
}

class _CreateTripScreenState extends State<CreateTripScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _destinationController = TextEditingController();
  final _budgetController = TextEditingController();
  final _notesController = TextEditingController();

  DateTime? _startDate;
  DateTime? _endDate;

  int _participants = 2;

  @override
  void dispose() {
    _nameController.dispose();
    _destinationController.dispose();
    _budgetController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  InputDecoration _decoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: AppColors.primary),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.all(17),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );
  }

  Future<void> _selectDate(bool isStart) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final selected = await showDatePicker(
      context: context,
      initialDate: isStart
          ? (_startDate ?? today)
          : (_endDate ?? _startDate ?? today),
      firstDate: isStart ? today : (_startDate ?? today),
      lastDate: DateTime(2035, 12, 31),
      helpText: isStart ? 'اختر تاريخ بداية الرحلة' : 'اختر تاريخ نهاية الرحلة',
      cancelText: 'إلغاء',
      confirmText: 'تأكيد',
    );

    if (selected == null) return;

    setState(() {
      if (isStart) {
        _startDate = selected;

        if (_endDate != null && _endDate!.isBefore(selected)) {
          _endDate = null;
        }
      } else {
        _endDate = selected;
      }
    });
  }

  Widget _dateCard({
    required String title,
    required DateTime? date,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_month,
                    color: AppColors.primary,
                    size: 19,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      DateFormatter.format(date),
                      style: const TextStyle(
                        color: AppColors.dark,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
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

  void _createTrip() {
    if (!_formKey.currentState!.validate()) return;

    if (_startDate == null || _endDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى اختيار تاريخ بداية ونهاية الرحلة')),
      );
      return;
    }

    if (_endDate!.isBefore(_startDate!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تاريخ النهاية يجب أن يكون بعد البداية')),
      );
      return;
    }

    final budgetText = _budgetController.text.trim();
    double? budget;

    if (budgetText.isNotEmpty) {
      budget = double.tryParse(budgetText);

      if (budget == null || budget < 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('يرجى إدخال ميزانية صحيحة')),
        );
        return;
      }
    }

    final trip = Trip(
      name: _nameController.text.trim(),
      destination: _destinationController.text.trim(),
      startDate: _startDate!,
      endDate: _endDate!,
      budget: budget,
      participants: _participants,
      notes: _notesController.text.trim(),
    );

    Navigator.pop(context, trip);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(title: const Text('إنشاء رحلة جديدة')),

      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.flight_takeoff, color: Colors.white, size: 35),
                    SizedBox(height: 12),
                    Text(
                      'خطط لمغامرتك القادمة!',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'أدخل تفاصيل رحلتك وابدأ التخطيط مع أصدقائك.',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              ),

              SectionTitle(
                title: 'معلومات الرحلة',
                icon: Icons.luggage_outlined,
              ),

              TextFormField(
                controller: _nameController,
                decoration: _decoration(
                  'مثلاً: رحلة الصيف',
                  Icons.edit_location_alt_outlined,
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'يرجى إدخال اسم الرحلة';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 14),

              TextFormField(
                controller: _destinationController,
                decoration: _decoration(
                  'إلى أين تريد الذهاب؟',
                  Icons.location_on_outlined,
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'يرجى إدخال وجهة الرحلة';
                  }
                  return null;
                },
              ),

              SectionTitle(
                title: 'موعد الرحلة',
                icon: Icons.calendar_month_outlined,
              ),

              Row(
                children: [
                  _dateCard(
                    title: 'تاريخ البداية',
                    date: _startDate,
                    onTap: () => _selectDate(true),
                  ),
                  const SizedBox(width: 12),
                  _dateCard(
                    title: 'تاريخ النهاية',
                    date: _endDate,
                    onTap: () => _selectDate(false),
                  ),
                ],
              ),

              SectionTitle(
                title: 'الميزانية المتوقعة',
                icon: Icons.account_balance_wallet_outlined,
              ),

              TextFormField(
                controller: _budgetController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: _decoration(
                  'أدخل الميزانية (اختياري)',
                  Icons.payments_outlined,
                ).copyWith(suffixText: 'المبلغ'),
              ),

              SectionTitle(title: 'المشاركون', icon: Icons.groups_outlined),

              Container(
                padding: const EdgeInsets.all(17),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'عدد المشاركين',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppColors.dark,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'حدد عدد الأشخاص في الرحلة',
                          style: TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        IconButton(
                          onPressed: () {
                            if (_participants > 1) {
                              setState(() => _participants--);
                            }
                          },
                          icon: const Icon(
                            Icons.remove_circle_outline,
                            color: AppColors.primary,
                          ),
                        ),
                        Text(
                          '$_participants',
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: AppColors.dark,
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            if (_participants < 30) {
                              setState(() => _participants++);
                            }
                          },
                          icon: const Icon(
                            Icons.add_circle_outline,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              SectionTitle(title: 'ملاحظات إضافية', icon: Icons.notes_outlined),

              TextFormField(
                controller: _notesController,
                maxLines: 4,
                decoration: _decoration(
                  'اكتب أي تفاصيل أو ملاحظات عن الرحلة...',
                  Icons.description_outlined,
                ),
              ),

              const SizedBox(height: 28),

              PrimaryButton(
                title: 'إنشاء الرحلة',
                icon: Icons.add,
                onPressed: _createTrip,
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
