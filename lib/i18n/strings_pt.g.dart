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
class TranslationsPt extends Translations with BaseTranslations<AppLocale, Translations> {
	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [AppLocale.build] is preferred.
	TranslationsPt({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, Translations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  _meta = meta ?? TranslationMetadata(
		    locale: AppLocale.pt,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  ),
		  super(cardinalResolver: cardinalResolver, ordinalResolver: ordinalResolver) {
		_meta.setFlatMapFunction(_flatMapFunction);
	}

	/// Metadata for the translations of <pt>.
	final TranslationMetadata<AppLocale, Translations> _meta;
	@override TranslationMetadata<AppLocale, Translations> get $meta => _meta;

	/// Access flat map
	@override dynamic operator[](String key) => _meta.getTranslation(key) ?? super[key];

	late final TranslationsPt _root = this; // ignore: unused_field

	@override 
	TranslationsPt $copyWith({TranslationMetadata<AppLocale, Translations>? meta}) => TranslationsPt(meta: meta ?? this.$meta);

	// Translations
	@override late final _Translations$nav$pt nav = _Translations$nav$pt._(_root);
	@override late final _Translations$ajustes$pt ajustes = _Translations$ajustes$pt._(_root);
	@override late final _Translations$idioma$pt idioma = _Translations$idioma$pt._(_root);
	@override late final _Translations$conversor$pt conversor = _Translations$conversor$pt._(_root);
	@override late final _Translations$enviar$pt enviar = _Translations$enviar$pt._(_root);
	@override late final _Translations$lista$pt lista = _Translations$lista$pt._(_root);
	@override late final _Translations$sala$pt sala = _Translations$sala$pt._(_root);
}

// Path: nav
class _Translations$nav$pt extends Translations$nav$es {
	_Translations$nav$pt._(TranslationsPt root) : this._root = root, super.internal(root);

	final TranslationsPt _root; // ignore: unused_field

	// Translations
	@override String get inicio => 'Início';
	@override String get conversor => 'Conversor';
	@override String get lista => 'Lista';
	@override String get mas => 'Mais';
	@override String get productos => 'Produtos';
	@override String get historial => 'Histórico';
	@override String get tickets => 'Comprovantes';
	@override String get ajustes => 'Ajustes';
}

// Path: ajustes
class _Translations$ajustes$pt extends Translations$ajustes$es {
	_Translations$ajustes$pt._(TranslationsPt root) : this._root = root, super.internal(root);

	final TranslationsPt _root; // ignore: unused_field

	// Translations
	@override String get titulo => 'Ajustes';
	@override String get grupoBasico => 'BÁSICO';
	@override String get grupoTasas => 'TAXAS';
	@override String get paisDecimales => 'País e decimais';
	@override String get datosConexion => 'Dados e conexão';
	@override String get tasasFuentes => 'Taxas e fontes';
	@override String get diagnostico => 'Diagnóstico das fontes';
	@override String get apariencia => 'Aparência';
	@override String get alertas => 'Alertas';
	@override String get repetirEventos => 'Repetir eventos';
}

// Path: idioma
class _Translations$idioma$pt extends Translations$idioma$es {
	_Translations$idioma$pt._(TranslationsPt root) : this._root = root, super.internal(root);

	final TranslationsPt _root; // ignore: unused_field

	// Translations
	@override String get titulo => 'Idioma';
	@override String get sub => 'Espanhol, inglês ou português — ou siga o telefone.';
	@override String get hoja => 'Idioma do app';
	@override String get sistema => 'Igual ao telefone';
	@override String get sistemaSub => 'Se o telefone estiver em espanhol ou inglês, o app também.';
	@override String get aplicado => 'Idioma aplicado';
}

// Path: conversor
class _Translations$conversor$pt extends Translations$conversor$es {
	_Translations$conversor$pt._(TranslationsPt root) : this._root = root, super.internal(root);

	final TranslationsPt _root; // ignore: unused_field

	// Translations
	@override String get enviarCalculo => 'Enviar cálculo';
	@override String get copiarResultado => 'Copiar resultado';
	@override String get ayer => 'Ontem';
	@override String get hoy => 'Hoje';
	@override String get fecha => 'Data';
	@override String get sinTasa => 'sem taxa';
	@override String get elegirFecha => 'Escolher data da taxa';
}

// Path: enviar
class _Translations$enviar$pt extends Translations$enviar$es {
	_Translations$enviar$pt._(TranslationsPt root) : this._root = root, super.internal(root);

	final TranslationsPt _root; // ignore: unused_field

	// Translations
	@override String get titulo => 'Enviar cálculo';
	@override String get descriptor => 'Compartilhe esta conversão sozinha ou com os dados de uma conta. O ValoraVE não envia nem recebe dinheiro.';
	@override String get soloCalculo => 'Só o cálculo';
	@override String get conFicha => 'Incluir ficha da conta';
	@override String get enviar => 'Enviar';
	@override String get copiar => 'Copiar';
	@override String get enviarTarjeta => 'Enviar cálculo como cartão';
	@override String get copiarTexto => 'Copiar o cálculo como texto';
	@override String sinCuentasEn({required Object moneda}) => 'Sem contas em ${moneda}';
	@override String agregarCuentaEn({required Object moneda}) => 'Adicionar conta em ${moneda}';
	@override String get guardaUnaVez => 'Salve uma conta nessa moeda uma vez e a cobrança sai sozinha.';
	@override String get calculoCopiado => 'Cálculo copiado';
	@override String get resultadoCopiado => 'Resultado copiado';
	@override String get sinTarjeta => 'Não consegui gerar o cartão';
	@override String get noCompartidoCopiado => 'Não consegui compartilhar; copiado';
}

// Path: lista
class _Translations$lista$pt extends Translations$lista$es {
	_Translations$lista$pt._(TranslationsPt root) : this._root = root, super.internal(root);

	final TranslationsPt _root; // ignore: unused_field

	// Translations
	@override String get titulo => 'Lista de compras';
	@override String get total => 'TOTAL DA COMPRA';
	@override String items({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('pt'))(n,
		one: '1 item',
		other: '${n} itens',
	);
	@override String get agregarProducto => 'ADICIONAR PRODUTO';
	@override String get agregar => 'Adicionar à lista';
	@override String get cerrarCompra => 'Fechar compra';
	@override String get cashea => 'Cálculo Cashea';
	@override String get sinTasa => 'sem taxa';
}

// Path: sala
class _Translations$sala$pt extends Translations$sala$es {
	_Translations$sala$pt._(TranslationsPt root) : this._root = root, super.internal(root);

	final TranslationsPt _root; // ignore: unused_field

	// Translations
	@override String get enVivo => 'Sala ao vivo';
	@override String salaCodigo({required Object codigo}) => 'Sala ${codigo}';
}

/// The flat map containing all translations for locale <pt>.
/// Only for edge cases! For simple maps, use the map function of this library.
///
/// The Dart AOT compiler has issues with very large switch statements,
/// so the map is split into smaller functions (512 entries each).
extension on TranslationsPt {
	dynamic _flatMapFunction(String path) {
		return switch (path) {
			'nav.inicio' => 'Início',
			'nav.conversor' => 'Conversor',
			'nav.lista' => 'Lista',
			'nav.mas' => 'Mais',
			'nav.productos' => 'Produtos',
			'nav.historial' => 'Histórico',
			'nav.tickets' => 'Comprovantes',
			'nav.ajustes' => 'Ajustes',
			'ajustes.titulo' => 'Ajustes',
			'ajustes.grupoBasico' => 'BÁSICO',
			'ajustes.grupoTasas' => 'TAXAS',
			'ajustes.paisDecimales' => 'País e decimais',
			'ajustes.datosConexion' => 'Dados e conexão',
			'ajustes.tasasFuentes' => 'Taxas e fontes',
			'ajustes.diagnostico' => 'Diagnóstico das fontes',
			'ajustes.apariencia' => 'Aparência',
			'ajustes.alertas' => 'Alertas',
			'ajustes.repetirEventos' => 'Repetir eventos',
			'idioma.titulo' => 'Idioma',
			'idioma.sub' => 'Espanhol, inglês ou português — ou siga o telefone.',
			'idioma.hoja' => 'Idioma do app',
			'idioma.sistema' => 'Igual ao telefone',
			'idioma.sistemaSub' => 'Se o telefone estiver em espanhol ou inglês, o app também.',
			'idioma.aplicado' => 'Idioma aplicado',
			'conversor.enviarCalculo' => 'Enviar cálculo',
			'conversor.copiarResultado' => 'Copiar resultado',
			'conversor.ayer' => 'Ontem',
			'conversor.hoy' => 'Hoje',
			'conversor.fecha' => 'Data',
			'conversor.sinTasa' => 'sem taxa',
			'conversor.elegirFecha' => 'Escolher data da taxa',
			'enviar.titulo' => 'Enviar cálculo',
			'enviar.descriptor' => 'Compartilhe esta conversão sozinha ou com os dados de uma conta. O ValoraVE não envia nem recebe dinheiro.',
			'enviar.soloCalculo' => 'Só o cálculo',
			'enviar.conFicha' => 'Incluir ficha da conta',
			'enviar.enviar' => 'Enviar',
			'enviar.copiar' => 'Copiar',
			'enviar.enviarTarjeta' => 'Enviar cálculo como cartão',
			'enviar.copiarTexto' => 'Copiar o cálculo como texto',
			'enviar.sinCuentasEn' => ({required Object moneda}) => 'Sem contas em ${moneda}',
			'enviar.agregarCuentaEn' => ({required Object moneda}) => 'Adicionar conta em ${moneda}',
			'enviar.guardaUnaVez' => 'Salve uma conta nessa moeda uma vez e a cobrança sai sozinha.',
			'enviar.calculoCopiado' => 'Cálculo copiado',
			'enviar.resultadoCopiado' => 'Resultado copiado',
			'enviar.sinTarjeta' => 'Não consegui gerar o cartão',
			'enviar.noCompartidoCopiado' => 'Não consegui compartilhar; copiado',
			'lista.titulo' => 'Lista de compras',
			'lista.total' => 'TOTAL DA COMPRA',
			'lista.items' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('pt'))(n, one: '1 item', other: '${n} itens', ), 
			'lista.agregarProducto' => 'ADICIONAR PRODUTO',
			'lista.agregar' => 'Adicionar à lista',
			'lista.cerrarCompra' => 'Fechar compra',
			'lista.cashea' => 'Cálculo Cashea',
			'lista.sinTasa' => 'sem taxa',
			'sala.enVivo' => 'Sala ao vivo',
			'sala.salaCodigo' => ({required Object codigo}) => 'Sala ${codigo}',
			_ => null,
		};
	}
}
