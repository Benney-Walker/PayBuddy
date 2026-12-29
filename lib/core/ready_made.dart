import 'models.dart';

/// A ready-made transaction listed in More. The agent adds the ones they use
/// and each then shows under "Your shortcuts" on Home.
class ReadyMade {
  const ReadyMade({required this.id, required this.name, required this.tag, required this.about, this.type});

  /// Saved in settings when added: never change it.
  final String id;
  final String name;

  /// Small second line on the Home shortcut.
  final String tag;

  /// One line in More.
  final String about;

  /// The transaction it opens. Null until its real MTN menu steps are built
  /// in: it then shows as "Coming soon" and can't be added.
  final TxnType? type;

  bool get ready => type != null;
}

/// The data bundles Ben named (29 Dec). Each is its own item.
const kReadyMade = [
  ReadyMade(
    id: 'data_bundle',
    name: 'Data bundle',
    tag: 'Normal',
    about: 'Any amount (Flexi) for a customer, paid by Mobile Money',
    type: TxnType.dataBundle,
  ),
  ReadyMade(
    id: 'midnight_bundle',
    name: 'Midnight bundle',
    tag: '12am to 5am',
    about: 'Night data for a customer, up to GH₵ 3, paid by Mobile Money',
    type: TxnType.midnightBundle,
  ),
];
