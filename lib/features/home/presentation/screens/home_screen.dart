import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/section_title.dart';

import '../../../destinations/presentation/screens/destinations_screen.dart';
import '../../../expenses/presentation/screens/expenses_screen.dart';
import '../../../explore/presentation/screens/explore_screen.dart';
import '../../../itinerary/presentation/screens/itinerary_screen.dart';
import '../../../participants/presentation/screens/participants_screen.dart';
import '../../../profile/presentation/screens/profile_screen.dart';
import '../../../notifications/presentation/screens/notifications_screen.dart';

import '../../../trips/data/models/trip_model.dart';
import '../../../trips/data/repositories/trip_repository.dart';
import '../../../trips/presentation/screens/create_trip_screen.dart';
import '../../../trips/presentation/screens/trip_details_screen.dart';
import '../../../trips/presentation/screens/trips_screen.dart';
import '../../../trips/presentation/widgets/trip_card.dart';

enum _TripFeature { destinations, participants, expenses, itinerary }

// ======================================================
// HOME SCREEN
// ======================================================

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TripRepository _repository = TripRepository.instance;

  int _selectedIndex = 0;

  // ====================================================
  // OPEN NOTIFICATIONS
  // ====================================================

  Future<void> _openNotifications() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()),
    );
  }

  // ====================================================
  // CREATE TRIP
  // ====================================================

  Future<void> _openCreateTrip() async {
    final Trip? newTrip = await Navigator.push<Trip>(
      context,
      MaterialPageRoute(builder: (_) => const CreateTripScreen()),
    );

    if (!mounted || newTrip == null) return;

    _repository.addTrip(newTrip);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم إنشاء الرحلة بنجاح'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  // ====================================================
  // OPEN TRIP DETAILS
  // ====================================================

  void _openTripDetails(Trip trip) {
    debugPrint('MASARI: HOME OPEN DETAILS: ${trip.name}');

    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => TripDetailsScreen(trip: trip)),
    );
  }

  // ====================================================
  // SELECT A TRIP FOR THE FEATURE
  // ====================================================

  Future<Trip?> _selectTripForFeature() async {
    final trips = _repository.trips;

    if (trips.isEmpty) {
      _showMessage('أنشئ رحلة أولاً حتى تتمكن من استخدام هذه الميزة.');
      return null;
    }

    return showDialog<Trip>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'اختر الرحلة',
            textAlign: TextAlign.right,
            style: TextStyle(
              color: AppColors.dark,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: trips.length,
              separatorBuilder: (_, _) =>
                  Divider(height: 1, color: AppColors.border),
              itemBuilder: (context, index) {
                final trip = trips[index];

                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.lightTeal,
                    child: Icon(
                      Icons.luggage_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  title: Text(
                    trip.name,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      color: AppColors.dark,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    trip.destination,
                    textAlign: TextAlign.right,
                    style: const TextStyle(color: AppColors.grey),
                  ),
                  onTap: () => Navigator.of(dialogContext).pop(trip),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text(
                'إلغاء',
                style: TextStyle(color: AppColors.grey),
              ),
            ),
          ],
        );
      },
    );
  }

  // ====================================================
  // OPEN FEATURE FOR SELECTED TRIP
  // ====================================================

  Future<void> _openTripFeature(_TripFeature feature) async {
    final trip = await _selectTripForFeature();

    if (!mounted || trip == null) return;

    late final Widget destination;

    switch (feature) {
      case _TripFeature.destinations:
        destination = DestinationsScreen(tripId: trip.id, tripName: trip.name);
        break;

      case _TripFeature.participants:
        destination = ParticipantsScreen(tripId: trip.id, tripName: trip.name);
        break;

      case _TripFeature.expenses:
        destination = ExpensesScreen(tripId: trip.id, tripName: trip.name);
        break;

      case _TripFeature.itinerary:
        destination = ItineraryScreen(
          tripId: trip.id,
          tripName: trip.name,
          startDate: trip.startDate,
          endDate: trip.endDate,
        );
        break;
    }

    debugPrint('MASARI: OPEN FEATURE $feature FOR TRIP ${trip.name}');

    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute<void>(builder: (_) => destination));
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
  // HOME CONTENT
  // ====================================================

  Widget _buildHomeContent() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'مرحباً بك 👋',
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.bold,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'خطط لرحلتك القادمة واصنع ذكريات جميلة.',
            style: TextStyle(fontSize: 14, color: Colors.grey),
          ),
          const SizedBox(height: 25),

          // CREATE TRIP BANNER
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
                const Icon(Icons.flight_takeoff, color: Colors.white, size: 42),
                const SizedBox(height: 15),
                const Text(
                  'رحلتك القادمة تبدأ هنا!',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'اجمع أصدقاءك ونظم رحلتك بسهولة.',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: _openCreateTrip,
                  icon: const Icon(Icons.add),
                  label: const Text('إنشاء رحلة جديدة'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // UPCOMING TRIPS
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'رحلاتي القادمة',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: AppColors.dark,
                ),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    _selectedIndex = 2;
                  });
                },
                child: const Text(
                  'عرض الكل',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // DYNAMIC TRIPS
          AnimatedBuilder(
            animation: _repository,
            builder: (context, child) {
              final trips = _repository.trips;

              if (trips.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(25),
                    child: Text(
                      'لا توجد رحلات حالياً.\nابدأ بإنشاء رحلتك الأولى!',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.grey),
                    ),
                  ),
                );
              }

              return Column(
                children: trips.take(3).map((trip) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: TripCard(
                      trip: trip,
                      onTap: () => _openTripDetails(trip),
                    ),
                  );
                }).toList(),
              );
            },
          ),

          const SizedBox(height: 20),

          // DISCOVER MASARI
          const SectionTitle(
            title: 'اكتشف مساري',
            icon: Icons.explore_outlined,
          ),

          // First row: destinations on the right, participants on the left.
          Row(
            children: [
              Expanded(
                child: FeatureCard(
                  icon: Icons.map_outlined,
                  title: 'الوجهات',
                  subtitle: 'اكتشف الأماكن',
                  onTap: () => _openTripFeature(_TripFeature.destinations),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FeatureCard(
                  icon: Icons.groups_outlined,
                  title: 'المشاركون',
                  subtitle: 'نظم مجموعتك',
                  onTap: () => _openTripFeature(_TripFeature.participants),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Second row: itinerary on the right, expenses on the left.
          Row(
            children: [
              Expanded(
                child: FeatureCard(
                  icon: Icons.calendar_month_outlined,
                  title: 'الجدول',
                  subtitle: 'نظم أنشطتك',
                  onTap: () => _openTripFeature(_TripFeature.itinerary),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FeatureCard(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'المصروفات',
                  subtitle: 'تابع ميزانيتك',
                  onTap: () => _openTripFeature(_TripFeature.expenses),
                ),
              ),
            ],
          ),

          const SizedBox(height: 25),
        ],
      ),
    );
  }

  // ====================================================
  // MAIN BUILD
  // ====================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _selectedIndex == 2
          ? null
          : AppBar(
              backgroundColor: Colors.white,
              elevation: 0,
              title: const Row(
                children: [
                  Icon(Icons.explore, color: AppColors.primary, size: 30),
                  SizedBox(width: 8),
                  Text(
                    'مساري',
                    style: TextStyle(
                      color: AppColors.dark,
                      fontWeight: FontWeight.bold,
                      fontSize: 23,
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: 'الإشعارات',
                  onPressed: _openNotifications,
                  icon: const Icon(
                    Icons.notifications_none,
                    color: AppColors.dark,
                    size: 27,
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ),

      // PAGE CONTENT
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          _buildHomeContent(),
          const ExploreScreen(),
          const TripsScreen(),
          const ProfileScreen(),
        ],
      ),

      // BOTTOM NAVIGATION
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFDDF2F1),
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: AppColors.primary),
            label: 'الرئيسية',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            label: 'استكشف',
          ),
          NavigationDestination(
            icon: Icon(Icons.luggage_outlined),
            label: 'رحلاتي',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'حسابي',
          ),
        ],
      ),
    );
  }
}

// ======================================================
// FEATURE CARD
// ======================================================

class FeatureCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const FeatureCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
          child: Column(
            children: [
              Icon(icon, color: AppColors.primary, size: 32),
              const SizedBox(height: 10),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.dark,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                subtitle,
                style: const TextStyle(color: Colors.grey, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
