import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'pet_details_screen.dart'; // Import the PetDetailsScreen
import 'common_app_bar.dart';
import '../../theme_service.dart';
import '../../theme_service_provider.dart';
import '../adaptive_layout.dart';
import '../block_service.dart';
import '../pet_list.dart';
import '../models/pet_model.dart';
import '../auth_guard.dart';

class BuyerDashboardScreen extends StatefulWidget {
  const BuyerDashboardScreen({super.key});

  @override
  State<BuyerDashboardScreen> createState() => _BuyerDashboardScreenState();
}

class _BuyerDashboardScreenState extends State<BuyerDashboardScreen> {
  int _selectedTabIndex = 0;
  String _searchQuery = '';
  bool _isLoading = false;
  bool _loadFailed = false;
  String _petsLabel = 'All Pets';
  List<PetModel> _pets = [];
  List<PetModel> _allPets = [];
  List<PetModel> _favoritePets = [];
  List<PetModel> _recentlyViewedPets = [];
  String _userName = 'Pet Parent';
  String? _userId; // TODO: Set this from auth
  List<String> _favoritePetIds = [];
  late ThemeService _themeService;
  bool _themeServiceInitialized = false;
  final _secureStorage = const FlutterSecureStorage();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_themeServiceInitialized) {
      _themeService = ThemeServiceProvider.of(context)!.themeService;
      _themeService.loadThemeFromDB();
      _themeServiceInitialized = true;
    }
  }

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _userId = user.uid;
      _userName = user.displayName ?? user.email?.split('@').first ?? 'Pet Parent';
    }
    // Signed-out visitors browse as guests (App Review 5.1.1): no redirect to login.
    BlockService.instance.addListener(_onBlockedChanged);
    _initializeDashboard();
  }

  @override
  void dispose() {
    BlockService.instance.removeListener(_onBlockedChanged);
    super.dispose();
  }

  void _onBlockedChanged() {
    if (!mounted) return;
    setState(() {
      _allPets = filterBlockedPets(_allPets, BlockService.instance.blockedIds);
      _applyTabFilter();
    });
  }

  Future<void> _initializeDashboard() async {
    setState(() => _isLoading = true);
    try {
      await _fetchFavoritePetIds();
    } catch (e) {
      // The pet list still works without the saved pets.
      debugPrint('Could not load favorites: $e');
    }
    await BlockService.instance.load();
    await _fetchPets();
    //await _fetchRecentlyViewedPets();
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _fetchPets() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    try {
      if (_userId == null) {
        // Firestore rules allow /pets reads only when signed in; guests read the
        // public projection (publicPets: featured pets, safe fields only).
        final publicSnapshot = await FirebaseFirestore.instance.collection('publicPets').orderBy('createdAt', descending: true).get();
        checkPetsLoaded(isEmpty: publicSnapshot.docs.isEmpty, isFromCache: publicSnapshot.metadata.isFromCache);
        final publicPets = publicSnapshot.docs.map((doc) => PetModel.fromPublicPet(doc.data(), doc.id)).toList();
        if (!mounted) return;
        setState(() {
          _allPets = availablePets(publicPets);
          _applyTabFilter();
          _isLoading = false;
        });
        return;
      }
      final petsSnapshot = await FirebaseFirestore.instance.collection('pets').orderBy('createdAt', descending: true).get();
      checkPetsLoaded(isEmpty: petsSnapshot.docs.isEmpty, isFromCache: petsSnapshot.metadata.isFromCache);
      final pets = petsSnapshot.docs.map((doc) {
        final data = doc.data();
        // Defensive: ensure all required fields are present and types are correct
        return PetModel.fromMap(data, doc.id, favoritePetIds: _favoritePetIds, viewerId: _userId);
      }).where((pet) => pet != null).toList();
      if (!mounted) return;
      setState(() {
        _allPets = filterBlockedPets(availablePets(pets), BlockService.instance.blockedIds);
        _applyTabFilter();
        _isLoading = false;
      });
    } catch (e, st) {
      debugPrint('Error fetching pets: $e\n$st');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadFailed = true;
      });
    }
  }

  Future<void> _fetchFavoritePetIds() async {
    if (_userId == null) return;
    final favSnapshot = await FirebaseFirestore.instance.collection('favorites').where('userId', isEqualTo: _userId).get();
    setState(() {
      _favoritePetIds = favSnapshot.docs.map((doc) => doc['petId'] as String).toList();
      _favoritePets = _allPets.where((p) => _favoritePetIds.contains(p.id)).toList();
    });
  }

  /// The pet page can save or remove a pet: update the hearts and the Favorites tab after coming back.
  Future<void> _refreshFavorites() async {
    if (!mounted || _userId == null) return;
    try {
      await _fetchFavoritePetIds();
    } catch (e) {
      debugPrint('Could not refresh favorites: $e');
      return;
    }
    if (!mounted) return;
    setState(_applyTabFilter);
  }

  Future<void> _fetchRecentlyViewedPets() async {
    if (_userId == null) return;
    final recentSnapshot = await FirebaseFirestore.instance
        .collection('recently-viewed-pets')
        .where('userId', isEqualTo: _userId)
        .orderBy('timestamp', descending: true)
        .limit(5)
        .get();
    final petIds = recentSnapshot.docs.map((doc) => doc['petId'] as String).toList();
    if (petIds.isEmpty) {
      setState(() => _recentlyViewedPets = []);
      return;
    }
    final petsSnapshot = await FirebaseFirestore.instance.collection('pets').where(FieldPath.documentId, whereIn: petIds).get();
    setState(() {
      _recentlyViewedPets = filterBlockedPets(
        petsSnapshot.docs.map((doc) => PetModel.fromMap(doc.data(), doc.id, favoritePetIds: _favoritePetIds, viewerId: _userId)).toList(),
        BlockService.instance.blockedIds,
      );
    });
  }

  void _onSearchChanged(String value) {
    setState(() {
      _searchQuery = value;
      _applyTabFilter();
    });
  }

  void _onTabChanged(int index) {
    if (index == 1 && _userId == null) {
      showSignInPrompt(context, message: 'Sign in to save and see your favorite pets.');
    }
    setState(() {
      _selectedTabIndex = index;
      _applyTabFilter();
    });
  }

  void _applyTabFilter() {
    if (_selectedTabIndex == 0) {
      _petsLabel = 'All Pets';
      _pets = _allPets;
    } else {
      _petsLabel = 'Favorite Pets';
      _pets = _allPets.where((p) => _favoritePetIds.contains(p.id)).toList();
    }
    // Ensure search filter is applied after tab filter
    if (_searchQuery.isNotEmpty) {
      _pets = _pets.where((pet) => (pet.name ?? '').toLowerCase().contains(_searchQuery.toLowerCase())).toList();
    }
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    await _secureStorage.delete(key: 'email');
    await _secureStorage.delete(key: 'password');
    if (mounted) {
      Navigator.of(context).pushReplacementNamed('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: _selectedTabIndex,
      child: Scaffold(
        appBar: CommonAppBar(
          currentUserRole: 'buyer',
          cartCount: _favoritePetIds.length,
          notificationCount: 0,
          userName: _userName,
          userImage: null,
          // v1 is adopter-only: dead actions (cart, notifications, Pet Giver
          // register/switch) are left null so CommonAppBar does not render them.
          onCartTap: null,
          onProfileTap: () {},
          onThemeTap: () {
            setState(() {
              final current = _themeService.activeTheme;
              final isDark = _themeService.isDarkTheme;
              final newTheme = isDark
                  ? current.replaceAll('-dark', '')
                  : '${current}-dark';
              _themeService.setActiveTheme(newTheme);
            });
          },
          onNotificationTap: null,
          onLogoTap: () {},
          onLogout: _logout,
          onSwitchRole: null,
          onRegisterSeller: null,
          isSeller: false,
          isDarkTheme: _themeService.isDarkTheme,
          themes: ThemeService.themes,
          onThemeChange: (theme) {
            setState(() {
              _themeService.setActiveTheme(theme);
            });
          },
        ),
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Find your furry forever friend. Explore Adopals today.', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Flexible(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: readableWidth),
                            child: TextField(
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.search),
                                hintText: 'Search for the pets',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(30)),
                              ),
                              onChanged: _onSearchChanged,
                            ),
                          ),
                        ),
                        // Filter button hidden until the filter dialog exists.
                      ],
                    ),
                    const SizedBox(height: 16),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: readableWidth),
                      child: TabBar(
                        onTap: _onTabChanged,
                        labelColor: Colors.purple,
                        unselectedLabelColor: Colors.grey,
                        indicatorColor: Colors.purple,
                        tabs: const [
                          Tab(text: 'All Pets'),
                          Tab(text: 'Favorites'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(_petsLabel, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Expanded(
                      child: _isLoading
                          ? const Center(child: CircularProgressIndicator())
                          : _pets.isEmpty
                              ? PetListMessage(
                                  text: petListMessage(
                                    loadFailed: _loadFailed,
                                    searching: _searchQuery.isNotEmpty,
                                    favorites: _selectedTabIndex == 1,
                                    signedIn: _userId != null,
                                  ),
                                  onRetry: _loadFailed ? _initializeDashboard : null,
                                )
                              : PetCardList(
                                  itemCount: _pets.length,
                                  itemBuilder: (context, index) {
                                    final pet = _pets[index];
                                    return Card(
                                      margin: const EdgeInsets.symmetric(vertical: 8),
                                      child: ListTile(
                                        leading: (pet.thumbnails != null && pet.thumbnails!.isNotEmpty)
                                            ? CircleAvatar(backgroundImage: NetworkImage(pet.thumbnails![0]))
                                            : (pet.photos != null && pet.photos!.isNotEmpty)
                                                ? CircleAvatar(backgroundImage: NetworkImage(pet.photos![0]))
                                                : CircleAvatar(child: Text((pet.name != null && (pet.name?.isNotEmpty ?? false)) ? pet.name![0] : '?')),
                                        title: Text(pet.name ?? ''),
                                        subtitle: Text(pet.breed ?? ''),
                                        trailing: Icon(
                                          _favoritePetIds.contains(pet.id) ? Icons.favorite : Icons.favorite_border,
                                          color: _favoritePetIds.contains(pet.id) ? Colors.red : null,
                                        ),
                                        onTap: () async {
                                          // Navigate to pet details screen
                                          await Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) => PetDetailsScreen(
                                                pet: pet,
                                                userId: _userId,
                                                isFavorite: _favoritePetIds.contains(pet.id),
                                              ),
                                            ),
                                          );
                                          await _refreshFavorites();
                                        },
                                      ),
                                    );
                                  },
                                ),
                    ),
                  ],
                ),
              ),
            ),
            // Side content: Recently Viewed
            // Expanded(
            //   flex: 1,
            //   child: Padding(
            //     padding: const EdgeInsets.all(16.0),
            //     child: Column(
            //       crossAxisAlignment: CrossAxisAlignment.start,
            //       children: [
            //         Text('Recently Viewed', style: Theme.of(context).textTheme.titleMedium),
            //         const SizedBox(height: 8),
            //         Expanded(
            //           child: _recentlyViewedPets.isEmpty
            //               ? const Text('No records found.')
            //               : ListView(
            //                   children: _recentlyViewedPets
            //                       .map((pet) => ListTile(
            //                             leading: CircleAvatar(child: Text(pet.name[0])),
            //                             title: Text(pet.name),
            //                             subtitle: Text(pet.breed ?? ''),
            //                           ))
            //                       .toList(),
            //                 ),
            //         ),
            //         if (_recentlyViewedPets.length < _allPets.length)
            //           TextButton(
            //             onPressed: () {
            //               // TODO: Load more recently viewed
            //             },
            //             child: const Text('Load More'),
            //           ),
            //       ],
            //     ),
            //   ),
            // ),
          ],
        ),
        // Chat FAB hidden until chat exists.
      ),
    );
  }
}
