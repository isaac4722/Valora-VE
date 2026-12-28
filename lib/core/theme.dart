/// Tema de ValoraVE — tokens EXACTOS del prototipo web de referencia
/// (TASK-34, orden del dueño): zinc neutro de precisión estilo Linear/Vercel,
/// tinta casi negra como primario (botón invertido fg→bg), bordes 100 % y
/// CERO sombras: plana como un instrumento. El color de datos solo
/// significa (oficial/paralelo, sube/baja/meta) y cada tono trae su fondo
/// tenue para badges legibles en ambos brillos.
/// CONTRATO (§8): aquí vive la ÚNICA definición de kEaseVe — ui.dart la
/// re-exporta para no romper a quien la importe desde ahí.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Curva firma del sistema (EASE [0.16, 1, 0.3, 1]).
const Cubic kEaseVe = Cubic(0.16, 1.0, 0.3, 1.0);

/// ─── Sistema tipográfico (orden del dueño, v28) ──────────────────────────
/// La app usa EXACTAMENTE 4 tamaños de texto, en todo el árbol:
///
///   [caption] 11   · rótulos, metadatos, sellos y hints (piso legible)
///   [body]    13.5 · texto y datos (el tamaño de trabajo)
///   [title]   17   · títulos de sección/tarjeta y botones grandes
///   [display] 30   · cifras héroe y títulos de pantalla (Space Grotesk)
///
/// Ningún otro tamaño existe en `lib/`. Los pesos (w500-w800), la familia
/// (Inter/Space Grotesk) y el color aportan la jerarquía; el tamaño no varía.
abstract final class VeType {
  static const double caption = 11;
  static const double body = 13.5;
  static const double title = 17;
  static const double display = 30;
}

/// Paleta por rol, light (zinc del prototipo) y dark (grafito zinc).
///
/// Los valores son EXACTOS a los CSS custom properties del prototipo de
/// referencia (`:root` y `.dark`): ni un tono inventado, ni una opacidad
/// nueva. El «primario» es la propia tinta (Linear/Vercel): el botón
/// principal es fg con texto bg — cero acentos de marca.
class VeColors {
  const VeColors._();

  // ── Claro (blanco + azul-gris · paleta v44.1 del dueño) ──
  static const Color bgLight = Color(0xFFF7F9FC); // --bg
  static const Color cardLight = Color(0xFFFFFFFF); // --surface
  static const Color fgLight = Color(0xFF111827); // --fg
  static const Color mutedLight = Color(0xFFEEF2F7); // --subtle
  static const Color mutedFgLight = Color(0xFF5C6B80); // --muted
  static const Color primaryLight = Color(0xFF1F4E79); // azul-gris profundo
  static const Color accentLight = Color(0xFFE3EAF3); // --hover
  static const Color borderLight = Color(0xFFD5DEE9); // --line
  static const Color destructiveLight = Color(0xFFB42318); // --neg

  // ── Oscuro (grafito azulado · paleta v44.1 del dueño) ──
  static const Color bgDark = Color(0xFF0B0F17); // --bg
  static const Color cardDark = Color(0xFF111827); // --surface
  static const Color fgDark = Color(0xFFE8EEF6); // --fg
  static const Color mutedDark = Color(0xFF1B2534); // --subtle
  static const Color mutedFgDark = Color(0xFF94A3B8); // --muted
  static const Color primaryDark = fgDark; // botón invertido fg→bg
  static const Color onPrimaryDark = Color(0xFF0B0F17); // --bg
  static const Color accentDark = Color(0xFF243246); // --hover
  static const Color borderDark = Color(0xFF2A3850); // --line
  static const Color destructiveDark = Color(0xFFF0705F); // --neg

  // ── Bordes fuertes y texto terciario (inputs, chips, kbd) ──
  /// `--line-strong` claro: el borde de controles vivos (inputs, botones
  /// secundarios) — un punto más decidido que [borderLight]. v56 (Goldfish
  /// 1.4.11): pasa el 3:1 sobre blanco (3.56), bg (3.37) y el fill `muted`
  /// del buscador de salas (3.16) — antes 1.73:1.
  static const Color lineStrongLight = Color(0xFF758AA1);

