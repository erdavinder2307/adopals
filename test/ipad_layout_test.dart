// ignore_for_file: depend_on_referenced_packages
import 'package:adopals/models/pet_model.dart';
import 'package:adopals/pet_list.dart';
import 'package:adopals/screens/authentication/login_screen.dart';
import 'package:adopals/screens/buyer_dashboard_screen.dart';
import 'package:adopals/screens/buyer_profile_screen.dart';
import 'package:adopals/screens/get_started_screen.dart';
import 'package:adopals/screens/pet_details_screen.dart';
import 'package:adopals/theme_service.dart';
import 'package:adopals/theme_service_provider.dart';
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_auth.dart';
import 'support/fake_firestore.dart';
import 'support/fake_photos.dart';

const iPhone = Size(402, 874);
const iPadPortrait = Size(1032, 1376);
const iPadLandscape = Size(1376, 1032);
const iPadMini = Size(744, 1133);
const splitNarrow = Size(375, 1032);
const splitHalf = Size(507, 1032);
const allSizes = [iPhone, iPadPortrait, iPadLandscape, iPadMini, splitNarrow, splitHalf];

final pet = PetModel.fromMap({
  'name': 'Bruno',
  'category': 'Dog',
  'breed': 'Indie',
  'gender': 'Male',
  'description': 'Bruno is a calm dog who loves long walks.',
  'photos': ['https://example.com/1.jpg', 'https://example.com/2.jpg', 'https://example.com/3.jpg'],
  'createdBy': 'giver',
  'medicalHistory': 'Healthy, vaccinated in November',
  'adoptionFee': {'careRecoveryFee': 500, 'totalFee': 500},
  'saleOrAdoptionStatus': 'Sale',
}, 'pet-1');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeAuth auth;

  setUpAll(() async {
    auth = await setUpFakeAuth();
    // Guests read publicPets.
    FirebaseFirestorePlatform.instance = FakeFirestore({
      'publicPets': {
        for (var i = 0; i < 60; i++) 'pet-$i': {'name': 'Pet $i', 'type': 'Dog', 'breed': 'Indie'},
      },
      'pets': {
        'pet-1': {'createdBy': 'giver'},
      },
      'users': {
        'giver': {'name': 'Happy Paws Animal Shelter'},
      },
    });
  });
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    auth.user = null;
  });

  Future<void> resize(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, Widget screen, Size size, {double textScale = 1, bool dark = false}) async {
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    useFakePhotos();
    tester.view.physicalSize = size;
    await tester.pumpWidget(ThemeServiceProvider(
      themeService: ThemeService(),
      child: MaterialApp(
        theme: ThemeService.themeDataFor(dark ? 'default-theme-dark' : 'default-theme'),
        home: screen,
      ),
    ));
    await tester.pumpAndSettle();
  }

  void testScreen(String description, Future<void> Function(WidgetTester tester) body) {
    testWidgets(description, (tester) async {
      try {
        await body(tester);
      } finally {
        debugNetworkImageHttpClientProvider = null;
      }
    });
  }

  /// The pet cards next to each other in the first row.
  int columnsShown(WidgetTester tester) {
    final top = tester.getTopLeft(find.byType(Card).first).dy;
    return find.byType(Card).evaluate().where((e) => tester.getTopLeft(find.byWidget(e.widget)).dy == top).length;
  }

  /// [finder] is no wider than a readable form and in the middle of the window.
  void expectReadable(WidgetTester tester, Finder finder) {
    final rect = tester.getRect(finder);
    expect(rect.width, lessThanOrEqualTo(560));
    expect(rect.center.dx, tester.view.physicalSize.width / 2);
  }

  group('pet list', () {
    for (final (size, columns) in [
      (iPhone, 1),
      (splitNarrow, 1),
      (splitHalf, 1),
      (iPadMini, 2),
      (iPadPortrait, 3),
      (iPadLandscape, 4),
    ]) {
      testScreen('shows $columns column(s) at $size', (tester) async {
        await open(tester, const BuyerDashboardScreen(), size);
        expect(columnsShown(tester), columns);
      });
    }

    testScreen('a card on a phone is as wide as before', (tester) async {
      await open(tester, const BuyerDashboardScreen(), iPhone);
      expect(tester.getSize(find.byType(TextField)).width, 402 - 32);
      expect(tester.getSize(find.byType(TabBar)).width, 402 - 32);
      expect(tester.getSize(find.widgetWithText(Card, 'Pet 0')).width, 402 - 32);
    });

    testScreen('search and tabs are not stretched on an iPad', (tester) async {
      await open(tester, const BuyerDashboardScreen(), iPadLandscape);
      // In line with the first column of pets.
      final firstCard = tester.getRect(find.widgetWithText(Card, 'Pet 0'));
      for (final type in [TextField, TabBar]) {
        final rect = tester.getRect(find.byType(type));
        expect(rect.width, 560);
        expect(rect.left, closeTo(firstCard.left, 4));
      }
    });

    testScreen('large text gets fewer columns', (tester) async {
      await open(tester, const BuyerDashboardScreen(), iPadLandscape, textScale: 2);
      expect(columnsShown(tester), 2);
    });

    testScreen('the last row keeps its cards in the columns', (tester) async {
      await open(
        tester,
        Scaffold(
          body: PetCardList(itemCount: 5, itemBuilder: (context, i) => Card(child: Text('Card $i'))),
        ),
        iPadPortrait,
      );
      Finder card(int i) => find.widgetWithText(Card, 'Card $i');
      expect(find.byType(Card), findsNWidgets(5));
      expect(tester.getRect(card(4)).left, tester.getRect(card(1)).left);
      expect(tester.getSize(card(4)), tester.getSize(card(1)));
    });

    testScreen('rotation keeps the search text', (tester) async {
      await open(tester, const BuyerDashboardScreen(), iPadPortrait);
      await tester.enterText(find.byType(TextField), 'Pet 1');
      await tester.pumpAndSettle();
      await resize(tester, iPadLandscape);
      await resize(tester, splitNarrow);
      expect(find.widgetWithText(TextField, 'Pet 1'), findsOneWidget);
      expect(find.text('Pet 10'), findsOneWidget);
      expect(find.text('Pet 2'), findsNothing);
    });

    testScreen('rotation and Split View keep the place in the list', (tester) async {
      await open(tester, const BuyerDashboardScreen(), iPadLandscape);
      await tester.drag(find.byType(PetCardList), const Offset(0, -500));
      await tester.pumpAndSettle();
      final listTop = tester.getTopLeft(find.byType(PetCardList)).dy;
      int firstPet() => find
          .byType(Card)
          .evaluate()
          .where((e) => tester.getRect(find.byWidget(e.widget)).bottom > listTop)
          .map((e) => int.parse(
              (tester.widget(find.descendant(of: find.byWidget(e.widget), matching: find.textContaining('Pet '))) as Text)
                  .data!
                  .substring(4)))
          .reduce((a, b) => a < b ? a : b);
      final before = firstPet();
      expect(before, greaterThan(12));
      for (final size in [splitNarrow, iPadPortrait, iPadLandscape]) {
        await resize(tester, size);
        expect(firstPet(), closeTo(before, 4), reason: '$size');
      }
    });
  });

  group('pet page', () {
    final photos = find.byType(PageView);
    final name = find.text('Indie');

    for (final size in [iPadPortrait, iPadLandscape, iPadMini]) {
      testScreen('photo and details side by side at $size', (tester) async {
        await open(tester, PetDetailsScreen(pet: pet), size);
        final photo = tester.getRect(photos);
        expect(photo.width, (size.width - 56) / 2);
        expect(photo.height, photo.width);
        expect(tester.getRect(name).left, photo.right + 24);
        expect(tester.getRect(name).top, lessThan(photo.center.dy));
      });
    }

    for (final size in [iPhone, splitNarrow, splitHalf]) {
      testScreen('phone layout at $size', (tester) async {
        await open(tester, PetDetailsScreen(pet: pet), size);
        final photo = tester.getRect(photos);
        expect(photo.size, Size(size.width - 32, 220));
        expect(tester.getRect(name).left, photo.left);
        expect(tester.getRect(name).top, greaterThan(photo.bottom));
      });
    }

    testScreen('a pet without photos has text of a readable width', (tester) async {
      final noPhotos = PetModel.fromMap({'name': 'Kitty', 'description': 'Very calm. ' * 60}, 'pet-2');
      await open(tester, PetDetailsScreen(pet: noPhotos), iPadLandscape);
      expect(photos, findsNothing);
      expect(tester.getSize(find.text(noPhotos.description!)).width, lessThanOrEqualTo(560));
    });

    testScreen('the arrows change the photo, and rotation and Split View keep it', (tester) async {
      await open(tester, PetDetailsScreen(pet: pet), iPadPortrait);
      double page() => tester.widget<PageView>(photos).controller!.page!;

      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pumpAndSettle();
      expect(page(), 1);
      for (final size in [iPadLandscape, splitNarrow, iPadPortrait]) {
        await resize(tester, size);
        expect(page(), 1, reason: '$size');
      }
      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pumpAndSettle();
      expect(page(), 2);
    });

    testScreen('a closed large photo stays closed after rotation', (tester) async {
      await open(tester, PetDetailsScreen(pet: pet), iPadPortrait);
      await tester.tap(photos);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      await tester.tapAt(const Offset(500, 5));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      await resize(tester, iPadLandscape);
      expect(find.byType(Dialog), findsNothing);
    });

    testScreen('rotation keeps the message to the giver', (tester) async {
      auth.user = FakeUser(auth);
      await open(tester, PetDetailsScreen(pet: pet), iPadPortrait);
      await tester.tap(find.text('Request to adopt'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'We have a garden.');
      await resize(tester, iPadLandscape);
      await resize(tester, splitNarrow);
      expect(find.text('We have a garden.'), findsOneWidget);
    });
  });

  group('forms and text', () {
    testScreen('sign-in is centred and keeps the typed text', (tester) async {
      await open(tester, const LoginScreen(), iPadPortrait);
      final email = find.widgetWithText(TextFormField, 'Email');
      expectReadable(tester, email);
      await tester.enterText(email, 'adopter@example.com');
      await resize(tester, iPadLandscape);
      expectReadable(tester, email);
      await resize(tester, splitNarrow);
      expect(tester.getSize(email).width, 375 - 30);
      expect(find.text('adopter@example.com'), findsOneWidget);
    });

    testScreen('onboarding is centred and stays on its page', (tester) async {
      await open(tester, GetStartedScreen(onContinue: () {}), iPadPortrait);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      for (final size in [iPadLandscape, splitNarrow, iPadPortrait]) {
        await resize(tester, size);
        expect(find.text('Adopt a Pet').hitTestable(), findsOneWidget, reason: '$size');
      }
      expectReadable(tester, find.textContaining('Browse pets listed'));
      expect(tester.getRect(find.text('Previous')).left, greaterThan(200));
      expect(tester.getRect(find.widgetWithText(ElevatedButton, 'Next')).right, lessThan(1032 - 200));
    });

    testScreen('profile and its dialogs are not stretched', (tester) async {
      await open(tester, const BuyerProfileScreen(), iPadLandscape);
      expectReadable(tester, find.widgetWithText(Card, 'About'));
      await tester.ensureVisible(find.text('Delete Account'));
      await tester.tap(find.text('Delete Account'));
      await tester.pumpAndSettle();
      expectReadable(tester, find.descendant(of: find.byType(AlertDialog), matching: find.byType(Material)).first);
    });
  });

  group('nothing overflows', () {
    final screens = <String, Widget Function()>{
      'get started': () => GetStartedScreen(onContinue: () {}),
      'sign-in': () => const LoginScreen(),
      'pet list': () => const BuyerDashboardScreen(),
      'pet page': () => PetDetailsScreen(pet: pet),
      'profile': () => const BuyerProfileScreen(),
    };
    for (final MapEntry(key: name, value: screen) in screens.entries) {
      for (final dark in [false, true]) {
        testScreen('$name, large text, ${dark ? 'dark' : 'light'}', (tester) async {
          if (name == 'pet page') auth.user = FakeUser(auth);
          for (final size in allSizes) {
            // A new screen for every size; a RenderFlex overflow fails the test by itself.
            await tester.pumpWidget(const SizedBox());
            await open(tester, screen(), size, textScale: 2, dark: dark);
            if (name == 'get started') {
              for (var page = 1; page < 3; page++) {
                await tester.tap(find.text('Next'));
                await tester.pumpAndSettle();
              }
            }
            expect(tester.takeException(), isNull, reason: '$name at $size');
          }
        });
      }
    }
  });
}
