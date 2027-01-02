/// ─── Idioma de la app (P1 · sistema i18n) ───────────────────────────────────
/// Preferencia persistida en SharedPreferences ('valorave.language'):
/// 'system' | 'es' | 'en' | 'pt' (null/ausente → system). El AppData de 16
/// claves NO se toca (regla protegida del repo): el idioma es preferencia de
/// UI y vive con las demás prefs (tema, recordatorio), no en el respaldo.
///
/// La aplicación del idioma es ASÍNCRONA por diseño: slang carga los idiomas
/// no-base con imports diferidos (solo es/en/pt en memoria al usarlos) y sus
/// versiones sync no pueden garantizar la carga previa.
library;

import 'package:shared_preferences/shared_preferences.dart';

import 'strings.g.dart' show AppLocale, LocaleSettings;

/// Clave de prefs del idioma elegido ('system' | 'es' | 'en' | 'pt').
const String kLanguagePref = 'valorave.language';

/// Aplica el idioma al runtime de slang SIN persistir:
/// · null/'system' → el idioma del TELÉFONO (en/pt si aplica; cualquier otro
///   cae a la base es — findDeviceLocale, nunca lanza).
/// · 'es'/'en'/'pt' → ese idioma fijo.
Future<AppLocale> applyLanguage(String? value) async {
  switch (value) {
    case 'es':
      return LocaleSettings.setLocale(AppLocale.es);
    case 'en':
      return LocaleSettings.setLocale(AppLocale.en);
    case 'pt':
      return LocaleSettings.setLocale(AppLocale.pt);
    default:
      return LocaleSettings.useDeviceLocale();
  }
}

/// Arranque: aplica la preferencia persistida (primera vez → teléfono).
Future<AppLocale> initLanguageFromPrefs(SharedPreferences prefs) =>
    applyLanguage(prefs.getString(kLanguagePref));

/// Cambio desde Ajustes: aplica Y persiste — el selector reutilizable
/// llama esta pieza única (nadie más escribe la clave).
Future<AppLocale> setLanguageSetting(
  String value,
  SharedPreferences prefs,
) async {
  final locale = await applyLanguage(value);
  await prefs.setString(kLanguagePref, value);
  return locale;
}