  /// `--line-strong` oscuro. v56: 3.54 sobre tarjeta, 3.83 sobre bg y
  /// 3.08 sobre el fill `mutedDark` — antes 1.97:1.
  static const Color lineStrongDark = Color(0xFF5E7188);

  // ── Sombras cortas (elevación 1: píldoras activas del segmentado Ve) ──
  /// v23.3 (pez 2-a): la sombra de la píldora activa en claro — la tinta
  /// `fg` al 8 % (el literal gemelo `0x140C1016` de theme.dart unificado).
  static const Color shadowLight = Color(0x1409090B);

  /// Sombra corta en oscuro — negro al 35 %.
  static const Color shadowDark = Color(0x59000000);

  /// `--faint` claro: texto terciario (placeholders, hints, kbd).
  static const Color faintLight = Color(0xFF7A879B);

  /// `--faint` oscuro.
  static const Color faintDark = Color(0xFF7C8AA0);

  // ── Semánticas de dinero y tasas (light / dark · prototipo) ──
  static const Color posLight = Color(0xFF0E7A57); // --pos
  static const Color posDark = Color(0xFF3ECF9A);
  static const Color negLight = Color(0xFFB42318); // --neg
  static const Color negDark = Color(0xFFF0705F);
  static const Color warnLight = Color(0xFFB45309); // --warn
  static const Color warnDark = Color(0xFFF0A560);
  static const Color manualLight = Color(0xFF5B4BC4); // --info
  static const Color manualDark = Color(0xFF9D90F2);
  // Monedas hermanas (fuera del prototipo VE): tonos propios que armonizan
  // con el zinc, sin tocar la semántica oficial/paralelo.
  static const Color copLight = Color(0xFF5D6B13);
  static const Color copDark = Color(0xFFB5C65E);
  static const Color brlLight = Color(0xFF12873C);
  static const Color brlDark = Color(0xFF5FCD84);
  static const Color mxnLight = Color(0xFFB03D90);
  static const Color mxnDark = Color(0xFFE391CB);
  // Cripto (v23.2): USDT teal — color de marca del coin, con versión
  // clara (contraste AA sobre fondo claro) y oscura (brillo).
  static const Color usdtLight = Color(0xFF17805F);
  static const Color usdtDark = Color(0xFF3FCB9C);

  // ── Fondos tenues de los tonos (badges del prototipo) ──
  /// `--pos-bg` claro: badge verde sobre fondo mentolado.
  static const Color posBgLight = Color(0xFFE6F4EE);

  /// `--pos-bg` oscuro.
  static const Color posBgDark = Color(0xFF0F2A21);

  /// `--neg-bg` claro.
  static const Color negBgLight = Color(0xFFFBEAE8);

  /// `--neg-bg` oscuro.
  static const Color negBgDark = Color(0xFF2D1411);

  /// `--warn-bg` claro.
  static const Color warnBgLight = Color(0xFFFDF1E1);

  /// `--warn-bg` oscuro.
  static const Color warnBgDark = Color(0xFF2B1E0F);

  /// `--info-bg` claro.
  static const Color infoBgLight = Color(0xFFEEEBFB);

  /// `--info-bg` oscuro.
  static const Color infoBgDark = Color(0xFF1C1840);

  /// Devuelve el set de semánticas del TEMA ACTIVO (v17.6 R1-1).
  ///
  /// Las semánticas viven ahora en [VeInk] como `ThemeExtension` registrado
  /// en `AppTheme.light()/dark()` — viajan DENTRO de ThemeData (lerp suave
  /// entre temas, visibles para tests dorados y Material You). El fallback
  /// por brillo queda como red de seguridad (pantallas sin tema registrado,
  /// tests). API pública intacta: ninguna llamada del repo cambia.
  static VeInk of(BuildContext context) {
    final ext = Theme.of(context).extension<VeInk>();
    if (ext != null) return ext;
    return Theme.of(context).brightness == Brightness.dark
        ? const VeInk.dark()
        : const VeInk.light();
  }
}

