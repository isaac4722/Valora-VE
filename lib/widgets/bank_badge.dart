/// ─── Insignia de banco (v44: teja blanca + hairline + logo real) ─────────
library;

import 'package:flutter/material.dart';

import '../core/banks_ve.dart';

/// v61 (Goldfish): tinta legible para el monograma — los monogramas BR
/// pintaban el color de marca PURO sobre la teja blanca y varias marcas
/// claras quedaban bajo el 3:1 AA de componente gráfico (Banco do Brasil
/// #FAA61A 1.86:1 · Banco Inter #FF7A00 2.38:1 · BTG Pactual #00B2A9 2.39:1).
/// La tinta de iniciales se oscurece hacia el MISMO matiz hasta alcanzar
/// 3:1 sobre el blanco real de la teja (blanco + tinte de marca al 10 %);
/// el tinte del fondo y la identidad de la marca se conservan intactos.
Color _monogramInk(String bank) {
  final brand = Color(bankBrandColor(bank));
  const white = Color(0xFFFFFFFF);
  final bg = Color.lerp(white, brand, 0.10)!; // fondo real del badge
  final bgLum = bg.computeLuminance() + 0.05;
  double ratio(Color c) {
    final cLum = c.computeLuminance() + 0.05;
    final hi = bgLum > cLum ? bgLum : cLum;
    final lo = bgLum > cLum ? cLum : bgLum;
    return hi / lo;
  }

  if (ratio(brand) >= 3) return brand;
  for (final f in const [0.9, 0.8, 0.7, 0.6, 0.5, 0.45, 0.4, 0.35, 0.3, 0.25]) {
    final ink = Color.fromARGB(
      255,
      ((brand.r * f) * 255).round(),
      ((brand.g * f) * 255).round(),
      ((brand.b * f) * 255).round(),
    );
    if (ratio(ink) >= 3) return ink;
  }
  return const Color(0xFF3A3A3A);
}

class BankBadge extends StatelessWidget {
  const BankBadge({super.key, required this.bank, this.size = 32});
  final String bank;
  final double size;

  @override
  Widget build(BuildContext context) {
    final asset = bankBadgeAsset(bank);
    final color = Color(bankBrandColor(bank));
    final initials = bankInitials(bank);
    // v61 (Goldfish): las iniciales usan la tinta legible (≥3:1), el tinte
    // del fondo sigue siendo el color de marca puro al 10 %.
    final ink = _monogramInk(bank);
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
                        color: ink,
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
