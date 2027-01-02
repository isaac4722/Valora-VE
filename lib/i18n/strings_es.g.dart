///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

part of 'strings.g.dart';

// Path: <root>
typedef TranslationsEs = Translations; // ignore: unused_element
class Translations with BaseTranslations<AppLocale, Translations> {
	/// Returns the current translations of the given [context].
	///
	/// Usage:
	/// final t = Translations.of(context);
	static Translations of(BuildContext context) => InheritedLocaleData.of<AppLocale, Translations>(context).translations;

	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [AppLocale.build] is preferred.
	Translations({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, Translations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  _meta = meta ?? TranslationMetadata(
		    locale: AppLocale.es,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  ) {
		_meta.setFlatMapFunction(_flatMapFunction);
	}

	/// Metadata for the translations of <es>.
	final TranslationMetadata<AppLocale, Translations> _meta;
	@override TranslationMetadata<AppLocale, Translations> get $meta => _meta;

	/// Access flat map
	dynamic operator[](String key) => _meta.getTranslation(key);

	late final Translations _root = this; // ignore: unused_field

	Translations $copyWith({TranslationMetadata<AppLocale, Translations>? meta}) => Translations(meta: meta ?? this.$meta);

	// Translations
	late final Translations$nav$es nav = Translations$nav$es.internal(_root);
	late final Translations$ajustes$es ajustes = Translations$ajustes$es.internal(_root);
	late final Translations$idioma$es idioma = Translations$idioma$es.internal(_root);
	late final Translations$conversor$es conversor = Translations$conversor$es.internal(_root);
	late final Translations$enviar$es enviar = Translations$enviar$es.internal(_root);
	late final Translations$lista$es lista = Translations$lista$es.internal(_root);
	late final Translations$sala$es sala = Translations$sala$es.internal(_root);
}

// Path: nav
class Translations$nav$es {
	Translations$nav$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Inicio'
	String get inicio => 'Inicio';

	/// es: 'Conversor'
	String get conversor => 'Conversor';

	/// es: 'Lista'
	String get lista => 'Lista';

	/// es: 'Más'
	String get mas => 'Más';

	/// es: 'Productos'
	String get productos => 'Productos';

	/// es: 'Historial'
	String get historial => 'Historial';

	/// es: 'Tickets'
	String get tickets => 'Tickets';

	/// es: 'Ajustes'
	String get ajustes => 'Ajustes';
}

// Path: ajustes
class Translations$ajustes$es {
	Translations$ajustes$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Ajustes'
	String get titulo => 'Ajustes';

	/// es: 'BÁSICO'
	String get grupoBasico => 'BÁSICO';

	/// es: 'TASAS'
	String get grupoTasas => 'TASAS';

	/// es: 'País y decimales'
	String get paisDecimales => 'País y decimales';

	/// es: 'Datos y conexión'
	String get datosConexion => 'Datos y conexión';

	/// es: 'Tasas y fuentes'
	String get tasasFuentes => 'Tasas y fuentes';

	/// es: 'Diagnóstico de fuentes'
	String get diagnostico => 'Diagnóstico de fuentes';

	/// es: 'Apariencia'
	String get apariencia => 'Apariencia';

	/// es: 'Alertas'
	String get alertas => 'Alertas';

	/// es: 'Repetir eventos'
	String get repetirEventos => 'Repetir eventos';
}

// Path: idioma
class Translations$idioma$es {
	Translations$idioma$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Idioma'
	String get titulo => 'Idioma';

	/// es: 'Español, inglés o portugués — o deja que siga al teléfono.'
	String get sub => 'Español, inglés o portugués — o deja que siga al teléfono.';

	/// es: 'Idioma de la app'
	String get hoja => 'Idioma de la app';

	/// es: 'Igual que el teléfono'
	String get sistema => 'Igual que el teléfono';

	/// es: 'Si el teléfono está en inglés o portugués, la app también.'
	String get sistemaSub => 'Si el teléfono está en inglés o portugués, la app también.';

	/// es: 'Idioma aplicado'
	String get aplicado => 'Idioma aplicado';
}

// Path: conversor
class Translations$conversor$es {
	Translations$conversor$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Enviar cálculo'
	String get enviarCalculo => 'Enviar cálculo';

	/// es: 'Copiar resultado'
	String get copiarResultado => 'Copiar resultado';

	/// es: 'Ayer'
	String get ayer => 'Ayer';

	/// es: 'Hoy'
	String get hoy => 'Hoy';

	/// es: 'Fecha'
	String get fecha => 'Fecha';

	/// es: 'sin tasa'
	String get sinTasa => 'sin tasa';

	/// es: 'Elegir fecha de la tasa'
	String get elegirFecha => 'Elegir fecha de la tasa';
}

// Path: enviar
class Translations$enviar$es {
	Translations$enviar$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Enviar cálculo'
	String get titulo => 'Enviar cálculo';

	/// es: 'Comparte esta conversión sola o con los datos de una cuenta. ValoraVE no envía ni recibe dinero.'
	String get descriptor => 'Comparte esta conversión sola o con los datos de una cuenta. ValoraVE no envía ni recibe dinero.';

	/// es: 'Solo cálculo'
	String get soloCalculo => 'Solo cálculo';

	/// es: 'Incluir ficha de cuenta'
	String get conFicha => 'Incluir ficha de cuenta';

	/// es: 'Enviar'
	String get enviar => 'Enviar';

	/// es: 'Copiar'
	String get copiar => 'Copiar';

	/// es: 'Enviar cálculo como tarjeta'
	String get enviarTarjeta => 'Enviar cálculo como tarjeta';

	/// es: 'Copiar el cálculo como texto'
	String get copiarTexto => 'Copiar el cálculo como texto';

	/// es: 'Sin cuentas en $moneda'
	String sinCuentasEn({required Object moneda}) => 'Sin cuentas en ${moneda}';

	/// es: 'Agregar cuenta en $moneda'
	String agregarCuentaEn({required Object moneda}) => 'Agregar cuenta en ${moneda}';

	/// es: 'Guarda una cuenta de esa moneda una vez y el cobro sale solo.'
	String get guardaUnaVez => 'Guarda una cuenta de esa moneda una vez y el cobro sale solo.';

	/// es: 'Cálculo copiado'
	String get calculoCopiado => 'Cálculo copiado';

	/// es: 'Resultado copiado'
	String get resultadoCopiado => 'Resultado copiado';

	/// es: 'No pude generar la tarjeta'
	String get sinTarjeta => 'No pude generar la tarjeta';

	/// es: 'No se pudo compartir; copiado'
	String get noCompartidoCopiado => 'No se pudo compartir; copiado';
}

// Path: lista
class Translations$lista$es {
	Translations$lista$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Lista de compras'
	String get titulo => 'Lista de compras';

	/// es: 'TOTAL DE LA COMPRA'
	String get total => 'TOTAL DE LA COMPRA';

	/// es: '(one) {1 ítem} (other) {$n ítems}'
	String items({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('es'))(n,
		one: '1 ítem',
		other: '${n} ítems',
	);

	/// es: 'AGREGAR PRODUCTO'
	String get agregarProducto => 'AGREGAR PRODUCTO';

	/// es: 'Agregar a la lista'
	String get agregar => 'Agregar a la lista';

	/// es: 'Cerrar compra'
	String get cerrarCompra => 'Cerrar compra';

	/// es: 'Cálculo Cashea'
	String get cashea => 'Cálculo Cashea';

	/// es: 'sin tasa'
	String get sinTasa => 'sin tasa';
}

// Path: sala
class Translations$sala$es {
	Translations$sala$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Sala en vivo'
	String get enVivo => 'Sala en vivo';

	/// es: 'Sala $codigo'
	String salaCodigo({required Object codigo}) => 'Sala ${codigo}';
}

/// The flat map containing all translations for locale <es>.
/// Only for edge cases! For simple maps, use the map function of this library.
///
/// The Dart AOT compiler has issues with very large switch statements,
/// so the map is split into smaller functions (512 entries each).
extension on Translations {
	dynamic _flatMapFunction(String path) {
		return switch (path) {
			'nav.inicio' => 'Inicio',
			'nav.conversor' => 'Conversor',
			'nav.lista' => 'Lista',
			'nav.mas' => 'Más',
			'nav.productos' => 'Productos',
			'nav.historial' => 'Historial',
			'nav.tickets' => 'Tickets',
			'nav.ajustes' => 'Ajustes',
			'ajustes.titulo' => 'Ajustes',
			'ajustes.grupoBasico' => 'BÁSICO',
			'ajustes.grupoTasas' => 'TASAS',
			'ajustes.paisDecimales' => 'País y decimales',
			'ajustes.datosConexion' => 'Datos y conexión',
			'ajustes.tasasFuentes' => 'Tasas y fuentes',
			'ajustes.diagnostico' => 'Diagnóstico de fuentes',
			'ajustes.apariencia' => 'Apariencia',
			'ajustes.alertas' => 'Alertas',
			'ajustes.repetirEventos' => 'Repetir eventos',
			'idioma.titulo' => 'Idioma',
			'idioma.sub' => 'Español, inglés o portugués — o deja que siga al teléfono.',
			'idioma.hoja' => 'Idioma de la app',
			'idioma.sistema' => 'Igual que el teléfono',
			'idioma.sistemaSub' => 'Si el teléfono está en inglés o portugués, la app también.',
			'idioma.aplicado' => 'Idioma aplicado',
			'conversor.enviarCalculo' => 'Enviar cálculo',
			'conversor.copiarResultado' => 'Copiar resultado',
			'conversor.ayer' => 'Ayer',
			'conversor.hoy' => 'Hoy',
			'conversor.fecha' => 'Fecha',
			'conversor.sinTasa' => 'sin tasa',
			'conversor.elegirFecha' => 'Elegir fecha de la tasa',
			'enviar.titulo' => 'Enviar cálculo',
			'enviar.descriptor' => 'Comparte esta conversión sola o con los datos de una cuenta. ValoraVE no envía ni recibe dinero.',
			'enviar.soloCalculo' => 'Solo cálculo',
			'enviar.conFicha' => 'Incluir ficha de cuenta',
			'enviar.enviar' => 'Enviar',
			'enviar.copiar' => 'Copiar',
			'enviar.enviarTarjeta' => 'Enviar cálculo como tarjeta',
			'enviar.copiarTexto' => 'Copiar el cálculo como texto',
			'enviar.sinCuentasEn' => ({required Object moneda}) => 'Sin cuentas en ${moneda}',
			'enviar.agregarCuentaEn' => ({required Object moneda}) => 'Agregar cuenta en ${moneda}',
			'enviar.guardaUnaVez' => 'Guarda una cuenta de esa moneda una vez y el cobro sale solo.',
			'enviar.calculoCopiado' => 'Cálculo copiado',
			'enviar.resultadoCopiado' => 'Resultado copiado',
			'enviar.sinTarjeta' => 'No pude generar la tarjeta',
			'enviar.noCompartidoCopiado' => 'No se pudo compartir; copiado',
			'lista.titulo' => 'Lista de compras',
			'lista.total' => 'TOTAL DE LA COMPRA',
			'lista.items' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('es'))(n, one: '1 ítem', other: '${n} ítems', ), 
			'lista.agregarProducto' => 'AGREGAR PRODUCTO',
			'lista.agregar' => 'Agregar a la lista',
			'lista.cerrarCompra' => 'Cerrar compra',
			'lista.cashea' => 'Cálculo Cashea',
			'lista.sinTasa' => 'sin tasa',
			'sala.enVivo' => 'Sala en vivo',
			'sala.salaCodigo' => ({required Object codigo}) => 'Sala ${codigo}',
			_ => null,
		};
	}
}
