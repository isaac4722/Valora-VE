/**
 * ─── Lista (puerto RN de lista_screen.dart · v52/v53) ──────────────────────
 * La jerarquización V1 «unidos» (orden del dueño): el CÁLCULO vive ENCIMA
 * del total DENTRO de la misma tarjeta, la denominación VIAJA con la cifra
 * y la tarjeta es tan ancha como la captura. Etiquetas flotantes en la
 * captura, «Marcados» en el tope (v53), chips por divisa y «Vaciar» que
 * confirma.
 */

import React, { useMemo, useState } from 'react';
import { Alert, Text, View, Pressable } from 'react-native';
import {
  VeCtx,
  VeCard,
  Eyebrow,
  VeInput,
  VeChip,
  VeBtn,
  displayNum,
} from '../components/kit';
import { useStore, rateContextOf } from '../store/useStore';
import { CurrencyCode, currencySymbol } from '../core/currencies';
import {
  CartItem,
  makeCartItem,
  cartTotalsUsd,
  accountDataLines,
} from '../core/models';
import { fmtMoney, fmtNum, parseLocaleNum } from '../core/fmt';
import { VE_FONT, VE_SIZE } from '../core/theme';

export function ListaScreen({ ctx }: { ctx: VeCtx }) {
  const store = useStore();
  const rateCtx = useMemo(() => rateContextOf(store), [store]);
  const calcCur = store.settings.calcCurrency;
  const toUSD = (a: number, c: CurrencyCode) => rateCtx.toUSD(a, c);

  const [nombre, setNombre] = useState('');
  const [precio, setPrecio] = useState('');
  const [cant, setCant] = useState('1');
  const [addCur, setAddCur] = useState<CurrencyCode>('USD');
  const [tienda, setTienda] = useState('');
  const [topeText, setTopeText] = useState('');

  const totals = cartTotalsUsd(store.cart, toUSD);
  const uCalc = rateCtx.unitsPerUSD(calcCur) ?? 0;
  const totalInCalc = calcCur === 'USD' ? totals : totals * uCalc;
  const budget = store.budget;

  const agregar = () => {
    const name = nombre.trim();
    const price = parseLocaleNum(precio) ?? 0;
    if (name.length === 0 || price <= 0) return;
    void store.addToCart(
      makeCartItem({
        name,
        price,
        currency: addCur,
        quantity: Math.min(Math.max(Number.parseInt(cant, 10) || 1, 1), 999),
        store: tienda.trim().length > 0 ? tienda.trim() : undefined,
      }),
    );
    setNombre('');
    setPrecio('');
    setCant('1');
  };

  const vaciar = () => {
    if (store.cart.length === 0) return;
    Alert.alert(
      '¿Vaciar la lista?',
      `Se quitan los ${store.cart.length} ${store.cart.length === 1 ? 'ítem' : 'ítems'} de la lista.`,
      [
        { text: 'Conservar', style: 'cancel' },
        { text: 'Vaciar', style: 'destructive', onPress: () => void store.clearCart() },
      ],
    );
  };

  const checked = store.cart.filter((i) => i.checked).length;
  const cartUsd = cartTotalsUsd(store.cart.filter((i) => i.checked), toUSD);
  const budgetUsd =
    budget.amount > 0 && uCalc > 0 ? budget.amount / uCalc : 0;
  const over = budgetUsd > 0 && totals > budgetUsd;

  return (
    <View style={{ gap: 14 }}>
      {/* ── 1 · El héroe: el CÁLCULO y el TOTAL en UNA tarjeta (V1 «unidos») ── */}
      <VeCard ctx={ctx} style={{ gap: 0 }}>
        {/* El cálculo, ENCIMA del total */}
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
          <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, color: ctx.s.mutedForeground }}>
            La lista se suma en
          </Text>
          <CurrencyPill value={calcCur} onPick={(c) => void store.setCalcCurrency(c)} ctx={ctx} />
          <View style={{ flex: 1 }} />
          <VeBtn
            title="Cambiar"
            size="sm"
            variant="ghost"
            ctx={ctx}
            onPress={() => {
              const order = ['VES', 'USD', 'EUR', 'COP', 'BRL', 'MXN'] as CurrencyCode[];
              const i = order.indexOf(calcCur);
              void store.setCalcCurrency(order[(i + 1) % order.length]!);
            }}
          />
        </View>
        <View style={{ height: 12, borderBottomWidth: 1, borderBottomColor: ctx.s.border }} />

        {/* El total, con SU moneda a la vista (v52: la denominación VIAJA) */}
        <View style={{ flexDirection: 'row', alignItems: 'center', paddingTop: 10 }}>
          <Eyebrow ctx={ctx}>Total de la compra</Eyebrow>
          <View style={{ flex: 1 }} />
          <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.caption, color: ctx.s.mutedForeground }}>
            {store.cart.length} {store.cart.length === 1 ? 'ítem' : 'ítems'}
          </Text>
        </View>
        <View style={{ flexDirection: 'row', alignItems: 'flex-end' }}>
          <Text
            style={[
              displayNum(ctx.s.foreground),
              { flex: 1 },
            ]}
            numberOfLines={1}
            adjustsFontSizeToFit
          >
            {totalInCalc > 0 ? fmtMoney(totalInCalc, calcCur) : '0,00'}
          </Text>
          <Text
            style={{
              fontFamily: VE_FONT.sans,
              fontSize: 17,
              fontWeight: '800',
              color: ctx.s.mutedForeground,
              marginLeft: 6,
            }}
          >
            {currencySymbol(calcCur)}
          </Text>
          {calcCur !== 'USD' && totals > 0 ? (
            <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, fontWeight: '700', color: ctx.s.mutedForeground, marginLeft: 10 }}>
              ≈ {fmtNum(totals, 2)} USD
            </Text>
          ) : null}
        </View>
      </VeCard>

      {/* ── 2 · Captura con etiquetas flotantes (v52/v53) ── */}
      <View style={{ gap: 8 }}>
        <Eyebrow ctx={ctx}>Agregar producto</Eyebrow>
        <VeCard ctx={ctx} style={{ gap: 10 }}>
          <VeInput value={nombre} onChangeText={setNombre} label="Producto" placeholder="¿Qué estás comprando?" ctx={ctx} />
          <View style={{ flexDirection: 'row', gap: 8, alignItems: 'flex-end' }}>
            <View style={{ width: 76 }}>
              <VeInput value={cant} onChangeText={setCant} label="Cant." keyboard="numeric" ctx={ctx} />
            </View>
            <View style={{ flex: 1 }}>
              <VeInput value={precio} onChangeText={setPrecio} label="Precio" keyboard="decimal" placeholder="0,00" ctx={ctx} />
            </View>
            <CurrencyPill
              value={addCur}
              onPick={(c) => setAddCur(c)}
              ctx={ctx}
            />
          </View>
          <VeInput value={tienda} onChangeText={setTienda} label="Tienda" placeholder="Opcional" ctx={ctx} onSubmitEditing={agregar} />
          <VeBtn title="Agregar a la lista" onPress={agregar} size="md" expanded ctx={ctx} />
        </VeCard>
      </View>

      {/* ── 3 · Tope de gasto (v53: «Marcados» + chips por divisa) ── */}
      <VeCard ctx={ctx} style={{ gap: 10 }}>
        <Eyebrow ctx={ctx}>Tope de gasto del mes</Eyebrow>
        <Text style={{ fontFamily: VE_FONT.sans, fontSize: 15, fontWeight: '700', color: ctx.s.foreground }}>
          ¿Cuánto puedes gastar este mes?
        </Text>
        <View style={{ flexDirection: 'row', gap: 8, alignItems: 'flex-end' }}>
          <View style={{ flex: 1 }}>
            <VeInput
              value={topeText}
              onChangeText={setTopeText}
              label="Monto del tope"
              placeholder={budget.amount > 0 ? fmtMoney(budget.amount, budget.currency) : 'Cuánto puedes gastar'}
              keyboard="decimal"
              ctx={ctx}
            />
          </View>
          <CurrencyPill value={budget.currency} onPick={(c) => void store.setBudget(budget.amount, c)} ctx={ctx} />
          <VeBtn
            title="Fijar tope"
            size="sm"
            ctx={ctx}
            onPress={() => {
              const v = parseLocaleNum(topeText) ?? 0;
              if (v > 0) {
                void store.setBudget(v, budget.currency);
                setTopeText('');
              }
            }}
          />
        </View>
        {/* Montos rápidos: símbolo + cifras con sentido en cada divisa (v53) */}
        <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
          {presetsOf(budget.currency).map((x) => (
            <VeChip key={x} onPress={() => setTopeText(String(x))} ctx={ctx}>
              {`${x} ${currencySymbol(budget.currency)}`}
            </VeChip>
          ))}
        </View>
        {budget.amount > 0 ? (
          <>
            <View
              style={{
                height: 6,
                borderRadius: 999,
                backgroundColor: ctx.s.muted,
                overflow: 'hidden',
              }}
            >
              <View
                style={{
                  height: 6,
                  width: `${Math.min((budgetUsd > 0 ? (totals / budgetUsd) * 100 : 0), 100)}%`,
                  backgroundColor: over ? ctx.ink.neg : totals / budgetUsd > 0.8 ? ctx.ink.warn : ctx.s.foreground,
                }}
              />
            </View>
            <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, color: over ? ctx.ink.neg : ctx.s.foreground }}>
              {over ? 'Excedido ' : 'Te quedan '}
              {fmtMoney(Math.abs(budgetUsd - totals) * uCalc, budget.currency)} {currencySymbol(budget.currency)} de {fmtMoney(budget.amount, budget.currency)}
            </Text>
            <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, fontWeight: '500', color: ctx.ink.pos }}>
              Marcados: {checked} {checked === 1 ? 'ítem' : 'ítems'}
              {uCalc > 0 && checked > 0 ? ` · ${fmtMoney(cartUsd * uCalc, calcCur)}` : ''}
            </Text>
            <VeBtn title="Quitar tope" size="sm" variant="ghost" ctx={ctx} onPress={() => void store.setBudget(0, budget.currency)} />
          </>
        ) : null}
      </VeCard>

      {/* ── 4 · La lista viva ── */}
      <View style={{ flexDirection: 'row', alignItems: 'center' }}>
        <Eyebrow ctx={ctx}>En la lista</Eyebrow>
        <View style={{ flex: 1 }} />
        <VeBtn title="Vaciar" size="sm" variant="ghost" onPress={vaciar} ctx={ctx} />
      </View>
      <VeCard ctx={ctx} style={{ gap: 10 }}>
        {store.cart.length === 0 ? (
          <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, color: ctx.s.mutedForeground }}>
            Lista vacía — escribe el producto arriba con su precio.
          </Text>
        ) : (
          store.cart.map((it) => <CartRow key={it.id} item={it} ctx={ctx} />)
        )}
      </VeCard>

      {/* El sello honesto si falta la tasa de la divisa de cálculo */}
      {uCalc <= 0 && calcCur !== 'USD' ? (
        <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.caption, color: ctx.ink.warn }}>
          No hay tasa viva para {calcCur}: la suma en {calcCur} queda en 0 hasta refrescar.
        </Text>
      ) : null}
    </View>
  );
}

