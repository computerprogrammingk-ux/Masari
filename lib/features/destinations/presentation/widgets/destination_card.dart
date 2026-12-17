import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/destination_model.dart';

enum DestinationCardAction { edit, delete }

class DestinationCard extends StatelessWidget {
  final DestinationModel destination;

  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onOpenMap;

  const DestinationCard({
    super.key,
    required this.destination,
    required this.onEdit,
    required this.onDelete,
    this.onOpenMap,
  });

  // =====================================================
  // COORDINATES FORMAT
  // =====================================================

  String get _coordinates {
    return '${destination.latitude.toStringAsFixed(5)}, '
        '${destination.longitude.toStringAsFixed(5)}';
  }

  // =====================================================
  // BUILD
  // =====================================================

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),

      child: Padding(
        padding: const EdgeInsets.all(15),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                // Destination Icon
                Container(
                  width: 55,
                  height: 55,

                  decoration: BoxDecoration(
                    color: AppColors.lightTeal,
                    borderRadius: BorderRadius.circular(15),
                  ),

                  child: const Icon(
                    Icons.location_city_outlined,
                    color: AppColors.primary,
                    size: 29,
                  ),
                ),

                const SizedBox(width: 12),

                // Destination Information
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Text(
                        destination.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,

                        style: const TextStyle(
                          color: AppColors.dark,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),

                      const SizedBox(height: 7),

                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 15,
                            color: AppColors.primary,
                          ),

                          const SizedBox(width: 5),

                          Expanded(
                            child: Text(
                              destination.address,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,

                              style: const TextStyle(
                                color: AppColors.grey,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Options Menu
                PopupMenuButton<DestinationCardAction>(
                  tooltip: 'خيارات الوجهة',

                  icon: const Icon(Icons.more_vert, color: AppColors.grey),

                  onSelected: (action) {
                    switch (action) {
                      case DestinationCardAction.edit:
                        onEdit();
                        break;

                      case DestinationCardAction.delete:
                        onDelete();
                        break;
                    }
                  },

                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: DestinationCardAction.edit,
                      child: Row(
                        children: [
                          Icon(
                            Icons.edit_outlined,
                            size: 19,
                            color: AppColors.primary,
                          ),
                          SizedBox(width: 9),
                          Text('تعديل الوجهة'),
                        ],
                      ),
                    ),

                    const PopupMenuItem(
                      value: DestinationCardAction.delete,
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline,
                            size: 19,
                            color: Colors.red,
                          ),
                          SizedBox(width: 9),
                          Text(
                            'حذف الوجهة',
                            style: TextStyle(color: Colors.red),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),

            // Description
            if (destination.description.isNotEmpty) ...[
              const SizedBox(height: 13),

              Text(
                destination.description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,

                style: const TextStyle(
                  color: AppColors.grey,
                  fontSize: 12,
                  height: 1.6,
                ),
              ),
            ],

            const SizedBox(height: 14),

            // Coordinates
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),

              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(10),
              ),

              child: Row(
                children: [
                  const Icon(
                    Icons.my_location,
                    size: 16,
                    color: AppColors.primary,
                  ),

                  const SizedBox(width: 7),

                  Expanded(
                    child: Text(
                      _coordinates,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.dark,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 13),

            // Open Map Button
            if (onOpenMap != null)
              SizedBox(
                width: double.infinity,
                height: 43,

                child: OutlinedButton.icon(
                  onPressed: onOpenMap,

                  icon: const Icon(Icons.map_outlined, size: 19),

                  label: const Text('عرض الموقع على الخريطة'),

                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
