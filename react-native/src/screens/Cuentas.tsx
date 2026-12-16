/**
 * ─── Cuentas (puerto RN de cuentas_pago_movil.dart · v50/v53) ──────────────
 * Cuentas de cobro por TIPO (el tipo decide los campos) con la calibración
 * de verdad: VE Pago Móvil (tipo doc V·E·J·G·P, teléfono en vivo, banco con
 * código de red, concepto), MX (RFC/CLABE), US (routing/ cuenta), CO y BR
 * (v53: CPF/CNPJ + agência). Lectura facilitada en fila, copia y mensaje.
 */

import React, { useMemo, useState } from 'react';
import { Alert, Share, Text, View, Pressable, ScrollView } from 'react-native';
import {
  VeCtx,
  VeCard,
  Eyebrow,
  VeInput,
  VeBtn,
  VeSegmented,
  type VeSegment,
} from '../components/kit';
import { useStore } from '../store/useStore';
import {
  PayAccount,
  PayAccountKind,
  makeAccount,
  newAccountId,
  accountDataLines,
  accountDisplayLabel,
  accountMissingFields,
  accountSoftWarnings,
  accountCobraEnBs,
  fmtPhoneVe,
  DOC_TYPES_BY_COUNTRY,
} from '../core/models';
import { bankWithCode, banksForCountry, bankBrandColor, bankInitials } from '../core/banks';
import { VE_FONT, VE_SIZE } from '../core/theme';

export function CuentasScreen({ ctx }: { ctx: VeCtx }) {
  const store = useStore();
  const [alta, setAlta] = useState(false);

  return (
    <View style={{ gap: 14 }}>
      <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, color: ctx.s.mutedForeground }}>
        Tus datos de cobro viven SOLO en este teléfono. El tipo decide qué datos comparten la fila, la copia y la tarjeta.
      </Text>

      {store.accounts.length === 0 ? (
        <VeCard ctx={ctx}>
          <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, color: ctx.s.mutedForeground, marginBottom: 10 }}>
            Aún no tienes cuentas de cobro.
          </Text>
          <VeBtn title="Agregar cuenta" onPress={() => setAlta(true)} ctx={ctx} />
        </VeCard>
      ) : (
        <>
          {(['VE', 'CO', 'MX', 'US', 'BR'] as const).map((country) => {
            const list = store.accounts.filter((a) => a.country === country);
            if (list.length === 0) return null;
            return (
              <View key={country} style={{ gap: 8 }}>
                <Eyebrow ctx={ctx}>{countryName(country)}</Eyebrow>
                {list.map((a) => (
                  <AccountTile key={a.id} account={a} ctx={ctx} />
                ))}
              </View>
            );
          })}
          <VeBtn title="Agregar cuenta" variant="secondary" onPress={() => setAlta(true)} ctx={ctx} />
        </>
      )}

      {alta ? <AltaSheet ctx={ctx} onClose={() => setAlta(false)} /> : null}
    </View>
  );
}

function countryName(c: string): string {
  return { VE: 'Venezuela', CO: 'Colombia', MX: 'México', US: 'Estados Unidos', BR: 'Brasil' }[c] ?? c;
}