function CartRow({ item, ctx }: { item: CartItem; ctx: VeCtx }) {
  const store = useStore();
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
      <Pressable
        onPress={() => void store.updateCartItem(item.id, { checked: !item.checked })}
        accessibilityRole="checkbox"
        accessibilityState={{ checked: !!item.checked }}
        accessibilityLabel={`${item.checked ? 'Desmarcar' : 'Marcar'} ${item.name}`}
        style={{
          width: 44,
          height: 44,
          alignItems: 'center',
          justifyContent: 'center',
        }}
      >
        <View
          style={{
            width: 22,
            height: 22,
            borderRadius: 999,
            borderWidth: 1.5,
            borderColor: item.checked ? ctx.s.foreground : ctx.s.border,
            backgroundColor: item.checked ? ctx.s.foreground : 'transparent',
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          {item.checked ? (
            <Text style={{ color: ctx.s.background, fontSize: 13, fontWeight: '800' }}>✓</Text>
          ) : null}
        </View>
      </Pressable>
      <View style={{ flex: 1 }}>
        <Text
          numberOfLines={1}
          style={{
            fontFamily: VE_FONT.sans,
            fontSize: VE_SIZE.body,
            fontWeight: '600',
            color: ctx.s.foreground,
            textDecorationLine: item.checked ? 'line-through' : 'none',
          }}
        >
          {item.name}
          {item.quantity > 1 ? ` ×${item.quantity}` : ''}
        </Text>
        {item.store ? (
          <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.caption, color: ctx.s.mutedForeground }}>
            {item.store}
          </Text>
        ) : null}
      </View>
      <Text style={{ fontFamily: VE_FONT.display, fontSize: 17, fontWeight: '700', color: ctx.s.foreground }}>
        {fmtNum(item.price * item.quantity)}{' '}
        <Text style={{ fontSize: 11, fontFamily: VE_FONT.sans, color: ctx.s.mutedForeground }}>
          {currencySymbol(item.currency)}
        </Text>
      </Text>
      <Pressable
        onPress={() => void store.removeFromCart(item.id)}
        accessibilityRole="button"
        accessibilityLabel={`Quitar ${item.name}`}
        style={{ width: 44, height: 44, alignItems: 'center', justifyContent: 'center' }}
      >
        <Text style={{ color: ctx.s.mutedForeground, fontSize: 16 }}>✕</Text>
      </Pressable>
    </View>
  );
}

