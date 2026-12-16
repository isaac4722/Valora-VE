/**
 * ─── Conversor (puerto RN de converter_screen.dart) ────────────────────────
 * El patrón calculadora: campos gemelos de solo lectura (el pad escribe),
 * selector de tasa con la frescura SIEMPRE (v50), sin «De/A» (orden del
 * dueño), ⌫ con borrado EN el cursor y pulsación larga que limpia (v29).
 */

import React, { useMemo, useState } from 'react';
import { Text, View, Pressable } from 'react-native';
import {
  VeCtx,
  VeCard,
  Eyebrow,
  VeKeypad,
  displayNum,
} from '../components/kit';
import { useStore, rateContextOf } from '../store/useStore';
import { refreshBoard } from '../store/rates';
import {
  CurrencyCode,
  FOCUS,
  sourceOf,
  type SourceCategory,
} from '../core/currencies';
import { currencySymbol } from '../core/currencies';
import { fmtNum, parseLocaleNum, smartDecimals, timeAgo } from '../core/fmt';
import { VE_FONT, VE_SIZE } from '../core/theme';

type Side = 'from' | 'to';

export function ConversorScreen({ ctx }: { ctx: VeCtx }) {
  const store = useStore();
  const rateCtx = useMemo(() => rateContextOf(store), [store]);
  const from = store.settings.converterFrom;
  const to = store.settings.converterTo;

  const [driver, setDriver] = useState<Side>('from');
  const [fromText, setFromText] = useState('');
  const [toText, setToText] = useState('');

  const plan = rateCtx.plan(from, to);
  const activeId = plan?.sourceIds[0] ?? '';
  const activeSrc = sourceOf(activeId);
  const parManual = activeSrc == null && activeId.includes('/');
  const tieneTasa = (plan?.rate ?? 0) > 0;

  const fromTyped = parseLocaleNum(fromText) ?? 0;
  const toTyped = parseLocaleNum(toText) ?? 0;
  const rate = plan?.rate ?? 0;

  // El pasivo se rellena SOLO con el cálculo nuevo (regla del 0: vacío
  // entra, vacío sale).
  const passive =
    driver === 'from'
      ? fromTyped > 0 && rate > 0
        ? fmtNum(fromTyped * rate, smartDecimals(fromTyped * rate, to))
        : ''
      : toTyped > 0 && rate > 0
        ? fmtNum(toTyped / rate, smartDecimals(toTyped / rate, from))
        : '';

  const onKey = (k: string) => {
    const active = driver === 'from' ? fromText : toText;
    let next: string;
    if (k === '⌫') {
      next = active.slice(0, -1);
    } else if (k === ',') {
      next = active.includes(',') ? active : `${active},`;
    } else {
      next = `${active}${k}`;
    }
    if (driver === 'from') setFromText(next);
    else setToText(next);
  };

  const onClear = () => {
    if (driver === 'from') setFromText('');
    else setToText('');
  };

  const setSide = (side: Side) => {
    if (side === driver) return;
    setDriver(side);
    if (side === 'from') setToText('');
    else setFromText('');
  };

  const swap = () => {
    // v53: display == valor — lo que se VE es lo que se calcula.
    const nuevo = driver === 'to' ? toTyped : fromTyped > 0 && rate > 0 ? fromTyped * rate : fromTyped;
    const shown = nuevo > 0 ? fmtNum(nuevo, smartDecimals(nuevo, to)) : '';
    const snapped = nuevo > 0 ? (parseLocaleNum(shown) ?? nuevo) : 0;
    void store.setConverterPair(to, from);
    setDriver('from');
    setFromText(shown);
    setToText('');
    void snapped; // el pasivo nace vacío (regla del 0)
  };

  const activeText = driver === 'from' ? fromText : toText;

  const field = (side: Side, cur: CurrencyCode) => {
    const on = driver === side;
    const shown = side === driver ? activeText : passive;
    return (
      <Pressable
        key={side}
        onPress={() => setSide(side)}
        accessibilityRole="button"
        accessibilityLabel={`Monto en ${cur}`}
        style={{
          flexDirection: 'row',
          alignItems: 'center',
          gap: 8,
          paddingVertical: 8,
          paddingHorizontal: 12,
          borderRadius: 12,
          backgroundColor: on ? ctx.s.card : 'transparent',
          borderWidth: on ? 1 : 0,
          borderColor: `${ctx.s.primary}47`,
        }}
      >
        <Text
          style={{
            fontFamily: VE_FONT.display,
            fontSize: 17,
            fontWeight: '700',
            color: on || shown.length > 0 ? ctx.s.foreground : ctx.s.mutedForeground,
          }}
        >
          {currencySymbol(cur)}
        </Text>
        <Text
          style={[
            displayNum(on || shown.length > 0 ? ctx.s.foreground : ctx.s.mutedForeground),
            { flex: 1, textAlign: 'right' },
          ]}
        >
          {shown.length > 0 ? shown : 'Monto'}
        </Text>
        <CurrencyPicker
          value={cur}
          exclude={side === 'from' ? to : from}
          onPick={(c) => {
            if (side === 'from') {
              if (c === to) swap();
              else void store.setConverterPair(c, to);
            } else {
              if (c === from) swap();
              else void store.setConverterPair(from, c);
            }
          }}
          ctx={ctx}
        />
      </Pressable>
    );
  };

  return (
    <View style={{ gap: 12 }}>
      {/* Selector de tasa (v50): rótulo + nombre COLOREADO + frescura */}
      <Pressable
        onPress={() => void refreshBoard()}
        accessibilityRole="button"
        style={{
          borderWidth: 1,
          borderColor: ctx.s.border,
          borderRadius: 12,
          padding: 10,
          flexDirection: 'row',
          alignItems: 'center',
          gap: 8,
        }}
      >
        <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.caption, fontWeight: '700', color: ctx.s.mutedForeground }}>
          Tasa:
        </Text>
        <Text
          numberOfLines={1}
          style={{
            flex: 1,
            fontFamily: VE_FONT.sans,
            fontSize: VE_SIZE.title,
            fontWeight: '800',
            color: tieneTasa
              ? parManual
                ? ctx.ink.manual
                : activeSrc
                  ? catText(ctx, activeSrc.category)
                  : ctx.s.foreground
              : ctx.s.mutedForeground,
          }}
        >
          {activeSrc
            ? activeSrc.label
            : parManual
              ? `Manual ${activeId}`
              : 'sin tasa'}
        </Text>
        <Text
          numberOfLines={1}
          style={{
            fontFamily: VE_FONT.sans,
            fontSize: VE_SIZE.caption,
            color: ctx.s.mutedForeground,
          }}
        >
          {/* v53: el par manual también dice «tu tasa manual». */}
          {tieneTasa
            ? activeSrc?.category === 'manual' || parManual
              ? 'tu tasa manual'
              : store.boardFetchedAt
                ? timeAgo(new Date(store.boardFetchedAt))
                : 'sin fecha aún'
            : 'sin tasa'}
        </Text>
      </Pressable>

      {/* Campos gemelos (v50: sin «De/A») */}
      <View style={{ gap: 4 }}>
        {field('from', from)}
        <Pressable
          onPress={swap}
          accessibilityRole="button"
          accessibilityLabel="Invertir par"
          style={{
            alignSelf: 'center',
            width: 44,
            height: 44,
            borderRadius: 999,
            backgroundColor: ctx.s.card,
            borderWidth: 1,
            borderColor: ctx.s.lineStrong,
            alignItems: 'center',
            justifyContent: 'center',
            marginVertical: 4,
          }}
        >
          <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, color: ctx.s.foreground }}>
            ⇅
          </Text>
        </Pressable>
        {field('to', to)}
      </View>

      {/* Precio unitario (1 unit from = X to) */}
      {rate > 0 ? (
        <Text
          style={{
            fontFamily: VE_FONT.sans,
            fontSize: VE_SIZE.caption,
            color: ctx.s.mutedForeground,
            textAlign: 'center',
          }}
        >
          1 {from} = {fmtNum(rate, rate >= 100 ? 2 : 4)} {to}
        </Text>
      ) : null}

      {/* Teclado full-width, separado del contenido (v50) */}
      <View style={{ borderTopWidth: 1, borderTopColor: ctx.s.border, paddingTop: 10 }}>
        <VeKeypad onKey={onKey} onClear={onClear} ctx={ctx} />
      </View>
    </View>
  );
}

