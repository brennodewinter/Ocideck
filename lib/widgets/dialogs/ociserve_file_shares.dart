import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ociserve_file_contract/ociserve_file_contract.dart';
import 'package:uuid/uuid.dart';
import '../../l10n/app_localizations.dart';
import '../../utils/error_snackbar.dart';
import '../../utils/log.dart';
import '../../services/ociserve/ociserve_gateway.dart';
import '../../state/ociserve_provider.dart';
import '../../services/ociserve/ociserve_http.dart';
import 'ociserve_file_browser.dart' show ociServeFileError;
import 'ociserve_passkeys_button.dart';

class OciServeFileShares extends ConsumerStatefulWidget {
  const OciServeFileShares({
    super.key,
    required this.organizationId,
    this.target,
  });
  final String organizationId;
  final CatalogEntry? target;
  static Future<void> show(
    BuildContext context, {
    required String organizationId,
    CatalogEntry? target,
  }) => showDialog<void>(
    context: context,
    builder: (_) =>
        OciServeFileShares(organizationId: organizationId, target: target),
  );
  @override
  ConsumerState<OciServeFileShares> createState() => _OciServeFileSharesState();
}

class _OciServeFileSharesState extends ConsumerState<OciServeFileShares> {
  List<ManagedFileShare> _shares = [];
  String? _cursor, _error, _link, _receipt;
  final _scope = OciServeRequestScope();
  bool _busy = false, _invalidated = false, _uncertainCreate = false;
  bool _uncertainEmail = false;
  int _epoch = 0;
  // Retained across retries in this dialog. A lost response never creates a
  // second invisible link. Management recovers through list + rotation.
  var _createKey = const Uuid().v4();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _authorized) _load();
    });
  }

  @override
  void dispose() {
    ++_epoch;
    _scope.cancel();
    _link = null;
    super.dispose();
  }

  Future<T> _call<T>(Future<T> Function(OciServeApi, String) operation) => ref
      .read(ociServeProvider.notifier)
      .fileOperation(widget.organizationId, operation, scope: _scope);

  Future<void> _run(Future<void> Function() action) async {
    if (!_authorized || _busy) return;
    final epoch = ++_epoch;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted && epoch == _epoch) {
        setState(() => _error = ociServeFileError(context, e));
      }
    } finally {
      if (mounted && epoch == _epoch) setState(() => _busy = false);
    }
  }

  Future<void> _load({bool more = false}) => _run(() async {
    final page = await _call(
      (api, token) => api.fileShares(
        accessToken: token,
        organizationId: widget.organizationId,
        cursor: more ? _cursor : null,
      ),
    );
    if (!mounted || _invalidated) return;
    setState(() {
      _shares = more ? [..._shares, ...page.items] : page.items;
      _cursor = page.nextCursor;
      if (!more) {
        _receipt = null;
        if (_uncertainEmail) {
          _uncertainCreate = _uncertainEmail = false;
          _createKey = const Uuid().v4();
        }
      }
    });
  });

  bool _hasAccess(OciServeState session) =>
      session.authenticated &&
      session.memberships.any(
        (m) =>
            m.organizationId == widget.organizationId &&
            m.isActive &&
            m.canShareFiles,
      );

  bool get _authorized =>
      !_invalidated && _hasAccess(ref.read(ociServeProvider));

  bool get _canCreate {
    final target = widget.target;
    return target != null &&
        target.id != 'root' &&
        target.canShare &&
        _authorized;
  }

  Future<void> _create({required bool email}) async {
    if (!_canCreate || _uncertainCreate) return;
    final options = await _ShareOptions.show(
      context,
      target: widget.target,
      email: email,
    );
    if (options == null) return;
    if (!mounted || !_canCreate) {
      options.clear();
      return;
    }
    await _run(() async {
      try {
        final result = await _call(
          (api, token) => api.createFileShare(
            accessToken: token,
            organizationId: widget.organizationId,
            fileId: widget.target!.id,
            requestKey: _createKey,
            expiresAt: options.expiry,
            password: options.password ?? '',
            recipientEmail: options.recipient,
            canWrite: options.canWrite,
          ),
        );
        if (!mounted || _invalidated) return;
        setState(() {
          _link = !email && !result.emailShare && result.canShare
              ? result.link
              : null;
          _receipt = email && result.emailShare ? result.id : null;
          _shares = [result, ..._shares.where((s) => s.id != result.id)];
          _createKey = const Uuid().v4();
        });
      } catch (e) {
        if (!mounted || _invalidated) return;
        final status = e is OciServeException ? e.statusCode : null;
        if (email && status == 503) {
          setState(() {
            _link = _receipt = null;
            _error = context.l10n.d(
              'Delen via e-mail is niet beschikbaar voor deze organisatie.',
            );
          });
          return;
        }
        if (status == null || status >= 500) {
          setState(() {
            _link = _receipt = null;
            _uncertainCreate = true;
            _uncertainEmail = email;
          });
        }
        rethrow;
      } finally {
        options.clear();
      }
    });
  }

  bool _canGrantWrite(ManagedFileShare share) =>
      share.canShare &&
      share.emailShare &&
      share.status == 'active' &&
      !share.canWrite &&
      widget.target?.canWrite == true;

  Future<void> _update(
    ManagedFileShare share, {
    bool rotate = false,
    bool readOnly = false,
    bool grantWrite = false,
  }) async {
    if (!_authorized || !share.canShare || share.status != 'active') return;
    if (rotate && share.emailShare) return;
    if (grantWrite && !_canGrantWrite(share)) return;
    if (readOnly && grantWrite) return;
    if (readOnly &&
        (!share.emailShare ||
            !share.canWrite ||
            !await _confirm('Alleen lezen instellen', _description(share)))) {
      return;
    }
    if (grantWrite &&
        !await _confirm('Bewerken toestaan', _description(share))) {
      return;
    }
    if (rotate &&
        !await _confirm(
          'Nieuwe link uitgeven?',
          'De oude link en bestaande ontgrendelingen werken daarna niet meer.',
        )) {
      return;
    }
    if (!mounted || _invalidated) return;
    final options = rotate || readOnly || grantWrite
        ? null
        : await _ShareOptions.show(
            context,
            share: share,
            email: share.emailShare,
          );
    if (!rotate && !readOnly && !grantWrite && options == null) return;
    if (!mounted || _invalidated) {
      options?.clear();
      return;
    }
    await _run(() async {
      try {
        final result = await _call(
          (api, token) => api.updateFileShare(
            accessToken: token,
            organizationId: widget.organizationId,
            share: share,
            rotate: rotate,
            canWrite: readOnly
                ? false
                : grantWrite
                ? true
                : null,
            expiresAt: options?.expiry,
            password: options?.password,
            clearPassword: options?.clearPassword ?? false,
          ),
        );
        if (!mounted || _invalidated) return;
        setState(() {
          _link = !share.emailShare && !result.emailShare && result.canShare
              ? result.link
              : null;
          _receipt = null;
          _shares = [for (final s in _shares) s.id == result.id ? result : s];
        });
      } finally {
        options?.clear();
      }
    });
  }

  Future<bool> _confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.l10n.d(title)),
          content: Text(context.l10n.d(body)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.l10n.d('Annuleren')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(context.l10n.d('Bevestigen')),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _revoke(ManagedFileShare share) async {
    if (!_authorized || share.status != 'active') return;
    if (!await _confirm(
      share.emailShare ? 'Toegang intrekken' : 'Deellink intrekken?',
      'Ontvangers kunnen daarna geen bestanden meer ophalen. Reeds gedownloade kopieën blijven bestaan.',
    )) {
      return;
    }
    if (!mounted || _invalidated) return;
    await _run(() async {
      await _call(
        (api, token) => api.revokeFileShare(
          accessToken: token,
          organizationId: widget.organizationId,
          shareId: share.id,
        ),
      );
      if (!mounted || _invalidated) return;
      setState(() {
        _link = _receipt = null;
        _shares = [
          for (final s in _shares)
            if (s.id != share.id) s,
        ];
      });
    });
  }

  String _status(String value) => context.l10n.d(switch (value) {
    'active' => 'Actief',
    'expired' => 'Verlopen',
    'revoked' => 'Ingetrokken',
    _ => 'Onbekend',
  });

  Future<void> _copy() async {
    final link = _link;
    if (link == null) return;
    try {
      await Clipboard.setData(ClipboardData(text: link));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.d('Deellink gekopieerd.'))),
        );
      }
    } catch (error) {
      logWarning('OciServe: klembordactie mislukt (${error.runtimeType})');
      if (mounted) {
        setState(
          () => _error = context.l10n.d(
            'Kopiëren is mislukt. Selecteer en kopieer de link handmatig.',
          ),
        );
      }
    }
  }

  String _description(ManagedFileShare share) {
    final l10n = context.l10n;
    final reference = _reference(share);
    final access = share.emailShare
        ? '${l10n.d('E-mail')} · ${l10n.d(share.canWrite ? 'Kan bewerken' : 'Alleen-lezen')}'
        : l10n.d(
            share.passwordProtected ? 'Met wachtwoord' : 'Zonder wachtwoord',
          );
    return '$access · $reference\n${_status(share.status)} · ${l10n.d('Geldig tot')} ${_localExpiry(context, share.expiresAt)}';
  }

  Widget _item(ManagedFileShare share) {
    final l10n = context.l10n;
    final description = _description(share);
    final snapshot = l10n
        .d('Momentopname: {items} onderdelen, {bytes} bytes')
        .replaceAll('{items}', '${share.snapshotItems}')
        .replaceAll('{bytes}', '${share.snapshotBytes}');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: _receipt == share.id
          ? Icon(Icons.check_circle_outline, semanticLabel: l10n.d('Gelukt'))
          : null,
      title: Text(
        share.targetName.isEmpty
            ? '${l10n.d('Vastgelegde versie')} ${share.rootId}'
            : share.targetName,
      ),
      subtitle: Text('$description\n$snapshot'),
      trailing: share.status == 'active'
          ? PopupMenuButton<String>(
              enabled: !_busy && _authorized,
              tooltip: l10n.d(
                share.emailShare ? 'Aanpassen' : 'Deellink beheren',
              ),
              onSelected: (action) {
                if (!_authorized) return;
                switch (action) {
                  case 'edit':
                    _update(share);
                  case 'rotate':
                    _update(share, rotate: true);
                  case 'read':
                    _update(share, readOnly: true);
                  case 'write':
                    _update(share, grantWrite: true);
                  case 'revoke':
                    _revoke(share);
                }
              },
              itemBuilder: (_) => [
                if (share.canShare)
                  PopupMenuItem(
                    value: 'edit',
                    child: Text(
                      l10n.d(
                        share.emailShare ? 'Einddatum en tijd' : 'Aanpassen',
                      ),
                    ),
                  ),
                if (share.canShare && share.emailShare && share.canWrite)
                  PopupMenuItem(
                    value: 'read',
                    child: Text(l10n.d('Alleen lezen instellen')),
                  ),
                if (_canGrantWrite(share))
                  PopupMenuItem(
                    value: 'write',
                    child: Text(l10n.d('Bewerken toestaan')),
                  ),
                if (share.canShare && !share.emailShare)
                  PopupMenuItem(
                    value: 'rotate',
                    child: Text(l10n.d('Nieuwe link uitgeven')),
                  ),
                PopupMenuItem(
                  value: 'revoke',
                  child: Text(l10n.d('Intrekken')),
                ),
              ],
            )
          : null,
    );
  }

  Widget _createButtons(CatalogEntry target) {
    final l10n = context.l10n;
    final enabled = !_busy && !_uncertainCreate;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(target.name, style: Theme.of(context).textTheme.titleMedium),
        Text(
          l10n.d(
            'De server deelt de gepubliceerde versie. Lokale wijzigingen worden niet geüpload.',
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: enabled ? () => _create(email: true) : null,
              icon: const Icon(Icons.mail_outline),
              label: Text(l10n.d('Delen via e-mailcode')),
            ),
            OutlinedButton.icon(
              onPressed: enabled ? () => _create(email: false) : null,
              icon: const Icon(Icons.link),
              label: Text(l10n.d('Deellink maken')),
            ),
          ],
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  void _invalidate() {
    ++_epoch;
    _scope.cancel();
    setState(() {
      _invalidated = true;
      _link = _receipt = _cursor = null;
      _shares = [];
      _busy = _uncertainCreate = false;
      _error = context.l10n.d('De sessie is gewijzigd. Open de bron opnieuw.');
    });
    // Ook invoer en datumkiezers boven dit venster horen bij de oude sessie.
    final dialog = ModalRoute.of(context);
    if (dialog != null && dialog.isActive && !dialog.isCurrent) {
      Navigator.of(context).popUntil((route) => route == dialog);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(ociServeProvider, (old, next) {
      if (!_invalidated &&
          old != null &&
          (old.settings != next.settings ||
              old.account?.id != next.account?.id ||
              old.status != next.status ||
              !_hasAccess(next))) {
        _invalidate();
      }
    });
    final l10n = context.l10n;
    final state = ref.watch(ociServeProvider);
    final org = state.memberships
        .where((m) => m.organizationId == widget.organizationId)
        .firstOrNull;
    return AlertDialog(
      title: Text('${l10n.d('OciServe-bestanden')} · ${l10n.d('Delen')}'),
      content: SizedBox(
        width: 650,
        height: 440,
        child: ListView(
          children: [
            if (_busy) const LinearProgressIndicator(),
            if (_error != null)
              Semantics(liveRegion: true, child: CopyableMessage(_error!)),
            if (!_invalidated && !_authorized)
              CopyableMessage(
                l10n.d('U hebt geen toegang tot deze bestanden of deze actie.'),
              ),
            if (_authorized) ...[
              Text(org?.name ?? widget.organizationId),
              if (_canCreate) _createButtons(widget.target!),
              if (_uncertainCreate && !_uncertainEmail)
                Text(
                  l10n.d(
                    'Vernieuw de lijst als het resultaat onzeker is. Geef vanuit de bestaande share een nieuwe link uit; maak geen tweede share.',
                  ),
                ),
              if (_link case final link?) ...[
                SelectableText(link),
                TextButton.icon(
                  onPressed: _copy,
                  icon: const Icon(Icons.copy),
                  label: Text(l10n.d('Deellink kopiëren')),
                ),
              ],
              if (_receipt != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    l10n.d(
                      'Laat de ontvanger op OciServe kiezen voor ‘E-mailadres en code’.',
                    ),
                  ),
                ),
              for (final share in _shares) _item(share),
              if (_cursor?.isNotEmpty == true)
                TextButton(
                  onPressed: _busy ? null : () => _load(more: true),
                  child: Text(l10n.d('Volgende pagina')),
                ),
            ],
          ],
        ),
      ),
      actions: [
        if (state.errorCode == 'web_step_up_required')
          OciServePasskeysButton(enabled: !_busy),
        TextButton(
          onPressed: _busy || !_authorized ? null : _load,
          child: Text(l10n.d('Vernieuwen')),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.d('Sluiten')),
        ),
      ],
    );
  }
}

