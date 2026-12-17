import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';

import '../../data/models/participant_model.dart';
import '../../data/repositories/participant_repository.dart';

import '../widgets/participant_card.dart';

// ======================================================
// PARTICIPANTS SCREEN
// ======================================================

class ParticipantsScreen extends StatefulWidget {
  final String tripId;
  final String tripName;

  const ParticipantsScreen({
    super.key,
    required this.tripId,
    required this.tripName,
  });

  @override
  State<ParticipantsScreen> createState() => _ParticipantsScreenState();
}

class _ParticipantsScreenState extends State<ParticipantsScreen> {
  final ParticipantRepository _repository = ParticipantRepository.instance;

  bool _isLoading = true;
  bool _loadError = false;

  // =====================================================
  // INITIALIZE PARTICIPANTS
  // =====================================================

  @override
  void initState() {
    super.initState();
    _initializeParticipants();
  }

  Future<void> _initializeParticipants() async {
    try {
      await _repository.loadParticipants(widget.tripId);

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _loadError = false;
      });
    } catch (error, stackTrace) {
      debugPrint('PARTICIPANTS SCREEN LOAD ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _loadError = true;
      });
    }
  }

  // =====================================================
  // RETRY LOADING
  // =====================================================

  void _retryLoading() {
    setState(() {
      _isLoading = true;
      _loadError = false;
    });

    _initializeParticipants();
  }

  // =====================================================
  // ADD / EDIT PARTICIPANT
  // =====================================================

  Future<void> _showParticipantDialog({Participant? participant}) async {
    final result = await showDialog<_ParticipantDialogData>(
      context: context,
      builder: (_) {
        return _ParticipantFormDialog(participant: participant);
      },
    );

    if (!mounted || result == null) return;

    try {
      if (participant == null) {
        _repository.addParticipant(
          tripId: widget.tripId,
          name: result.name,
          email: result.email,
          status: InvitationStatus.pending,
        );

        _showMessage('تمت إضافة المشارك بنجاح');
      } else {
        final updated = _repository.updateParticipant(
          tripId: widget.tripId,
          participantId: participant.id,
          name: result.name,
          email: result.email,
        );

        if (updated) {
          _showMessage('تم تعديل بيانات المشارك بنجاح');
        }
      }
    } on ArgumentError catch (error) {
      _showMessage(error.message.toString());
    }
  }

  // =====================================================
  // ACCEPT INVITATION
  // =====================================================

  void _acceptInvitation(Participant participant) {
    final success = _repository.updateInvitationStatus(
      tripId: widget.tripId,
      participantId: participant.id,
      status: InvitationStatus.accepted,
    );

    if (success) {
      _showMessage('تم قبول دعوة ${participant.name}');
    }
  }

  // =====================================================
  // REJECT INVITATION
  // =====================================================

  void _rejectInvitation(Participant participant) {
    final success = _repository.updateInvitationStatus(
      tripId: widget.tripId,
      participantId: participant.id,
      status: InvitationStatus.rejected,
    );

    if (success) {
      _showMessage('تم رفض دعوة ${participant.name}');
    }
  }

  // =====================================================
  // SET TRIP LEADER
  // =====================================================

  void _setLeader(Participant participant) {
    final success = _repository.setLeader(
      tripId: widget.tripId,
      participantId: participant.id,
    );

    if (success) {
      _showMessage('${participant.name} أصبح قائد الرحلة');
    }
  }

  // =====================================================
  // EDIT PARTICIPANT
  // =====================================================

  void _editParticipant(Participant participant) {
    _showParticipantDialog(participant: participant);
  }

  // =====================================================
  // DELETE PARTICIPANT
  // =====================================================

  Future<void> _deleteParticipant(Participant participant) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'حذف المشارك',
            style: TextStyle(
              color: AppColors.dark,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text('هل تريد حذف ${participant.name} من الرحلة؟'),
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

    final success = _repository.removeParticipant(
      tripId: widget.tripId,
      participantId: participant.id,
    );

    if (success) {
      _showMessage('تم حذف المشارك بنجاح');
    }
  }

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
  // STATISTICS CARD
  // =====================================================

  Widget _buildStatCard({
    required String title,
    required int count,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 25),
            const SizedBox(height: 8),
            Text(
              '$count',
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
                color: AppColors.dark,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: const TextStyle(fontSize: 11, color: AppColors.grey),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================================
  // EMPTY STATE
  // =====================================================

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.groups_outlined,
              size: 80,
              color: AppColors.primary,
            ),
            const SizedBox(height: 18),
            const Text(
              'لا يوجد مشاركون حتى الآن',
              style: TextStyle(
                color: AppColors.dark,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'أضف أصدقاءك وابدأ بتنظيم رحلتكم معًا.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.grey, fontSize: 13),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => _showParticipantDialog(),
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('إضافة مشارك'),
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

  // =====================================================
  // PARTICIPANTS LIST
  // =====================================================

  Widget _buildParticipantsList(List<Participant> participants) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 90),
      itemCount: participants.length,
      itemBuilder: (context, index) {
        final participant = participants[index];

        return ParticipantCard(
          participant: participant,
          onEdit: () {
            _editParticipant(participant);
          },
          onSetLeader: () {
            _setLeader(participant);
          },
          onAccept: () {
            _acceptInvitation(participant);
          },
          onReject: () {
            _rejectInvitation(participant);
          },
          onDelete: () {
            _deleteParticipant(participant);
          },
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

      appBar: AppBar(title: const Text('المشاركون')),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isLoading || _loadError
            ? null
            : () => _showParticipantDialog(),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('إضافة مشارك'),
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
                  const Text('تعذر تحميل المشاركين'),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _retryLoading,
                    icon: const Icon(Icons.refresh),
                    label: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            )
          : AnimatedBuilder(
              animation: _repository,
              builder: (context, child) {
                final participants = _repository.getParticipants(widget.tripId);

                final total = participants.length;

                final accepted = _repository.getAcceptedCount(widget.tripId);

                final pending = _repository.getPendingCount(widget.tripId);

                return Column(
                  children: [
                    // Trip Header
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.fromLTRB(18, 15, 18, 15),
                      padding: const EdgeInsets.all(17),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.groups,
                            color: Colors.white,
                            size: 30,
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'مشاركو الرحلة',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            widget.tripName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Statistics
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Row(
                        children: [
                          _buildStatCard(
                            title: 'الإجمالي',
                            count: total,
                            icon: Icons.groups_outlined,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 10),
                          _buildStatCard(
                            title: 'مقبول',
                            count: accepted,
                            icon: Icons.check_circle_outline,
                            color: Colors.green,
                          ),
                          const SizedBox(width: 10),
                          _buildStatCard(
                            title: 'معلق',
                            count: pending,
                            icon: Icons.schedule,
                            color: Colors.orange,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Participants Content
                    Expanded(
                      child: participants.isEmpty
                          ? _buildEmptyState()
                          : _buildParticipantsList(participants),
                    ),
                  ],
                );
              },
            ),
    );
  }
}

// ======================================================
// PARTICIPANT DIALOG DATA
// ======================================================

class _ParticipantDialogData {
  final String name;
  final String email;

  const _ParticipantDialogData({required this.name, required this.email});
}

// ======================================================
// PARTICIPANT FORM DIALOG
// ======================================================

class _ParticipantFormDialog extends StatefulWidget {
  final Participant? participant;

  const _ParticipantFormDialog({this.participant});

  @override
  State<_ParticipantFormDialog> createState() => _ParticipantFormDialogState();
}

class _ParticipantFormDialogState extends State<_ParticipantFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _emailController;

  // =====================================================
  // INITIALIZATION
  // =====================================================

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(
      text: widget.participant?.name ?? '',
    );

    _emailController = TextEditingController(
      text: widget.participant?.email ?? '',
    );
  }

  // =====================================================
  // DISPOSE CONTROLLERS
  // =====================================================

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();

    super.dispose();
  }

  // =====================================================
  // SUBMIT FORM
  // =====================================================

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final result = _ParticipantDialogData(
      name: _nameController.text.trim(),
      email: _emailController.text.trim(),
    );

    Navigator.of(context).pop(result);
  }

  // =====================================================
  // BUILD DIALOG
  // =====================================================

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.participant != null;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        isEditing ? 'تعديل بيانات المشارك' : 'إضافة مشارك جديد',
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
              // Name
              TextFormField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'اسم المشارك',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'أدخل اسم المشارك';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 15),

              // Email
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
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

                  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
                    return 'أدخل بريدًا إلكترونيًا صحيحًا';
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
          child: Text(isEditing ? 'حفظ التعديلات' : 'إضافة'),
        ),
      ],
    );
  }
}