/// Semánticas de datos para el tema activo.
///
/// v17.6 (RECHECK R1-1): [VeInk] ES ahora un `ThemeExtension<VeInk>` —
/// el registro vive en `AppTheme._build` (`extensions:`), así el set viaja
/// con el ThemeData (requirement «ThemeExtension creado y aplicado en
/// MaterialApp»). Evolución, no reescritura: los 7 campos y los constructores
/// light/dark son EXACTAMENTE los mismos tokens de siempre.
class VeInk extends ThemeExtension<VeInk> {
  const VeInk({
    required this.pos,
    required this.neg,
    required this.warn,
    required this.manual,
    required this.cop,
    required this.brl,
    required this.mxn,
    required this.usdt,
    this.posBg = const Color(0x1A0E7A57),
    this.negBg = const Color(0x1AD33A2C),
    this.warnBg = const Color(0x1AB45309),
    this.infoBg = const Color(0x1A5B4BC4),
  });

  const VeInk.light()
    : this(
        pos: VeColors.posLight,
        neg: VeColors.negLight,
        warn: VeColors.warnLight,
        manual: VeColors.manualLight,
        cop: VeColors.copLight,
        brl: VeColors.brlLight,
        mxn: VeColors.mxnLight,
        usdt: VeColors.usdtLight,
        posBg: VeColors.posBgLight,
        negBg: VeColors.negBgLight,
        warnBg: VeColors.warnBgLight,
        infoBg: VeColors.infoBgLight,
      );

  const VeInk.dark()
    : this(
        pos: VeColors.posDark,
        neg: VeColors.negDark,
        warn: VeColors.warnDark,
        manual: VeColors.manualDark,
        cop: VeColors.copDark,
        brl: VeColors.brlDark,
        mxn: VeColors.mxnDark,
        usdt: VeColors.usdtDark,
        posBg: VeColors.posBgDark,
        negBg: VeColors.negBgDark,
        warnBg: VeColors.warnBgDark,
        infoBg: VeColors.infoBgDark,
      );

  final Color pos; // verde — oficiales, positivo
  final Color neg; // rojo — paralelos, negativo, destructivo
  final Color warn; // ámbar — promedios, avisos
  final Color manual; // violeta — manuales / EUR
  final Color cop; // oliva
  final Color brl; // verde Brasil
  final Color mxn; // magenta
  final Color usdt; // teal USDT (v23.2)

  /// Fondos tenues de badge (`--pos-bg` & co. del prototipo): superficie
  /// donde el tono correspondiente es texto — contraste AA sin esfuerzo.
  final Color posBg;
  final Color negBg;
  final Color warnBg;
  final Color infoBg;

  @override
  VeInk copyWith({
    Color? pos,
    Color? neg,
    Color? warn,
    Color? manual,
    Color? cop,
    Color? brl,
    Color? mxn,
    Color? usdt,
    Color? posBg,
    Color? negBg,
    Color? warnBg,
    Color? infoBg,
  }) => VeInk(
    pos: pos ?? this.pos,
    neg: neg ?? this.neg,
    warn: warn ?? this.warn,
    manual: manual ?? this.manual,
    cop: cop ?? this.cop,
    brl: brl ?? this.brl,
    mxn: mxn ?? this.mxn,
    usdt: usdt ?? this.usdt,
    posBg: posBg ?? this.posBg,
    negBg: negBg ?? this.negBg,
    warnBg: warnBg ?? this.warnBg,
    infoBg: infoBg ?? this.infoBg,
  );

  @override
  VeInk lerp(VeInk? other, double t) {
    if (other == null) return this;
    return VeInk(
      pos: Color.lerp(pos, other.pos, t)!,
      neg: Color.lerp(neg, other.neg, t)!,
      warn: Color.lerp(warn, other.warn, t)!,
      manual: Color.lerp(manual, other.manual, t)!,
      cop: Color.lerp(cop, other.cop, t)!,
      brl: Color.lerp(brl, other.brl, t)!,
      mxn: Color.lerp(mxn, other.mxn, t)!,
      usdt: Color.lerp(usdt, other.usdt, t)!,
      posBg: Color.lerp(posBg, other.posBg, t)!,
      negBg: Color.lerp(negBg, other.negBg, t)!,
      warnBg: Color.lerp(warnBg, other.warnBg, t)!,
      infoBg: Color.lerp(infoBg, other.infoBg, t)!,
    );
  }
}