String _reference(ManagedFileShare share) {
  final id = share.id;
  return '#${id.length > 8 ? id.substring(id.length - 8) : id}';
}

String _localExpiry(BuildContext context, DateTime instant) {
  final date = instant.toLocal();
  final material = MaterialLocalizations.of(context);
  return '${material.formatCompactDate(date)} ${TimeOfDay.fromDateTime(date).format(context)} (${date.timeZoneName})';
}

class _ShareInput {
  _ShareInput(
    this.expiry,
    this.password,
    this.clearPassword,
    this.recipient,
    this.canWrite,
  );
  final DateTime expiry;
  String? password, recipient;
  final bool clearPassword, canWrite;
  void clear() => password = recipient = null;
}

class _ShareOptions extends StatefulWidget {
  const _ShareOptions({this.target, this.share, required this.email});
  final CatalogEntry? target;
  final ManagedFileShare? share;
  final bool email;
  static Future<_ShareInput?> show(
    BuildContext context, {
    CatalogEntry? target,
    ManagedFileShare? share,
    required bool email,
  }) => showDialog<_ShareInput>(
    context: context,
    builder: (_) => _ShareOptions(target: target, share: share, email: email),
  );
  @override
  State<_ShareOptions> createState() => _ShareOptionsState();
}

class _ShareOptionsState extends State<_ShareOptions> {
  final _password = TextEditingController();
  final _recipient = TextEditingController();
  late DateTime _expiry = widget.share?.expiresAt.toLocal() ?? _defaultExpiry();
  bool _clear = false, _write = false, _validTime = true;
  String? _error;

