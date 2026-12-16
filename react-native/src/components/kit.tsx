/**
 * ─── ValoraVE · Kit «Ve» para React Native (puerto de widgets/ui.dart + ve/controls.dart) ───
 * La misma gramática del kit Flutter: botones píldora sin borde, chips
 * tonales, inputs SUBRAYADOS con etiqueta flotante (v52), segmentado con
 * píldora deslizante, tarjetas planas con hairline y teclado de calculadora.
 * Golpe de 44 en todo lo táctil (MVP-CRUD §9).
 */

import React, { useMemo, useState } from 'react';
import {
  Pressable,
  Text,
  View,
  TextInput,
  TextStyle,
  ViewStyle,
  StyleSheet,
  ActivityIndicator,
} from 'react-native';
import { VE_HIT, VE_RADIUS, VE_SIZE, VE_FONT } from '../core/theme';
import type { VeScheme, VeInk } from '../core/theme';
import { parseLocaleNum } from '../core/fmt';

export interface VeCtx {
  s: VeScheme;
  ink: VeInk;
  dark: boolean;
}

// ─── Texto ─────────────────────────────────────────────────────────────────

/** El rótulo de sección: acepta string o piezas de texto (se concatenan). */
export function Eyebrow({
  children,
  ctx,
}: {
  children: string | readonly string[];
  ctx: VeCtx;
}) {
  const text = (typeof children === 'string' ? children : children.join('')).toUpperCase();
  return (
    <Text
      style={{
        fontFamily: VE_FONT.sans,
        fontSize: VE_SIZE.caption,
        fontWeight: '600',
        letterSpacing: 0.84,
        color: ctx.s.mutedForeground,
      }}
    >
      {text}
    </Text>
  );
}

// ─── Botones ────────────────────────────────────────────────────────────────

type BtnVariant = 'primary' | 'secondary' | 'ghost' | 'danger';
type BtnSize = 'sm' | 'md' | 'lg';

const BTN_SIZE: Record<BtnSize, { h: number; px: number; font: number; icon: number }> = {
  sm: { h: 36, px: 12, font: 11, icon: 11 },
  md: { h: 44, px: 16, font: 13.5, icon: 13.5 },
  lg: { h: 52, px: 18, font: 17, icon: 17 },
};

export function VeBtn({
  title,
  onPress,
  variant = 'primary',
  size = 'md',
  disabled = false,
  expanded = false,
  icon,
  ctx,
  testID,
}: {
  title: string;
  onPress?: () => void;
  variant?: BtnVariant;
  size?: BtnSize;
  disabled?: boolean;
  expanded?: boolean;
  icon?: React.ReactNode;
  ctx: VeCtx;
  testID?: string;
}) {
  const dim = BTN_SIZE[size];
  const bg =
    variant === 'primary'
      ? ctx.s.primary
      : variant === 'secondary'
        ? ctx.s.muted
        : variant === 'danger'
          ? `${ctx.s.destructive}1A`
          : 'transparent';
  const fg =
    variant === 'primary'
      ? ctx.s.primaryForeground
      : variant === 'danger'
        ? ctx.s.destructive
        : ctx.s.foreground;
  return (
    <Pressable
      testID={testID}
      onPress={onPress}
      disabled={disabled}
      style={({ pressed }) => [
        {
          height: dim.h,
          borderRadius: 999,
          paddingHorizontal: dim.px,
          opacity: disabled ? 0.45 : 1,
          backgroundColor: pressed && variant === 'ghost' ? ctx.s.accent : bg,
          alignItems: 'center',
          justifyContent: 'center',
          flexDirection: 'row',
          gap: 7,
          alignSelf: expanded ? 'stretch' : 'flex-start',
        },
      ]}
    >
      {icon}
      <Text
        style={{
          fontFamily: VE_FONT.sans,
          fontSize: dim.font,
          fontWeight: '700',
          color: fg,
        }}
      >
        {title}
      </Text>
    </Pressable>
  );
}

