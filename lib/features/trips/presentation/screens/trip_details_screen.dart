import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/section_title.dart';

import '../../data/models/trip_model.dart';

import '../../../participants/data/repositories/participant_repository.dart';
import '../../../participants/presentation/screens/participants_screen.dart';

import '../../../itinerary/data/repositories/itinerary_repository.dart';
import '../../../itinerary/presentation/screens/itinerary_screen.dart';

import '../../../destinations/data/repositories/destination_repository.dart';
import '../../../destinations/presentation/screens/destinations_screen.dart';

import '../../../expenses/presentation/screens/expenses_screen.dart';

// ======================================================
// TRIP DETAILS SCREEN
// ======================================================

class TripDetailsScreen extends StatelessWidget {
  final Trip trip;

  const TripDetailsScreen({super.key, required this.trip});

  // =====================================================
  // OPEN PARTICIPANTS
  // =====================================================

  void _openParticipants(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ParticipantsScreen(tripId: trip.id, tripName: trip.name),
      ),
    );
  }

  // =====================================================
  // OPEN ITINERARY
  // =====================================================

  void _openItinerary(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ItineraryScreen(
          tripId: trip.id,
          tripName: trip.name,
          startDate: trip.startDate,
          endDate: trip.endDate,
        ),
      ),
    );
  }

  // =====================================================
  // OPEN DESTINATIONS
  // =====================================================

  void _openDestinations(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            DestinationsScreen(tripId: trip.id, tripName: trip.name),
      ),
    );
  }

  // =====================================================
  // OPEN EXPENSES
  // =====================================================

  void _openExpenses(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ExpensesScreen(tripId: trip.id, tripName: trip.name),
      ),
    );
  }

  // =====================================================
  // INFORMATION CARD
  // =====================================================

  Widget _infoCard({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 45,
            height: 45,
            decoration: BoxDecoration(
              color: AppColors.lightTeal,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primary),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: AppColors.grey, fontSize: 12),
                ),
                const SizedBox(height: 5),
                Text(
                  value,
                  style: const TextStyle(
                    color: AppColors.dark,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // REUSABLE FEATURE PANEL
  // =====================================================

  Widget _buildFeaturePanel({
    required IconData icon,
    required String title,
    required String description,
    required String details,
    required String buttonLabel,
    required VoidCallback onPressed,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.lightTeal,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: AppColors.primary, size: 27),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.dark,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      description,
                      style: const TextStyle(
                        color: AppColors.grey,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      details,
                      style: const TextStyle(
                        color: AppColors.grey,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 49,
            child: ElevatedButton.icon(
              onPressed: onPressed,
              icon: Icon(icon),
              label: Text(
                buttonLabel,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // PARTICIPANTS SECTION
  // =====================================================

  Widget _buildParticipantsSection(BuildContext context) {
    final repository = ParticipantRepository.instance;

    return AnimatedBuilder(
      animation: repository,
      builder: (context, child) {
        final count = repository.getParticipantCount(trip.id);
        final accepted = repository.getAcceptedCount(trip.id);
        final pending = repository.getPendingCount(trip.id);

        return _buildFeaturePanel(
          icon: Icons.groups_outlined,
          title: 'المشاركون',
          description: '$count مشاركين مسجلين',
          details: '$accepted مقبول · $pending بانتظار الرد',
          buttonLabel: 'إدارة المشاركين',
          onPressed: () => _openParticipants(context),
        );
      },
    );
  }

  // =====================================================
  // ITINERARY SECTION
  // =====================================================

  Widget _buildItinerarySection(BuildContext context) {
    final repository = ItineraryRepository.instance;

    return AnimatedBuilder(
      animation: repository,
      builder: (context, child) {
        final total = repository.getActivityCount(trip.id);
        final completed = repository.getCompletedCount(trip.id);

        return _buildFeaturePanel(
          icon: Icons.calendar_month_outlined,
          title: 'جدول الرحلة',
          description: '$total أنشطة مخططة',
          details: '$completed أنشطة مكتملة',
          buttonLabel: 'عرض جدول الرحلة',
          onPressed: () => _openItinerary(context),
        );
      },
    );
  }

  // =====================================================
  // DESTINATIONS SECTION
  // =====================================================

  Widget _buildDestinationsSection(BuildContext context) {
    final repository = DestinationRepository.instance;

    return AnimatedBuilder(
      animation: repository,
      builder: (context, child) {
        final count = repository.getDestinationCount(trip.id);

        return _buildFeaturePanel(
          icon: Icons.place_outlined,
          title: 'الوجهات السياحية',
          description: '$count وجهات مسجلة',
          details: 'نظم الأماكن التي ترغب بزيارتها',
          buttonLabel: 'إدارة الوجهات السياحية',
          onPressed: () => _openDestinations(context),
        );
      },
    );
  }

  // =====================================================
  // EXPENSES SECTION
  // =====================================================

  Widget _buildExpensesSection(BuildContext context) {
    return _buildFeaturePanel(
      icon: Icons.account_balance_wallet_outlined,
      title: 'مصروفات الرحلة',
      description: 'إدارة المصروفات المالية للرحلة',
      details: 'أضف المصروفات وتابع إجمالي المبالغ',
      buttonLabel: 'إدارة المصروفات',
      onPressed: () => _openExpenses(context),
    );
  }

  // =====================================================
  // MAIN SCREEN
  // =====================================================

  @override
  Widget build(BuildContext context) {
    final duration = trip.endDate.difference(trip.startDate).inDays + 1;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('تفاصيل الرحلة')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Trip Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.flight_takeoff,
                    color: Colors.white,
                    size: 40,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    trip.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: Colors.white70,
                        size: 18,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          trip.destination,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Trip Information
            const SectionTitle(
              title: 'معلومات الرحلة',
              icon: Icons.info_outline,
            ),

            _infoCard(
              icon: Icons.calendar_today_outlined,
              title: 'تاريخ البداية',
              value: DateFormatter.format(trip.startDate),
            ),

            const SizedBox(height: 12),

            _infoCard(
              icon: Icons.event_available_outlined,
              title: 'تاريخ النهاية',
              value: DateFormatter.format(trip.endDate),
            ),

            const SizedBox(height: 12),

            _infoCard(
              icon: Icons.timelapse,
              title: 'مدة الرحلة',
              value: '$duration أيام',
            ),

            const SizedBox(height: 12),

            _infoCard(
              icon: Icons.groups_outlined,
              title: 'عدد المشاركين المخطط له',
              value: '${trip.participants} أشخاص',
            ),

            if (trip.budget != null) ...[
              const SizedBox(height: 12),
              _infoCard(
                icon: Icons.account_balance_wallet_outlined,
                title: 'الميزانية المتوقعة',
                value: trip.budget!.toStringAsFixed(2),
              ),
            ],

            // Participants
            const SectionTitle(
              title: 'إدارة المجموعة',
              icon: Icons.people_alt_outlined,
            ),

            _buildParticipantsSection(context),

            // Itinerary
            const SectionTitle(
              title: 'تنظيم الأنشطة',
              icon: Icons.calendar_month_outlined,
            ),

            _buildItinerarySection(context),

            // Destinations
            const SectionTitle(
              title: 'الوجهات السياحية',
              icon: Icons.explore_outlined,
            ),

            _buildDestinationsSection(context),

            // Expenses
            const SectionTitle(
              title: 'إدارة المصروفات',
              icon: Icons.payments_outlined,
            ),

            _buildExpensesSection(context),

            // Notes
            const SectionTitle(
              title: 'ملاحظات الرحلة',
              icon: Icons.notes_outlined,
            ),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                trip.notes.isEmpty ? 'لا توجد ملاحظات إضافية.' : trip.notes,
                style: const TextStyle(
                  color: AppColors.dark,
                  fontSize: 14,
                  height: 1.7,
                ),
              ),
            ),

            const SizedBox(height: 25),
          ],
        ),
      ),
    );
  }
}