/// Temas Material de la app, construidos sobre los tokens del diseño.
///
/// Material You (dp6 · mejora 2): [dynamicScheme] llega de DynamicColorBuilder
/// (Android 12+) ya armonizado. CONTRATO: SOLO pinta primario/onPrimary —
/// superficies, bordes, texto y la semántica de dinero (error/pos/neg/warn)
/// son tokens de marca y NUNCA se tocan: la cifra de una compra no cambia de
/// color porque el usuario eligió otro wallpaper.
abstract final class AppTheme {
  static ThemeData light([ColorScheme? dynamicScheme]) => _build(
    bg: VeColors.bgLight,
    card: VeColors.cardLight,
    fg: VeColors.fgLight,
    muted: VeColors.mutedLight,
    mutedFg: VeColors.mutedFgLight,
    primary: VeColors.primaryLight,
    onPrimary: Colors.white,
    accent: VeColors.accentLight,
    border: VeColors.borderLight,
    destructive: VeColors.destructiveLight,
    isDark: false,
    dynamicScheme: dynamicScheme,
  );

  static ThemeData dark([ColorScheme? dynamicScheme]) => _build(
    bg: VeColors.bgDark,
    card: VeColors.cardDark,
    fg: VeColors.fgDark,
    muted: VeColors.mutedDark,
    mutedFg: VeColors.mutedFgDark,
    primary: VeColors.primaryDark,
    onPrimary: VeColors.onPrimaryDark,
    accent: VeColors.accentDark,
    border: VeColors.borderDark,
    destructive: VeColors.destructiveDark,
    isDark: true,
    dynamicScheme: dynamicScheme,
  );

