// Implements: LOG-008
import 'dart:math';

/// A random id for one submission (letters and digits, 24 characters). The server uses it to recognise a delivery that is uploaded
/// twice, so a dropped connection never creates a duplicate entry (LOG-008).
// @req LOG-008
String newRequestId([Random? random]) {
  final r = random ?? Random.secure();
  const alphabet = 'abcdefghijklmnopqrstuvwxyz0123456789';
  return List.generate(24, (_) => alphabet[r.nextInt(alphabet.length)]).join();
}
