// De planning-sectie "Mijn inschrijvingen" (issues #2123 en #2127):
// binnenkort en geweest bijeenkomsten, de aangeboden-plek-flow en zelf
// afmelden met het annuleervenster van de uitvoering.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../l10n/app_localizations.dart';
import '../../utils/error_snackbar.dart';
import '../../models/ociserve_models.dart';
import '../../services/ociserve/ociserve_http.dart';
import '../../state/ociserve_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/log.dart';
import '../../utils/session_timezone.dart';

/// De eigen inschrijvingen voor één organisatie. Locatie, instructeur,
/// wachtlijstpositie en het annuleervenster staan niet in `me/bookings` maar
/// in de uitvoering — die wordt daarom per voorkomende uitvoering
/// bijgehaald (begrensd, mislukt → kaart zonder die velden).
class OciServeBookingsView extends ConsumerWidget {
  const OciServeBookingsView({super.key, required this.organizationId});

  final String organizationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(
      ociServeProvider.select((state) => state.calendarScope(organizationId)),
    );
    // Een open scherm bevat mogelijk nog een eenmalige URL. Vervang de hele
    // weergave bij een wissel, ook wanneer de organisatie dezelfde blijft.
    if (scope == null) return const SizedBox.shrink();
    return _ScopedBookings(organizationId, scope);
  }
}

class _ScopedBookings extends ConsumerStatefulWidget {
  _ScopedBookings(this.organizationId, this.scope)
    : super(key: ValueKey(scope));

  final String organizationId;
  final String scope;

  @override
  ConsumerState<_ScopedBookings> createState() => _OciServeBookingsViewState();
}

class _OciServeBookingsViewState extends ConsumerState<_ScopedBookings> {
  /// Pagina's en uitvoeringen zijn begrensd: een pathologisch grote agenda
  /// mag de dialoog niet eindeloos laten laden.
  static const _maxBookingPages = 5;
  static const _maxEnrichedOfferings = 10;

  bool _loading = true;
  String? _error;
  List<OciServeBooking> _bookings = const [];

  /// Agenda-abonnement (#2427): de verloopdatum uit apparaat-lokale staat en
  /// — net na uitgeven of roteren — de eenmalige URL. Die URL gaat nooit een
  /// opslag of log in; verdwijnt hij uit beeld, dan is roteren de enige weg
  /// terug.
  DateTime? _calendarExpiresAt;
  String? _freshFeedUrl;
  bool _calendarBusy = false;
  int _calendarRevision = 0;
  Timer? _expiryTimer;
  Map<String, OciServeOfferingSummary> _offerings = const {};
  Map<String, OciServeTrainingSession> _sessions = const {};
  String? _actingOn;

  @override
  void initState() {
    super.initState();
    ensureSessionTimezones();
    Future<void>.microtask(_load);
  }

  // Tussen een sessiewijziging en het volgende frame kan het oude scherm
  // nog mounted zijn, bijvoorbeeld bij terugkomst uit een bevestiging.
  bool get _current =>
      mounted &&
      ref.read(ociServeProvider).calendarScope(widget.organizationId) ==
          widget.scope;

  @override
  void dispose() {
    _expiryTimer?.cancel();
    super.dispose();
  }

  void _showCalendar(DateTime? expiresAt, {String? feedUrl}) {
    _expiryTimer?.cancel();
    final remaining = expiresAt?.difference(DateTime.now());
    if (remaining == null || remaining <= Duration.zero) {
      _calendarExpiresAt = null;
      _freshFeedUrl = null;
      return;
    }
    _calendarExpiresAt = expiresAt;
    _freshFeedUrl = feedUrl;
    // Browsers begrenzen één timer op ongeveer 25 dagen.
    const interval = Duration(days: 14);
    final checkAgain = remaining > interval;
    _expiryTimer = Timer(checkAgain ? interval : remaining, () {
      if (!_current) return;
      setState(
        () => _showCalendar(
          checkAgain ? expiresAt : null,
          feedUrl: _freshFeedUrl,
        ),
      );
    });
  }