function presetsOf(c: CurrencyCode): number[] {
  switch (c) {
    case 'VES': return [500, 1000, 2000, 5000];
    case 'COP': return [50000, 100000, 200000, 500000];
    case 'MXN': return [300, 500, 1000, 2000];
    case 'BRL': return [100, 250, 500, 1000];
    default: return [30, 60, 100, 200];
  }
}

function CurrencyPill({
  value,
  onPick,
  ctx,
}: {
  value: CurrencyCode;
  onPick: (c: CurrencyCode) => void;
  ctx: VeCtx;
}) {
  const [open, setOpen] = useState(false);
  const all: CurrencyCode[] = ['USD', 'VES', 'EUR', 'COP', 'BRL', 'MXN'];
  const options = all.filter((c) => c !== value);
  return (
    <View>
      <Pressable
        onPress={() => setOpen((o) => !o)}
        accessibilityRole="button"
        accessibilityLabel={`Divisa ${value}. Toca para cambiar`}
        style={{
          height: 44,
          minWidth: 56,
          borderRadius: 999,
          backgroundColor: ctx.s.muted,
          alignItems: 'center',
          justifyContent: 'center',
          paddingHorizontal: 10,
        }}
      >
        <Text style={{ fontFamily: VE_FONT.display, fontSize: VE_SIZE.body, fontWeight: '700', color: ctx.s.foreground }}>
          {value}
        </Text>
      </Pressable>
      {open ? (
        <View
          style={{
            position: 'absolute',
            bottom: 52,
            right: 0,
            backgroundColor: ctx.s.card,
            borderWidth: 1,
            borderColor: ctx.s.border,
            borderRadius: 12,
            padding: 6,
            zIndex: 10,
            minWidth: 110,
          }}
        >
          {options.map((c) => (
            <Pressable
              key={c}
              onPress={() => {
                setOpen(false);
                onPick(c);
              }}
              style={{ paddingVertical: 8, paddingHorizontal: 10 }}
            >
              <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, color: ctx.s.foreground }}>{c}</Text>
            </Pressable>
          ))}
        </View>
      ) : null}
    </View>
  );
}

/** Las líneas de una cuenta (para el share de la Lista en Cuentas). */
export function accountLinesFor(a: Parameters<typeof accountDataLines>[0]): string {
  return accountDataLines(a)
    .map(([k, v]) => `${k}: ${v}`)
    .join('\n');
}