  bool get _allowEdit =>
      widget.email &&
      widget.share == null &&
      widget.target?.canWrite == true &&
      widget.target?.canShare == true;

  DateTime _defaultExpiry() {
    final next = DateTime.now().add(const Duration(days: 7));
    return next.subtract(
      Duration(
        seconds: next.second,
        milliseconds: next.millisecond,
        microseconds: next.microsecond,
      ),
    );
  }

  @override
  void dispose() {
    _password.dispose();
    _recipient.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final last = now.add(const Duration(days: 90));
    final date = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: last,
      initialDate: _expiry.isAfter(last)
          ? last
          : _expiry.isBefore(now)
          ? now
          : _expiry,
    );
    if (!mounted || date == null) return;
    _combine(date, TimeOfDay.fromDateTime(_expiry));
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_expiry),
    );
    if (!mounted || time == null) return;
    _combine(_expiry, time);
  }

  void _combine(DateTime date, TimeOfDay time) {
    // De parser weigert een lokale tijd die door de zomertijd niet bestaat.
    final wall = DateTime.utc(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    try {
      final result = parseShareExpiryInput(
        wall.toIso8601String().substring(0, 16),
      );
      setState(() {
        _expiry = result;
        _validTime = true;
        _error = null;
      });
    } on FormatException {
      _validTime = false;
      setState(
        () => _error = context.l10n.d(
          'Deze lokale tijd bestaat niet door de overgang naar zomertijd. Kies een andere tijd.',
        ),
      );
    }
  }

  void _submit() {
    String? recipient;
    if (widget.email && widget.share == null) {
      try {
        recipient = validateShareRecipient(_recipient.text);
      } on FormatException {
        setState(
          () => _error = context.l10n.d('Dit is geen geldig e-mailadres.'),
        );
        return;
      }
    }
    try {
      validateShareExpiry(_expiry, DateTime.now());
      if (!widget.email) validateSharePassword(_password.text);
      final result = _ShareInput(
        _expiry.toUtc(),
        widget.email || _password.text.isEmpty ? null : _password.text,
        !widget.email && _clear,
        recipient,
        _allowEdit && _write,
      );
      _password.clear();
      _recipient.clear();
      Navigator.pop(context, result);
    } on FormatException {
      setState(
        () => _error = context.l10n.d(
          widget.email
              ? 'Kies een tijdstip in de komende 90 dagen.'
              : 'Kies een tijdstip binnen 90 dagen en een wachtwoord van 8 tot 256 bytes, of laat het wachtwoord leeg.',
        ),
      );
    }
  }

  Widget _expiryFields() {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.d('Einddatum en tijd'),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text(
                MaterialLocalizations.of(context).formatCompactDate(_expiry),
              ),
            ),
            OutlinedButton.icon(
              onPressed: _pickTime,
              icon: const Icon(Icons.access_time),
              label: Text(TimeOfDay.fromDateTime(_expiry).format(context)),
            ),
          ],
        ),
        Text('${l10n.d('Lokale tijdzone')} · ${_expiry.timeZoneName}'),
        Text(l10n.d('Kies een tijdstip in de komende 90 dagen.')),
      ],
    );
  }

  Widget _emailFields() {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.d(
            'De ontvanger kan met een e-mailcode de opgeslagen versie bekijken en downloaden.',
          ),
        ),
        TextField(
          controller: _recipient,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: l10n.d('E-mailadres ontvanger'),
          ),
        ),
        if (_allowEdit)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _write,
            title: Text(l10n.d('Bewerken toestaan')),
            subtitle: Text(
              l10n.d(
                'De ontvanger kan de originele bestanden wijzigen en ziet updates. Dit geldt ook voor bestaande bestanden in submappen.',
              ),
            ),
            onChanged: (v) => setState(() => _write = v ?? false),
          )
        else
          Text(l10n.d('Alleen-lezen')),
      ],
    );
  }

  Widget _linkFields() {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.target?.directory == true)
          Text(
            l10n.d(
              'De server legt deze map en maximaal 2.000 items vast als alleen-lezen snapshot. Latere wijzigingen vallen buiten deze link.',
            ),
          ),
        Text(
          l10n.d(
            widget.share == null
                ? 'Links zijn alleen bij aanmaak of rotatie zichtbaar. Aanpassen verbreekt bestaande ontgrendelingen.'
                : 'Aanpassen maakt bestaande ontgrendelingen ongeldig. Ontvangers moeten de link opnieuw openen.',
          ),
        ),
        TextField(
          controller: _password,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          enabled: !_clear,
          decoration: InputDecoration(
            labelText: l10n.d(
              widget.share == null
                  ? 'Optioneel wachtwoord'
                  : 'Nieuw wachtwoord (leeg = ongewijzigd)',
            ),
          ),
        ),
        if (widget.share?.passwordProtected == true)
          CheckboxListTile(
            value: _clear,
            title: Text(l10n.d('Wachtwoord verwijderen')),
            onChanged: (v) => setState(() {
              _clear = v ?? false;
              if (_clear) _password.clear();
            }),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final share = widget.share;
    return AlertDialog(
      scrollable: true,
      title: Text(
        l10n.d(
          widget.email
              ? 'Delen via e-mailcode'
              : share == null
              ? 'Deellink maken'
              : 'Deellink aanpassen',
        ),
      ),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.target case final target?) Text(target.name),
            if (share != null)
              Text('${share.targetName} · ${_reference(share)}'),
            if (!widget.email)
              _linkFields()
            else if (share == null)
              _emailFields()
            else
              Text(l10n.d(share.canWrite ? 'Kan bewerken' : 'Alleen-lezen')),
            const SizedBox(height: 16),
            _expiryFields(),
            if (_error != null)
              Semantics(liveRegion: true, child: CopyableMessage(_error!)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.d('Annuleren')),
        ),
        FilledButton(
          onPressed: _validTime ? _submit : null,
          child: Text(l10n.d('Bevestigen')),
        ),
      ],
    );
  }
}
