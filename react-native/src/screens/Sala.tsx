/**
 * ─── Sala en vivo (puerto RN del hub de room_screen.dart, modo EXPERIMENTO) ──
 * En la app Flutter la sala es P2P de verdad (Cerca/WiFi/BT/relay). En este
 * experimento RN el hub replica la PANTALLA y la terminología honesta
 * («escuchar», no «escanear»), con un transporte local honesto: el estado
 * vive en este teléfono y queda claro qué falta para la paridad total.
 */

import React, { useMemo, useState } from 'react';
import { Text, View, Pressable } from 'react-native';
import { VeCtx, VeCard, Eyebrow, VeBtn, VeSegmented, VeInput, Stamp } from '../components/kit';
import { useStore } from '../store/useStore';
import { VE_FONT, VE_SIZE, VE_RADIUS } from '../core/theme';
import { fmtMoney, fmtNum } from '../core/fmt';
import { currencySymbol } from '../core/currencies';

type RoomMode = 'cerca' | 'wifi' | 'bt' | 'servidor';

/** El estado de la sala DEMO (local): código, PIN, miembros, lista. */
interface DemoRoom {
  code: string;
  name: string;
  hostName: string;
  pin: string;
  members: { id: string; name: string }[];
}

function randomCode(): string {
  const abc = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  let s = '';
  for (let i = 0; i < 8; i++) s += abc[Math.floor(Math.random() * abc.length)];
  return s;
}

const EMOJIS = ['🍕', '🚀', '🎸', '🦊', '⚽', '🧠', '🌵', '🎲'];