function AccountTile({ account, ctx }: { account: PayAccount; ctx: VeCtx }) {
  const store = useStore();
  const lines = accountDataLines(account);
  const copy = [
    accountDisplayLabel(account),
    ...lines.map(([k, v]) => `${k}: ${v}`),
  ].join('\n');

  return (
    <VeCard ctx={ctx} style={{ gap: 8 }}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
        {/* La insignia de la cuenta: monograma con el color de marca */}
        <View
          style={{
            width: 40,
            height: 40,
            borderRadius: 12,
            backgroundColor: `${bankBrandColor(account.bank || 'Zelle')}1A`,
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          <Text
            style={{
              fontFamily: VE_FONT.sans,
              fontSize: VE_SIZE.body,
              fontWeight: '800',
              color: bankBrandColor(account.bank || 'Zelle'),
            }}
          >
            {account.kind === 'zelle' ? 'Z' : bankInitials(account.bank)}
          </Text>
        </View>
        <View style={{ flex: 1 }}>
          <Text
            numberOfLines={1}
            style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, fontWeight: '800', color: ctx.s.foreground }}
          >
            {accountDisplayLabel(account)}
            {account.isDefault ? '  ★' : ''}
          </Text>
          <Text style={{ fontFamily: VE_FONT.mono, fontSize: VE_SIZE.caption, color: ctx.s.mutedForeground }}>
            {PAY_KIND_LABEL[account.kind]}
          </Text>
        </View>
        {!account.isDefault ? (
          <Pressable
            onPress={() => void store.setDefaultAccount(account.id)}
            accessibilityRole="button"
            accessibilityLabel="Hacer cuenta principal"
            style={{ width: 44, height: 44, alignItems: 'center', justifyContent: 'center' }}
          >
            <Text style={{ fontSize: 16, color: ctx.s.mutedForeground }}>☆</Text>
          </Pressable>
        ) : null}
      </View>
      <View style={{ gap: 3 }}>
        {lines.map(([k, v]) => (
          <View key={k} style={{ flexDirection: 'row', gap: 8 }}>
            <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.caption, fontWeight: '600', color: ctx.s.mutedForeground, minWidth: 64 }}>
              {k}
            </Text>
            <Text
              selectable
              style={{ flex: 1, fontFamily: VE_FONT.display, fontSize: VE_SIZE.body, fontWeight: '700', color: ctx.s.foreground }}
            >
              {v}
            </Text>
          </View>
        ))}
      </View>
      <View style={{ flexDirection: 'row', gap: 6, marginTop: 4 }}>
        <VeBtn
          title="Copiar"
          size="sm"
          variant="secondary"
          ctx={ctx}
          onPress={() => void Share.share({ message: copy })}
        />
        {!account.isDefault ? (
          <VeBtn
            title="Borrar"
            size="sm"
            variant="ghost"
            ctx={ctx}
            onPress={() =>
              Alert.alert('¿Borrar cuenta?', accountDisplayLabel(account), [
                { text: 'Conservar', style: 'cancel' },
                {
                  text: 'Borrar',
                  style: 'destructive',
                  onPress: () => void store.removeAccount(account.id),
                },
              ])
            }
          />
        ) : null}
      </View>
    </VeCard>
  );
}

const PAY_KIND_LABEL: Record<PayAccountKind, string> = {
  pagoMovil: 'Pago Móvil',
  transferencia: 'Transferencia',
  zelle: 'Zelle',
};

// ─── Alta: la hoja del tipo decide los campos ──────────────────────────────

