/// Tests de formato es-VE (§3.3): números, fechas, parsers tolerantes,
/// búsqueda sin acentos y CSV.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:valorave/core/currencies.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/fmt.dart';
import 'package:flutter/material.dart';
import 'package:valorave/features/tickets/tickets_screen.dart'
    show pesoGaleriaFmt;
import 'package:valorave/core/theme.dart';
import 'package:valorave/widgets/ui.dart';

void main() {
  group('fmtNum es-VE', () {
    test('punto de miles y coma decimal', () {
      expect(fmtNum(1234.56), '1.234,56');
      expect(fmtNum(1000000, decimals: 0), '1.000.000');
      expect(fmtNum(0.5, decimals: 2), '0,50');
      expect(fmtNum(-5.5), '−5,50');
    });

    test('smartDecimals: COP 0 · <1 → 4 · resto moneda', () {
      expect(smartDecimals(4200000, CurrencyX.from('COP')), 0);
      expect(smartDecimals(0.5, CurrencyX.from('USD')), 4);
      expect(smartDecimals(915.38, CurrencyX.from('USD')), 2);
    });

    test('fmtRate: ≥100 → 2 · ≥1 → 4 · <1 → 6', () {
      expect(fmtRate(915.381234), '915,38');
      expect(fmtRate(43.401234), '43,4012');
      expect(fmtRate(0.5), '0,500000');
    });

    test('fmtEurRate: siempre 4 decimales', () {
      expect(fmtEurRate(43.4), '43,4000');
    });

    test('v27 · precisión elegida: 2/3/4 decimales', () {
      expect(fmtRatePrecise(919.8227, 2), '919,82');
      expect(fmtRatePrecise(919.8227, 3), '919,823');
      expect(fmtRatePrecise(919.8227, 4), '919,8227');
      expect(fmtMoneyPrecise(1234.5, Currency.usd, 2), '1.234,50');
      expect(fmtMoneyPrecise(1234.5, Currency.usd, 4), '1.234,5000');
      // COP conserva 0 decimales por formato local.
      expect(fmtMoneyPrecise(4200000, Currency.cop, 4), '4.200.000');
    });

    test('fmtPct con signo', () {
      expect(fmtPct(2.14), '+2,1 %');
      expect(fmtPct(-3.2), '−3,2 %');
    });
  });

  group('fechas es-VE', () {
    test('fmtDate «02-feb-2026»', () {
      expect(fmtDate(DateTime(2026, 2, 2)), '02-feb-2026');
    });

    test('fmtDateLong completo', () {
      // sábado 6 de septiembre de 2026
      expect(
        fmtDateLong(DateTime(2026, 9, 5)),
        'sábado, 5 de septiembre de 2026',
      );
    });

    test('timeAgo: instantes/min/horas/días', () {
      final now = DateTime(2026, 9, 10, 12);
      expect(timeAgo(now, now), 'hace instantes');
      expect(
        timeAgo(now.subtract(const Duration(minutes: 5)), now),
        'hace 5 min',
      );
      expect(timeAgo(now.subtract(const Duration(hours: 3)), now), 'hace 3 h');
      expect(timeAgo(now.subtract(const Duration(days: 2)), now), 'hace 2 d');
    });

    test('saludo por hora', () {
      expect(saludo(DateTime(2026, 1, 1, 9)), 'Buenos días');
      expect(saludo(DateTime(2026, 1, 1, 14)), 'Buenas tardes');
      expect(saludo(DateTime(2026, 1, 1, 21)), 'Buenas noches');
    });
  });

  group('parsers tolerantes (§3.3)', () {
    test('parseLocaleNum acepta formatos mixtos', () {
      expect(parseLocaleNum('1.234,56'), 1234.56);
      expect(parseLocaleNum('1234.56'), 1234.56);
      expect(parseLocaleNum('1.234'), 1234); // separador de miles
      expect(parseLocaleNum('1234'), 1234);
      expect(parseLocaleNum('\$915,38'), 915.38);
      expect(parseLocaleNum('Bs. 40'), 40);
      expect(parseLocaleNum('−5'), -5);
      expect(parseLocaleNum(''), isNull);
      expect(parseLocaleNum('abc'), isNull);
      expect(parseLocaleNum(null), isNull);
    });

    test('v19.6: punto con 3+ dígitos detrás es miles (bug del conversor)', () {
      // El 5.º dígito tecleado sobre «4.000» deja «4.0000»: eso son 40
      // mil, no «4,0000» = 4 (regla idéntica a MoneyField._canon).
      expect(parseLocaleNum('4.0000'), 40000);
      expect(parseLocaleNum('40.0000'), 400000); // 6.º dígito
      expect(parseLocaleNum('400.000'), 400000);
      expect(parseLocaleNum('4.000.000'), 4000000); // varios puntos
      // Cero inicial = decimal explícito: «0.0001» es una tasa chiquita.
      expect(parseLocaleNum('0.0001'), closeTo(0.0001, 1e-9));
      // 1-2 dígitos tras el punto siguen siendo decimales (hábito EN).
      expect(parseLocaleNum('3.5'), 3.5);
      expect(parseLocaleNum('3.25'), 3.25);
    });

    test('parseDateField ISO', () {
      expect(parseDateField('2026-09-10'), DateTime(2026, 9, 10));
      expect(parseDateField('nada'), isNull);
      expect(parseDateField(null), isNull);
    });
  });

  group('búsqueda sin acentos (fold)', () {
    test('fold normaliza acentos y mayúsculas', () {
      expect(fold('HIGIENE'), 'higiene');
      expect(fold('Alimentación'), 'alimentacion');
      expect(fold('píceas'), 'piceas');
    });

    test('coincidencias sin acentos', () {
      expect(fold('Café molido'.toLowerCase()).contains(fold('cafe')), isTrue);
    });
  });

  group('CSV (toCSV/parseCSV)', () {
    test('round-trip con delimitador coma', () {
      final rows = [
        ['Producto', 'Precio'],
        ['Café "especial"', '9,50'],
      ];
      final text = toCSV(rows);
      final parsed = parseCSV(text);
      expect(parsed[0][0], 'Producto');
      expect(parsed[1][0], 'Café "especial"');
    });

    test('delimitador punto y coma (Excel es-VE)', () {
      final parsed = parseCSV('a;b\nc;d');
      expect(parsed.length, 2);
      expect(parsed[1], ['c', 'd']);
    });

    test('salto de línea embebido en comillas', () {
      final parsed = parseCSV('a,"línea1\nlínea2",c');
      expect(parsed[0][1], 'línea1\nlínea2');
      expect(parsed[0][2], 'c');
    });

    test('v20.4: round-trip RFC 4180 con CRLF (csv package)', () {
      final rows = [
        ['Producto', 'Nota'],
        ['Café "especial"', 'línea1\nlínea2, con coma'],
      ];
      final text = toCSV(rows); // ListToCsv/CsvEncoder usa CRLF (RFC 4180)
      expect(text.contains('\r\n'), isTrue);
      final parsed = parseCSV(text);
      expect(parsed[1][0], 'Café "especial"');
      expect(parsed[1][1], 'línea1\nlínea2, con coma');
    });

    test('BOM se descarta', () {
      final parsed = parseCSV('\ufeffa,b');
      expect(parsed[0][0], 'a');
    });
  });

  group('presentationLabel', () {
    test('peso 1000 g → «1 kg»', () {
      final p = Product(
        id: '1',
        name: 'Harina',
        category: ProductCategory.alimentos,
        presentation: Presentation.weight,
        size: 1000,
        createdAt: DateTime(2026),
        records: const [],
      );
      expect(presentationLabel(p), '1 kg');
    });

    test('volumen 2000 ml → «2 L»', () {
      final p = Product(
        id: '2',
        name: 'Refresco',
        category: ProductCategory.bebidas,
        presentation: Presentation.volume,
        size: 2000,
        createdAt: DateTime(2026),
        records: const [],
      );
      expect(presentationLabel(p), '2 L');
    });
  });

  group(
    'Moneda: símbolo SIEMPRE después del número (v28 · orden del dueño)',
    () {
      test('USD: «915,38 \$»', () {
        expect(fmtCurrency(915.38, Currency.usd), '915,38 \$');
      });
      test('Bs: «10.000,00 Bs» — punto de miles, coma decimal', () {
        expect(fmtCurrency(10000, Currency.ves), '10.000,00 Bs');
      });
      test('COP 0 decimales: «4.200.000 COP»', () {
        expect(fmtCurrency(4200000, Currency.cop), '4.200.000 COP');
      });
    },
  );

  // ── Migrado de v49_test.dart (ronda v49 · Fase 4) ──
  group('v49 B-2 · peso de la galería con coma es-VE', () {
    test('«0,5 MB» y «≤0,1», nunca punto decimal', () {
      expect(pesoGaleriaFmt(0.5), '0,5');
      expect(pesoGaleriaFmt(0.05), '≤0,1');
      expect(pesoGaleriaFmt(12.34), '12,3');
      expect(pesoGaleriaFmt(104.5), '104,5');
    });
  });

  // ── Migrado de v50_test.dart (ronda v50 · Fase 4) ──
  group('v50 · lectura facilitada (fmtDocVe · fmtPhoneVe · fmtDigits4)', () {
    test('C.I legible: «V12345678» → «V-12.345.678»', () {
      expect(fmtDocVe('V12345678'), 'V-12.345.678');
      expect(fmtDocVe('E456789'), 'E-456.789');
      expect(fmtDocVe('12345678'), '12.345.678');
      expect(fmtDocVe('V-12.345.678'), 'V-12.345.678'); // idempotente
      expect(fmtDocVe(''), '');
    });

    test('Teléfono legible: «04141234567» → «0414-123 4567»', () {
      // v53: los 7 restantes viajan 3+4 con espacio — como lo pinta
      // cualquier app bancaria al confirmar la operación.
      expect(fmtPhoneVe('04141234567'), '0414-123 4567');
      expect(fmtPhoneVe('0412-123 4567'), '0412-123 4567'); // idempotente
      expect(fmtPhoneVe('02121234567'), '0212-123 4567');
      expect(fmtPhoneVe(''), '');
    });

    test('Cuentas largas agrupadas de 4 en 4; cortas intactas', () {
      expect(
        fmtAccountNumber('01020000000000000000', 'VE'),
        '0102 0000 0000 0000 0000',
      );
      expect(fmtAccountNumber('123456789', 'US'), '123456789'); // routing
      expect(
        fmtAccountNumber('032180001234567890', 'MX'),
        '0321 8000 1234 5678 90',
      );
    });

    test('docDisplay junta el TIPO elegido con el número', () {
      expect(docDisplay('VE', 'V', '12345678'), 'V-12.345.678');
      // Sin tipo (respaldo viejo): el prefijo del propio docId manda.
      expect(docDisplay('VE', '', 'V12345678'), 'V-12.345.678');
      expect(docDisplay('CO', 'CC', '1020304050'), 'CC 1.020.304.050');
      expect(docDisplay('MX', '', 'XAXX010101000'), 'XAXX010101000');
    });
  });

  // ── Migrado de v51_test.dart (ronda v51 · Fase 4) ──
  group('B-6 · ⌫ anuncia el borrado antes del cursor', () {
    testWidgets('label del teclado alineado con el contrato v50', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Center(
              child: VeKeypad(onKey: noopKeyV51, onClear: noopV51),
            ),
          ),
        ),
      );
      final handle = tester.ensureSemantics();
      // Con onClear el label es la forma LARGA (mantener pulsado).
      expect(
        find.bySemanticsLabel(RegExp('Borrar el dígito anterior al cursor')),
        findsOneWidget,
      );
      handle.dispose();
    });
  });
}

// ── Helpers de la ronda v51 (migrados de v51_test.dart) ──
void noopV51() {}

void noopKeyV51(String _) {}

const RateContext ctxDemoV51 = RateContext(
  rates: {'ves-bcv': 40.0, 'usdt-ves': 42.0, 'ves-manual': 0},
  selected: {},
);
