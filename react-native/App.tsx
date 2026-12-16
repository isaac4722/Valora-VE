/**
 * ─── ValoraVE · Raíz de la app React Native (experimento) ──────────────────
 * El mismo esqueleto de la app Flutter: shell con pestañas (Inicio ·
 * Conversor · Lista · Cuentas · Sala · Ajustes), tema claro/oscuro del
 * sistema, fuentes reales (Inter · SpaceGrotesk · JetBrainsMono) y el
 * tablero de tasas vivo al abrir.
 */

import React, { useEffect, useMemo, useState } from 'react';
import {
  I18nManager,
  Pressable,
  ScrollView,
  StatusBar,
  Text,
  View,
  useColorScheme,
} from 'react-native';
import { useFonts } from 'expo-font';
import { SafeAreaProvider, SafeAreaView } from 'react-native-safe-area-context';
import { VE_DARK, VE_INK_DARK, VE_INK_LIGHT, VE_LIGHT, VE_FONT, VE_SIZE } from './src/core/theme';
import { useStore } from './src/store/useStore';
import { refreshBoard } from './src/store/rates';
import { InicioScreen } from './src/screens/Inicio';
import { ConversorScreen } from './src/screens/Conversor';
import { ListaScreen } from './src/screens/Lista';
import { CuentasScreen } from './src/screens/Cuentas';
import { AjustesScreen } from './src/screens/Ajustes';
import { SalaScreen } from './src/screens/Sala';
import type { VeCtx } from './src/components/kit';

type TabId = 'inicio' | 'conversor' | 'lista' | 'cuentas' | 'sala' | 'ajustes';

const TABS: { id: TabId; label: string }[] = [
  { id: 'inicio', label: 'Inicio' },
  { id: 'conversor', label: 'Conversor' },
  { id: 'lista', label: 'Lista' },
  { id: 'cuentas', label: 'Cuentas' },
  { id: 'sala', label: 'Sala' },
  { id: 'ajustes', label: 'Ajustes' },
];

export default function App() {
  const [fontsReady] = useFonts({
    [VE_FONT.sans]: require('./assets/fonts/Inter-Regular.ttf'),
    'Inter-Medium': require('./assets/fonts/Inter-Medium.ttf'),
    'Inter-SemiBold': require('./assets/fonts/Inter-SemiBold.ttf'),
    'Inter-Bold': require('./assets/fonts/Inter-Bold.ttf'),
    [VE_FONT.display]: require('./assets/fonts/SpaceGrotesk-Bold.ttf'),
    [VE_FONT.mono]: require('./assets/fonts/JetBrainsMono.ttf'),
  });

  const systemDark = useColorScheme() === 'dark';
  const themePref = useStore((s) => s.settings.theme);
  const hydrate = useStore((s) => s.hydrate);
  const dark = themePref === 'system' ? systemDark : themePref === 'dark';

  const [tab, setTab] = useState<TabId>('inicio');
  const [booted, setBooted] = useState(false);

  useEffect(() => {
    let alive = true;
    (async () => {
      await hydrate();
      if (!alive) return;
      setBooted(true);
      // El tablero se refresca al abrir (offline-first: si no hay red,
      // pinta lo del último disco).
      void refreshBoard();
    })();
    return () => {
      alive = false;
    };
  }, [hydrate]);

  const ctx: VeCtx = useMemo(
    () => ({
      s: dark ? VE_DARK : VE_LIGHT,
      ink: dark ? VE_INK_DARK : VE_INK_LIGHT,
      dark,
    }),
    [dark],
  );

  if (!fontsReady || !booted) {
    return (
      <SafeAreaProvider>
        <SafeAreaView style={{ flex: 1, backgroundColor: ctx.s.background }} />
      </SafeAreaProvider>
    );
  }

  I18nManager.allowRTL(false);

  return (
    <SafeAreaProvider>
      <StatusBar barStyle={dark ? 'light-content' : 'dark-content'} />
      <SafeAreaView style={{ flex: 1, backgroundColor: ctx.s.background }} edges={['top']}>
        {/* Encabezado de pantalla */}
        <View
          style={{
            paddingHorizontal: 16,
            paddingTop: 8,
            paddingBottom: 6,
            borderBottomWidth: 1,
            borderBottomColor: ctx.s.border,
            backgroundColor: ctx.s.background,
          }}
        >
          <Text
            style={{
              fontFamily: VE_FONT.sans,
              fontSize: VE_SIZE.title,
              fontWeight: '800',
              color: ctx.s.foreground,
            }}
          >
            {TABS.find((t) => t.id === tab)?.label}
          </Text>
          <Text
            style={{
              fontFamily: VE_FONT.sans,
              fontSize: VE_SIZE.caption,
              color: ctx.s.mutedForeground,
              marginTop: 1,
            }}
          >
            ValoraVE — cuánto vale tu dinero en Venezuela
          </Text>
        </View>

        <ScrollView
          style={{ flex: 1, backgroundColor: ctx.s.background }}
          contentContainerStyle={{ padding: 16, paddingBottom: 96 }}
          keyboardShouldPersistTaps="handled"
        >
          {tab === 'inicio' && <InicioScreen ctx={ctx} />}
          {tab === 'conversor' && <ConversorScreen ctx={ctx} />}
          {tab === 'lista' && <ListaScreen ctx={ctx} />}
          {tab === 'cuentas' && <CuentasScreen ctx={ctx} />}
          {tab === 'sala' && <SalaScreen ctx={ctx} />}
          {tab === 'ajustes' && <AjustesScreen ctx={ctx} />}
        </ScrollView>

        {/* Barra de pestañas */}
        <View
          style={{
            flexDirection: 'row',
            backgroundColor: ctx.s.card,
            borderTopWidth: 1,
            borderTopColor: ctx.s.border,
            paddingBottom: 12,
            paddingTop: 6,
          }}
        >
          {TABS.map((t) => {
            const on = t.id === tab;
            return (
              <Pressable
                key={t.id}
                onPress={() => setTab(t.id)}
                accessibilityRole="tab"
                accessibilityState={{ selected: on }}
                style={{ flex: 1, alignItems: 'center', paddingVertical: 6 }}
              >
                <Text
                  style={{
                    fontFamily: VE_FONT.sans,
                    fontSize: VE_SIZE.caption,
                    fontWeight: on ? '800' : '600',
                    color: on ? ctx.s.foreground : ctx.s.mutedForeground,
                  }}
                >
                  {t.label}
                </Text>
              </Pressable>
            );
          })}
        </View>
      </SafeAreaView>
    </SafeAreaProvider>
  );
}