function AltaSheet({ ctx, onClose }: { ctx: VeCtx; onClose: () => void }) {
  const store = useStore();
  const [kind, setKind] = useState<PayAccountKind>('pagoMovil');
  const [country, setCountry] = useState('VE');
  const [bank, setBank] = useState('');
  const [label, setLabel] = useState('');
  const [number, setNumber] = useState('');
  const [routing, setRouting] = useState('');
  const [docId, setDocId] = useState('');
  const [docType, setDocType] = useState('V');
  const [phone, setPhone] = useState('');
  const [concept, setConcept] = useState('');
  const [holder, setHolder] = useState('');
  const [type, setType] = useState<'corriente' | 'ahorro'>('corriente');
  const [avisos, setAvisos] = useState<string[]>([]);

  // El país inicial nace con el tablero.
  useMemo(() => {
    const p = store.settings.country;
    if (['VE', 'CO', 'MX', 'US', 'BR'].includes(p)) setCountry(p);
    setDocType((DOC_TYPES_BY_COUNTRY[p] ?? ['V'])[0]!);
    setBank(banksForCountry(p)[0] ?? '');
    if (p !== 'VE') setKind(p === 'US' ? 'zelle' : 'transferencia');
  }, [store.settings.country]);

  const candidate = makeAccount({
    id: newAccountId(),
    kind,
    country,
    bank: kind === 'zelle' ? '' : bank,
    type,
    number: kind === 'transferencia' ? number : '',
    routing: kind === 'transferencia' && (country === 'US' || country === 'BR') ? routing : '',
    docId: kind === 'zelle' ? '' : docId,
    docType: kind === 'zelle' ? '' : docType,
    phone: kind === 'transferencia' ? '' : phone,
    concept: kind === 'pagoMovil' && country === 'VE' ? concept : '',
    label,
    holderName: kind === 'zelle' ? holder : '',
  });

  const falta = accountMissingFields(candidate);
  const kindSegments: VeSegment<PayAccountKind>[] = [
    ...(country === 'VE' ? [{ value: 'pagoMovil' as const, label: 'Pago Móvil' }] : []),
    { value: 'transferencia', label: 'Transferencia' },
    ...(country === 'VE' || country === 'US'
      ? [{ value: 'zelle' as const, label: 'Zelle' }]
      : []),
  ];

  const guardar = () => {
    if (falta.length > 0) {
      setAvisos([`Falta ${falta.join(' · falta ')}.`]);
      return;
    }
    const avisosFin = accountSoftWarnings(candidate);
    void store.addAccount(candidate);
    setAvisos(avisosFin);
    if (avisosFin.length === 0) onClose();
  };

  return (
    <ScrollView
      style={{
        position: 'absolute',
        left: 0,
        right: 0,
        bottom: 0,
        maxHeight: 520,
        backgroundColor: ctx.s.card,
        borderTopLeftRadius: 20,
        borderTopRightRadius: 20,
        borderWidth: 1,
        borderColor: ctx.s.border,
        padding: 16,
        zIndex: 20,
      }}
      contentContainerStyle={{ gap: 10 }}
      keyboardShouldPersistTaps="handled"
    >
      <View style={{ flexDirection: 'row', alignItems: 'center' }}>
        <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, fontWeight: '800', color: ctx.s.foreground }}>
          Nueva cuenta de cobro
        </Text>
        <View style={{ flex: 1 }} />
        <Pressable onPress={onClose} accessibilityRole="button" accessibilityLabel="Cerrar" style={{ width: 44, height: 44, alignItems: 'center', justifyContent: 'center' }}>
          <Text style={{ color: ctx.s.mutedForeground, fontSize: 16 }}>✕</Text>
        </Pressable>
      </View>

      {/* El TIPO primero — el país después (el país decide catálogo y campos) */}
      <VeSegmented value={kind} segments={kindSegments} onChange={setKind} ctx={ctx} />
      <VeSegmented
        value={country as 'VE'}
        segments={[
          { value: 'VE', label: 'VE' },
          { value: 'CO', label: 'CO' },
          { value: 'MX', label: 'MX' },
          { value: 'US', label: 'US' },
          { value: 'BR', label: 'BR' },
        ]}
        onChange={(v) => {
          setCountry(v);
          setBank(banksForCountry(v)[0] ?? '');
          setDocType((DOC_TYPES_BY_COUNTRY[v] ?? ['V'])[0]!);
          if (v !== 'VE' && kind === 'pagoMovil') setKind(v === 'US' ? 'zelle' : 'transferencia');
          if (v !== 'US' && kind === 'zelle') setKind('transferencia');
        }}
        ctx={ctx}
      />
      <VeInput value={label} onChangeText={setLabel} label="Nombre (opcional)" placeholder="Cuenta principal" ctx={ctx} />

      {kind !== 'zelle' ? (
        <View>
          <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.caption, fontWeight: '600', color: ctx.s.mutedForeground, marginBottom: 4 }}>
            Banco{country === 'VE' ? ` · ${bank ? bankWithCode(bank).split(' · ')[1] ?? '' : ''}` : ''}
          </Text>
          <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ gap: 8, paddingRight: 16 }}>
            {banksForCountry(country).map((b) => (
              <Pressable
                key={b}
                onPress={() => setBank(b)}
                accessibilityRole="button"
                accessibilityState={{ selected: bank === b }}
                style={{
                  minHeight: 44,
                  justifyContent: 'center',
                  borderRadius: 999,
                  paddingHorizontal: 12,
                  backgroundColor: bank === b ? ctx.s.foreground : ctx.s.muted,
                }}
              >
                <Text
                  style={{
                    fontFamily: VE_FONT.sans,
                    fontSize: VE_SIZE.caption,
                    fontWeight: '700',
                    color: bank === b ? ctx.s.background : ctx.s.foreground,
                  }}
                >
                  {country === 'VE' ? bankWithCode(b) : b}
                </Text>
              </Pressable>
            ))}
          </ScrollView>
        </View>
      ) : null}

      {kind === 'transferencia' ? (
        <>
          {country !== 'US' ? (
            <VeSegmented
              value={type}
              segments={[
                { value: 'corriente', label: 'Corriente' },
                { value: 'ahorro', label: 'Ahorro' },
              ]}
              onChange={setType}
              ctx={ctx}
            />
          ) : null}
          {country === 'US' ? (
            <VeInput value={routing} onChangeText={setRouting} label="Routing ABA" placeholder="021000021" keyboard="numeric" maxLength={9} ctx={ctx} />
          ) : null}
          {country === 'BR' ? (
            <VeInput value={routing} onChangeText={setRouting} label="Agência" placeholder="1234" keyboard="numeric" maxLength={5} ctx={ctx} />
          ) : null}
          <VeInput
            value={number}
            onChangeText={setNumber}
            label={country === 'MX' ? 'CLABE' : 'Número de cuenta'}
            placeholder={country === 'MX' ? '18 dígitos' : country === 'US' ? '1234567890' : '20 dígitos'}
            keyboard="numeric"
            maxLength={country === 'MX' ? 18 : 20}
            ctx={ctx}
          />
        </>
      ) : null}

      {kind === 'zelle' ? (
        <>
          <VeInput value={holder} onChangeText={setHolder} label="Titular (nombre completo)" placeholder="Como aparece en Zelle" maxLength={40} ctx={ctx} />
          <VeInput value={phone} onChangeText={setPhone} label="Correo o teléfono de EE. UU." placeholder="nombre@correo.com" keyboard="email" ctx={ctx} />
        </>
      ) : null}

      {kind !== 'zelle' && country !== 'US' ? (
        <>
          {DOC_TYPES_BY_COUNTRY[country] ? (
            <VeSegmented
              value={docType}
              segments={DOC_TYPES_BY_COUNTRY[country]!.map((t) => ({
                value: t,
                label: t,
                semantic: docSemantic(country, t),
              }))}
              onChange={setDocType}
              ctx={ctx}
            />
          ) : null}
          <VeInput
            value={docId}
            onChangeText={setDocId}
            label={country === 'MX' ? 'RFC' : country === 'VE' ? 'Documento' : 'Cédula'}
            placeholder={
              country === 'MX'
                ? 'XXXX000000XXX'
                : country === 'VE'
                  ? docType === 'P'
                    ? 'VA123456'
                    : '12345678'
                  : '1020304050'
            }
            keyboard={country === 'MX' || (country === 'VE' && docType === 'P') ? 'default' : 'numeric'}
            maxLength={country === 'MX' ? 13 : country === 'BR' ? 14 : 10}
            ctx={ctx}
          />
        </>
      ) : null}

      {kind === 'pagoMovil' ? (
        <>
          {/* v53: el teléfono se formatea EN VIVO «0414-123 4567». */}
          <VeInput
            value={fmtPhoneVe(phone)}
            onChangeText={(v) => setPhone(v.replace(/[^0-9]/g, ''))}
            label="Teléfono"
            placeholder="04141234567"
            keyboard="phone"
            maxLength={13}
            ctx={ctx}
          />
          <VeInput value={concept} onChangeText={setConcept} label="Concepto (opcional)" placeholder="Compra #1023" maxLength={24} ctx={ctx} />
        </>
      ) : null}

      {avisos.length > 0 ? (
        <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, color: ctx.ink.warn }}>
          {avisos.join(' · ')}
        </Text>
      ) : null}

      <View style={{ flexDirection: 'row', gap: 8 }}>
        <View style={{ flex: 1 }}>
          <VeBtn title="Cancelar" variant="secondary" onPress={onClose} expanded ctx={ctx} />
        </View>
        <View style={{ flex: 1 }}>
          <VeBtn title="Guardar" onPress={guardar} expanded ctx={ctx} />
        </View>
      </View>
      <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.caption, color: ctx.s.mutedForeground }}>
        {accountCobraEnBs(candidate) ? 'Esta cuenta cobra en bolívares.' : 'Esta cuenta cobra en su divisa local.'}
      </Text>
    </ScrollView>
  );
}

function docSemantic(country: string, t: string): string {
  if (country === 'VE') {
    return (
      {
        V: 'Venezolano',
        E: 'Extranjero',
        J: 'Jurídico, RIF',
        G: 'Gobierno, RIF',
        P: 'Pasaporte',
      }[t] ?? t
    );
  }
  if (country === 'BR') {
    return { CPF: 'CPF, persona física', CNPJ: 'CNPJ, empresa' }[t] ?? t;
  }
  return t;
}
