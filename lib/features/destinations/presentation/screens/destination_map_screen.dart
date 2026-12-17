import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/destination_model.dart';
import '../../data/repositories/destination_repository.dart';

class DestinationMapScreen extends StatefulWidget {
  final String tripId;
  final String tripName;

  // عند تفعيل هذا الخيار تصبح الخريطة مخصصة لاختيار موقع جديد.
  final bool isPickingLocation;

  // موقع اختياري لبدء عرض الخريطة بالقرب منه.
  final LatLng? initialLocation;

  const DestinationMapScreen({
    super.key,
    required this.tripId,
    required this.tripName,
    this.isPickingLocation = false,
    this.initialLocation,
  });

  @override
  State<DestinationMapScreen> createState() => _DestinationMapScreenState();
}

class _DestinationMapScreenState extends State<DestinationMapScreen> {
  final DestinationRepository _repository = DestinationRepository.instance;

  DestinationModel? _selectedDestination;
  LatLng? _pickedLocation;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          widget.isPickingLocation ? 'تحديد موقع الوجهة' : 'خريطة الوجهات',
        ),
        centerTitle: true,
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.dark,
      ),
      body: AnimatedBuilder(
        animation: _repository,
        builder: (context, child) {
          final destinations = _repository.getDestinations(widget.tripId);

          final validDestinations = destinations.where((destination) {
            return destination.latitude.isFinite &&
                destination.longitude.isFinite &&
                destination.latitude >= -90 &&
                destination.latitude <= 90 &&
                destination.longitude >= -180 &&
                destination.longitude <= 180;
          }).toList();

          final initialCenter =
              widget.initialLocation ??
              (validDestinations.isNotEmpty
                  ? LatLng(
                      validDestinations.first.latitude,
                      validDestinations.first.longitude,
                    )
                  : const LatLng(18.2164, 42.5053));

          final markers = validDestinations.map((destination) {
            return Marker(
              point: LatLng(destination.latitude, destination.longitude),
              width: 54,
              height: 62,
              alignment: Alignment.topCenter,
              child: GestureDetector(
                onTap: () {
                  if (!widget.isPickingLocation) {
                    setState(() {
                      _selectedDestination = destination;
                    });
                  }
                },
                child: Icon(
                  Icons.location_on,
                  color: _selectedDestination?.id == destination.id
                      ? Colors.orange
                      : AppColors.primary,
                  size: 48,
                ),
              ),
            );
          }).toList();

          // علامة الموقع الذي اختاره المستخدم.
          if (widget.isPickingLocation && _pickedLocation != null) {
            markers.add(
              Marker(
                point: _pickedLocation!,
                width: 56,
                height: 64,
                alignment: Alignment.topCenter,
                child: const Icon(
                  Icons.location_on,
                  color: Colors.orange,
                  size: 52,
                ),
              ),
            );
          }

          return Stack(
            children: [
              FlutterMap(
                options: MapOptions(
                  initialCenter: initialCenter,
                  initialZoom: widget.isPickingLocation
                      ? 14
                      : (validDestinations.isNotEmpty ? 12 : 2.5),
                  minZoom: 2,
                  maxZoom: 18,

                  // الضغط على الخريطة يحدد إحداثيات الموقع.
                  onTap: (tapPosition, point) {
                    if (widget.isPickingLocation) {
                      setState(() {
                        _pickedLocation = point;
                      });
                    }
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.masari',
                    tileProvider: NetworkTileProvider(
                      headers: {
                        'User-Agent': 'Masari/1.0 (com.example.masari)',
                      },
                    ),
                    errorTileCallback: (tile, error, stackTrace) {
                      debugPrint('========== MAP TILE ERROR ==========');
                      debugPrint(error.toString());
                      debugPrint('====================================');
                    },
                  ),
                  MarkerLayer(markers: markers),
                ],
              ),

              // حقوق OpenStreetMap.
              Positioned(
                bottom: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    '© OpenStreetMap contributors',
                    style: TextStyle(fontSize: 11, color: Colors.black87),
                  ),
                ),
              ),

              // التعليمات أو عدد الوجهات.
              Positioned(
                top: 12,
                right: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.10),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: Text(
                    widget.isPickingLocation
                        ? 'اضغط على الخريطة لتحديد موقع الوجهة'
                        : '${validDestinations.length} وجهة سياحية',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),

              // رسالة عدم وجود وجهات في وضع العرض فقط.
              if (!widget.isPickingLocation && validDestinations.isEmpty)
                Positioned(
                  top: 70,
                  left: 20,
                  right: 20,
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'لا توجد وجهات بإحداثيات صالحة لعرضها على الخريطة.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),

              // تفاصيل الموقع المحدد في وضع اختيار الموقع.
              if (widget.isPickingLocation)
                Positioned(
                  bottom: 42,
                  left: 12,
                  right: 12,
                  child: _buildPickerPanel(),
                ),

              // تفاصيل الوجهة المحددة في وضع عرض الوجهات.
              if (!widget.isPickingLocation && _selectedDestination != null)
                Positioned(
                  bottom: 45,
                  left: 16,
                  right: 16,
                  child: _buildDestinationDetails(_selectedDestination!),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPickerPanel() {
    final location = _pickedLocation;

    return Card(
      elevation: 5,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.location_on, color: AppColors.primary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'اختر موقع الوجهة',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (location == null)
              const Text(
                'حرّك الخريطة إلى المكان المطلوب ثم اضغط عليه.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              )
            else ...[
              Text(
                'Latitude: ${location.latitude.toStringAsFixed(6)}\n'
                'Longitude: ${location.longitude.toStringAsFixed(6)}',
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Colors.black87),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop(location);
                  },
                  icon: const Icon(Icons.check),
                  label: const Text('اعتماد هذا الموقع'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDestinationDetails(DestinationModel destination) {
    return Card(
      elevation: 5,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.location_on, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    destination.name,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () {
                    setState(() {
                      _selectedDestination = null;
                    });
                  },
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (destination.address.isNotEmpty) Text(destination.address),
            if (destination.description.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(destination.description),
            ],
            const SizedBox(height: 8),
            Text(
              'Latitude: ${destination.latitude}   '
              'Longitude: ${destination.longitude}',
              style: const TextStyle(fontSize: 11, color: Colors.grey),
              textDirection: TextDirection.ltr,
            ),
          ],
        ),
      ),
    );
  }
}