/** Botón de icono plano: visual pequeño, PISTA de 44 (el patrón del kit). */
export function VeIconBtn({
  icon,
  label,
  onPress,
  ctx,
  danger = false,
}: {
  icon: React.ReactNode;
  label: string;
  onPress?: () => void;
  ctx: VeCtx;
  danger?: boolean;
}) {
  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="button"
      accessibilityLabel={label}
      style={({ pressed }) => ({
        width: VE_HIT,
        height: VE_HIT,
        alignItems: 'center',
        justifyContent: 'center',
        borderRadius: 999,
        backgroundColor: pressed ? ctx.s.accent : 'transparent',
        opacity: pressed ? 0.7 : 1,
      })}
    >
      {icon}
    </Pressable>
  );
}

// ─── Chips ──────────────────────────────────────────────────────────────────

export function VeChip({
  children,
  active = false,
  onPress,
  ctx,
}: {
  children: React.ReactNode;
  active?: boolean;
  onPress?: () => void;
  ctx: VeCtx;
}) {
  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="button"
      accessibilityState={{ selected: active }}
      style={({ pressed }) => ({
        minHeight: VE_HIT,
        justifyContent: 'center',
        borderRadius: 999,
        paddingHorizontal: 14,
        backgroundColor: active
          ? ctx.s.foreground
          : pressed
            ? ctx.s.accent
            : ctx.s.muted,
      })}
    >
      <Text
        style={{
          fontFamily: VE_FONT.sans,
          fontSize: VE_SIZE.caption,
          fontWeight: '700',
          color: active ? ctx.s.background : ctx.s.foreground,
        }}
      >
        {children}
      </Text>
    </Pressable>
  );
}

// ─── Tarjeta plana con hairline ────────────────────────────────────────────

export function VeCard({
  children,
  style,
  ctx,
}: {
  children: React.ReactNode;
  style?: ViewStyle;
  ctx: VeCtx;
}) {
  return (
    <View
      style={[
        {
          backgroundColor: ctx.s.card,
          borderWidth: StyleSheet.hairlineWidth,
          borderColor: ctx.s.border,
          borderRadius: VE_RADIUS.card,
          padding: 14,
        },
        style,
      ]}
    >
      {children}
    </View>
  );
}

// ─── Input subrayado con etiqueta FLOTANTE (v52/v53) ───────────────────────

export function VeInput({
  value,
  onChangeText,
  label,
  placeholder,
  keyboard = 'default',
  ctx,
  onSubmitEditing,
  maxLength,
  disabled,
  testID,
}: {
  value: string;
  onChangeText?: (v: string) => void;
  label?: string;
  placeholder?: string;
  keyboard?: 'default' | 'numeric' | 'decimal' | 'phone' | 'email' | 'url';
  ctx: VeCtx;
  onSubmitEditing?: () => void;
  maxLength?: number;
  disabled?: boolean;
  testID?: string;
}) {
  const [focused, setFocused] = useState(false);
  const floated = focused || value.length > 0;
  return (
    <View style={{ minHeight: label ? 56 : 44, justifyContent: 'flex-end' }}>
      {label ? (
        <Text
          style={{
            fontFamily: VE_FONT.sans,
            fontSize: floated ? VE_SIZE.caption : VE_SIZE.body,
            fontWeight: '600',
            color: ctx.s.mutedForeground,
            marginBottom: 2,
          }}
        >
          {label}
        </Text>
      ) : null}
      <TextInput
        testID={testID}
        value={value}
        onChangeText={onChangeText}
        onFocus={() => setFocused(true)}
        onBlur={() => setFocused(false)}
        onSubmitEditing={onSubmitEditing}
        maxLength={maxLength}
        editable={!disabled}
        keyboardType={
          keyboard === 'decimal' ? 'decimal-pad' : keyboard === 'numeric' ? 'number-pad' : keyboard === 'phone' ? 'phone-pad' : keyboard === 'email' ? 'email-address' : keyboard === 'url' ? 'url' : 'default'
        }
        placeholder={placeholder}
        placeholderTextColor={ctx.s.mutedForeground}
        style={{
          fontFamily: VE_FONT.sans,
          fontSize: VE_SIZE.body,
          color: ctx.s.foreground,
          borderBottomWidth: focused ? 2 : 1,
          borderBottomColor: focused ? ctx.s.primary : ctx.s.border,
          paddingVertical: 6,
          paddingHorizontal: 2,
        }}
      />
    </View>
  );
}