function catText(ctx: VeCtx, cat: SourceCategory): string {
  return { official: ctx.ink.pos, mixed: ctx.ink.warn, parallel: ctx.ink.neg, manual: ctx.ink.manual }[cat];
}

function CurrencyPicker({
  value,
  exclude,
  onPick,
  ctx,
}: {
  value: CurrencyCode;
  exclude: CurrencyCode;
  onPick: (c: CurrencyCode) => void;
  ctx: VeCtx;
}) {
  const [open, setOpen] = useState(false);
  return (
    <View>
      <Pressable
        onPress={() => setOpen(!open)}
        accessibilityRole="button"
        accessibilityLabel={`Divisa ${value}. Toca para cambiar`}
        style={{
          height: 44,
          borderRadius: 999,
          backgroundColor: ctx.s.muted,
          paddingHorizontal: 12,
          alignItems: 'center',
          justifyContent: 'center',
        }}
      >
        <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, fontWeight: '700', color: ctx.s.foreground }}>
          {value}
        </Text>
      </Pressable>
      {open ? (
        <View
          style={{
            position: 'absolute',
            top: 48,
            right: 0,
            backgroundColor: ctx.s.card,
            borderWidth: 1,
            borderColor: ctx.s.border,
            borderRadius: 12,
            padding: 6,
            zIndex: 10,
            minWidth: 120,
          }}
        >
          {FOCUS.filter((c) => c !== exclude && c !== value).map((c) => (
            <Pressable
              key={c}
              onPress={() => {
                setOpen(false);
                onPick(c);
              }}
              style={{ paddingVertical: 8, paddingHorizontal: 10 }}
            >
              <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, color: ctx.s.foreground }}>
                {c}
              </Text>
            </Pressable>
          ))}
        </View>
      ) : null}
    </View>
  );
}
