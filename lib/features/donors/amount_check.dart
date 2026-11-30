import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';

/// From ₹10 lakh up, an amount is checked before saving — one extra zero
/// turns ₹1,00,000 into ₹10,00,000.
const bigAmount = 1000000;

/// Under an amount box, like on a cheque: "₹1,50,000 · one lakh fifty
/// thousand rupees". Null when empty.
String? amountInWords(String typed) {
  final n = int.tryParse(typed.trim()) ?? 0;
  if (n <= 0) return null;
  final words = Formatters.inWords(n);
  final said = '${words[0].toUpperCase()}${words.substring(1)} rupees';
  return n >= bigAmount
      ? '${Formatters.inr(n)} · $said — check the zeros'
      : '${Formatters.inr(n)} · $said';
}

/// Before saving a very large amount, ask once. True to go ahead.
Future<bool> confirmBigAmount(BuildContext context, int amount) async {
  if (amount < bigAmount) return true;
  final words = Formatters.inWords(amount);
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('Is ${Formatters.inr(amount)} right?'),
      content: Text(
          'That’s ${words[0].toUpperCase()}${words.substring(1)} rupees. '
          'Check the receipt, cheque or UPI message before saving.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Fix the amount')),
        FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Yes, it’s right')),
      ],
    ),
  );
  return ok == true;
}