  Future<void> _load() async {
    if (!_current) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final notifier = ref.read(ociServeProvider.notifier);
      final bookings = <OciServeBooking>[];
      String? cursor;
      for (var page = 0; page < _maxBookingPages; page++) {
        final result = await notifier.myBookings(
          widget.organizationId,
          cursor: cursor,
          includePast: true,
        );
        if (!_current) return;
        bookings.addAll(result.bookings);
        cursor = result.nextCursor;
        if (cursor == null) break;
      }
      final offeringIds = <String>{
        for (final booking in bookings) booking.offeringId,
      }.take(_maxEnrichedOfferings);
      final offerings = <String, OciServeOfferingSummary>{};
      final sessions = <String, OciServeTrainingSession>{};
      final revision = _calendarRevision;
      DateTime? calendarExpiresAt;
      try {
        calendarExpiresAt = await notifier.calendarSubscriptionExpiry(
          widget.organizationId,
        );
      } catch (error) {
        // Lokale metadata — als die niet leesbaar is, is de boekingenlijst
        // nog steeds bruikbaar.
        logWarning('OciServe: agenda-verloopdatum lezen', error.runtimeType);
      }
      for (final offeringId in offeringIds) {
        if (!_current) return;
        try {
          final offering = await notifier.courseOffering(
            organizationId: widget.organizationId,
            offeringId: offeringId,
          );
          offerings[offeringId] = offering;
          for (final session in offering.sessions) {
            sessions[session.id] = session;
          }
        } catch (error) {
          // Verrijking is niet essentieel: de kaart toont dan geen locatie,
          // instructeur of wachtlijstpositie.
          logWarning('OciServe: uitvoering bij boeking laden', error);
        }
      }
      if (!_current) return;
      setState(() {
        _bookings = bookings;
        _offerings = offerings;
        _sessions = sessions;
        if (!_calendarBusy && revision == _calendarRevision) {
          _showCalendar(calendarExpiresAt);
        }
        _loading = false;
      });
    } catch (error, stack) {
      logError('OciServe: inschrijvingen laden', error.runtimeType, stack);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'load_failed';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final palette = AppPalette.of(theme);
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return _empty(
        l10n,
        palette,
        Icons.cloud_off_outlined,
        l10n.d('Uw inschrijvingen konden niet worden opgehaald.'),
        action: OutlinedButton.icon(
          onPressed: _load,
          icon: const Icon(Icons.refresh),
          label: Text(l10n.d('Opnieuw proberen')),
        ),
      );
    }
    if (_bookings.isEmpty) {
      return _empty(
        l10n,
        palette,
        Icons.event_available_outlined,
        l10n.d('U bent nog niet ingeschreven voor een bijeenkomst.'),
      );
    }
    final now = DateTime.now().toUtc();
    bool active(OciServeBooking b) =>
        b.startsAt.isAfter(now) &&
        (b.status == OciServeBookingStatus.booked ||
            b.status == OciServeBookingStatus.waitlisted);
    final offered = _bookings
        .where(
          (b) =>
              b.status == OciServeBookingStatus.offered &&
              b.startsAt.isAfter(now),
        )
        .toList();
    final upcoming = _bookings.where(active).toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final past =
        _bookings.where((b) => !active(b) && !offered.contains(b)).toList()
          ..sort((a, b) => b.startsAt.compareTo(a.startsAt));
    return ListView(
      padding: const EdgeInsets.fromLTRB(30, 0, 30, 28),
      children: [
        _calendarCard(l10n, theme, palette),
        for (final booking in offered)
          _bookingCard(l10n, theme, palette, booking),
        if (upcoming.isNotEmpty) ...[
          _sectionHeader(l10n.d('Binnenkort'), theme, palette),
          for (final booking in upcoming)
            _bookingCard(l10n, theme, palette, booking),
        ],
        if (past.isNotEmpty) ...[
          _sectionHeader(l10n.d('Geweest'), theme, palette),
          for (final booking in past)
            _bookingCard(l10n, theme, palette, booking),
        ],
      ],
    );
  }

  /// De agenda-koppeling (#2427). Drie toestanden: geen abonnement (knop om
  /// te koppelen), net uitgegeven (URL eenmalig in beeld met Kopieer), en
  /// lopend (verloopdatum plus vernieuwen/intrekken).
  Widget _calendarCard(
    AppLocalizations l10n,
    ThemeData theme,
    AppPalette palette,
  ) {
    final material = MaterialLocalizations.of(context);
    final valid = _calendarExpiresAt?.isAfter(DateTime.now()) ?? false;
    final expiresAt = valid ? _calendarExpiresAt : null;
    final freshUrl = valid ? _freshFeedUrl : null;
    // Twee weken vóór verloop waarschuwen, zodat het abonnement niet
    // ongemerkt stopt met bijwerken.
    final expiresSoon =
        expiresAt != null &&
        expiresAt.isBefore(DateTime.now().add(const Duration(days: 14)));
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.calendar_month_outlined, color: palette.mutedText),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.d('Agenda koppelen'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (freshUrl != null) ...[
            Text(
              l10n.d(
                'Dit is uw agenda-link. Hij staat hier eenmalig — plak hem '
                'in uw agenda-app. Iedereen met de link kan uw afspraken '
                'zien; deel hem dus niet.',
              ),
              style: TextStyle(color: palette.mutedText, fontSize: 12.5),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(
                freshUrl,
                style: const TextStyle(fontSize: 12),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                FilledButton.tonalIcon(
                  onPressed: () async {
                    if (!_current || freshUrl != _freshFeedUrl) return;
                    await Clipboard.setData(ClipboardData(text: freshUrl));
                    if (!mounted || !_current) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.d('Link gekopieerd.'))),
                    );
                  },
                  icon: const Icon(Icons.copy_outlined),
                  label: Text(l10n.d('Kopieer')),
                ),
                const SizedBox(width: 10),
                TextButton(
                  onPressed: () => setState(() => _freshFeedUrl = null),
                  child: Text(l10n.d('Gereed')),
                ),
              ],
            ),
          ] else if (expiresAt != null) ...[
            Text(
              expiresSoon
                  ? l10n
                        .d(
                          'Uw agenda-link verloopt op {datum}. Vernieuw de link voor hij stopt.',
                        )
                        .replaceAll(
                          '{datum}',
                          material.formatFullDate(expiresAt.toLocal()),
                        )
                  : l10n
                        .d('Uw agenda is gekoppeld tot {datum}.')
                        .replaceAll(
                          '{datum}',
                          material.formatFullDate(expiresAt.toLocal()),
                        ),
              style: TextStyle(
                color: expiresSoon
                    ? theme.colorScheme.error
                    : palette.mutedText,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: _calendarBusy ? null : _renewCalendar,
                  child: Text(
                    _calendarBusy ? l10n.d('Bezig…') : l10n.d('Nieuwe link'),
                  ),
                ),
                TextButton(
                  onPressed: _calendarBusy ? null : _revokeCalendar,
                  child: Text(l10n.d('Intrekken')),
                ),
              ],
            ),
          ] else ...[
            Text(
              l10n.d(
                'Zet uw bijeenkomsten in uw eigen agenda — bijgewerkt bij wijzigingen en annuleringen.',
              ),
              style: TextStyle(color: palette.mutedText, fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            FilledButton.tonal(
              onPressed: _calendarBusy ? null : _linkCalendar,
              child: Text(
                _calendarBusy ? l10n.d('Bezig…') : l10n.d('Koppelen'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _linkCalendar() async {
    if (!_current) return;
    setState(() => _calendarBusy = true);
    try {
      final result = await ref
          .read(ociServeProvider.notifier)
          .issueCalendarSubscription(widget.organizationId);
      if (!mounted || !_current) return;
      setState(() {
        _calendarRevision++;
        _showCalendar(result.expiresAt, feedUrl: result.feedUrl.toString());
      });
    } catch (error, stack) {
      logError('OciServe: agenda koppelen', error.runtimeType, stack);
      if (mounted && _current) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: CopyableMessage(
              context.l10n.d(
                'De koppeling is niet gelukt. Probeer het opnieuw.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _calendarBusy = false);
    }
  }

  /// Vernieuwen = roteren: de server maakt de oude URL meteen ongeldig. Dat
  /// vragen we eerst uit, want de agenda-app werkt dan niet meer tot de
  /// nieuwe link erin staat.
  Future<void> _renewCalendar() async {
    final l10n = context.l10n;
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.d('Agenda-link vernieuwen?')),
        content: Text(
          l10n.d(
            'De oude link werkt dan niet meer. Plak de nieuwe link opnieuw in uw agenda-app.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.d('Vernieuwen')),
          ),
        ],
      ),
    );
    if (sure != true || !_current) return;
    await _linkCalendar();
  }

  Future<void> _revokeCalendar() async {
    final l10n = context.l10n;
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.d('Agenda-koppeling intrekken?')),
        content: Text(
          l10n.d(
            'Uw agenda-app kan dan niet meer bij de bijeenkomsten. De afspraken zelf blijven bestaan.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.d('Intrekken')),
          ),
        ],
      ),
    );
    if (sure != true || !_current) return;
    setState(() => _calendarBusy = true);
    try {
      await ref
          .read(ociServeProvider.notifier)
          .revokeCalendarSubscription(widget.organizationId);
      if (!mounted || !_current) return;
      setState(() {
        _calendarRevision++;
        _showCalendar(null);
      });
    } catch (error, stack) {
      logError('OciServe: agenda intrekken', error.runtimeType, stack);
      if (mounted && _current) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: CopyableMessage(
              context.l10n.d(
                'Het intrekken is niet gelukt. Probeer het opnieuw.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _calendarBusy = false);
    }
  }

  Widget _sectionHeader(String title, ThemeData theme, AppPalette palette) =>
      Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 10),
        child: Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      );

  Widget _bookingCard(
    AppLocalizations l10n,
    ThemeData theme,
    AppPalette palette,
    OciServeBooking booking,
  ) {
    final material = MaterialLocalizations.of(context);
    final session = _sessions[booking.sessionId];
    final offering = _offerings[booking.offeringId];
    final clock = sessionClockView(
      booking.startsAt,
      booking.endsAt,
      booking.timezone,
    );
    final offered = booking.status == OciServeBookingStatus.offered;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: offered
              ? theme.colorScheme.primary
              : theme.colorScheme.outlineVariant,
          width: offered ? 2 : 1,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        booking.sessionTitle.isEmpty
                            ? booking.offeringName
                            : booking.sessionTitle,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (booking.offeringName.isNotEmpty)
                        Text(
                          booking.offeringName,
                          style: TextStyle(
                            color: palette.mutedText,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                _statusChip(l10n, theme, booking, session),
              ],
            ),
            const SizedBox(height: 10),
            _detailRow(
              palette,
              Icons.calendar_month_outlined,
              '${material.formatFullDate(clock.sessionStart)} · '
              '${material.formatTimeOfDay(TimeOfDay.fromDateTime(clock.sessionStart))}'
              '–${material.formatTimeOfDay(TimeOfDay.fromDateTime(clock.sessionEnd))}',
            ),
            if (!clock.sameZone)
              _detailRow(
                palette,
                Icons.public,
                l10n
                    .d('In uw tijdzone: {datum} · {van}–{tot}')
                    .replaceAll(
                      '{datum}',
                      material.formatFullDate(clock.localStart),
                    )
                    .replaceAll(
                      '{van}',
                      material.formatTimeOfDay(
                        TimeOfDay.fromDateTime(clock.localStart),
                      ),
                    )
                    .replaceAll(
                      '{tot}',
                      material.formatTimeOfDay(
                        TimeOfDay.fromDateTime(clock.localEnd),
                      ),
                    ),
              ),
            if (session != null && (session.location?.isNotEmpty ?? false))
              _detailRow(palette, Icons.place_outlined, session.location!),
            if (session != null && session.instructors.isNotEmpty)
              _detailRow(
                palette,
                Icons.person_outline,
                session.instructors
                    .map((instructor) => instructor.displayName)
                    .where((name) => name.isNotEmpty)
                    .join(', '),
              ),
            if (offered) _offerBody(l10n, theme, palette, booking, clock),
            if (_cancellable(booking, offering, clock))
              _cancelBody(l10n, theme, palette, booking, offering, clock),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(AppPalette palette, IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(top: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: palette.mutedText),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: palette.mutedText, fontSize: 12.5),
          ),
        ),
      ],
    ),
  );

  Widget _statusChip(
    AppLocalizations l10n,
    ThemeData theme,
    OciServeBooking booking,
    OciServeTrainingSession? session,
  ) {
    final position = session?.waitlistPosition;
    final label = switch (booking.status) {
      OciServeBookingStatus.booked => l10n.d('Ingeschreven'),
      OciServeBookingStatus.waitlisted =>
        position != null && position > 0
            ? l10n
                  .d('Op de wachtlijst, plaats {plaats} van {totaal}')
                  .replaceAll('{plaats}', '$position')
                  .replaceAll(
                    '{totaal}',
                    '${position > (session!.waitlisted) ? position : session.waitlisted}',
                  )
            : l10n.d('Op de wachtlijst'),
      OciServeBookingStatus.offered => l10n.d('Er is een plaats vrij'),
      OciServeBookingStatus.cancelled => l10n.d('Geannuleerd'),
      OciServeBookingStatus.attended => l10n.d('Aanwezig geweest'),
      OciServeBookingStatus.noShow => l10n.d('Niet aanwezig geweest'),
      OciServeBookingStatus.unknown => l10n.d('Onbekende status'),
    };
    final highlight = booking.status == OciServeBookingStatus.offered;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: highlight
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: highlight
              ? theme.colorScheme.onPrimaryContainer
              : theme.colorScheme.onSurfaceVariant,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _offerBody(
    AppLocalizations l10n,
    ThemeData theme,
    AppPalette palette,
    OciServeBooking booking,
    SessionClockView clock,
  ) {
    final material = MaterialLocalizations.of(context);
    // De exacte aanbiedingsdeadline zit niet in het deelnemerscontract; de
    // server laat een aanbod nooit later dan 24 uur voor aanvang staan.
    final bound = clock.sessionStart.subtract(const Duration(hours: 24));
    final busy = _actingOn == booking.id;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n
                .d(
                  'Er is een plaats vrij voor u. Bevestig zo snel mogelijk — het aanbod vervalt uiterlijk {deadline}.',
                )
                .replaceAll(
                  '{deadline}',
                  '${material.formatFullDate(bound)} '
                      '${material.formatTimeOfDay(TimeOfDay.fromDateTime(bound))}',
                ),
            style: TextStyle(
              color: AppPalette.of(theme).accentInk,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              FilledButton(
                onPressed: busy ? null : () => _confirm(booking),
                child: Text(busy ? l10n.d('Bezig…') : l10n.d('Bevestigen')),
              ),
              const SizedBox(width: 10),
              TextButton(
                onPressed: busy ? null : () => _decline(booking),
                child: Text(l10n.d('Afzien')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Alleen toekomstige, actieve boekingen zijn zelf af te melden.
  bool _cancellable(
    OciServeBooking booking,
    OciServeOfferingSummary? offering,
    SessionClockView clock,
  ) =>
      booking.startsAt.isAfter(DateTime.now().toUtc()) &&
      (booking.status == OciServeBookingStatus.booked ||
          booking.status == OciServeBookingStatus.waitlisted);

  Widget _cancelBody(
    AppLocalizations l10n,
    ThemeData theme,
    AppPalette palette,
    OciServeBooking booking,
    OciServeOfferingSummary? offering,
    SessionClockView clock,
  ) {
    final material = MaterialLocalizations.of(context);
    final session = _sessions[booking.sessionId];
    final withinWindow =
        offering != null &&
        session != null &&
        DateTime.now().toUtc().isAfter(offering.cancellationDeadline(session));
    if (withinWindow) {
      final deadline = offering.cancellationDeadline(session);
      final wall = sessionClockView(deadline, deadline, booking.timezone);
      return _detailRow(
        palette,
        Icons.event_busy_outlined,
        l10n
            .d(
              'Zelf afmelden kon tot {deadline}. Daarna afmelden kan alleen nog via {organisatie}.',
            )
            .replaceAll(
              '{deadline}',
              '${material.formatFullDate(wall.sessionStart)} '
                  '${material.formatTimeOfDay(TimeOfDay.fromDateTime(wall.sessionStart))}',
            )
            .replaceAll('{organisatie}', _organizationName(l10n)),
      );
    }
    return Align(
      alignment: Alignment.centerRight,
      child: TextButton.icon(
        onPressed: _actingOn == null ? () => _cancel(booking, clock) : null,
        icon: const Icon(Icons.event_busy_outlined, size: 17),
        label: Text(l10n.d('Afmelden')),
      ),
    );
  }

  String _organizationName(AppLocalizations l10n) {
    final memberships =
        ref.read(ociServeProvider).account?.activeMemberships ?? const [];
    for (final membership in memberships) {
      if (membership.organizationId == widget.organizationId &&
          membership.name.isNotEmpty) {
        return membership.name;
      }
    }
    return l10n.d('uw organisatie');
  }

  Future<void> _confirm(OciServeBooking booking) => _act(
    booking,
    (notifier) => notifier.confirmBookingOffer(
      organizationId: widget.organizationId,
      bookingId: booking.id,
      idempotencyKey: const Uuid().v4(),
    ),
  );

  Future<void> _decline(OciServeBooking booking) => _act(
    booking,
    (notifier) => notifier.declineBooking(
      organizationId: widget.organizationId,
      bookingId: booking.id,
      idempotencyKey: const Uuid().v4(),
    ),
  );

  Future<void> _cancel(OciServeBooking booking, SessionClockView clock) async {
    final l10n = context.l10n;
    final material = MaterialLocalizations.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.d('Afmelden voor bijeenkomst')),
        content: Text(
          l10n
              .d(
                'Wilt u zich afmelden voor {titel} op {datum}? Een eventuele plaats op de wachtlijst gaat dan naar de volgende.',
              )
              .replaceAll(
                '{titel}',
                booking.sessionTitle.isEmpty
                    ? booking.offeringName
                    : booking.sessionTitle,
              )
              .replaceAll(
                '{datum}',
                material.formatFullDate(clock.sessionStart),
              ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.d('Afmelden')),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await _act(
      booking,
      (notifier) => notifier.cancelBooking(
        organizationId: widget.organizationId,
        bookingId: booking.id,
        idempotencyKey: const Uuid().v4(),
      ),
    );
  }

  Future<void> _act(
    OciServeBooking booking,
    Future<OciServeSessionBooking> Function(OciServeNotifier) call,
  ) async {
    setState(() => _actingOn = booking.id);
    try {
      await call(ref.read(ociServeProvider.notifier));
      if (!mounted) return;
      await _load();
    } catch (error, stack) {
      logError('OciServe: boeking bijwerken', error.runtimeType, stack);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: CopyableMessage(_mutationError(context.l10n, error))),
      );
    } finally {
      if (mounted) setState(() => _actingOn = null);
    }
  }

  String _mutationError(AppLocalizations l10n, Object error) {
    if (error is OciServeException) {
      if (error.isPlanningConflict('cancellation notice')) {
        return l10n.d(
          'Afmelden kan niet meer: de termijn is verstreken. Neem contact op met uw organisatie.',
        );
      }
      if (error.isPlanningConflict('no pending offer')) {
        return l10n.d('Dit aanbod is niet meer geldig. De lijst is ververst.');
      }
    }
    return l10n.d('De wijziging is niet gelukt. Probeer het opnieuw.');
  }

  Widget _empty(
    AppLocalizations l10n,
    AppPalette palette,
    IconData icon,
    String message, {
    Widget? action,
  }) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 44, color: palette.mutedText),
          const SizedBox(height: 12),
          if (action == null)
            Text(message, textAlign: TextAlign.center)
          else
            CopyableMessage(message, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 14), action],
        ],
      ),
    ),
  );
}
