import 'models.dart';

/// A ready-made USSD code listed in More. The agent adds the ones they use and
/// each then shows next to Airtime on Home.
class ReadyMade {
  const ReadyMade({required this.id, required this.name, required this.about, this.type});

  /// Saved in settings when added: never change it.
  final String id;
  final String name;

  /// One line in More.
  final String about;

  /// The transaction it opens. Null until its real MTN menu steps are built
  /// in: it then shows as "Coming soon" and can't be added.
  final TxnType? type;

  bool get ready => type != null;
}

/// The data bundles Ben named (29 Dec), each paid by MoMo or by airtime (30
/// Dec). Each is its own item: agents add either way of paying, or both.
const kReadyMade = [
  ReadyMade(id: 'data_bundle', name: 'Data bundle', about: 'Any amount, GH₵ 0.03 to 399', type: TxnType.dataBundle),
  ReadyMade(
    id: 'midnight_bundle',
    name: 'Midnight bundle',
    about: 'Night data, up to GH₵ 3',
    type: TxnType.midnightBundle,
  ),
  ReadyMade(
    id: 'data_bundle_airtime',
    name: 'Data bundle',
    about: 'Any amount, GH₵ 0.03 to 399',
    type: TxnType.dataBundleAirtime,
  ),
  ReadyMade(
    id: 'midnight_bundle_airtime',
    name: 'Midnight bundle',
    about: 'Night data, up to GH₵ 3',
    type: TxnType.midnightBundleAirtime,
  ),
  // Ben, 1 Jan: moved off the balance card. Agents who want it add it here.
  ReadyMade(
    id: 'commission',
    name: 'Check commission',
    about: 'Shows your commission balance. No money moves.',
    type: TxnType.commission,
  ),
];
