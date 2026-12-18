import 'package:material_ui/material_ui.dart';

import '../../../utils/error_snackbar.dart';
import '../../../l10n/app_localizations.dart';
import '../../../services/git/git_forge.dart';
import '../../git_connection_feedback.dart';

final class GitRepositoryPicker extends StatefulWidget {
  const GitRepositoryPicker({super.key, required this.forge});

  final GitForgeAccount forge;

  @override
  State<GitRepositoryPicker> createState() => _GitRepositoryPickerState();
}

class _GitRepositoryPickerState extends State<GitRepositoryPicker> {
  final _repositories = <String, GitRepositoryChoice>{};
  var _page = 1;
  var _busy = false;
  var _hasNext = true;
  String? _account;
  String _query = '';
  GitForgeError? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final account = _account ?? await widget.forge.authenticate();
      if (!mounted) return;
      setState(() => _account = account);
      final result = await widget.forge.listRepositories(_page);
      if (!mounted) return;
      setState(() {
        _page++;
        _hasNext =
            result.hasNext &&
            result.repositories.any(
              (repo) => !_repositories.containsKey(repo.slug),
            );
        for (final repo in result.repositories) {
          _repositories[repo.slug] = repo;
        }
      });
    } on GitForgeException catch (error) {
      if (mounted) setState(() => _error = error.kind);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final error = _error;
    final account = _account;
    final entries = _repositories.values
        .where((repo) => repo.slug.toLowerCase().contains(_query))
        .toList();
    return AlertDialog(
      title: Text(l10n.d('Repository kiezen…')),
      content: SizedBox(
        width: 520,
        height: 360,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (account != null) Text('${l10n.d('Aanmelden')} · $account'),
            TextField(
              decoration: InputDecoration(labelText: l10n.d('Zoeken')),
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
            ),
            Expanded(
              child: entries.isEmpty && !_busy && error == null
                  ? Center(child: Text(l10n.d('Geen resultaten')))
                  : ListView.builder(
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final repo = entries[index];
                        return ListTile(
                          title: Text(repo.slug),
                          subtitle: repo.defaultBranch == null
                              ? null
                              : Text(repo.defaultBranch!),
                          onTap: () => Navigator.pop(context, repo),
                        );
                      },
                    ),
            ),
            if (_busy) const LinearProgressIndicator(),
            if (error != null)
              CopyableMessage(
                gitConnectionFailure(l10n, error),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        if (error != null)
          TextButton(
            onPressed: _busy ? null : _load,
            child: Text(l10n.d('Opnieuw proberen')),
          )
        else if (_hasNext && !_busy)
          TextButton(onPressed: _load, child: Text(l10n.d('Meer laden'))),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.d('Annuleren')),
        ),
      ],
    );
  }
}