// ─── Segmentado con píldora deslizante ─────────────────────────────────────

export interface VeSegment<T extends string> {
  value: T;
  label: string;
  semantic?: string;
}

export function VeSegmented<T extends string>({
  value,
  segments,
  onChange,
  ctx,
  height = 44,
}: {
  value: T;
  segments: VeSegment<T>[];
  onChange: (v: T) => void;
  ctx: VeCtx;
  height?: number;
}) {
  const active = segments.findIndex((s) => s.value === value);
  return (
    <View style={{ flexDirection: 'row', padding: 2, height }}>
      {segments.map((seg, i) => {
        const on = i === active;
        return (
          <Pressable
            key={seg.value}
            onPress={() => onChange(seg.value)}
            accessibilityRole="button"
            accessibilityLabel={seg.semantic ?? seg.label}
            accessibilityState={{ selected: on }}
            style={{
              flex: 1,
              borderRadius: 999,
              backgroundColor: on ? ctx.s.primary : 'transparent',
              alignItems: 'center',
              justifyContent: 'center',
              paddingHorizontal: 6,
            }}
          >
            <Text
              numberOfLines={1}
              style={{
                fontFamily: VE_FONT.sans,
                fontSize: VE_SIZE.body,
                fontWeight: '500',
                color: on ? ctx.s.primaryForeground : ctx.s.mutedForeground,
              }}
            >
              {seg.label}
            </Text>
          </Pressable>
        );
      })}
    </View>
  );
}

// ─── Toggle ─────────────────────────────────────────────────────────────────

export function VeToggle({
  value,
  onValueChange,
  ctx,
}: {
  value: boolean;
  onValueChange: (v: boolean) => void;
  ctx: VeCtx;
}) {
  return (
    <Pressable
      onPress={() => onValueChange(!value)}
      accessibilityRole="switch"
      accessibilityState={{ checked: value }}
      style={{
        width: 44,
        height: 26,
        borderRadius: 999,
        backgroundColor: value ? ctx.s.primary : ctx.s.muted,
        borderWidth: 1,
        borderColor: value ? ctx.s.primary : ctx.s.border,
        padding: 2,
        justifyContent: 'center',
      }}
    >
      <View
        style={{
          width: 20,
          height: 20,
          borderRadius: 999,
          backgroundColor: value ? ctx.s.primaryForeground : ctx.s.mutedForeground,
          transform: [{ translateX: value ? 18 : 0 }],
        }}
      />
    </Pressable>
  );
}

// ─── Fila de switch (toda la fila enciende el toggle — v52) ───────────────

export function VeSwitchRow({
  title,
  desc,
  value,
  onValueChange,
  ctx,
}: {
  title: string;
  desc?: string;
  value: boolean;
  onValueChange: (v: boolean) => void;
  ctx: VeCtx;
}) {
  return (
    <Pressable
      onPress={() => onValueChange(!value)}
      style={{ flexDirection: 'row', alignItems: 'center', paddingVertical: 8, gap: 10 }}
    >
      <View style={{ flex: 1 }}>
        <Text
          style={{
            fontFamily: VE_FONT.sans,
            fontSize: VE_SIZE.body,
            fontWeight: '700',
            color: ctx.s.foreground,
          }}
        >
          {title}
        </Text>
        {desc ? (
          <Text
            style={{
              fontFamily: VE_FONT.sans,
              fontSize: VE_SIZE.caption,
              color: ctx.s.mutedForeground,
              marginTop: 1,
            }}
          >
            {desc}
          </Text>
        ) : null}
      </View>
      <VeToggle value={value} onValueChange={onValueChange} ctx={ctx} />
    </Pressable>
  );
}

