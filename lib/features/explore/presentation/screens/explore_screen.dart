import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';

import '../../../trips/data/models/trip_model.dart';
import '../../../trips/data/repositories/trip_repository.dart';

import '../../../destinations/data/repositories/destination_repository.dart';

// ====================================================
// EXPLORE SCREEN
// ====================================================

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final TextEditingController _searchController = TextEditingController();

  final TripRepository _tripRepository = TripRepository.instance;

  final DestinationRepository _destinationRepository =
      DestinationRepository.instance;

  String _selectedCategory = 'الكل';

  bool _isAddingDestination = false;

  // ====================================================
  // PLACES DATA
  // Coordinates are approximate city-center locations.
  // ====================================================

  final List<Map<String, dynamic>> _places = [
    {
      'name': 'أبها',
      'country': 'المملكة العربية السعودية',
      'category': 'طبيعة',
      'description': 'مدينة الجبال والضباب والأجواء الجميلة.',
      'icon': Icons.landscape,
      'latitude': 18.2164,
      'longitude': 42.5053,
    },
    {
      'name': 'الرياض',
      'country': 'المملكة العربية السعودية',
      'category': 'مدن',
      'description': 'اكتشف المعالم الحديثة والمراكز الترفيهية.',
      'icon': Icons.location_city,
      'latitude': 24.7136,
      'longitude': 46.6753,
    },
    {
      'name': 'جدة',
      'country': 'المملكة العربية السعودية',
      'category': 'بحر',
      'description': 'استمتع بالبحر والكورنيش والأماكن الساحلية.',
      'icon': Icons.beach_access,
      'latitude': 21.4858,
      'longitude': 39.1925,
    },
    {
      'name': 'الطائف',
      'country': 'المملكة العربية السعودية',
      'category': 'طبيعة',
      'description': 'مدينة الورود والجبال والأجواء المعتدلة.',
      'icon': Icons.park,
      'latitude': 21.2703,
      'longitude': 40.4158,
    },
    {
      'name': 'العلا',
      'country': 'المملكة العربية السعودية',
      'category': 'تاريخ',
      'description': 'اكتشف المواقع التاريخية والتكوينات الصخرية.',
      'icon': Icons.account_balance,
      'latitude': 26.6084,
      'longitude': 37.9232,
    },
    {
      'name': 'الدمام',
      'country': 'المملكة العربية السعودية',
      'category': 'بحر',
      'description': 'وجهة ساحلية جميلة على الخليج العربي.',
      'icon': Icons.waves,
      'latitude': 26.4207,
      'longitude': 50.0888,
    },
  ];

  final List<String> _categories = ['الكل', 'طبيعة', 'بحر', 'مدن', 'تاريخ'];

  // ====================================================
  // FILTER PLACES
  // ====================================================

  List<Map<String, dynamic>> get _filteredPlaces {
    return _places.where((place) {
      final matchesCategory =
          _selectedCategory == 'الكل' || place['category'] == _selectedCategory;

      final query = _searchController.text.trim();

      final matchesSearch =
          (place['name'] as String).contains(query) ||
          (place['country'] as String).contains(query);

      return matchesCategory && matchesSearch;
    }).toList();
  }

  // ====================================================
  // DISPOSE
  // ====================================================

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ====================================================
  // SHOW MESSAGE
  // ====================================================

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
      );
  }

  // ====================================================
  // SHOW PLACE DETAILS
  // ====================================================

  void _showPlaceDetails(Map<String, dynamic> place) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                Center(
                  child: Container(
                    width: 85,
                    height: 85,
                    decoration: BoxDecoration(
                      color: AppColors.lightTeal,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Icon(
                      place['icon'] as IconData,
                      size: 45,
                      color: AppColors.primary,
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                Center(
                  child: Text(
                    place['name'] as String,
                    style: const TextStyle(
                      color: AppColors.dark,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                Center(
                  child: Text(
                    place['country'] as String,
                    style: const TextStyle(color: AppColors.grey, fontSize: 13),
                  ),
                ),

                const SizedBox(height: 20),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.lightTeal,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'التصنيف: ${place['category']}',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                const Text(
                  'عن الوجهة',
                  style: TextStyle(
                    color: AppColors.dark,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  place['description'] as String,
                  style: const TextStyle(
                    color: AppColors.grey,
                    fontSize: 14,
                    height: 1.8,
                  ),
                ),

                const SizedBox(height: 25),

                // ADD TO TRIP BUTTON
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isAddingDestination
                        ? null
                        : () async {
                            Navigator.pop(sheetContext);
                            await _chooseTripForPlace(place);
                          },
                    icon: const Icon(Icons.add_location_alt_outlined),
                    label: const Text('إضافة إلى رحلتي'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                    },
                    child: const Text('إغلاق'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ====================================================
  // CHOOSE TRIP
  // ====================================================

  Future<void> _chooseTripForPlace(Map<String, dynamic> place) async {
    if (_isAddingDestination) return;

    final selectedTrip = await showModalBottomSheet<Trip>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return AnimatedBuilder(
          animation: _tripRepository,
          builder: (context, child) {
            final trips = _tripRepository.trips;

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'اختر الرحلة',
                      style: TextStyle(
                        color: AppColors.dark,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      'إضافة ${place['name']} إلى أي رحلة؟',
                      style: const TextStyle(
                        color: AppColors.grey,
                        fontSize: 13,
                      ),
                    ),

                    const SizedBox(height: 18),

                    if (trips.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                          'لا توجد رحلات حاليًا. أنشئ رحلة أولًا.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.grey),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: trips.length,
                          separatorBuilder: (_, index) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final trip = trips[index];

                            return Material(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(13),
                              child: ListTile(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                leading: const Icon(
                                  Icons.luggage_outlined,
                                  color: AppColors.primary,
                                ),
                                title: Text(
                                  trip.name,
                                  style: const TextStyle(
                                    color: AppColors.dark,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Text(
                                  trip.destination,
                                  style: const TextStyle(color: AppColors.grey),
                                ),
                                trailing: const Icon(
                                  Icons.add_circle_outline,
                                  color: AppColors.primary,
                                ),
                                onTap: () {
                                  Navigator.pop(sheetContext, trip);
                                },
                              ),
                            );
                          },
                        ),
                      ),

                    const SizedBox(height: 10),

                    TextButton(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                      },
                      child: const Text('إلغاء'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (!mounted || selectedTrip == null) return;

    await _addPlaceToTrip(place: place, trip: selectedTrip);
  }

  // ====================================================
  // ADD PLACE TO SELECTED TRIP
  // ====================================================

  Future<void> _addPlaceToTrip({
    required Map<String, dynamic> place,
    required Trip trip,
  }) async {
    if (_isAddingDestination) return;

    setState(() {
      _isAddingDestination = true;
    });

    try {
      // Load destinations before adding.
      await _destinationRepository.loadDestinations(trip.id);

      if (!mounted) return;

      // Prevent duplicate destinations.
      final existingDestinations = _destinationRepository.getDestinations(
        trip.id,
      );

      final alreadyExists = existingDestinations.any(
        (destination) =>
            destination.name.trim() == (place['name'] as String).trim(),
      );

      if (alreadyExists) {
        _showMessage('هذه الوجهة موجودة بالفعل في رحلة ${trip.name}');

        return;
      }

      // Save destination through repository.
      _destinationRepository.addDestination(
        tripId: trip.id,
        name: place['name'] as String,
        address: '${place['name']}، ${place['country']}',
        description: '${place['description']} (إحداثيات تقريبية لمركز المدينة)',
        latitude: (place['latitude'] as num).toDouble(),
        longitude: (place['longitude'] as num).toDouble(),
      );

      debugPrint('MASARI EXPLORE: ${place['name']} added to ${trip.name}');

      _showMessage('تمت إضافة ${place['name']} إلى رحلة ${trip.name}');
    } on ArgumentError catch (error) {
      _showMessage(error.message.toString());
    } on StateError catch (error) {
      _showMessage(error.message);
    } catch (error, stackTrace) {
      debugPrint('EXPLORE ADD DESTINATION ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      _showMessage('تعذر إضافة الوجهة. حاول مرة أخرى.');
    } finally {
      if (mounted) {
        setState(() {
          _isAddingDestination = false;
        });
      }
    }
  }

  // ====================================================
  // BUILD
  // ====================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            _buildSearchField(),
            _buildCategories(),
            Expanded(child: _buildPlaces()),
          ],
        ),
      ),
    );
  }

  // ====================================================
  // HEADER
  // ====================================================

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 25),
      decoration: const BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.explore_outlined, color: Colors.white, size: 38),

          const SizedBox(height: 15),

          const Text(
            'اكتشف أماكن جديدة!',
            style: TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 7),

          const Text(
            'ابحث عن وجهتك القادمة واستمتع برحلتك.',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
        ],
      ),
    );
  }

  // ====================================================
  // SEARCH FIELD
  // ====================================================

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 12),
      child: TextField(
        controller: _searchController,
        textDirection: TextDirection.rtl,
        onChanged: (_) {
          setState(() {});
        },
        decoration: InputDecoration(
          hintText: 'ابحث عن مدينة أو وجهة...',
          prefixIcon: const Icon(Icons.search),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  // ====================================================
  // CATEGORIES
  // ====================================================

  Widget _buildCategories() {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        scrollDirection: Axis.horizontal,
        itemCount: _categories.length,
        separatorBuilder: (_, index) => const SizedBox(width: 9),
        itemBuilder: (context, index) {
          final category = _categories[index];
          final selected = _selectedCategory == category;

          return ChoiceChip(
            label: Text(category),
            selected: selected,
            onSelected: (_) {
              setState(() {
                _selectedCategory = category;
              });
            },
            selectedColor: AppColors.primary,
            backgroundColor: Colors.white,
            labelStyle: TextStyle(
              color: selected ? Colors.white : AppColors.dark,
              fontWeight: FontWeight.bold,
            ),
          );
        },
      ),
    );
  }

  // ====================================================
  // PLACES LIST
  // ====================================================

  Widget _buildPlaces() {
    final places = _filteredPlaces;

    if (places.isEmpty) {
      return const Center(
        child: Text(
          'لم يتم العثور على وجهات.',
          style: TextStyle(color: AppColors.grey),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(18),
      itemCount: places.length,
      itemBuilder: (context, index) {
        final place = places[index];

        return Container(
          margin: const EdgeInsets.only(bottom: 15),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                _showPlaceDetails(place);
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 65,
                      height: 65,
                      decoration: BoxDecoration(
                        color: AppColors.lightTeal,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Icon(
                        place['icon'] as IconData,
                        color: AppColors.primary,
                        size: 32,
                      ),
                    ),

                    const SizedBox(width: 13),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            place['name'] as String,
                            style: const TextStyle(
                              color: AppColors.dark,
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                            ),
                          ),

                          const SizedBox(height: 5),

                          Text(
                            place['country'] as String,
                            style: const TextStyle(
                              color: AppColors.grey,
                              fontSize: 12,
                            ),
                          ),

                          const SizedBox(height: 6),

                          Text(
                            place['description'] as String,
                            style: const TextStyle(
                              color: AppColors.grey,
                              fontSize: 12,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(width: 5),

                    const Icon(
                      Icons.arrow_forward_ios,
                      size: 17,
                      color: AppColors.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