  static ThemeData _build({
    required Color bg,
    required Color card,
    required Color fg,
    required Color muted,
    required Color mutedFg,
    required Color primary,
    required Color onPrimary,
    required Color accent,
    required Color border,
    required Color destructive,
    required bool isDark,
    ColorScheme? dynamicScheme,
  }) {
    // Material You: solo el par primario es dinámico; lo demás queda de marca.
    final Color effPrimary = dynamicScheme?.primary ?? primary;
    final Color effOnPrimary = dynamicScheme?.onPrimary ?? onPrimary;
    final ColorScheme scheme = ColorScheme(
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: effPrimary,
      onPrimary: effOnPrimary,
      secondary: mutedFg,
      onSecondary: card,
      tertiary: effPrimary,
      onTertiary: effOnPrimary,
      error: destructive,
      onError: Colors.white,
      surface: card,
      onSurface: fg,
      surfaceContainerLowest: bg,
      surfaceContainerLow: card,
      surfaceContainer: isDark ? VeColors.mutedDark : muted,
      surfaceContainerHigh: accent,
      surfaceContainerHighest: muted,
      onSurfaceVariant: mutedFg,
      outline: mutedFg,
      outlineVariant: border,
      shadow: const Color(0xFF0C1016),
      scrim: Colors.black,
      inversePrimary: effPrimary,
      onInverseSurface: bg,
      inverseSurface: fg,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      // RECHECK R1-1 (v17.6): las semánticas de dinero viajan EN el tema —
      // una sola verdad: Theme.of(context).extension<VeInk>(). En esta
      // versión de Flutter extensions es Iterable: la clave la pone el
      // framework con runtimeType.
      extensions: <ThemeExtension<dynamic>>[
        isDark ? const VeInk.dark() : const VeInk.light(),
      ],
      scaffoldBackgroundColor: bg,
      fontFamily: 'Inter',
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: bg,
        foregroundColor: fg,
        // §8: display en SpaceGrotesk (los números siguen tabulares).
        titleTextStyle: TextStyle(
          fontFamily: 'SpaceGrotesk',
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: fg,
          letterSpacing: -0.2,
        ),
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      // v25 «HOJA»: la tarjeta es INVISIBLE — la jerarquía la crean la
      // tipografía y el espacio, no cajas. Elev 0, sin borde, radio 0 y
      // fondo del papel: cualquier Card residual se disuelve en la hoja.
      cardTheme: CardThemeData(
        elevation: 0,
        shadowColor: Colors.transparent,
        color: bg,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.none,
        shape: const RoundedRectangleBorder(),
      ),
      // §8 transición de página firma (slide 18/10 px + fade).
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: VePageTransitionsBuilder(),
          TargetPlatform.iOS: VePageTransitionsBuilder(),
          TargetPlatform.macOS: VePageTransitionsBuilder(),
          TargetPlatform.linux: VePageTransitionsBuilder(),
          TargetPlatform.windows: VePageTransitionsBuilder(),
          TargetPlatform.fuchsia: VePageTransitionsBuilder(),
        },
      ),
      // v25 «HOJA»: las listas se dividen con hairlines al 65 % de la
      // línea — la separación existe, pero no dibuja cajas.
      dividerTheme: DividerThemeData(
        color: border.withValues(alpha: 0.65),
        thickness: 1,
        space: 1,
      ),
      // Superficies del navegador (§craft-floor): la selección de texto y
      // las barras de scroll también son parte del sistema — no quedan con
      // los defaults del navegador azul.
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: effPrimary,
        selectionColor: mutedFg.withValues(alpha: 0.28),
        selectionHandleColor: effPrimary,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: WidgetStateProperty.all(4),
        minThumbLength: 40,
        radius: Radius.circular(999),
        thumbColor: WidgetStateProperty.resolveWith((Set<WidgetState> s) {
          if (s.contains(WidgetState.dragged)) {
            return isDark ? VeColors.lineStrongDark : VeColors.lineStrongLight;
          }
          if (s.contains(WidgetState.hovered)) {
            return mutedFg.withValues(alpha: 0.55);
          }
          return mutedFg.withValues(alpha: 0.32);
        }),
        trackVisibility: WidgetStateProperty.all(false),
        crossAxisMargin: 2,
        mainAxisMargin: 2,
      ),
      // v25 «HOJA»: input SUBRAYADO — sin fill, sin caja. Reposo línea 1 px
      // line-strong (v56: el token AA ≥3:1 del 1.4.11 — la línea de reposo
      // es la ÚNICA frontera del campo); foco línea 2 px tinta.
      inputDecorationTheme: InputDecorationTheme(
        filled: false,
        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        border: UnderlineInputBorder(
          borderSide: BorderSide(
            color: isDark ? VeColors.lineStrongDark : VeColors.lineStrongLight,
          ),
        ),
        enabledBorder: UnderlineInputBorder(
          borderSide: BorderSide(
            color: isDark ? VeColors.lineStrongDark : VeColors.lineStrongLight,
          ),
        ),
        disabledBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: border.withValues(alpha: 0.45)),
        ),
        focusedBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: effPrimary, width: 2),
        ),
        hintStyle: TextStyle(
          // v45 (Goldfish): al 75 % el placeholder caía a 3.23:1 en claro
          // (AA 4.5) en los TextField crudos sin hintStyle propio — misma
          // cifra plena que fijó VIS-9 (v40) para VeInput.
          color: mutedFg,
          fontSize: 13.5,
        ),
      ),
      // v25 «HOJA»: botones PÍLDORA (radius 999). Primario = píldora de
      // tinta sólida; secundario = tonal muted SIN borde. Ambos h44.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: effPrimary,
          foregroundColor: effOnPrimary,
          elevation: 0,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: fg,
          backgroundColor: muted,
          side: BorderSide.none,
          elevation: 0,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: effPrimary,
          // v63 (G-B1): piso de golpe §9 también en las acciones de
          // diálogo — el default M3 (~40 px) quedaba bajo el 44 del
          // producto (Vaciar, Cerrar sala, zona de peligro…).
          minimumSize: const Size(64, 44),
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      // Tooltip de tinta invertida (la piel de la era shadcn, ahora en
      // Material puro): claro = tinta sobre blanco; oscuro = superficie
      // accent con texto claro.
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: isDark ? VeColors.accentDark : VeColors.primaryLight,
          borderRadius: BorderRadius.circular(6),
        ),
        textStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: isDark ? VeColors.fgDark : Colors.white,
        ),
        waitDuration: const Duration(milliseconds: 450),
      ),
      // v25 «HOJA»: snackbar de TINTA INVERTIDA (papel → tinta), radio 14,
      // cero elevación.
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: fg,
        contentTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 13.5,
          color: bg,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      // v25 «HOJA»: hojas/diálogos radio 20, ELEV 0 — solo el scrim los
      // separa del papel (sombra transparente).
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
        contentTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 13.5,
          height: 1.45,
          color: mutedFg,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (Set<WidgetState> states) =>
              states.contains(WidgetState.selected) ? effOnPrimary : card,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (Set<WidgetState> states) =>
              states.contains(WidgetState.selected) ? effPrimary : border,
        ),
        // v25 «HOJA»: toggle SIN borde de pista.
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      // v25 «HOJA»: chip PÍLDORA tonal (muted) SIN borde — el activo se
      // pinta aparte con tinta sólida.
      chipTheme: ChipThemeData(
        backgroundColor: muted,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        labelStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: mutedFg,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      ),
      // v25 «HOJA»: bottom sheet radio 20, elev 0 (sombra transparente).
      bottomSheetTheme: const BottomSheetThemeData(
        showDragHandle: true,
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
    );
  }
}

