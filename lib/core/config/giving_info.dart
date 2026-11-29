/// How people can give to Gandhibhavan — the same details as the
/// "Donate" page on gandhibhavan.org. Change them here and every giving
/// screen in the app follows.
abstract final class GivingInfo {
  static const trustName = 'Gandhibhavan International Trust';
  static const place = 'Pathanapuram, Kollam';
  static const website = 'gandhibhavan.org/donate';

  /// UPI ID inside the trust's Federal Bank BharatQR standee.
  static const upiId = 'br121395a@fbl';

  /// The exact payload of the printed BharatQR (Federal Bank, merchant
  /// category 8398 — charitable organisations). Scans in GPay, PhonePe,
  /// Paytm, BHIM and every bank app.
  static const bharatQr =
      '00020101021102164064290101287193061661002701012871960825FDRL00010521052020000626526380010A0000005240113br121395a@fbl02031.027240010A00000052401061790505204839853033565802IN5922GANDHIBHAVAN INTERNATI6012Pathanapuram61066896956213070917905000163042A5F';

  static const banks = [
    BankAccount(
      bank: 'State Bank of India',
      short: 'SBI',
      branch: 'Pathanapuram',
      accountName: trustName,
      accountNumber: '67093277002',
      ifsc: 'SBIN0070072',
    ),
    BankAccount(
      bank: 'Federal Bank',
      short: 'Federal Bank',
      branch: 'Pathanapuram',
      accountName: trustName,
      accountNumber: '10520200006265',
      ifsc: 'FDRL0001052',
    ),
  ];

  /// Where things (rice, clothes, medicines) can be sent or dropped off.
  static const shippingAddress =
      'Gandhibhavan International Trust\nPathanapuram, Kollam, Kerala - 689695';
  static const dropOffPhones = ['+91 96050 46000', '+91 96050 47000'];

  /// The QR to show a donor. With [amount] the UPI app opens with the
  /// amount already filled in (a "dynamic" BharatQR: same payee, the
  /// amount added and the checksum recomputed).
  static String upiQr({int? amount}) {
    if (amount == null || amount <= 0) return bharatQr;
    final fields = _parse(bharatQr)
      ..removeWhere((f) => f.$1 == '63' || f.$1 == '54');
    final out = StringBuffer();
    for (final (tag, value) in fields) {
      // 11 = static QR, 12 = QR made for one payment.
      final v = tag == '01' ? '12' : value;
      out.write(_field(tag, v));
      if (tag == '53') out.write(_field('54', '$amount.00'));
    }
    out.write('6304');
    return '$out${_crc16(out.toString())}';
  }

  /// Text to send a donor on WhatsApp.
  static String shareText({int? amount, String? purpose}) {
    final b = StringBuffer()
      ..writeln('Thank you for wanting to support $trustName, $place.')
      ..writeln();
    if (amount != null && amount > 0) {
      b.writeln('Amount: ₹$amount${purpose == null ? '' : ' · $purpose'}');
      b.writeln();
    }
    b
      ..writeln('UPI (GPay, PhonePe, Paytm, BHIM): $upiId')
      ..writeln();
    for (final a in banks) {
      b
        ..writeln('${a.bank}, ${a.branch}')
        ..writeln('Account name: ${a.accountName}')
        ..writeln('Account no: ${a.accountNumber}')
        ..writeln('IFSC: ${a.ifsc}')
        ..writeln();
    }
    b
      ..writeln('Things like rice, clothes or medicines can be sent to:')
      ..writeln(shippingAddress)
      ..writeln('Drop-offs: ${dropOffPhones.join(' / ')}')
      ..writeln()
      ..write('More: $website');
    return b.toString();
  }

  // ------------------------------------------------------------ EMV QR

  static List<(String, String)> _parse(String s) {
    final out = <(String, String)>[];
    var i = 0;
    while (i + 4 <= s.length) {
      final tag = s.substring(i, i + 2);
      final len = int.parse(s.substring(i + 2, i + 4));
      out.add((tag, s.substring(i + 4, i + 4 + len)));
      i += 4 + len;
    }
    return out;
  }

  static String _field(String tag, String value) =>
      '$tag${value.length.toString().padLeft(2, '0')}$value';

  /// CRC-16/CCITT-FALSE, as EMV QR codes use.
  static String _crc16(String data) {
    var crc = 0xFFFF;
    for (final byte in data.codeUnits) {
      crc ^= byte << 8;
      for (var i = 0; i < 8; i++) {
        crc = (crc & 0x8000) != 0 ? (crc << 1) ^ 0x1021 : crc << 1;
        crc &= 0xFFFF;
      }
    }
    return crc.toRadixString(16).toUpperCase().padLeft(4, '0');
  }
}

class BankAccount {
  const BankAccount({
    required this.bank,
    required this.short,
    required this.branch,
    required this.accountName,
    required this.accountNumber,
    required this.ifsc,
  });

  final String bank;
  final String short;
  final String branch;
  final String accountName;
  final String accountNumber;
  final String ifsc;
}
