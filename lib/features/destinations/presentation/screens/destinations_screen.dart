import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/constants/app_colors.dart';

import '../../data/models/destination_model.dart';
import '../../data/repositories/destination_repository.dart';

import '../widgets/destination_card.dart';
import 'destination_map_screen.dart';

// ======================================================
// DESTINATIONS SCREEN
// ======================================================

class DestinationsScreen extends StatefulWidget {
  final String tripId;
  final String tripName;

  const DestinationsScreen({
    super.key,
    required this.tripId,
    required this.tripName,
  });

  @override
  State<DestinationsScreen> createState() => _DestinationsScreenState();
}

class _DestinationsScreenState extends State<DestinationsScreen> {
  final DestinationRepository _repository = DestinationRepository.instance;

  bool _isLoading = true;
  bool _loadError = false;

  // ====================================================
  // INITIALIZE DESTINATIONS
  // ====================================================

  @override
  void initState() {
    super.initState();
    _initializeDestinations();
  }

  Future<void> _initializeDestinations() async {
    try {
      await _repository.loadDestinations(widget.tripId);

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _loadError = false;
      });
    } catch (error, stackTrace) {
      debugPrint('DESTINATIONS SCREEN LOAD ERROR: $error');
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

    _initializeDestinations();
  }

  // ====================================================
  // ADD / EDIT DESTINATION
  // ====================================================

  Future<void> _showDestinationDialog({DestinationModel? destination}) async {
    if (_isLoading || _loadError) return;

    final result = await showDialog<_DestinationFormData>(
      context: context,
      builder: (_) {
        return _DestinationFormDialog(
          tripId: widget.tripId,
          tripName: widget.tripName,
          destination: destination,
        );
      },
    );

    if (!mounted || result == null) return;

    try {
      if (destination == null) {
        _repository.addDestination(
          tripId: widget.tripId,
          name: result.name,
          address: result.address,
          description: result.description,
          latitude: result.latitude,
          longitude: result.longitude,
        );

        _showMessage('تمت إضافة الوجهة بنجاح');
      } else {
        final success = _repository.updateDestination(
          tripId: widget.tripId,
          destinationId: destination.id,
          name: result.name,
          address: result.address,
          description: result.description,
          latitude: result.latitude,
          longitude: result.longitude,
        );

        if (success) {
          _showMessage('تم تعديل الوجهة بنجاح');
        } else {
          _showMessage('تعذر تعديل الوجهة');
        }
      }
    } on ArgumentError catch (error) {
      _showMessage(error.message.toString());
    } on StateError catch (error) {
      _showMessage(error.message);
    }
  }

  // ====================================================
  // EDIT DESTINATION
  // ====================================================

  void _editDestination(DestinationModel destination) {
    _showDestinationDialog(destination: destination);
  }

  // ====================================================
  // OPEN DESTINATIONS MAP
  // ====================================================

  void _openMap() {
    if (_isLoading || _loadError) return;

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DestinationMapScreen(
          tripId: widget.tripId,
          tripName: widget.tripName,
        ),
      ),
    );
  }

  // ====================================================
  // DELETE DESTINATION
  // ====================================================

  Future<void> _deleteDestination(DestinationModel destination) async {
    if (_isLoading || _loadError) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'حذف الوجهة',
            style: TextStyle(
              color: AppColors.dark,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text('هل تريد حذف "${destination.name}" من الرحلة؟'),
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

    final success = _repository.deleteDestination(
      tripId: widget.tripId,
      destinationId: destination.id,
    );

    if (success) {
      _showMessage('تم حذف الوجهة بنجاح');
    } else {
      _showMessage('تعذر حذف الوجهة');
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
  // STATISTICS
  // ====================================================

  Widget _buildStatistics() {
    return AnimatedBuilder(
      animation: _repository,
      builder: (context, child) {
        final count = _repository.getDestinationCount(widget.tripId);

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.lightTeal,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.place_outlined,
                  color: AppColors.primary,
                  size: 28,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'الوجهات المسجلة',
                      style: TextStyle(color: AppColors.grey, fontSize: 12),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '$count وجهات',
                      style: const TextStyle(
                        color: AppColors.dark,
                        fontWeight: FontWeight.bold,
                        fontSize: 19,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.location_on, color: AppColors.primary, size: 27),
            ],
          ),
        );
      },
    );
  }

  // ====================================================
  // EMPTY STATE
  // ====================================================

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.travel_explore_outlined,
              size: 75,
              color: AppColors.primary,
            ),
            const SizedBox(height: 17),
            const Text(
              'لا توجد وجهات سياحية بعد',
              style: TextStyle(
                color: AppColors.dark,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'أضف الأماكن التي ترغب بزيارتها خلال رحلتك.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.grey, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  // ====================================================
  // DESTINATIONS LIST
  // ====================================================

  Widget _buildDestinationsList(List<DestinationModel> destinations) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 90),
      itemCount: destinations.length,
      itemBuilder: (context, index) {
        final destination = destinations[index];

        return DestinationCard(
          destination: destination,
          onEdit: () {
            _editDestination(destination);
          },
          onDelete: () {
            _deleteDestination(destination);
          },
          onOpenMap: _openMap,
        );
      },
    );
  }

  // ====================================================
  // LOADING ERROR
  // ====================================================

  Widget _buildLoadError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 50),
            const SizedBox(height: 12),
            const Text(
              'تعذر تحميل الوجهات السياحية',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.dark,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'تحقق من قاعدة البيانات وحاول مرة أخرى.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.grey, fontSize: 13),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _retryLoading,
              icon: const Icon(Icons.refresh),
              label: const Text('إعادة المحاولة'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ====================================================
  // MAIN SCREEN
  // ====================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(title: const Text('الوجهات السياحية')),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isLoading || _loadError
            ? null
            : () => _showDestinationDialog(),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('إضافة وجهة'),
      ),

      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadError
          ? _buildLoadError()
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 15, 18, 18),
                  child: Column(
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(19),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.explore_outlined,
                              color: Colors.white,
                              size: 34,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'اكتشف أجمل الأماكن!',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 7),
                            Text(
                              widget.tripName,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      _buildStatistics(),
                      const SizedBox(height: 18),
                      const Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'الأماكن التي تريد زيارتها',
                          style: TextStyle(
                            color: AppColors.dark,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: AnimatedBuilder(
                    animation: _repository,
                    builder: (context, child) {
                      final destinations = _repository.getDestinations(
                        widget.tripId,
                      );

                      if (destinations.isEmpty) {
                        return _buildEmptyState();
                      }

                      return _buildDestinationsList(destinations);
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

// ======================================================
// DESTINATION FORM DATA
// ======================================================

class _DestinationFormData {
  final String name;
  final String address;
  final String description;
  final double latitude;
  final double longitude;

  const _DestinationFormData({
    required this.name,
    required this.address,
    required this.description,
    required this.latitude,
    required this.longitude,
  });
}

// ======================================================
// DESTINATION FORM DIALOG
// ======================================================

class _DestinationFormDialog extends StatefulWidget {
  final String tripId;
  final String tripName;
  final DestinationModel? destination;

  const _DestinationFormDialog({
    required this.tripId,
    required this.tripName,
    this.destination,
  });

  @override
  State<_DestinationFormDialog> createState() => _DestinationFormDialogState();
}

class _DestinationFormDialogState extends State<_DestinationFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _addressController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _latitudeController;
  late final TextEditingController _longitudeController;

  // ====================================================
  // INITIALIZATION
  // ====================================================

  @override
  void initState() {
    super.initState();

    final destination = widget.destination;

    _nameController = TextEditingController(text: destination?.name ?? '');

    _addressController = TextEditingController(
      text: destination?.address ?? '',
    );

    _descriptionController = TextEditingController(
      text: destination?.description ?? '',
    );

    _latitudeController = TextEditingController(
      text: destination?.latitude.toString() ?? '',
    );

    _longitudeController = TextEditingController(
      text: destination?.longitude.toString() ?? '',
    );
  }

  // ====================================================
  // DISPOSE CONTROLLERS
  // ====================================================

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _descriptionController.dispose();
    _latitudeController.dispose();
    _longitudeController.dispose();

    super.dispose();
  }

  // ====================================================
  // PICK LOCATION FROM MAP
  // ====================================================

  Future<void> _selectLocation() async {
    final currentLatitude = double.tryParse(_latitudeController.text.trim());
    final currentLongitude = double.tryParse(_longitudeController.text.trim());

    LatLng? initialLocation;
    if (currentLatitude != null && currentLongitude != null) {
      initialLocation = LatLng(currentLatitude, currentLongitude);
    }

    final selectedLocation = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute<LatLng>(
        builder: (_) => DestinationMapScreen(
          tripId: widget.tripId,
          tripName: widget.tripName,
          isPickingLocation: true,
          initialLocation: initialLocation,
        ),
      ),
    );

    if (!mounted || selectedLocation == null) return;

    setState(() {
      _latitudeController.text = selectedLocation.latitude.toStringAsFixed(6);
      _longitudeController.text = selectedLocation.longitude.toStringAsFixed(6);
    });
  }

  // ====================================================
  // VALIDATE COORDINATES
  // ====================================================

  String? _validateCoordinate(
    String? value, {
    required double min,
    required double max,
    required String fieldName,
  }) {
    final number = double.tryParse(value?.trim() ?? '');

    if (number == null) {
      return 'أدخل $fieldName صحيحًا';
    }

    if (!number.isFinite || number < min || number > max) {
      return '$fieldName خارج النطاق الصحيح';
    }

    return null;
  }

  // ====================================================
  // SUBMIT
  // ====================================================

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final result = _DestinationFormData(
      name: _nameController.text.trim(),
      address: _addressController.text.trim(),
      description: _descriptionController.text.trim(),
      latitude: double.parse(_latitudeController.text.trim()),
      longitude: double.parse(_longitudeController.text.trim()),
    );

    Navigator.of(context).pop(result);
  }

  // ====================================================
  // BUILD DIALOG
  // ====================================================

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.destination != null;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        isEditing ? 'تعديل الوجهة' : 'إضافة وجهة جديدة',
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
              TextFormField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'اسم المكان',
                  hintText: 'مثلاً: المتحف الوطني',
                  prefixIcon: Icon(Icons.place_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'أدخل اسم المكان';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 13),

              TextFormField(
                controller: _addressController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'العنوان',
                  hintText: 'المدينة والمنطقة',
                  prefixIcon: Icon(Icons.location_on_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'أدخل عنوان المكان';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 10),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _selectLocation,
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('تحديد الموقع على الخريطة'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),

              const SizedBox(height: 13),

              TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'وصف المكان',
                  hintText: 'اكتب نبذة عن الوجهة...',
                  prefixIcon: Icon(Icons.description_outlined),
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),

              const SizedBox(height: 13),

              TextFormField(
                controller: _latitudeController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'خط العرض Latitude',
                  hintText: 'مثلاً: 15.3694',
                  prefixIcon: Icon(Icons.north),
                  border: OutlineInputBorder(),
                ),
                validator: (value) => _validateCoordinate(
                  value,
                  min: -90,
                  max: 90,
                  fieldName: 'خط العرض',
                ),
              ),

              const SizedBox(height: 13),

              TextFormField(
                controller: _longitudeController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'خط الطول Longitude',
                  hintText: 'مثلاً: 44.1910',
                  prefixIcon: Icon(Icons.east),
                  border: OutlineInputBorder(),
                ),
                validator: (value) => _validateCoordinate(
                  value,
                  min: -180,
                  max: 180,
                  fieldName: 'خط الطول',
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
          child: Text(isEditing ? 'حفظ التعديلات' : 'إضافة الوجهة'),
        ),
      ],
    );
  }
}
