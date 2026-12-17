// ─── Cuentas y cobro (v30 · H-43: el tipo decide los datos) ─────────────────
/// Cuentas propias de cobro por TIPO: Pago Móvil (banco + cédula +
/// teléfono) · Transferencia (banco + tipo + número de 20 + cédula) ·
/// Zelle (titular + email/teléfono US). El alta elige el tipo PRIMERO
/// (picker de 44 px) y muestra SOLO sus campos; la fila, la copia, el
/// mensaje de cobro y la tarjeta 1080×1080 renderizan EXACTAMENTE las
/// líneas del tipo (`PayAccount.dataLines`, única fuente). Candado
/// biométrico OPT-IN (default OFF). Dato sensible: solo en el teléfono
/// (allowBackup=false desde v20.4).
part of 'settings_screen.dart';

/// Sección de Ajustes: lista de cuentas + alta por tipo + candado.
class CuentasPagoMovil extends ConsumerStatefulWidget {
  const CuentasPagoMovil({super.key});

  @override
  ConsumerState<CuentasPagoMovil> createState() => _CuentasPagoMovilState();
}

class _CuentasPagoMovilState extends ConsumerState<CuentasPagoMovil> {
  /// Candado vivo: false hasta que la huella (si está pedida) abra.
  bool _abierta = false;

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(appStoreProvider);
    final scheme = Theme.of(context).colorScheme;
    // Como main.dart (§12): el servicio se instancia aquí — no es estado,
    // es un puente a local_auth.
    final biometric = BiometricService();

