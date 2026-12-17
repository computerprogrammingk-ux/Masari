import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/activity_model.dart';

class ActivityCard extends StatelessWidget {
  final ActivityModel activity;

  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onToggleCompleted;

  const ActivityCard({
    super.key,
    required this.activity,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleCompleted,
  });

  // =====================================================
  // TIME FORMAT
  // =====================================================

  String get _formattedTime {
    final parts = activity.startTime.split(':');

    if (parts.length != 2) {
      return activity.startTime;
    }

    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);

    if (hour == null || minute == null) {
      return activity.startTime;
    }

    final period = hour >= 12 ? 'مساءً' : 'صباحاً';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;

    return '$displayHour:${minute.toString().padLeft(2, '0')} $period';
  }

  // =====================================================
  // BUILD
  // =====================================================

  @override
  Widget build(BuildContext context) {
    final completed = activity.isCompleted;

    return Container(
      margin: const EdgeInsets.only(bottom: 13),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: completed
              ? Colors.green.withValues(alpha: 0.25)
              : AppColors.border,
        ),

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

        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            // COMPLETION CHECKBOX
            GestureDetector(
              onTap: onToggleCompleted,
              child: Container(
                width: 38,
                height: 38,

                decoration: BoxDecoration(
                  color: completed
                      ? Colors.green.withValues(alpha: 0.10)
                      : AppColors.lightTeal,
                  borderRadius: BorderRadius.circular(12),
                ),

                child: Icon(
                  completed ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: completed ? Colors.green : AppColors.primary,
                  size: 23,
                ),
              ),
            ),

            const SizedBox(width: 12),

            // ACTIVITY INFORMATION
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  // TITLE
                  Text(
                    activity.title,

                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,

                    style: TextStyle(
                      color: AppColors.dark,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,

                      decoration: completed
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,

                      decorationColor: AppColors.grey,
                    ),
                  ),

                  const SizedBox(height: 9),

                  // TIME
                  Row(
                    children: [
                      const Icon(
                        Icons.access_time,
                        size: 16,
                        color: AppColors.primary,
                      ),

                      const SizedBox(width: 6),

                      Text(
                        _formattedTime,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.grey,
                        ),
                      ),
                    ],
                  ),

                  // LOCATION
                  if (activity.location.isNotEmpty) ...[
                    const SizedBox(height: 7),

                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: AppColors.primary,
                        ),

                        const SizedBox(width: 6),

                        Expanded(
                          child: Text(
                            activity.location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.grey,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  // DESCRIPTION
                  if (activity.description.isNotEmpty) ...[
                    const SizedBox(height: 9),

                    Text(
                      activity.description,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.grey,
                        height: 1.5,
                      ),
                    ),
                  ],

                  const SizedBox(height: 10),

                  // STATUS
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),

                    decoration: BoxDecoration(
                      color: completed
                          ? Colors.green.withValues(alpha: 0.09)
                          : AppColors.lightTeal,
                      borderRadius: BorderRadius.circular(20),
                    ),

                    child: Text(
                      completed ? 'مكتمل' : 'لم يكتمل بعد',

                      style: TextStyle(
                        color: completed ? Colors.green : AppColors.primary,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 4),

            // ACTIONS
            PopupMenuButton<String>(
              tooltip: 'خيارات النشاط',

              icon: const Icon(Icons.more_vert, color: AppColors.grey),

              onSelected: (value) {
                if (value == 'edit') {
                  onEdit();
                } else if (value == 'delete') {
                  onDelete();
                } else if (value == 'complete') {
                  onToggleCompleted();
                }
              },

              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'edit',
                  child: Row(
                    children: [
                      Icon(
                        Icons.edit_outlined,
                        size: 19,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 9),
                      Text('تعديل النشاط'),
                    ],
                  ),
                ),

                PopupMenuItem(
                  value: 'complete',
                  child: Row(
                    children: [
                      Icon(
                        completed ? Icons.refresh : Icons.check_circle_outline,
                        size: 19,
                        color: Colors.green,
                      ),
                      const SizedBox(width: 9),
                      Text(completed ? 'إلغاء الإكمال' : 'تحديد كمكتمل'),
                    ],
                  ),
                ),

                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline, size: 19, color: Colors.red),
                      SizedBox(width: 9),
                      Text('حذف النشاط', style: TextStyle(color: Colors.red)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