/// Transición de página firma (§8): slide sutil (dx 18 px · dy 10 px) +
/// fade, con la curva kEaseVe sobre la duración estándar de ruta (300 ms).
/// Con `disableAnimations` del sistema → SOLO fade (accesibilidad).
class VePageTransitionsBuilder extends PageTransitionsBuilder {
  const VePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final CurvedAnimation curved = CurvedAnimation(
      parent: animation,
      curve: kEaseVe,
      reverseCurve: kEaseVe.flipped,
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      return FadeTransition(opacity: curved, child: child);
    }
    final Size size = MediaQuery.sizeOf(context);
    final Offset begin = Offset(
      size.width > 0 ? 18 / size.width : 0.02,
      size.height > 0 ? 10 / size.height : 0.012,
    );
    return SlideTransition(
      position: Tween<Offset>(begin: begin, end: Offset.zero).animate(curved),
      child: FadeTransition(opacity: curved, child: child),
    );
  }
}

/// Estilos tipográficos firma del sistema.
abstract final class VeText {
  /// `display-num` — Space Grotesk con cifras tabulares (no bailan).
  static TextStyle displayNum(
    double size, {
    required Color color,
    FontWeight weight = FontWeight.w700,
    double? letterSpacing,
  }) => TextStyle(
    fontFamily: 'SpaceGrotesk',
    fontSize: size,
    fontWeight: weight,
    color: color,
    letterSpacing: letterSpacing ?? -0.02 * size,
    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    height: 1.05,
  );

