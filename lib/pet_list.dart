import 'package:flutter/material.dart';

import 'models/pet_model.dart';

/// Status values that mean a pet is no longer up for adoption. Same list as the
/// website (functions/public_pets.py and firestore.rules).
const Set<String> _goneStatuses = {'adopted', 'sold', 'out of stock'};

/// False once a pet is adopted. A pet with a pending request is still listed, as on the website.
bool isPetAvailable(PetModel pet) =>
    !_goneStatuses.contains(pet.availabilityStatus.trim().toLowerCase()) &&
    !_goneStatuses.contains((pet.saleOrAdoptionStatus ?? '').trim().toLowerCase());

List<PetModel> availablePets(List<PetModel> pets) => pets.where(isPetAvailable).toList();

/// Offline, Firestore does not fail: it answers from the phone's cache, which is empty on a first start.
/// Throws in that case, so the list shows an error instead of "no pets".
void checkPetsLoaded({required bool isEmpty, required bool isFromCache}) {
  if (isEmpty && isFromCache) throw StateError('Pets not loaded: offline and nothing cached');
}

/// What an empty pet list says, so a failed load never looks like "no pets".
String petListMessage({
  required bool loadFailed,
  required bool searching,
  required bool favorites,
  required bool signedIn,
}) {
  if (loadFailed) return 'Could not load the pets. Check your internet connection and try again.';
  if (searching) return 'No pets match your search.';
  if (favorites) {
    return signedIn ? 'You have not saved any pets yet.' : 'Sign in to save and see your favorite pets.';
  }
  return signedIn
      ? 'No pets are listed right now. Please check again soon.'
      : 'No featured pets right now. Sign in to see all pets.';
}

/// Centered text for an empty pet list, with "Try again" after a failed load.
class PetListMessage extends StatelessWidget {
  const PetListMessage({super.key, required this.text, this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
            ],
          ],
        ),
      ),
    );
  }
}

/// A pet card needs about this much width; larger text needs more.
const double _petCardWidth = 300;

/// The pet cards: one column on a phone, more when [width] has room for them.
int petColumns(double width, TextScaler textScaler) {
  final scale = textScaler.scale(16) / 16;
  return (width / (_petCardWidth * (scale > 1 ? scale : 1))).floor().clamp(1, 6);
}

/// Scrolling pet cards in [petColumns] columns.
class PetCardList extends StatefulWidget {
  const PetCardList({super.key, required this.itemCount, required this.itemBuilder});

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  State<PetCardList> createState() => _PetCardListState();
}

class _PetCardListState extends State<PetCardList> {
  int? _columns;

  /// The same pets sit at another height when the number of columns changes (rotation, Split View): scroll there.
  void _keepPlace(int columns) {
    final oldColumns = _columns;
    _columns = columns;
    if (oldColumns == null || oldColumns == columns) return;
    final controller = PrimaryScrollController.of(context);
    if (!controller.hasClients) return;
    final offset = controller.offset * oldColumns / columns;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !controller.hasClients) return;
      controller.jumpTo(offset.clamp(0.0, controller.position.maxScrollExtent));
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = petColumns(constraints.maxWidth, MediaQuery.textScalerOf(context));
        _keepPlace(columns);
        return ListView.builder(
          primary: true,
          itemCount: (widget.itemCount / columns).ceil(),
          itemBuilder: (context, row) {
            if (columns == 1) return widget.itemBuilder(context, row);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                for (var i = row * columns; i < (row + 1) * columns; i++)
                  Expanded(child: i < widget.itemCount ? widget.itemBuilder(context, i) : const SizedBox.shrink()),
              ],
            );
          },
        );
      },
    );
  }
}
