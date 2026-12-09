/// ─── Insignia de banco (v44: teja blanca + hairline + logo real) ─────────
library;

import 'package:flutter/material.dart';
import '../core/banks_ve.dart';

class BankBadge extends StatelessWidget {
  const BankBadge({super.key, required this.bank, this.size = 32});
  final String bank;
  final double size;

  @override
  Widget build(BuildContext context) {
    final asset = bankBadgeAsset(bank);
    final color = Color(bankBrandColor(bank));
    final initials = bankInitials(bank);
    final border = Theme.of(context).colorScheme.outlineVariant;
    return Semantics(
      label: bank,
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.24),
          border: Border.all(color: border.withValues(alpha: 0.7), width: 0.5),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.24 - 0.5),
          child: ColoredBox(
            color: Colors.white,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: color.withValues(alpha: 0.10),
                  child: Center(
                    child: Text(
                      initials,
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: 'SpaceGrotesk',
                        fontSize: size * (initials.length > 3 ? 0.22 : 0.29),
                        fontWeight: FontWeight.w700,
                        color: color,
                        height: 1,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                ),
                if (asset != null)
                  Image.asset(
                    asset,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ZelleBadge extends StatelessWidget {
  const ZelleBadge({super.key, this.size = 32});
  final double size;

  @override
  Widget build(BuildContext context) {
    final border = Theme.of(context).colorScheme.outlineVariant;
    return Semantics(
      label: 'Zelle',
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(size * 0.24),
          border: Border.all(color: border.withValues(alpha: 0.7), width: 0.5),
        ),
        padding: EdgeInsets.all(size * 0.14),
        child: Image.asset(
          kZelleBadgeAsset,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const Icon(
            Icons.account_balance_wallet_outlined,
            color: Color(0xFF6D1EDB),
          ),
        ),
      ),
    );
  }
}