    // v32: GUI plana — el intro lo pone el encabezado de la sección en la
    // pantalla principal; aquí solo cuentas, alta y candado, sin caja.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!store.settings.accountsBiometric || _abierta) ...[
          for (final c in const ['VE', 'CO', 'MX', 'US', 'BR'])
            if (store.data.accounts.any((a) => a.country == c)) ...[
              _CountryHeader(country: c),
              for (final a in store.data.accounts)
                if (a.country == c) _AccountTile(account: a),
            ],
          if (store.data.accounts.isEmpty)
            _EmptyAccounts(onAdd: () => _abrirAlta(context, store))
          else if (store.data.accounts.length < AppStore.kMaxAccounts)
            Align(
              alignment: Alignment.centerLeft,
              child: VeBtn(
                variant: VeBtnVariant.ghost,
                size: VeBtnSize.sm,
                icon: LucideIcons.plus,
                onPressed: () => _abrirAlta(context, store),
                child: const Text('Agregar cuenta'),
              ),
            ),
          const SizedBox(height: 8),
          _FilaSwitch(
            titulo: 'Pedir huella para ver mis cuentas',
            sub: 'Opcional. El candado de la app ya protege todo.',
            value: store.settings.accountsBiometric,
            onChanged: (v) async {
              if (v) {
                final ok = await biometric.authenticate(
                  reason: 'Activar el candado de tus cuentas',
                );
                if (!ok) return;
              }
              store.setAccountsBiometric(v);
              // v47 (COD-8): la puerta SE REARMA con el toggle — activar el
              // candado cierra la lista al instante (el desbloqueo vuelve por
              // el botón de huella) y desactivar la abre. La expresión vieja
              // `!v || true` era siempre true: el candado nunca rearmaba.
              setState(() => _abierta = !v);
            },
          ),
        ] else
          // Puerta biométrica: mismo patrón que la puerta de marca
          // al abrir la app (§12) — sin soporte no bloquea. v32: centrado.
          Center(
            child: Column(
              children: [
                const SizedBox(height: 6),
                Icon(
                  LucideIcons.fingerprint,
                  size: 30,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(height: 8),
                Text(
                  'Tus cuentas están bajo huella',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                VeBtn(
                  variant: VeBtnVariant.secondary,
                  icon: LucideIcons.fingerprint,
                  onPressed: () async {
                    final ok = await biometric.authenticate(
                      reason: 'Ver tus cuentas y datos de cobro',
                    );
                    if (ok) setState(() => _abierta = true);
                  },
                  child: const Text('Desbloquear'),
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
      ],
    );
  }

  /// Alta de cuenta por TIPO (v30 · H-43): el picker de 44 px elige
  /// PRIMERO y la hoja muestra SOLO los campos de ese tipo. R-30c: si
  /// falta algo, la hoja NO se cierra — el snackbar dice QUÉ falta por
  /// tipo. R-30b: al guardar, los campos cruzados se condicionan (una
  /// transferencia jamás guarda teléfono de pago móvil).
  ///
  /// v50 (calibración del dueño — «¿qué necesita la operación de verdad?»):
  /// el Pago Móvil venezolano pide documento CON SU TIPO (V·E·J·G·P),
  /// teléfono, banco con su código en la red y concepto (OPCIONAL); la
  /// cédula colombiana lleva su tipo (CC·CE·NIT·TI·PA). Verificado contra
  /// las guías públicas de Pago Móvil (códigos SUDEBAN, nov 2025).
  Future<void> _abrirAlta(BuildContext context, AppStore store) async {
    final labelCtrl = TextEditingController();
    final holderCtrl = TextEditingController();
    final numberCtrl = TextEditingController();
    final docCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final routingCtrl = TextEditingController();
    final conceptCtrl = TextEditingController();
    var kind = PayAccountKind.pagoMovil;
    // v42: el país de la cuenta decide el catálogo de bancos y los campos.
    // Nace con el país del tablero (si el usuario cambió de país, no tiene
    // que volver a elegirlo) y se puede corregir en la hoja.
    var country = store.settings.country.toUpperCase();
    if (!kBankCatalogs.containsKey(country)) country = 'VE';
    var bank = banksForCountry(country).first;
    var type = 'corriente';
    // v50: tipo de documento del país (VE 'V' · CO 'CC').
    var docType = (kDocTypesByCountry[country] ?? const ['V']).first;

    // La candidata EN VIVO de la hoja: solo los campos de su tipo.
    PayAccount candidate(String id) => PayAccount(
      id: id,
      kind: kind,
      // R-30b: campos condicionados — el tipo decide qué existe.
      bank: kind == PayAccountKind.zelle ? '' : bank,
      country: country,
      type: kind == PayAccountKind.transferencia ? type : 'corriente',
      number: kind == PayAccountKind.transferencia
          ? numberCtrl.text.trim()
          : '',
      routing: kind == PayAccountKind.transferencia && country == 'US'
          ? routingCtrl.text.trim()
          : '',
      docId: kind == PayAccountKind.zelle ? '' : docCtrl.text.trim(),
      docType: kind == PayAccountKind.zelle ? '' : docType,
      phone: switch (kind) {
        PayAccountKind.pagoMovil => phoneCtrl.text.trim(),
        PayAccountKind.zelle => phoneCtrl.text.trim(),
        PayAccountKind.transferencia => '',
      },
      concept: kind == PayAccountKind.pagoMovil && country == 'VE'
          ? conceptCtrl.text.trim()
          : '',
      label: labelCtrl.text.trim(),
      // El titular solo existe en el Zelle (H-43) — condicionado al tipo.
      holderName: kind == PayAccountKind.zelle ? holderCtrl.text.trim() : '',
    );

    final ok = await showVeSheet<bool>(
      context: context,
      title: 'Nueva cuenta de cobro',
      builder: (ctx) => StatefulBuilder(
        // v44 (Goldfish B-9): el chrome de showVeSheet YA reserva el IME —
        // el Padding interno duplicaba la franja muerta del teclado.
        builder: (ctx, setSheet) => SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── El TIPO primero (H-43): picker de 44 px — el MISMO
              // control segmentado de fecha del Conversor.
              VeField(
                label: 'Tipo de cobro',
                child: VeSegmented<PayAccountKind>(
                  value: kind,
                  height: 44,
                  onChanged: (v) => setSheet(() => kind = v),
                  segments: [
                    if (country == 'VE')
                      const VeSegment(
                        value: PayAccountKind.pagoMovil,
                        label: 'Pago Móvil',
                      ),
                    const VeSegment(
                      value: PayAccountKind.transferencia,
                      label: 'Transferencia',
                    ),
                    if (country == 'VE' || country == 'US')
                      const VeSegment(
                        value: PayAccountKind.zelle,
                        label: 'Zelle',
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // v42: el país de la cuenta (catálogo + campos). El selector
              // vive dentro del alta: el usuario define para qué país es
              // la cuenta y la hoja muestra solo lo que ese país pide.
              VeField(
                label: 'País de la cuenta',
                child: VeSegmented<String>(
                  value: country,
                  height: 44,
                  onChanged: (v) => setSheet(() {
                    country = v;
                    bank = banksForCountry(v).first;
                    // v50: el tipo de documento viaja con el país (VE V·E·J·G·P
                    // → CO CC·CE·NIT·TI·PA).
                    docType = (kDocTypesByCountry[v] ?? const ['V']).first;
                    // Fuera de VE el pago móvil no existe: se pasa a
                    // transferencia (o Zelle en EE. UU.).
                    if (v != 'VE' && kind == PayAccountKind.pagoMovil) {
                      kind = v == 'US'
                          ? PayAccountKind.zelle
                          : PayAccountKind.transferencia;
                    }
                    if (v != 'US' && kind == PayAccountKind.zelle) {
                      kind = PayAccountKind.transferencia;
                    }
                  }),
                  segments: const [
                    VeSegment(value: 'VE', label: 'VE'),
                    VeSegment(value: 'CO', label: 'CO'),
                    VeSegment(value: 'MX', label: 'MX'),
                    VeSegment(value: 'US', label: 'US'),
                    // v53: Brasil entra al alta — el tablero ya hablaba BRL
                    // y la cuenta caía en silencio a Venezuela.
                    VeSegment(value: 'BR', label: 'BR'),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              VeField(
                label: 'Nombre (opcional)',
                hint: 'Cómo la reconoces: «Principal», «Zelle»…',
                child: VeInput(
                  controller: labelCtrl,
                  maxLength: 18,
                  placeholder: 'Cuenta principal',
                  semantic: 'Nombre de la cuenta',
                  // v46 (COD-B8): el IME avanza al campo siguiente —
                  // antes «Listo» solo cerraba el teclado.
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => FocusScope.of(ctx).nextFocus(),
                ),
              ),
              const SizedBox(height: 10),
              // ── SOLO los campos del tipo elegido.
              if (kind != PayAccountKind.zelle) ...[
                VeField(
                  label: 'Banco',
                  child: VeSelect<String>(
                    value: bank,
                    semantic: 'Banco',
                    options: [
                      // v50: el banco se elige con su id de la red bancaria
                      // («Banesco · 0134») — lo que pide cualquier operación.
                      for (final b in banksForCountry(country))
                        VeSelectOption(
                          value: b,
                          label: country == 'VE' ? bankWithCode(b) : b,
                          leading: BankBadge(bank: b, size: 20),
                        ),
                    ],
                    onChanged: (v) => setSheet(() => bank = v),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (kind == PayAccountKind.transferencia) ...[
                if (country != 'US') ...[
                  VeField(
                    label: 'Tipo',
                    child: VeSegmented<String>(
                      // v48 (B-2): golpe 44 — gemelo del segmented de los
                      // tipos de esta misma hoja (que ya van a 44); el
                      // default 32 daba una fila táctil de 28 px.
                      height: 44,
                      value: type,
                      onChanged: (v) => setSheet(() => type = v),
                      segments: const [
                        VeSegment(value: 'corriente', label: 'Corriente'),
                        VeSegment(value: 'ahorro', label: 'Ahorro'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                // v45 (Goldfish): el routing ABA es OBLIGATORIO para una
                // transferencia de EE. UU. (missingFields del modelo) —
                // sin este campo el guard bloqueaba el alta para siempre.
                if (country == 'US') ...[
                  VeField(
                    label: 'Routing ABA',
                    hint: '9 dígitos',
                    child: VeInput(
                      controller: routingCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 9,
                      placeholder: '021000021',
                      semantic: 'Routing ABA',
                      textInputAction: TextInputAction.next,
                      onSubmitted: (_) => FocusScope.of(ctx).nextFocus(),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                // v53: Brasil — la AGÊNCIA es la mitad de la operación
                // (banco + agência + conta); viaja en el campo routing.
                if (country == 'BR') ...[
                  VeField(
                    label: 'Agência',
                    hint: '4 o 5 dígitos (sin el dígito verificador)',
                    child: VeInput(
                      controller: routingCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 5,
                      placeholder: '1234',
                      semantic: 'Agência del banco',
                      textInputAction: TextInputAction.next,
                      onSubmitted: (_) => FocusScope.of(ctx).nextFocus(),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                VeField(
                  label: country == 'MX' ? 'CLABE' : 'Número de cuenta',
                  hint: switch (country) {
                    'MX' => '18 dígitos',
                    'US' => 'El número de la cuenta en tu banco',
                    _ => 'Suele tener 20 dígitos',
                  },
                  child: VeInput(
                    controller: numberCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: country == 'MX' ? 18 : 20,
                    placeholder: country == 'MX'
                        ? '18 dígitos'
                        : country == 'US'
                        ? '1234567890'
                        : '20 dígitos',
                    semantic: 'Número de cuenta',
                    // En transferencia US es el ÚLTIMO campo del alta;
                    // en VE/CO/MX sigue la cédula/RFC.
                    textInputAction: country == 'US'
                        ? TextInputAction.done
                        : TextInputAction.next,
                    onSubmitted: country == 'US'
                        ? null
                        : (_) => FocusScope.of(ctx).nextFocus(),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (kind == PayAccountKind.zelle) ...[
                VeField(
                  label: 'Titular (nombre completo)',
                  child: VeInput(
                    controller: holderCtrl,
                    maxLength: 40,
                    placeholder: 'Como aparece en Zelle',
                    semantic: 'Titular de la cuenta',
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => FocusScope.of(ctx).nextFocus(),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (kind != PayAccountKind.zelle && country != 'US') ...[
                // v50: el TIPO del documento — la operación lo exige
                // (VE: V·E·J·G·P — los que acepta el Pago Móvil;
                // CO: CC·CE·NIT·TI·PA). Se elige, no se adivina.
                if (kDocTypesByCountry[country] != null) ...[
                  VeField(
                    label: country == 'MX' ? 'RFC' : 'Tipo de documento',
                    child: VeSegmented<String>(
                      height: 44,
                      value: docType,
                      onChanged: (v) => setSheet(() => docType = v),
                      segments: [
                        // v53: etiqueta HABLADA — el segmented anunciaba
                        // «V, botón» sin decir qué se estaba eligiendo.
                        for (final t in kDocTypesByCountry[country]!)
                          VeSegment(
                            value: t,
                            label: t,
                            semantic: _docSemantic(country, t),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                VeField(
                  label: country == 'MX'
                      ? 'RFC'
                      : (country == 'VE' ? 'Documento' : 'Cédula'),
                  hint: country == 'MX'
                      ? '12 o 13 caracteres'
                      : (country == 'VE'
                            ? 'El número del documento elegido'
                            : 'El número de tu documento'),
                  child: VeInput(
                    controller: docCtrl,
                    // v51 (B-1): el RFC de México es alfanumérico — el
                    // teclado numérico (mejora VE/CO de v50) no tiene
                    // letras y dejaba el campo inservible para MX.
                    // v53: el PASAPORTE (VE tipo P) también es alfanumérico
                    // («VA123456») — mismo teclado de texto.
                    keyboardType:
                        country == 'MX' || (country == 'VE' && docType == 'P')
                        ? TextInputType.text
                        : TextInputType.number,
                    maxLength: country == 'MX'
                        ? 13
                        : (country == 'BR' ? 14 : 10),
                    placeholder: country == 'MX'
                        ? 'XXXX000000XXX'
                        : (country == 'VE'
                              ? (docType == 'P' ? 'VA123456' : '12345678')
                              : '1020304050'),
                    semantic: country == 'MX' ? 'RFC' : 'Número de documento',
                    // El teléfono sigue SOLO en pago móvil — en
                    // transferencia VE/CO/MX/BR el documento cierra el alta.
                    textInputAction: kind == PayAccountKind.pagoMovil
                        ? TextInputAction.next
                        : TextInputAction.done,
                    onSubmitted: kind == PayAccountKind.pagoMovil
                        ? (_) => FocusScope.of(ctx).nextFocus()
                        : null,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (kind == PayAccountKind.pagoMovil)
                VeField(
                  label: 'Teléfono',
                  hint: 'Se comparte como 0414-123 4567',
                  child: VeInput(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    // 13 con el formato en vivo (11 dígitos + guion + espacio).
                    maxLength: 13,
                    inputFormatters: [_PhoneVeFormatter()],
                    placeholder: '04141234567',
                    semantic: 'Teléfono',
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => FocusScope.of(ctx).nextFocus(),
                  ),
                )
              else if (kind == PayAccountKind.zelle)
                VeField(
                  label: 'Correo o teléfono de EE. UU.',
                  child: VeInput(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.emailAddress,
                    maxLength: 40,
                    placeholder: 'nombre@correo.com',
                    semantic: 'Correo o teléfono de Zelle',
                  ),
                ),
              // v50: Concepto del cobro (OPCIONAL) — algunos bancos lo piden
              // al pagar por Pago Móvil; se guarda una vez y viaja con el
              // cobro. Vacío no molesta.
              if (kind == PayAccountKind.pagoMovil)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: VeField(
                    label: 'Concepto (opcional)',
                    hint: 'P. ej. «Compra #1023» — algunos bancos lo piden',
                    child: VeInput(
                      controller: conceptCtrl,
                      maxLength: 24,
                      placeholder: 'Compra #1023',
                      semantic: 'Concepto del cobro',
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      footer: Builder(
        builder: (sheetCtx) => Row(
          children: [
            Expanded(
              child: VeBtn(
                variant: VeBtnVariant.secondary,
                expands: true,
                onPressed: () => Navigator.of(sheetCtx).pop(false),
                child: const Text('Cancelar'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: VeBtn(
                variant: VeBtnVariant.primary,
                expands: true,
                // R-30c: la validación vive AQUÍ — la hoja no se cierra con
                // datos incompletos y el snackbar dice qué falta por tipo.
                onPressed: () {
                  final falta = candidate('x').missingFields;
                  if (falta.isNotEmpty) {
                    // v56 (Goldfish): aviso unificado del kit — mismo
                    // lenguaje de feedback efímero que toda la app.
                    showToast(
                      sheetCtx,
                      'Falta ${falta.join(' · falta ')}.',
                      kind: ToastKind.warn,
                    );
                    return;
                  }
                  Navigator.of(sheetCtx).pop(true);
                },
                child: const Text('Guardar'),
              ),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      final nueva = candidate(store.newId());
      // Avisos SUAVES por tipo (nunca bloqueo: la longitud real varía por
      // banco; el correo/US se corrige al vuelo).
      final avisos = accountSoftWarnings(nueva);
      if (avisos.isNotEmpty && context.mounted) {
        showToast(context, 'Ojo: ${avisos.join(' · ')}.', kind: ToastKind.warn);
      }
      store.addAccount(nueva);
    }
    // La hoja resuelve su futuro ANTES de terminar la animación de
    // salida: los campos siguen pintándose unos ms más y botar los
    // controllers aquí los mataba a mitad de fade («used after being
    // disposed», cazado por el test del alta). Viven hasta que el texto
    // deje de pintarse.
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      labelCtrl.dispose();
      holderCtrl.dispose();
      numberCtrl.dispose();
      docCtrl.dispose();
      phoneCtrl.dispose();
      routingCtrl.dispose();
      conceptCtrl.dispose();
    });
  }
}

class _CountryHeader extends StatelessWidget {
  const _CountryHeader({required this.country});
  final String country;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final flag = switch (country) {
      'CO' => 'assets/flags/co.png',
      'MX' => 'assets/flags/mx.png',
      'US' => 'assets/flags/us.png',
      // v54 (GF-B1): BR entró en v53 (D-4) y el duplicado de la UI se
      // quedó atrás — una cuenta brasileña encabezaba como «VENEZUELA».
      'BR' => 'assets/flags/br.png',
      _ => 'assets/flags/ve.png',
    };
    final name = switch (country) {
      'CO' => 'Colombia',
      'MX' => 'México',
      'US' => 'Estados Unidos',
      'BR' => 'Brasil',
      _ => 'Venezuela',
    };
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 2),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: Image.asset(
              flag,
              width: 18,
              height: 13,
              fit: BoxFit.cover,
              semanticLabel: name,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            name.toUpperCase(),
            style: VeText.labelCaps(11, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// Estado vacío de cuentas (v30): una tarjeta con la puerta de alta.
class _EmptyAccounts extends ConsumerWidget {
  const _EmptyAccounts({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.landmark, size: 24, color: scheme.onSurfaceVariant),
          const SizedBox(height: 10),
          Text(
            'Aún no tienes cuentas',
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 3),
          Text(
            'Elige el tipo — pago móvil, transferencia o Zelle — y guarda sus '
            'datos una vez. El Conversor arma el cobro por ti.',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          VeBtn(
            variant: VeBtnVariant.primary,
            size: VeBtnSize.sm,
            icon: LucideIcons.plus,
            onPressed: onAdd,
            child: const Text('Agregar cuenta'),
          ),
        ],
      ),
    );
  }
}

/// Fila de cuenta (v30 · H-43): la insignia del banco (o el monograma del
/// Zelle), el título del tipo y las líneas EXACTAS del tipo debajo —
/// `dataLines` es la única fuente. Menú de tres acciones: cuenta
/// principal, copiar datos (las mismas líneas) y borrar.
class _AccountTile extends ConsumerWidget {
  const _AccountTile({required this.account});

  final PayAccount account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(appStoreProvider);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Zelle no tiene banco: monograma propio (púrpura de la marca).
          account.kind == PayAccountKind.zelle
              ? ZelleBadge(size: 38)
              : BankBadge(bank: account.bank, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    account.displayLabel,
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                // Las líneas EXACTAS del tipo (H-43): nada de campos
                // cruzados — la transferencia no pinta «Teléfono».
                for (final (k, v) in account.dataLines)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '$k: $v',
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 11,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Semantics(
            button: true,
            label: account.isDefault
                ? 'Cuenta principal'
                : 'Marcar ${account.displayLabel} como cuenta principal',
            child: VeIconBtn(
              icon: account.isDefault
                  ? Icons.star_rounded
                  : Icons.star_border_rounded,
              label: account.isDefault
                  ? 'Cuenta principal'
                  : 'Marcar como principal',
              onTap: account.isDefault
                  ? null
                  : () => store.setDefaultAccount(account.id),
            ),
          ),
          // v28 · acciones INLINE (sin menú flotante): copiar y borrar son
          // botones de icono identificables al lado de la cuenta. v32: al
          // tamaño común del kit (36/17).
          VeIconBtn(
            icon: LucideIcons.share2,
            label: 'Compartir datos de la cuenta',
            onTap: () async {
              final format = await showShareFormatSheet(context);
              if (format == null || !context.mounted) return;
              final png = await renderAccountPng(
                context,
                account: account,
                format: format,
              );
              if (!context.mounted) return;
              if (png == null) {
                showToast(
                  context,
                  'No pude generar la tarjeta',
                  kind: ToastKind.warn,
                );
                return;
              }
              await sharePng(
                png,
                'cuenta-${account.country.toLowerCase()}-${account.id}.png',
              );
            },
          ),
          VeIconBtn(
            icon: Icons.copy_rounded,
            label: 'Copiar datos de la cuenta',
            onTap: () {
              // La copia = título + las líneas del tipo (misma fuente).
              final text = [
                account.displayLabel,
                for (final (k, v) in account.dataLines) '$k: $v',
              ].join('\n');
              copiarAlPortapapeles(
                context,
                text,
                'Datos de la cuenta copiados',
              );
            },
          ),
          VeIconBtn(
            icon: Icons.delete_outline_rounded,
            label: 'Borrar cuenta',
            danger: true,
            onTap: () => store.removeAccount(account.id),
          ),
        ],
      ),
    );
  }
}

/// Avisos SUAVES de datos de cobro POR TIPO (v30 · H-43, sustituye al shim
/// `pagoMovilSoftWarnings`): transferencia → cuenta de 20 dígitos y cédula
/// 5-9; pago móvil → cédula 5-9 y teléfono 11; Zelle → correo con dominio
/// o teléfono de EE. UU. de 10. Vacío no avisa (eso es validación dura del
/// alta); espacios y guiones no son dígitos. Pura y sin UI — el alta la
/// junta en UN snackbar y el guardado jamás se bloquea.
List<String> accountSoftWarnings(PayAccount a) {
  int digitos(String s) => s.replaceAll(RegExp('[^0-9]'), '').length;
  final avisos = <String>[];

  void cedula(String docId, {int min = 5, int max = 9}) {
    // v53: el pasaporte es ALFANUMÉRICO — contarle solo dígitos mentía
    // (un «VA123456» sano alertaba «3 dígitos»).
    if (a.country == 'VE' && a.docType == 'P') return;
    final n = digitos(docId);
    if (docId.isNotEmpty && (n < min || n > max)) {
      avisos.add('la cédula tiene $n dígitos, no entre $min y $max');
    }
  }

  switch (a.kind) {
    case PayAccountKind.transferencia:
      switch (a.country) {
        case 'US':
          final nRouting = digitos(a.routing);
          if (a.routing.isNotEmpty && nRouting != 9) {
            avisos.add('el routing tiene $nRouting dígitos, no 9');
          }
          final nCuenta = digitos(a.number);
          if (a.number.isNotEmpty && (nCuenta < 4 || nCuenta > 17)) {
            avisos.add(
              'la cuenta tiene $nCuenta dígitos. Revisa que esté completa',
            );
          }
        case 'MX':
          final nClabe = digitos(a.number);
          if (a.number.isNotEmpty && nClabe != 18) {
            avisos.add('la CLABE tiene $nClabe dígitos, no 18');
          }
          final rfc = a.docId.trim();
          if (rfc.isNotEmpty && (rfc.length < 12 || rfc.length > 13)) {
            avisos.add('el RFC tiene ${rfc.length} caracteres, no 12 o 13');
          }
        case 'CO':
          final nCuenta = digitos(a.number);
          if (a.number.isNotEmpty && (nCuenta < 6 || nCuenta > 17)) {
            avisos.add(
              'la cuenta tiene $nCuenta dígitos. Revisa que esté completa',
            );
          }
          cedula(a.docId, min: 6, max: 10);
        case 'BR':
          // v53: agência 4-5 · CPF 11 · CNPJ 14.
          final nAg = digitos(a.routing);
          if (a.routing.isNotEmpty && (nAg < 4 || nAg > 5)) {
            avisos.add('la agência tiene $nAg dígitos, no 4 o 5');
          }
          final nDoc = digitos(a.docId);
          if (a.docId.isNotEmpty && nDoc != 11 && nDoc != 14) {
            avisos.add('el documento tiene $nDoc dígitos (CPF 11 · CNPJ 14)');
          }
          final nCuenta = digitos(a.number);
          if (a.number.isNotEmpty && (nCuenta < 4 || nCuenta > 14)) {
            avisos.add(
              'la cuenta tiene $nCuenta dígitos. Revisa que esté completa',
            );
          }
        default:
          final nCuenta = digitos(a.number);
          if (a.number.isNotEmpty && nCuenta != 20) {
            avisos.add(
              'la cuenta tiene $nCuenta dígitos, no 20. '
              'Revisa que esté completa',
            );
          }
          cedula(a.docId);
      }
    case PayAccountKind.pagoMovil:
      cedula(a.docId);
      final nTel = digitos(a.phone);
      if (a.phone.isNotEmpty && nTel != 11) {
        avisos.add(
          'el teléfono tiene $nTel dígitos, no 11. Revisa que esté completo',
        );
      }
      // v53: prefijo MÓVIL de verdad — un fijo 0212 o un 0800 pasaban sin
      // ninguna señal y el cobro Pago Móvil no llega a fijos.
      const moviles = {'0412', '0414', '0416', '0424', '0426'};
      if (nTel == 11) {
        final pref = a.phone.replaceAll(RegExp('[^0-9]'), '').substring(0, 4);
        if (!moviles.contains(pref)) {
          avisos.add(
            'el prefijo $pref no es de un móvil (0412 · 0414 · 0416 · '
            '0424 · 0426)',
          );
        }
      }
    case PayAccountKind.zelle:
      final c = a.phone.trim();
      if (c.contains('@')) {
        if (!RegExp(r'@[^.@\s]+\.[^.@\s]+').hasMatch(c)) {
          avisos.add('el correo no tiene dominio completo. Revísalo');
        }
      } else if (c.isNotEmpty) {
        final n = digitos(c);
        if (n != 10 && n != 11) {
          avisos.add(
            'el teléfono de EE. UU. tiene $n dígitos, no 10. Revísalo',
          );
        }
      }
  }
  return avisos;
}

/// v53: etiqueta HABLADA de un tipo de documento — el segmented del alta
/// anunciaba «V, botón» y un lector de pantalla no tenía forma de saber
/// qué era V.
String _docSemantic(String country, String t) {
  if (country == 'VE') {
    return switch (t) {
      'V' => 'Venezolano',
      'E' => 'Extranjero',
      'J' => 'Jurídico, RIF',
      'G' => 'Gobierno, RIF',
      'P' => 'Pasaporte',
      _ => t,
    };
  }
  if (country == 'BR') {
    return switch (t) {
      'CPF' => 'CPF, persona física',
      'CNPJ' => 'CNPJ, empresa',
      _ => t,
    };
  }
  return t;
}

/// v53: formateo EN VIVO del teléfono móvil venezolano — «04141234567» se
/// teclea y se ve «0414-123 4567» (la legibilidad v50 pero mientras se
/// escribe, no solo al compartir). Puro: dígitos → prefijo-guion-grupos.
class _PhoneVeFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp('[^0-9]'), '');
    if (digits.isEmpty) return TextEditingValue.empty;
    final d = digits.length > 11 ? digits.substring(0, 11) : digits;
    String out;
    if (d.length <= 4) {
      out = d;
    } else if (d.length <= 7) {
      out = '${d.substring(0, 4)}-${d.substring(4)}';
    } else {
      out = '${d.substring(0, 4)}-${d.substring(4, 7)} ${d.substring(7)}';
    }
    // v54 (GF-B8): el cursor QUEDA DONDE EDITA — se cuenta cuántos dígitos
    // hay antes del cursor en el texto crudo y se convierte a la posición
    // equivalente del texto formateado (antes saltaba al FINAL en cada
    // tecla: corregir un dígito del prefijo expulsaba del punto de edición;
    // el patrón es el del MoneyField).
    final rawLen = newValue.text.length;
    final cursor = newValue.selection.baseOffset.clamp(0, rawLen);
    final digitsBefore = newValue.text
        .substring(0, cursor)
        .replaceAll(RegExp('[^0-9]'), '')
        .length;
    int mapped;
    if (digitsBefore <= 0) {
      mapped = 0;
    } else if (digitsBefore >= d.length) {
      mapped = out.length;
    } else {
      var seen = 0;
      mapped = out.length;
      for (var i = 0; i < out.length; i++) {
        if (RegExp('[0-9]').hasMatch(out[i])) {
          seen++;
          if (seen == digitsBefore) {
            mapped = i + 1;
            break;
          }
        }
      }
    }
    return TextEditingValue(
      text: out,
      selection: TextSelection.collapsed(offset: mapped),
    );
  }
}