// ─── Teclado de calculadora (v24.1: la única vía de entrada del conversor) ─

export function VeKeypad({
  onKey,
  onClear,
  ctx,
}: {
  onKey: (k: string) => void;
  /** v29 (H-25, orden del dueño): ⌫ con pulsación LARGA limpia el campo. */
  onClear?: () => void;
  ctx: VeCtx;
}) {
  const rows = [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9'], [',', '0', '⌫']];
  const key = (k: string) => (
    <Pressable
      key={k}
      onPress={() => onKey(k)}
      onLongPress={k === '⌫' && onClear ? onClear : undefined}
      accessibilityRole="button"
      accessibilityLabel={
        k === '⌫'
          ? 'Borrar el dígito anterior al cursor; mantén pulsado para limpiar el campo'
          : k === ','
            ? 'Coma decimal'
            : k
      }
      style={({ pressed }) => ({
        flex: 1,
        height: 50,
        borderRadius: VE_RADIUS.control + 4,
        alignItems: 'center',
        justifyContent: 'center',
        backgroundColor: pressed ? ctx.s.border : ctx.s.muted,
      })}
    >
      <Text
        style={{
          fontFamily: VE_FONT.display,
          fontSize: VE_SIZE.display,
          fontWeight: '700',
          color: k === '⌫' || k === ',' ? ctx.s.mutedForeground : ctx.s.foreground,
        }}
      >
        {k}
      </Text>
    </Pressable>
  );
  return (
    <View style={{ gap: 6 }}>
      {rows.map((r, i) => (
        <View key={i} style={{ flexDirection: 'row', gap: 6 }}>
          {r.map(key)}
        </View>
      ))}
    </View>
  );
}

// ─── Punto que late ────────────────────────────────────────────────────────

export function VePulseDot({ color }: { color: string }) {
  return (
    <View style={{ flexDirection: 'row', gap: 3, alignItems: 'center' }}>
      <View style={{ width: 8, height: 8, borderRadius: 999, backgroundColor: color }} />
    </View>
  );
}

// ─── Sello de categoría (tinta del dato) ───────────────────────────────────

export function Stamp({ text, color }: { text: string; color: string }) {
  return (
    <View
      style={{
        borderRadius: 999,
        backgroundColor: `${color}1A`,
        paddingHorizontal: 8,
        paddingVertical: 2,
        alignSelf: 'flex-start',
      }}
    >
      <Text
        style={{
          fontFamily: VE_FONT.sans,
          fontSize: VE_SIZE.caption,
          fontWeight: '700',
          color,
        }}
      >
        {text}
      </Text>
    </View>
  );
}

/** Sello de sincronía de la lista compartida (v53: dice la verdad). */
export function SyncStamp({
  syncing,
  ink,
}: {
  syncing: boolean;
  ink: VeInk;
}) {
  return (
    <Text
      accessibilityLabel={syncing ? 'Sincronizando la lista' : 'Lista sincronizada'}
      style={{
        fontFamily: VE_FONT.sans,
        fontSize: VE_SIZE.caption,
        fontWeight: '700',
        color: syncing ? ink.warn : ink.pos,
      }}
    >
      {syncing ? 'Sincronizando…' : 'Sincronizado'}
    </Text>
  );
}

// ─── Helpers de estilo comunes ────────────────────────────────────────────

export const rowStyle: ViewStyle = { flexDirection: 'row', alignItems: 'center', gap: 8 };

export function displayNum(
  color: string,
  size = VE_SIZE.display,
  weight: '600' | '700' = '700',
): TextStyle {
  return {
    fontFamily: VE_FONT.display,
    fontSize: size,
    fontWeight: weight,
    color,
  };
}

/** Monto formateado a partir del texto del campo (null si vacío/inválido). */
export function parseField(raw: string): number {
  return parseLocaleNum(raw) ?? 0;
}

export function useVeCtx(s: VeScheme, ink: VeInk, dark: boolean): VeCtx {
  return useMemo(() => ({ s, ink, dark }), [s, ink, dark]);
}
