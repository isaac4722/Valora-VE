/**
 * ─── Ajustes (puerto RN de settings_screen.dart) ───────────────────────────
 * País del tablero, tema, precisión de tasas, tasa manual y par manual —
 * todo lo que calibra el motor sin salir de la app.
 */

import React, { useState } from 'react';
import { Text, View } from 'react-native';
import { VeCtx, VeCard, Eyebrow, VeBtn, VeSegmented, VeInput } from '../components/kit';
import { useStore } from '../store/useStore';
import { AVG_POINT_IDS, sourceOf } from '../core/currencies';
import { fmtRate, parseLocaleNum } from '../core/fmt';
import { VE_FONT, VE_SIZE } from '../core/theme';

export function AjustesScreen({ ctx }: { ctx: VeCtx }) {
  const store = useStore();
  const [manualVes, setManualVes] = useState(
    store.settings.manualRates['ves-manual'] != null
      ? String(store.settings.manualRates['ves-manual'])
      : '',
  );
  const [manualPair, setManualPair] = useState(
    store.settings.manualPairs['USD/VES'] != null
      ? String(store.settings.manualPairs['USD/VES'])
      : '',
  );

  return (
    <View style={{ gap: 14 }}>
      {/* País del tablero */}
      <VeCard ctx={ctx} style={{ gap: 10 }}>
        <Eyebrow ctx={ctx}>País del tablero</Eyebrow>
        <VeSegmented
          value={store.settings.country as 'VE'}
          segments={[
            { value: 'VE', label: 'VE' },
            { value: 'CO', label: 'CO' },
            { value: 'MX', label: 'MX' },
            { value: 'US', label: 'US' },
            { value: 'BR', label: 'BR' },
          ]}
          onChange={(v) => void store.setCountry(v)}
          ctx={ctx}
        />
        <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.caption, color: ctx.s.mutedForeground }}>
          Elige el país para ver sus tasas primero en Inicio.
        </Text>
      </VeCard>

      {/* Tema */}
      <VeCard ctx={ctx} style={{ gap: 10 }}>
        <Eyebrow ctx={ctx}>Apariencia</Eyebrow>
        <VeSegmented
          value={store.settings.theme}
          segments={[
            { value: 'system', label: 'Sistema' },
            { value: 'light', label: 'Claro' },
            { value: 'dark', label: 'Oscuro' },
          ]}
          onChange={(t) => void store.setTheme(t)}
          ctx={ctx}
        />
      </VeCard>

      {/* Precisión de tasas */}
      <VeCard ctx={ctx} style={{ gap: 10 }}>
        <Eyebrow ctx={ctx}>Precisión de las tasas</Eyebrow>
        <VeSegmented
          value={String(store.settings.precision)}
          segments={[
            { value: '2', label: '2' },
            { value: '4', label: '4' },
            { value: '6', label: 'Completo' },
          ]}
          onChange={(v) => void store.setPrecision(Number.parseInt(v, 10))}
          ctx={ctx}
        />
        <Text style={{ fontFamily: VE_FONT.mono, fontSize: VE_SIZE.caption, color: ctx.s.mutedForeground }}>
          «Completo» muestra todos los decimales reales, sin ceros de relleno.
        </Text>
      </VeCard>

      {/* Puntos del Promedio (v50) */}
      <VeCard ctx={ctx} style={{ gap: 8 }}>
        <Eyebrow ctx={ctx}>Puntos del Promedio</Eyebrow>
        <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, color: ctx.s.mutedForeground }}>
          Las tasas que promedia tu Promedio — se recalcula al momento.
        </Text>
        {AVG_POINT_IDS.map((id) => {
          const on = store.settings.avgPoints.includes(id);
          const def = sourceOf(id)!;
          const rate = useStore.getState().board[id]?.rate ?? 0;
          const manual = store.settings.manualRates[id];
          const shown = manual != null ? manual : rate;
          return (
            <VeBtn
              key={id}
              title={`${on ? '✓ ' : ''}${id === 'ves-manual' ? 'Manual (VES)' : id === 'usdt-manual' ? 'Manual (USDT)' : def.label} · ${shown > 0 ? fmtRate(shown) : '—'}`}
              variant={on ? 'secondary' : 'ghost'}
              size="sm"
              ctx={ctx}
              onPress={() =>
                void store.setAvgPoints(
                  on
                    ? store.settings.avgPoints.filter((p) => p !== id)
                    : [...store.settings.avgPoints, id],
                )
              }
            />
          );
        })}
      </VeCard>

      {/* Tasa manual Bs por USD */}
      <VeCard ctx={ctx} style={{ gap: 8 }}>
        <Eyebrow ctx={ctx}>Tasa manual (Bs por USD)</Eyebrow>
        <VeInput
          value={manualVes}
          onChangeText={setManualVes}
          label="Tu tasa"
          placeholder="36,50"
          keyboard="decimal"
          ctx={ctx}
          onSubmitEditing={() => {
            const v = parseLocaleNum(manualVes) ?? 0;
            void store.setManualRate('ves-manual', v);
            void store.setAvgPoints([
              ...new Set([...store.settings.avgPoints, 'ves-manual']),
            ]);
          }}
        />
        <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.caption, color: ctx.s.mutedForeground }}>
          Se guarda al presionar «Listo» y entra sola a tus puntos del Promedio.
        </Text>
      </VeCard>

      {/* Par manual USD/VES (v42) */}
      <VeCard ctx={ctx} style={{ gap: 8 }}>
        <Eyebrow ctx={ctx}>Par manual USD/VES (v42)</Eyebrow>
        <VeInput
          value={manualPair}
          onChangeText={setManualPair}
          label="Tu par"
          placeholder="35"
          keyboard="decimal"
          ctx={ctx}
          onSubmitEditing={() => {
            const v = parseLocaleNum(manualPair) ?? 0;
            void store.setManualPair('USD/VES', v > 0 ? v : null);
          }}
        />
        <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.caption, color: ctx.s.mutedForeground }}>
          Si la fijas, MANDA sobre cualquier arista viva para ese par (y su inverso se deriva).
        </Text>
      </VeCard>

      {/* Acerca de */}
      <VeCard ctx={ctx}>
        <Eyebrow ctx={ctx}>Acerca de</Eyebrow>
        <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, color: ctx.s.mutedForeground, marginTop: 6 }}>
          ValoraVE (experimento React Native) — mismo motor, mismo diseño y
          mismos textos que la app Flutter. Las tasas oficiales vienen de
          DolarAPI (BCV) y el tether de CoinGecko; todo lo demás vive en tu
          teléfono.
        </Text>
      </VeCard>
    </View>
  );
}
