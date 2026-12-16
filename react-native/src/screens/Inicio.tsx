/**
 * ─── Inicio (puerto RN de home_screen.dart) ────────────────────────────────
 * El tablero de tasas del país: héroe con la tasa protagonista, frescura
 * SIEMPRE a la vista (v50), brecha del mercado (USDT vs BCV) y las filas
 * de las fuentes del país con su sello de categoría.
 */

import React, { useEffect } from 'react';
import { Text, View, RefreshControl } from 'react-native';
import { ScrollView } from 'react-native';
import { VeCtx, VeCard, Eyebrow, Stamp, VeBtn } from '../components/kit';
import { useStore, rateContextOf } from '../store/useStore';
import { refreshBoard } from '../store/rates';
import { countryFrom, countryCurrency, sourceOf, CATEGORY_LABEL, type SourceCategory } from '../core/currencies';
import { fmtRate, fmtPct, timeAgo, saludo, fmtDateLong } from '../core/fmt';
import { VE_FONT, VE_SIZE } from '../core/theme';

export function InicioScreen({ ctx }: { ctx: VeCtx }) {
  const store = useStore();
  const rateCtx = rateContextOf(store);
  const country = countryFrom(store.settings.country);
  const heroCurrency = countryCurrency(country);

  const [refreshing, setRefreshing] = React.useState(false);
  const onRefresh = React.useCallback(async () => {
    setRefreshing(true);
    await refreshBoard();
    setRefreshing(false);
  }, []);

  const heroId = store.settings.sourceByCurrency[heroCurrency] ?? 'ves-bcv';
  const heroRate = rateCtx.rate(heroCurrency === 'VES' ? heroId : heroId);
  const heroSource = sourceOf(heroId) ?? sourceOf('ves-bcv')!;
  const fetchedAt = store.boardFetchedAt ? new Date(store.boardFetchedAt) : null;
  const gap = rateCtx.gapPct();

  // Refresca el tablero si está viejo (más de 30 min).
  useEffect(() => {
    if (!fetchedAt || Date.now() - fetchedAt.getTime() > 30 * 60_000) {
      void refreshBoard();
    }
  }, [fetchedAt]);

  const featured: { id: string }[] =
    country === 'VE'
      ? [{ id: 'ves-bcv' }, { id: 'ves-avg' }, { id: 'usdt-ves' }]
      : country === 'CO'
        ? [{ id: 'cop-trm' }, { id: 'cop-market' }]
        : country === 'BR'
          ? [{ id: 'brl-br' }]
          : country === 'MX'
            ? [{ id: 'mxn-banxico' }]
            : [{ id: 'ves-bcv' }, { id: 'cop-trm' }, { id: 'brl-br' }];

  return (
    <ScrollView
      refreshControl={
        <RefreshControl refreshing={refreshing} onRefresh={onRefresh} tintColor={ctx.s.mutedForeground} />
      }
      style={{ flex: 1 }}
    >
      {/* Saludo del día */}
      <Text
        style={{
          fontFamily: VE_FONT.sans,
          fontSize: VE_SIZE.body,
          color: ctx.s.mutedForeground,
          marginBottom: 12,
        }}
      >
        {saludo(new Date())} · {fmtDateLong(new Date())}
      </Text>

      {/* HÉROE: la tasa protagonista del país */}
      <VeCard ctx={ctx} style={{ gap: 6 }}>
        <View style={{ flexDirection: 'row', alignItems: 'center' }}>
          <Eyebrow ctx={ctx}>{heroSource.label}</Eyebrow>
          <View style={{ flex: 1 }} />
          <Stamp text={CATEGORY_LABEL[heroSource.category]} color={categoryInk(ctx, heroSource.category)} />
        </View>
        <Text
          style={{
            fontFamily: VE_FONT.display,
            fontSize: 30,
            fontWeight: '700',
            color: ctx.s.foreground,
          }}
        >
          {fmtRate(heroRate)}
          {heroCurrency !== 'USD' ? (
            <Text style={{ fontFamily: VE_FONT.sans, fontSize: 17, fontWeight: '800', color: ctx.s.mutedForeground }}>
              {' 1 USD = '}{fmtRate(heroRate)} {heroCurrency}
            </Text>
          ) : null}
        </Text>
        {/* v50: la frescura SIEMPRE presente — «sin tasa» solo sin dato. */}
        <Text
          style={{
            fontFamily: VE_FONT.sans,
            fontSize: VE_SIZE.caption,
            color: ctx.s.mutedForeground,
          }}
        >
          {heroRate > 0
            ? fetchedAt
              ? `Actualizado ${timeAgo(fetchedAt)} · ${store.boardProviders.join(' · ') || 'libro local'}`
              : 'Tasa de tu libro local — sin conexión'
            : 'Sin tasa todavía — baja de la barra o espera la red'}
        </Text>
        {gap != null && country === 'VE' ? (
          <Text
            style={{
              fontFamily: VE_FONT.sans,
              fontSize: VE_SIZE.body,
              fontWeight: '600',
              color: gap > 5 ? ctx.ink.warn : ctx.s.mutedForeground,
              marginTop: 2,
            }}
          >
            USDT {fmtPct(gap)} vs Dólar BCV
          </Text>
        ) : null}
      </VeCard>

      {/* Las fuentes del país */}
      <View style={{ height: 14 }} />
      <Eyebrow ctx={ctx}>TASAS DE {'VENEZUELA'}</Eyebrow>
      <View style={{ height: 8 }} />
      <VeCard ctx={ctx} style={{ gap: 12 }}>
        {featured.map(({ id }) => {
          const def = sourceOf(id);
          if (!def) return null;
          const rate = rateCtx.rate(id);
          return (
            <View key={id} style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
              <View style={{ flex: 1 }}>
                <Text
                  style={{
                    fontFamily: VE_FONT.sans,
                    fontSize: VE_SIZE.body,
                    fontWeight: '700',
                    color: rate > 0 ? categoryText(ctx, def.category) : ctx.s.mutedForeground,
                  }}
                >
                  {def.label}
                </Text>
                <Text
                  style={{
                    fontFamily: VE_FONT.mono,
                    fontSize: VE_SIZE.caption,
                    color: ctx.s.mutedForeground,
                  }}
                >
                  {def.detail}
                </Text>
              </View>
              <Text
                style={{
                  fontFamily: VE_FONT.display,
                  fontSize: 17,
                  fontWeight: '700',
                  color: rate > 0 ? ctx.s.foreground : ctx.s.mutedForeground,
                }}
              >
                {rate > 0 ? fmtRate(rate) : '—'}
              </Text>
            </View>
          );
        })}
      </VeCard>

      {/* Tu Promedio: editor de puntos (v50) */}
      <View style={{ height: 14 }} />
      <Eyebrow ctx={ctx}>TU PROMEDIO</Eyebrow>
      <View style={{ height: 8 }} />
      <VeCard ctx={ctx} style={{ gap: 8 }}>
        <Text
          style={{
            fontFamily: VE_FONT.sans,
            fontSize: VE_SIZE.body,
            color: ctx.s.mutedForeground,
          }}
        >
          Elige qué tasas promedia tu Promedio — se recalcula al momento con los puntos que tengas vivos.
        </Text>
        {(['ves-bcv', 'usdt-ves', 'ves-manual', 'usdt-manual'] as const).map((id) => {
          const on = store.settings.avgPoints.includes(id);
          const def = sourceOf(id)!;
          const rate = rateCtx.rate(id);
          return (
            <VeBtn
              key={id}
              title={`${on ? '✓ ' : ''}${id.includes('usdt') && id.includes('manual') ? 'Manual (USDT)' : id === 'ves-manual' ? 'Manual (VES)' : def.label} · ${rate > 0 ? fmtRate(rate) : '—'}`}
              variant={on ? 'secondary' : 'ghost'}
              size="sm"
              ctx={ctx}
              onPress={() => {
                const pts = store.settings.avgPoints;
                void store.setAvgPoints(
                  on ? pts.filter((p) => p !== id) : [...pts, id],
                );
              }}
            />
          );
        })}
        <Text
          style={{
            fontFamily: VE_FONT.sans,
            fontSize: VE_SIZE.caption,
            color: ctx.s.mutedForeground,
          }}
        >
          Promedio actual: {rateCtx.avgVes() > 0 ? fmtRate(rateCtx.avgVes()) : '—'}
        </Text>
      </VeCard>
    </ScrollView>
  );
}

function categoryInk(ctx: VeCtx, cat: SourceCategory): string {
  return {
    official: ctx.ink.pos,
    mixed: ctx.ink.warn,
    parallel: ctx.ink.neg,
    manual: ctx.ink.manual,
  }[cat];
}

function categoryText(ctx: VeCtx, cat: SourceCategory): string {
  return {
    official: ctx.ink.pos,
    mixed: ctx.ink.warn,
    parallel: ctx.ink.neg,
    manual: ctx.ink.manual,
  }[cat];
}
