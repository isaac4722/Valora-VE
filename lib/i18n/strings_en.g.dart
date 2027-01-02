///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:slang/generated.dart';
import 'strings.g.dart';

// Path: <root>
class TranslationsEn extends Translations with BaseTranslations<AppLocale, Translations> {
	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [AppLocale.build] is preferred.
	TranslationsEn({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, Translations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  _meta = meta ?? TranslationMetadata(
		    locale: AppLocale.en,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  ),
		  super(cardinalResolver: cardinalResolver, ordinalResolver: ordinalResolver) {
		_meta.setFlatMapFunction(_flatMapFunction);
	}

	/// Metadata for the translations of <en>.
	final TranslationMetadata<AppLocale, Translations> _meta;
	@override TranslationMetadata<AppLocale, Translations> get $meta => _meta;

	/// Access flat map
	@override dynamic operator[](String key) => _meta.getTranslation(key) ?? super[key];

	late final TranslationsEn _root = this; // ignore: unused_field

	@override 
	TranslationsEn $copyWith({TranslationMetadata<AppLocale, Translations>? meta}) => TranslationsEn(meta: meta ?? this.$meta);

	// Translations
	@override late final _Translations$nav$en nav = _Translations$nav$en._(_root);
	@override late final _Translations$ajustes$en ajustes = _Translations$ajustes$en._(_root);
	@override late final _Translations$idioma$en idioma = _Translations$idioma$en._(_root);
	@override late final _Translations$conversor$en conversor = _Translations$conversor$en._(_root);
	@override late final _Translations$enviar$en enviar = _Translations$enviar$en._(_root);
	@override late final _Translations$lista$en lista = _Translations$lista$en._(_root);
	@override late final _Translations$sala$en sala = _Translations$sala$en._(_root);
}

// Path: nav
class _Translations$nav$en extends Translations$nav$es {
	_Translations$nav$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get inicio => 'Home';
	@override String get conversor => 'Converter';
	@override String get lista => 'List';
	@override String get mas => 'More';
	@override String get productos => 'Products';
	@override String get historial => 'History';
	@override String get tickets => 'Tickets';
	@override String get ajustes => 'Settings';
}

// Path: ajustes
class _Translations$ajustes$en extends Translations$ajustes$es {
	_Translations$ajustes$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get titulo => 'Settings';
	@override String get grupoBasico => 'BASIC';
	@override String get grupoTasas => 'RATES';
	@override String get paisDecimales => 'Country & decimals';
	@override String get datosConexion => 'Data & connection';
	@override String get tasasFuentes => 'Rates & sources';
	@override String get diagnostico => 'Source diagnostics';
	@override String get apariencia => 'Appearance';
	@override String get alertas => 'Alerts';
	@override String get repetirEventos => 'Repeat events';
}

// Path: idioma
class _Translations$idioma$en extends Translations$idioma$es {
	_Translations$idioma$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get titulo => 'Language';
	@override String get sub => 'Spanish, English or Portuguese — or follow the phone.';
	@override String get hoja => 'App language';
	@override String get sistema => 'Same as the phone';
	@override String get sistemaSub => 'If the phone is in Spanish or Portuguese, so is the app.';
	@override String get aplicado => 'Language applied';
}

// Path: conversor
class _Translations$conversor$en extends Translations$conversor$es {
	_Translations$conversor$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get enviarCalculo => 'Send calculation';
	@override String get copiarResultado => 'Copy result';
	@override String get ayer => 'Yesterday';
	@override String get hoy => 'Today';
	@override String get fecha => 'Date';
	@override String get sinTasa => 'no rate';
	@override String get elegirFecha => 'Choose rate date';
}

// Path: enviar
class _Translations$enviar$en extends Translations$enviar$es {
	_Translations$enviar$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get titulo => 'Send calculation';
	@override String get descriptor => 'Share this conversion alone or with an account\'s details. ValoraVE does not send or receive money.';
	@override String get soloCalculo => 'Calculation only';
	@override String get conFicha => 'Include account card';
	@override String get enviar => 'Send';
	@override String get copiar => 'Copy';
	@override String get enviarTarjeta => 'Send calculation as a card';
	@override String get copiarTexto => 'Copy the calculation as text';
	@override String sinCuentasEn({required Object moneda}) => 'No accounts in ${moneda}';
	@override String agregarCuentaEn({required Object moneda}) => 'Add account in ${moneda}';
	@override String get guardaUnaVez => 'Save an account in that currency once and the charge builds itself.';
	@override String get calculoCopiado => 'Calculation copied';
	@override String get resultadoCopiado => 'Result copied';
	@override String get sinTarjeta => 'Couldn\'t generate the card';
	@override String get noCompartidoCopiado => 'Couldn\'t share; copied';
}

// Path: lista
class _Translations$lista$en extends Translations$lista$es {
	_Translations$lista$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get titulo => 'Shopping list';
	@override String get total => 'TOTAL OF THE PURCHASE';
	@override String items({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '1 item',
		other: '${n} items',
	);
	@override String get agregarProducto => 'ADD PRODUCT';
	@override String get agregar => 'Add to list';
	@override String get cerrarCompra => 'Close purchase';
	@override String get cashea => 'Cashea plan';
	@override String get sinTasa => 'no rate';
}

// Path: sala
class _Translations$sala$en extends Translations$sala$es {
	_Translations$sala$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get enVivo => 'Live room';
	@override String salaCodigo({required Object codigo}) => 'Room ${codigo}';
}

/// The flat map containing all translations for locale <en>.
/// Only for edge cases! For simple maps, use the map function of this library.
///
/// The Dart AOT compiler has issues with very large switch statements,
/// so the map is split into smaller functions (512 entries each).
extension on TranslationsEn {
	dynamic _flatMapFunction(String path) {
		return switch (path) {
			'nav.inicio' => 'Home',
			'nav.conversor' => 'Converter',
			'nav.lista' => 'List',
			'nav.mas' => 'More',
			'nav.productos' => 'Products',
			'nav.historial' => 'History',
			'nav.tickets' => 'Tickets',
			'nav.ajustes' => 'Settings',
			'ajustes.titulo' => 'Settings',
			'ajustes.grupoBasico' => 'BASIC',
			'ajustes.grupoTasas' => 'RATES',
			'ajustes.paisDecimales' => 'Country & decimals',
			'ajustes.datosConexion' => 'Data & connection',
			'ajustes.tasasFuentes' => 'Rates & sources',
			'ajustes.diagnostico' => 'Source diagnostics',
			'ajustes.apariencia' => 'Appearance',
			'ajustes.alertas' => 'Alerts',
			'ajustes.repetirEventos' => 'Repeat events',
			'idioma.titulo' => 'Language',
			'idioma.sub' => 'Spanish, English or Portuguese — or follow the phone.',
			'idioma.hoja' => 'App language',
			'idioma.sistema' => 'Same as the phone',
			'idioma.sistemaSub' => 'If the phone is in Spanish or Portuguese, so is the app.',
			'idioma.aplicado' => 'Language applied',
			'conversor.enviarCalculo' => 'Send calculation',
			'conversor.copiarResultado' => 'Copy result',
			'conversor.ayer' => 'Yesterday',
			'conversor.hoy' => 'Today',
			'conversor.fecha' => 'Date',
			'conversor.sinTasa' => 'no rate',
			'conversor.elegirFecha' => 'Choose rate date',
			'enviar.titulo' => 'Send calculation',
			'enviar.descriptor' => 'Share this conversion alone or with an account\'s details. ValoraVE does not send or receive money.',
			'enviar.soloCalculo' => 'Calculation only',
			'enviar.conFicha' => 'Include account card',
			'enviar.enviar' => 'Send',
			'enviar.copiar' => 'Copy',
			'enviar.enviarTarjeta' => 'Send calculation as a card',
			'enviar.copiarTexto' => 'Copy the calculation as text',
			'enviar.sinCuentasEn' => ({required Object moneda}) => 'No accounts in ${moneda}',
			'enviar.agregarCuentaEn' => ({required Object moneda}) => 'Add account in ${moneda}',
			'enviar.guardaUnaVez' => 'Save an account in that currency once and the charge builds itself.',
			'enviar.calculoCopiado' => 'Calculation copied',
			'enviar.resultadoCopiado' => 'Result copied',
			'enviar.sinTarjeta' => 'Couldn\'t generate the card',
			'enviar.noCompartidoCopiado' => 'Couldn\'t share; copied',
			'lista.titulo' => 'Shopping list',
			'lista.total' => 'TOTAL OF THE PURCHASE',
			'lista.items' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '1 item', other: '${n} items', ), 
			'lista.agregarProducto' => 'ADD PRODUCT',
			'lista.agregar' => 'Add to list',
			'lista.cerrarCompra' => 'Close purchase',
			'lista.cashea' => 'Cashea plan',
			'lista.sinTasa' => 'no rate',
			'sala.enVivo' => 'Live room',
			'sala.salaCodigo' => ({required Object codigo}) => 'Room ${codigo}',
			_ => null,
		};
	}
}