export function SalaScreen({ ctx }: { ctx: VeCtx }) {
  const store = useStore();
  const [mode, setMode] = useState<RoomMode>('cerca');
  const [room, setRoom] = useState<DemoRoom | null>(null);
  const [myName, setMyName] = useState('Comprador');
  const [roomName, setRoomName] = useState('');
  const [usePin, setUsePin] = useState(true);
  const [pin, setPin] = useState<string[]>([]);

  const totals = useMemo(
    () => store.cart.reduce((a, it) => a + it.price * it.quantity, 0),
    [store.cart],
  );

  const create = () => {
    const code = randomCode();
    setRoom({
      code,
      name: roomName.trim().length > 0 ? roomName.trim() : `Sala ${code}`,
      hostName: myName.trim().length >= 2 ? myName.trim() : 'Anfitrión',
      pin: usePin ? pin.join('') : '',
      members: [{ id: 'host', name: myName.trim().length >= 2 ? myName.trim() : 'Anfitrión' }],
    });
  };

  if (room) {
    // ── Sala viva (demo local) ──
    return (
      <View style={{ gap: 14 }}>
        <VeCard ctx={ctx} style={{ gap: 8 }}>
          <View style={{ flexDirection: 'row', alignItems: 'center' }}>
            <Eyebrow ctx={ctx}>Código de la sala</Eyebrow>
            <View style={{ flex: 1 }} />
            <Text
              accessibilityLabel={`Código ${room.code.slice(0, 4)} ${room.code.slice(4)}`}
              style={{ fontFamily: VE_FONT.display, fontSize: VE_SIZE.title, fontWeight: '700', color: ctx.s.foreground, letterSpacing: 2 }}
            >
              {room.code.slice(0, 4)}-{room.code.slice(4)}
            </Text>
          </View>
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6, marginTop: 4 }}>
            <Stamp text={`${room.name}`} color={ctx.s.foreground} />
            <Stamp text={`En vivo · ${mode}`} color={ctx.ink.pos} />
            {room.pin.length > 0 ? <Stamp text={`PIN ${room.pin}`} color={ctx.ink.manual} /> : null}
          </View>
        </VeCard>

        <VeCard ctx={ctx} style={{ gap: 10 }}>
          <View style={{ flexDirection: 'row', alignItems: 'center' }}>
            <Eyebrow ctx={ctx}>Lista compartida</Eyebrow>
            <View style={{ flex: 1 }} />
            {/* v53: el sello dice la verdad (demo local = sin sincronizar). */}
            <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.caption, fontWeight: '700', color: ctx.ink.warn }}>
              Sincronizando…
            </Text>
          </View>
          {store.cart.length === 0 ? (
            <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, color: ctx.s.mutedForeground }}>
              La lista compartida nace vacía — agrega productos en la pestaña Lista.
            </Text>
          ) : (
            store.cart.map((it) => (
              <View key={it.id} style={{ flexDirection: 'row', alignItems: 'center' }}>
                <Text
                  numberOfLines={1}
                  style={{ flex: 1, fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, color: ctx.s.foreground }}
                >
                  {it.checked ? '✓ ' : '· '}{it.name} ×{it.quantity}
                </Text>
                <Text style={{ fontFamily: VE_FONT.display, fontSize: VE_SIZE.body, fontWeight: '700', color: ctx.s.foreground }}>
                  {fmtNum(it.price * it.quantity)} {currencySymbol(it.currency)}
                </Text>
              </View>
            ))
          )}
          <View style={{ borderTopWidth: 1, borderTopColor: ctx.s.border, paddingTop: 8, flexDirection: 'row' }}>
            <Text style={{ flex: 1, fontFamily: VE_FONT.sans, fontSize: VE_SIZE.caption, color: ctx.s.mutedForeground }}>
              TOTAL (demo local)
            </Text>
            <Text style={{ fontFamily: VE_FONT.display, fontSize: VE_SIZE.body, fontWeight: '700', color: ctx.s.foreground }}>
              {fmtMoney(totals, 'USD')} $
            </Text>
          </View>
        </VeCard>

        <VeCard ctx={ctx} style={{ gap: 8 }}>
          <Eyebrow ctx={ctx}>Personas</Eyebrow>
          {room.members.map((m) => (
            <Text key={m.id} style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, fontWeight: '700', color: ctx.s.foreground }}>
              {m.name} · <Text style={{ color: ctx.ink.pos, fontWeight: '500' }}>ANFITRIÓN</Text>
            </Text>
          ))}
        </VeCard>

        <VeBtn title="Cerrar la sala" variant="danger" onPress={() => setRoom(null)} ctx={ctx} />
      </View>
    );
  }

  // ── El hub ──
  return (
    <View style={{ gap: 14 }}>
      <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, color: ctx.s.mutedForeground }}>
        Sincroniza la lista P2P — sin internet, sin cuentas. (Experimento RN:
        esta vista funciona en LOCAL; la sincronización entre teléfonos es la
        parte que vive en la app Flutter con su propia tecnología.)
      </Text>

      {/* Modo de conexión */}
      <VeCard ctx={ctx} style={{ gap: 10 }}>
        <Eyebrow ctx={ctx}>Modo de conexión</Eyebrow>
        <VeSegmented
          value={mode}
          segments={[
            { value: 'cerca', label: 'Cerca' },
            { value: 'wifi', label: 'WiFi' },
            { value: 'bt', label: 'BT' },
            { value: 'servidor', label: 'Servidor' },
          ]}
          onChange={setMode}
          ctx={ctx}
        />
        <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, color: ctx.s.mutedForeground }}>
          {mode === 'servidor'
            ? 'En modo Servidor las salas no se anuncian en la red — se entra con el código de 8 o con el QR del anfitrión.'
            : 'En Cerca, WiFi y Bluetooth los datos viajan directo entre teléfonos (P2P).'}
        </Text>
      </VeCard>

      {/* La decisión: dos puertas */}
      <VeCard ctx={ctx} style={{ gap: 12 }}>
        <Eyebrow ctx={ctx}>Crear una sala</Eyebrow>
        <VeInput value={myName} onChangeText={setMyName} label="Tu nombre (anfitrión)" ctx={ctx} />
        <VeInput value={roomName} onChangeText={setRoomName} label="Nombre de la sala" placeholder="Compra del sábado" ctx={ctx} />
        <Pressable
          onPress={() => setUsePin(!usePin)}
          accessibilityRole="switch"
          accessibilityState={{ checked: usePin }}
          style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}
        >
          <View
            style={{
              width: 44,
              height: 26,
              borderRadius: 999,
              padding: 2,
              backgroundColor: usePin ? ctx.s.primary : ctx.s.muted,
              justifyContent: 'center',
            }}
          >
            <View
              style={{
                width: 20,
                height: 20,
                borderRadius: 999,
                backgroundColor: usePin ? ctx.s.primaryForeground : ctx.s.mutedForeground,
                transform: [{ translateX: usePin ? 18 : 0 }],
              }}
            />
          </View>
          <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, color: ctx.s.foreground }}>
            Pedir PIN de emojis (opcional)
          </Text>
        </Pressable>
        {usePin ? (
          <View style={{ gap: 6 }}>
            <View style={{ flexDirection: 'row', gap: 8 }}>
              {Array.from({ length: 4 }).map((_, i) => (
                <View
                  key={i}
                  style={{
                    width: 42,
                    height: 42,
                    borderRadius: 11,
                    backgroundColor: ctx.s.muted,
                    borderWidth: 1,
                    borderColor: ctx.s.border,
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  <Text style={{ fontSize: 17 }}>{pin[i] ?? ''}</Text>
                </View>
              ))}
            </View>
            <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
              {EMOJIS.map((e) => (
                <Pressable
                  key={e}
                  onPress={() => setPin((p) => (p.length < 4 ? [...p, e] : p))}
                  accessibilityRole="button"
                  accessibilityLabel={`Marcar ${e}`}
                  style={{
                    width: 44,
                    height: 44,
                    borderRadius: 12,
                    backgroundColor: ctx.s.muted,
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  <Text style={{ fontSize: 17 }}>{e}</Text>
                </Pressable>
              ))}
            </View>
            <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.caption, color: ctx.s.mutedForeground }}>
              Muéstralos en persona a quien se una; deberá marcarlos para entrar.
            </Text>
          </View>
        ) : null}
        <VeBtn title={`Crear por ${MODE_LABEL[mode]}`} onPress={create} expanded ctx={ctx} />
      </VeCard>

      {/* Unirse: el código de 8 a mano (el QR solo llena — orden del dueño) */}
      <VeCard ctx={ctx} style={{ gap: 10 }}>
        <Eyebrow ctx={ctx}>Unirme a una sala</Eyebrow>
        <VeInput value={myName} onChangeText={setMyName} label="Tu nombre (comprador)" ctx={ctx} />
        <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, color: ctx.s.mutedForeground }}>
          Escribe las 8 letras y números que te dio el anfitrión. En la app
          Flutter el QR SOLO llena este campo — nunca entra solo.
        </Text>
        <VeBtn
          title="Unirme por Cerca"
          variant="secondary"
          ctx={ctx}
          onPress={() => {
            // Experimento: la unión real entre teléfonos vive en la app
            // Flutter (Cerca/WiFi/BT/relay con su propia tecnología).
          }}
        />
      </VeCard>

      {/* Salas cercanas: la escucha es EXPLÍCITA (orden del dueño) */}
      <VeCard ctx={ctx} style={{ gap: 8 }}>
        <View style={{ flexDirection: 'row', alignItems: 'center' }}>
          <Eyebrow ctx={ctx}>Salas cercanas</Eyebrow>
          <View style={{ flex: 1 }} />
        </View>
        {mode === 'servidor' ? (
          <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, color: ctx.s.mutedForeground }}>
            En modo Servidor las salas no se anuncian en la red — se entra con el código de 8 o con el QR del anfitrión.
          </Text>
        ) : (
          <Text style={{ fontFamily: VE_FONT.sans, fontSize: VE_SIZE.body, color: ctx.s.mutedForeground }}>
            Salas públicas por {MODE_LABEL[mode]} — en la app Flutter tocas
            «Escuchar» y el radar las encuentra (la palabra es ESCUCHAR: el
            escaneo es para el QR).
          </Text>
        )}
      </VeCard>
    </View>
  );
}

const MODE_LABEL: Record<RoomMode, string> = {
  cerca: 'Cerca',
  wifi: 'WiFi o Hotspot',
  bt: 'Bluetooth',
  servidor: 'Servidor',
};

/** Radio del kit — reexport para futuros usos de la sala. */
export { VE_RADIUS };
