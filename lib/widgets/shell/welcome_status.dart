// Part of the app_shell library — see ../app_shell.dart.
// Het statuscentrum linksonder op het welkomscherm: subtiele lampjes voor de
// optionele verbindingen (AI-backend, eLearning, opslag), met de uitleg in een
// hover-ballon. Losgetrokken uit welcome_screen.dart voor de groottegrens.
// Het lampje zelf — StatusChip met StatusLevel — staat gedeeld in
// connection_status.dart; de leeromgeving gebruikt hetzelfde.
part of '../app_shell.dart';

enum _DecisionStatus { ready, missingModel, unreachable }

final _decisionStatusProvider = FutureProvider.autoDispose<_DecisionStatus>((
  ref,
) async {
  ref.watch(layaSettingsProvider);
  final discover = ref.watch(layaDiscoveryProvider);
  final profile = await ref.read(layaSettingsProvider.notifier).current();
  if (profile == null || profile.baseUrl.isEmpty) {
    return _DecisionStatus.unreachable;
  }
  try {
    final catalog = await discover(profile.baseUrl);
    return catalog.models.contains(profile.model)
        ? _DecisionStatus.ready
        : _DecisionStatus.missingModel;
  } on Exception {
    return _DecisionStatus.unreachable;
  }
});

/// De statuslampjes in de voettekst van het welkomscherm. Alleen de
/// verbindingen die de gebruiker daadwerkelijk heeft ingesteld verschijnen —
/// wie AI, eLearning of een externe opslagplek niet gebruikt, ziet geen
/// doodgeknipte lampjes maar gewoon niets.
class _WelcomeStatusCenter extends ConsumerWidget {
  const _WelcomeStatusCenter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    // De chip gate intern ook, maar zou hier dan als leeg kind toch een
    // tussenruimte in de Wrap opeten. Het lampje hoort bij beide eLearning-
    // schakelaars: "eLearning maken" (de module) én "eLearning volgen" (de
    // koppeling) — voor de cursist is dat één ding dat aan kan staan.
    final elearningOn =
        ref.watch(elearningEnabledProvider) ||
        ref.watch(ociServeProvider.select((s) => s.settings.enabled));
    openIntegrations() => SettingsDialog.show(
      context,
      initialSection: SettingsSection.integrations,
    );
    final items = <Widget>[
      ..._aiStatusItem(context, ref, l10n, openIntegrations),
      ?_layaStatusItem(ref, l10n, openIntegrations),
      if (elearningOn)
        OciServeStatusChip(
          onTap: openIntegrations,
          onDoubleTap: openIntegrations,
        ),
      ?_storageStatusItem(context, ref, l10n),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 14,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: items,
    );
  }

  /// Het AI-lampje volgt [aiStatusProvider]: die peilt de gate én pingt de
  /// endpoint zelf, zodat dit scherm nooit zelf het netwerk hoeft te kennen.
  /// Een tik op het lampje hertikt meteen; een dubbelklik opent de
  /// AI-instelling op het Integraties-tabblad (#2930).
  List<Widget> _aiStatusItem(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    VoidCallback openIntegrations,
  ) {
    final status = ref.watch(aiStatusProvider);
    if (status.availability == AiAvailability.hidden) return const [];
    final (level, message) = switch (status.availability) {
      AiAvailability.reachable => (StatusLevel.ok, l10n.d('AI: functioneert')),
      AiAvailability.checking => (
        StatusLevel.attention,
        l10n.d('AI: wordt gecontroleerd…'),
      ),
      AiAvailability.unreachable => (
        StatusLevel.unreachable,
        l10n.d('AI: server niet bereikbaar'),
      ),
      AiAvailability.denied => (
        StatusLevel.attention,
        _aiDenialMessage(l10n, status.denial),
      ),
      // Onmogelijk: hidden keerde hierboven al terug. De switch is exhaustief,
      // dus de arm moet er staan — de waarde doet er niet toe.
      AiAvailability.hidden => (StatusLevel.attention, ''),
    };
    return [
      StatusChip(
        icon: Icons.auto_awesome_outlined,
        level: level,
        message: message,
        onTap: () => ref.read(aiStatusProvider.notifier).recheck(),
        onDoubleTap: openIntegrations,
      ),
    ];
  }

  Widget? _layaStatusItem(
    WidgetRef ref,
    AppLocalizations l10n,
    VoidCallback openIntegrations,
  ) {
    final preference = ref.watch(layaSettingsProvider).asData?.value;
    if (preference == null || !preference.enabled) return null;
    final status = ref.watch(_decisionStatusProvider).asData?.value;
    final (level, message) = switch (status) {
      _DecisionStatus.ready => (StatusLevel.ok, l10n.d('Verbinding gelukt')),
      _DecisionStatus.missingModel => (
        StatusLevel.attention,
        l10n.d('Het gekozen model ontbreekt in de modellijst.'),
      ),
      _DecisionStatus.unreachable => (
        StatusLevel.unreachable,
        l10n.d('Verbinding mislukt'),
      ),
      null => (StatusLevel.attention, l10n.d('AI: wordt gecontroleerd…')),
    };
    return StatusChip(
      icon: Icons.alt_route_outlined,
      level: level,
      message: '${LocalAiRuntime.laya.label} · $message',
      onTap: openIntegrations,
      onDoubleTap: openIntegrations,
    );
  }

  /// Waarom de gate de AI-aanroep weigert — per reden een eigen zin, want
  /// "niet ingesteld" en "toestemming nodig" vragen om heel verschillende
  /// vervolgstappen van de gebruiker.
  String _aiDenialMessage(AppLocalizations l10n, AiGateDenial? denial) {
    return switch (denial) {
      AiGateDenial.modeNone ||
      AiGateDenial.notConfigured => l10n.d('AI: niet volledig ingesteld'),
      AiGateDenial.loopbackRequired => l10n.d(
        'AI: lokale server moet op dit apparaat draaien',
      ),
      AiGateDenial.privateNotTrusted => l10n.d(
        'AI: server niet als vertrouwd gemarkeerd',
      ),
      AiGateDenial.cloudNeedsConsent => l10n.d(
        'AI: toestemming voor uitgaand verkeer nodig',
      ),
      AiGateDenial.cloudNotConfirmed => l10n.d(
        'AI: externe dienst nog niet bevestigd',
      ),
      AiGateDenial.cloudBlockedOnWeb => l10n.d(
        'AI: niet beschikbaar in de webversie',
      ),
      AiGateDenial.disabled || null => l10n.d('AI: niet volledig ingesteld'),
    };
  }

  /// Één lampje voor álle opslag — bij veel schijven wil je niet even
  /// veel lampjes. De kleur is de slechtste toestand van de ingestelde
  /// verbindingen; de hover-ballon somt ze één voor één op. Een tik
  /// opent het opslag-tabblad, waar dezelfde status per verbinding
  /// naast de testknop staat. De dubbelklik doet hetzelfde — anders zou
  /// de tweede klik op de barrier van het zojuist geopende venster
  /// landen en hem meteen weer sluiten (#2930).
  Widget? _storageStatusItem(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) {
    final statuses = ref.watch(storageStatusProvider);
    final connections = ref
        .watch(settingsProvider.select((s) => s.connections))
        .where((c) => statuses.containsKey(c.id))
        .toList();
    if (connections.isEmpty) return null;
    final notifier = ref.read(storageStatusProvider.notifier);
    final lines = <String>[];
    for (final connection in connections) {
      final name = _connectionName(connection);
      final diagnosis = notifier.gitDiagnosis(connection.id);
      lines.add(
        diagnosis != null
            ? '$name\n${gitDiagnosisMessage(l10n, diagnosis)}'
            : switch (statuses[connection.id]!) {
                StorageReach.reachable =>
                  l10n.d('{naam}: bereikbaar').replaceAll('{naam}', name),
                StorageReach.checking =>
                  l10n
                      .d('{naam}: wordt gecontroleerd…')
                      .replaceAll('{naam}', name),
                StorageReach.unreachable =>
                  l10n.d('{naam}: niet bereikbaar').replaceAll('{naam}', name),
              },
      );
    }
    var level = StatusLevel.ok;
    for (final c in connections) {
      switch (statuses[c.id]!) {
        case StorageReach.unreachable:
          level = StatusLevel.unreachable;
        case StorageReach.checking:
          if (level == StatusLevel.ok) level = StatusLevel.attention;
        case StorageReach.reachable:
          if (level == StatusLevel.ok &&
              notifier.gitDiagnosis(c.id)?.warning == true) {
            level = StatusLevel.attention;
          }
      }
    }
    openStorage() =>
        SettingsDialog.show(context, initialSection: SettingsSection.storage);
    return StatusChip(
      icon: Icons.inventory_2_outlined,
      level: level,
      message: lines.join('\n'),
      onTap: openStorage,
      onDoubleTap: openStorage,
    );
  }

  /// De naam die de gebruiker gaf, of de afgeleide omschrijving als die leeg
  /// is — dezelfde terugval als de lijst op het opslag-tabblad.
  String _connectionName(StorageConnection c) {
    final name = c.name.trim();
    return name.isEmpty ? c.fallbackLabel : name;
  }
}
