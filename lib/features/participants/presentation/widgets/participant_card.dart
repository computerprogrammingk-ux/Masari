import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/participant_model.dart';

enum ParticipantCardAction { edit, setLeader, accept, reject, delete }

class ParticipantCard extends StatelessWidget {
  final Participant participant;

  final VoidCallback? onEdit;
  final VoidCallback? onSetLeader;
  final VoidCallback? onAccept;
  final VoidCallback? onReject;
  final VoidCallback? onDelete;

  const ParticipantCard({
    super.key,
    required this.participant,
    this.onEdit,
    this.onSetLeader,
    this.onAccept,
    this.onReject,
    this.onDelete,
  });

  // =====================================================
  // PARTICIPANT INITIAL
  // =====================================================

  String get _initial {
    final name = participant.name.trim();

    if (name.isEmpty) return '?';

    return name.characters.first.toUpperCase();
  }

  // =====================================================
  // ROLE LABEL
  // =====================================================

  String get _roleLabel {
    switch (participant.role) {
      case ParticipantRole.leader:
        return 'قائد الرحلة';

      case ParticipantRole.member:
        return 'عضو';
    }
  }

  // =====================================================
  // STATUS LABEL
  // =====================================================

  String get _statusLabel {
    switch (participant.status) {
      case InvitationStatus.pending:
        return 'دعوة معلقة';

      case InvitationStatus.accepted:
        return 'مشارك مقبول';

      case InvitationStatus.rejected:
        return 'دعوة مرفوضة';
    }
  }

  Color get _statusColor {
    switch (participant.status) {
      case InvitationStatus.pending:
        return const Color(0xFFE69A25);

      case InvitationStatus.accepted:
        return Colors.green;

      case InvitationStatus.rejected:
        return Colors.redAccent;
    }
  }

  IconData get _statusIcon {
    switch (participant.status) {
      case InvitationStatus.pending:
        return Icons.schedule;

      case InvitationStatus.accepted:
        return Icons.check_circle_outline;

      case InvitationStatus.rejected:
        return Icons.cancel_outlined;
    }
  }

  // =====================================================
  // ACTION MENU
  // =====================================================

  List<PopupMenuEntry<ParticipantCardAction>> _menuItems() {
    return [
      if (onEdit != null)
        const PopupMenuItem(
          value: ParticipantCardAction.edit,
          child: Row(
            children: [
              Icon(Icons.edit_outlined, size: 20),
              SizedBox(width: 10),
              Text('تعديل البيانات'),
            ],
          ),
        ),

      if (!participant.isLeader && onSetLeader != null)
        const PopupMenuItem(
          value: ParticipantCardAction.setLeader,
          child: Row(
            children: [
              Icon(Icons.star_outline, size: 20),
              SizedBox(width: 10),
              Text('تعيين قائد الرحلة'),
            ],
          ),
        ),

      if (participant.status == InvitationStatus.pending && onAccept != null)
        const PopupMenuItem(
          value: ParticipantCardAction.accept,
          child: Row(
            children: [
              Icon(Icons.check_circle_outline, color: Colors.green, size: 20),
              SizedBox(width: 10),
              Text('قبول الدعوة'),
            ],
          ),
        ),

      if (participant.status == InvitationStatus.pending && onReject != null)
        const PopupMenuItem(
          value: ParticipantCardAction.reject,
          child: Row(
            children: [
              Icon(Icons.cancel_outlined, color: Colors.redAccent, size: 20),
              SizedBox(width: 10),
              Text('رفض الدعوة'),
            ],
          ),
        ),

      if (onDelete != null)
        const PopupMenuItem(
          value: ParticipantCardAction.delete,
          child: Row(
            children: [
              Icon(Icons.delete_outline, color: Colors.red, size: 20),
              SizedBox(width: 10),
              Text('حذف المشارك', style: TextStyle(color: Colors.red)),
            ],
          ),
        ),
    ];
  }

  // =====================================================
  // HANDLE ACTION
  // =====================================================

  void _handleAction(ParticipantCardAction action) {
    switch (action) {
      case ParticipantCardAction.edit:
        onEdit?.call();
        break;

      case ParticipantCardAction.setLeader:
        onSetLeader?.call();
        break;

      case ParticipantCardAction.accept:
        onAccept?.call();
        break;

      case ParticipantCardAction.reject:
        onReject?.call();
        break;

      case ParticipantCardAction.delete:
        onDelete?.call();
        break;
    }
  }

  // =====================================================
  // BUILD CARD
  // =====================================================

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),

      padding: const EdgeInsets.all(14),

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

      child: Row(
        children: [
          // Avatar
          CircleAvatar(
            radius: 27,
            backgroundColor: AppColors.lightTeal,
            child: Text(
              _initial,
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
                fontSize: 21,
              ),
            ),
          ),

          const SizedBox(width: 12),

          // Participant Information
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  participant.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.dark,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  participant.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.grey, fontSize: 11),
                ),

                const SizedBox(height: 9),

                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _buildLabel(_roleLabel, AppColors.primary),

                    _buildLabel(_statusLabel, _statusColor, icon: _statusIcon),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(width: 4),

          // Actions
          if (_menuItems().isNotEmpty)
            PopupMenuButton<ParticipantCardAction>(
              tooltip: 'خيارات المشارك',
              icon: const Icon(Icons.more_vert, color: AppColors.grey),
              onSelected: _handleAction,
              itemBuilder: (context) => _menuItems(),
            ),
        ],
      ),
    );
  }

  // =====================================================
  // LABEL WIDGET
  // =====================================================

  Widget _buildLabel(String text, Color color, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],

          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