  /// `label-caps` — rótulos técnicos en mayúsculas con tracking amplio.
  ///
  /// Piso de legibilidad (v28): en móvil ningún rótulo baja de 11 px
  /// ([VeType.caption]) aunque el diseño pida menos — el tamaño de todo el
  /// sistema es uno de los 4 canónicos.
  static TextStyle labelCaps(
    double size, {
    required Color color,
    FontWeight weight = FontWeight.w600,
  }) => TextStyle(
    fontFamily: 'Inter',
    fontSize: size < VeType.caption ? VeType.caption : size,
    fontWeight: weight,
    color: color,
    letterSpacing: 0.12 * (size < VeType.caption ? VeType.caption : size),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// ── Fachada «Ve» (ex lib/core/ve_theme.dart · Fase 1: tema único) ──────────
// La piel «Instrumento SaaS» sobre Material 3 nativo: expone los tokens del
// diseño con la MISMA forma que consumía el kit de la era shadcn/ui —
// `context.ve.colorScheme.primary`, `context.ve.brightness`. Los valores son
// EXACTAMENTE los de VeColors (arriba), 1:1 con los roles CSS del prototipo
// Linear/Vercel. `VeInk` (semántica de dinero) sigue viajando con el tema
// Material como ThemeExtension, como siempre.
// ─────────────────────────────────────────────────────────────────────────────

/// Radio firma (Linear/Vercel): tarjetas y popovers 10, controles 8.
/// Antes kVeRadius/kVeControlRadius — mismos números, dueño nuevo.
const double kVeRadius = 10;
const double kVeControlRadius = 8;

/// Esquema de la fachada: los mismos roles que el ShadColorScheme de la
/// era shadcn, con los tokens EXACTOS de VeColors por brillo.
class VeScheme {
  const VeScheme({
    required this.background,
    required this.foreground,
    required this.card,
    required this.cardForeground,
    required this.popover,
    required this.popoverForeground,
    required this.primary,
    required this.primaryForeground,
    required this.secondary,
    required this.secondaryForeground,
    required this.muted,
    required this.mutedForeground,
    required this.accent,
    required this.accentForeground,
    required this.destructive,
    required this.destructiveForeground,
    required this.border,
    required this.input,
    required this.ring,
    required this.selection,
  });

  final Color background;
  final Color foreground;
  final Color card;
  final Color cardForeground;
  final Color popover;
  final Color popoverForeground;
  final Color primary;
  final Color primaryForeground;
  final Color secondary;
  final Color secondaryForeground;
  final Color muted;
  final Color mutedForeground;
  final Color accent;
  final Color accentForeground;
  final Color destructive;
  final Color destructiveForeground;
  final Color border;
  final Color input;
  final Color ring;
  final Color selection;

  /// Alias Material de los roles que las pantallas ya usaban.
  Color get onSurface => foreground;
  Color get onSurfaceVariant => mutedForeground;
  Color get outlineVariant => border;
  Color get surfaceContainerLowest => card;

  static const VeScheme light = VeScheme(
    background: VeColors.bgLight,
    foreground: VeColors.fgLight,
    card: VeColors.cardLight,
    cardForeground: VeColors.fgLight,
    popover: VeColors.cardLight,
    popoverForeground: VeColors.fgLight,
    primary: VeColors.primaryLight,
    primaryForeground: Colors.white,
    secondary: VeColors.mutedLight,
    secondaryForeground: VeColors.fgLight,
    muted: VeColors.mutedLight,
    mutedForeground: VeColors.mutedFgLight,
    accent: VeColors.accentLight,
    accentForeground: VeColors.fgLight,
    destructive: VeColors.destructiveLight,
    destructiveForeground: Colors.white,
    border: VeColors.borderLight,
    input: VeColors.lineStrongLight,
    ring: VeColors.primaryLight,
    selection: Color(0x331F4E79),
  );

  static const VeScheme dark = VeScheme(
    background: VeColors.bgDark,
    foreground: VeColors.fgDark,
    card: VeColors.cardDark,
    cardForeground: VeColors.fgDark,
    popover: VeColors.cardDark,
    popoverForeground: VeColors.fgDark,
    primary: VeColors.primaryDark,
    primaryForeground: VeColors.onPrimaryDark,
    secondary: VeColors.mutedDark,
    secondaryForeground: VeColors.fgDark,
    muted: VeColors.mutedDark,
    mutedForeground: VeColors.mutedFgDark,
    accent: VeColors.accentDark,
    accentForeground: VeColors.fgDark,
    destructive: VeColors.destructiveDark,
    destructiveForeground: VeColors.onPrimaryDark,
    border: VeColors.borderDark,
    input: VeColors.lineStrongDark,
    ring: VeColors.primaryDark,
    selection: Color(0x4DE8EEF6),
  );
}

/// Fachada del tema: `.colorScheme` (VeScheme) + `.brightness`, la misma
/// superficie que consumía `context.ve` — el rename es mecánico.
class VeThemeData {
  const VeThemeData({required this.colorScheme, required this.brightness});

  final VeScheme colorScheme;
  final Brightness brightness;

  static VeThemeData of(BuildContext context) {
    final b = Theme.of(context).brightness;
    return VeThemeData(
      colorScheme: b == Brightness.dark ? VeScheme.dark : VeScheme.light,
      brightness: b,
    );
  }
}

/// Acceso corto: `context.ve.colorScheme.primary` / `context.ve.brightness`.
extension VeThemeX on BuildContext {
  VeThemeData get ve => VeThemeData.of(this);
}
// (Fase 1 · orden del dueño: ve_theme.dart se fusionó aquí — un solo tema.)
