import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/json/json_object.dart';
import '../domain/portfolio.dart';
import '../domain/portfolio_repository.dart';

/// Reads `private/portfolio`, which the security rules only expose to the
/// lab owner. Any other account gets `permission-denied` -> null.
class FirestorePortfolioRepository implements PortfolioRepository {
  const FirestorePortfolioRepository();

  @override
  Future<Portfolio?> fetchPortfolio() async {
    try {
      final snap = await FirebaseFirestore.instance
          .doc('private/portfolio')
          .get();
      final data = snap.data();
      return data == null ? null : Portfolio.fromJson(data);
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return null;
      throw PortfolioLoadFailure(e);
    } on JsonContractException catch (e) {
      throw PortfolioLoadFailure(e);
    }
  }
}
