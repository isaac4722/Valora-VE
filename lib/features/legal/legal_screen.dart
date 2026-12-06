/// ─── Legal: licencias de plugins y privacidad ───────────────────────────────
/// Sin cuentas, sin telemetría, sin nube: los datos viven en el teléfono.
/// Fuentes de tasas públicas consultadas en directo (dolarapi.com y
/// respaldos), nunca a través de servidores propios de terceros.
/// v40 (rescate v38 C-5): Legal ya no es la única pantalla fuera del
/// sistema — PushScreen (cabecera hairline + vuelta 44) y secciones
/// delineadas (superficie + hairline + radio 12), el patrón de Análisis.
library;

import 'package:flutter/material.dart';

import '../../widgets/ui.dart' show PushScreen;

class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PushScreen(
      title: 'Licencias y privacidad',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          _SeccionLegal(
            titulo: 'Privacidad',
            cuerpo:
                'ValoraVE no tiene cuentas, no te pide datos personales y no '
                'envía nada a servidores propios. Todo lo que registras —productos, '
                'compras, movimientos, fotos de tickets— vive en tu teléfono. '
                'Los respaldos son archivos JSON tuyos: los exportas y los '
                'importas donde quieras.\n\n'
                'Cuentas y cobro: si guardas tus datos de cobro (banco, '
                'número de cuenta, cédula y teléfono), esos datos también viven '
                'SOLO en este teléfono — el respaldo automático de Android está '
                'desactivado y puedes blindar la sección con tu huella desde '
                'Ajustes. El botón «Pago Móvil» del Conversor comparte ese '
                'mensaje como texto plano: lo reciba quien lo reciba, lo lee.\n\n'
                'Para las tasas, la app consulta en directo fuentes públicas '
                '(ve.dolarapi.com, rates.dolarvzla.com, co.dolarapi.com, mx.dolarapi.com, '
                'br.dolarapi.com, api.frankfurter.dev (respaldo MX), api.coingecko.com '
                '(tether) y el worker público de CalculaYa), con respaldos de '
                'datos.gov.co y AwesomeAPI. '
                'Esas consultas son anónimas: llevan la URL y nada más.',
          ),
          SizedBox(height: 12),
          _SeccionLegal(
            titulo: 'Sala en vivo',
            cuerpo:
                'La sala de compras usa cuatro caminos con el mismo protocolo: '
                'un relay socket.io que TÚ decides (viene en server/lista-sync '
                'del repo y se configura en Ajustes), Google Nearby Connections '
                '(WiFi-Direct/Bluetooth, sin internet), WiFi local entre pares '
                'y Bluetooth clásico. El código de la sala es lo único que '
                'compartes; no hay registro.',
          ),
          SizedBox(height: 12),
          _SeccionLegal(
            titulo: 'Licencias',
            cuerpo:
                'App: ValoraVE — código propietario de su autor. '
                'Tipografías: Inter (SIL OFL 1.1) y Space Grotesk (SIL OFL 1.1), '
                'empaquetadas localmente para que la primera ejecución sin red '
                'mantenga la misma tipografía. Plugins oficiales de pub.dev con su licencia '
                'BSD/MIT correspondiente (Flutter, provider, hive_ce, dio, '
                'uuid, csv, talker, flutter_local_notifications, entre otros).',
          ),
        ],
      ),
    );
  }
}

/// Sección delineada: superficie + hairline + radio 12 (v40 · C-5) — el
/// patrón de la intro de Análisis; el cardTheme disolvía las Cards en
/// texto suelto sin jerarquía.
class _SeccionLegal extends StatelessWidget {
  const _SeccionLegal({required this.titulo, required this.cuerpo});

  final String titulo;
  final String cuerpo;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            cuerpo,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.55,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
