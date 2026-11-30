import 'package:flutter/material.dart';

import '../models.dart';

/// How files are grouped on the profile.
enum DocGroup {
  papers('Papers', Icons.folder_copy_outlined),
  medical('Medical', Icons.medical_information_outlined),
  media('Photos & videos', Icons.perm_media_outlined);

  const DocGroup(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// A kind of document. One list for admission and the profile, so a paper
/// asked for at the gate can always be added later too.
@immutable
class DocType {
  const DocType(this.name, this.icon, this.group, this.hint,
      {this.validMonths, this.childrenOnly = false});

  final String name;
  final IconData icon;
  final DocGroup group;
  final String hint;

  /// Usually valid this long — suggests an expiry date when added.
  final int? validMonths;
  final bool childrenOnly;
}

const docTypes = <DocType>[
  // Papers: identity and legal — what an inspection asks for.
  DocType('ID proof', Icons.badge_outlined, DocGroup.papers,
      'Aadhaar, voter ID, ration card…'),
  DocType('Age proof', Icons.cake_outlined, DocGroup.papers,
      'Birth certificate or school record'),
  DocType('CWC order', Icons.gavel_rounded, DocGroup.papers,
      'Child Welfare Committee order', childrenOnly: true),
  DocType('Police letter', Icons.local_police_outlined, DocGroup.papers,
      'Letter or GD entry from the station'),
  DocType('Court / PO order', Icons.balance_outlined, DocGroup.papers,
      'Order or Protection Officer letter'),
  DocType('Hospital referral', Icons.local_hospital_outlined, DocGroup.papers,
      'Referral letter from a hospital'),
  DocType('Consent & undertaking', Icons.draw_outlined, DocGroup.papers,
      'Signed by the relative or panchayat member'),
  DocType('Treatment consent', Icons.how_to_reg_outlined, DocGroup.papers,
      'Signed by the person'),
  // Medical
  DocType('Medical fitness certificate', Icons.verified_outlined,
      DocGroup.medical, 'From a government doctor', validMonths: 12),
  DocType('Prescription', Icons.receipt_long_outlined, DocGroup.medical,
      'Doctor’s prescription'),
  DocType('Lab / scan report', Icons.biotech_outlined, DocGroup.medical,
      'Blood test, X-ray, scan…'),
  DocType('Hospital discharge', Icons.assignment_turned_in_outlined,
      DocGroup.medical, 'Discharge summary after a stay'),
  DocType('Medical papers', Icons.medical_information_outlined,
      DocGroup.medical, 'Anything else medical'),
  // Life here
  DocType('Photos & videos', Icons.perm_media_outlined, DocGroup.media,
      'Arrival photo, birthdays, events'),
  DocType('Other', Icons.folder_outlined, DocGroup.papers, 'Anything else'),
];

/// The type for a file's category (old or unknown names land in Other's group).
DocType docTypeOf(String category) =>
    docTypes.where((t) => t.name == category).firstOrNull ??
    DocType(category, Icons.folder_outlined, DocGroup.papers, '');

/// Files that belong in Medical records on the Health tab.
final medicalCategories = {
  for (final t in docTypes)
    if (t.group == DocGroup.medical) t.name
};

/// Types that make sense for this resident (CWC order only for children).
List<DocType> docTypesFor(Resident r) => [
      for (final t in docTypes)
        if (!t.childrenOnly || r.careType.isMinor) t
    ];

// ------------------------------------------------------------- Papers list

enum PaperState {
  missing('Not on file'),
  expired('Expired'),
  expiring('Runs out soon'),
  unavailable('Not available'),
  onFile('On file');

  const PaperState(this.label);
  final String label;

  bool get needsAction => this == missing || this == expired;
}

/// One paper a resident should have, and where it stands.
@immutable
class PaperStatus {
  const PaperStatus(this.type, this.files, this.state,
      {this.expires, this.reason});

  final DocType type;

  /// Newest first.
  final List<Attachment> files;
  final PaperState state;
  final DateTime? expires;

  /// Why it can't be had (when [PaperState.unavailable]).
  final String? reason;
}

/// The papers this resident should have — and any other paper on file that
/// runs out — with what is missing, expired or not available.
List<PaperStatus> papersFor(Resident r, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final soon = today.add(const Duration(days: 30));
  final names = <String>[
    ...r.papersNeeded,
    // Anything with an expiry date is worth watching too.
    for (final a in r.attachments)
      if (a.expiresOn != null) a.category,
  ];
  final seen = <String>{};
  final out = <PaperStatus>[];
  for (final name in names) {
    if (!seen.add(name)) continue;
    final files = [for (final a in r.attachments) if (a.category == name) a]
      ..sort((a, b) => (b.docDate ?? b.addedAt).compareTo(a.docDate ?? a.addedAt));
    final type = docTypeOf(name);
    if (files.isEmpty) {
      final why = r.papersUnavailable[name];
      out.add(PaperStatus(type, files,
          why == null ? PaperState.missing : PaperState.unavailable,
          reason: why));
      continue;
    }
    // The newest paper decides: a renewed certificate replaces the old one.
    final exp = files.first.expiresOn;
    final state = exp == null
        ? PaperState.onFile
        : files.first.expiredOn(today)
            ? PaperState.expired
            : exp.isBefore(soon)
                ? PaperState.expiring
                : PaperState.onFile;
    out.add(PaperStatus(type, files, state, expires: exp));
  }
  // What needs doing first.
  const order = [
    PaperState.expired,
    PaperState.missing,
    PaperState.expiring,
    PaperState.unavailable,
    PaperState.onFile,
  ];
  out.sort((a, b) => order.indexOf(a.state).compareTo(order.indexOf(b.state)));
  return out;
}
