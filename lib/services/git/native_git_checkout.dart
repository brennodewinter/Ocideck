part of 'native_git_mirror_io.dart';

extension _NativeGitCheckout on _NativeGitMirror {
  Future<void> _ensureClone() async {
    if (_cloned) return _verifyExistingOrigin();
    await _worktree.parent.create(recursive: true);
    final staging = await _worktree.parent.createTemp('.ocideck-clone-');
    try {
      await _cloneIntoStaging(staging);
    } finally {
      await staging.delete(recursive: true);
    }
  }

  Future<void> _cloneIntoStaging(Directory staging) async {
    final checkout = Directory(p.join(staging.path, 'checkout'));
    await _git.run(
      [
        'clone',
        '--no-checkout',
        '--filter=blob:none',
        '--branch',
        _branch,
        '--origin',
        'origin',
      ],
      operands: [_cloneUrl, checkout.path],
      workingDirectory: staging.path,
      config: await _networkConfig(),
      timeout: const Duration(minutes: 5),
      allowedProtocol: Uri.parse(_config.baseUrl.trim()).scheme.toLowerCase(),
    );
    final mirror = _NativeGitMirror(
      git: _git,
      config: _config,
      token: _token,
      worktree: checkout,
    );
    await mirror._checkDeckTree('HEAD');
    await mirror._run(const [
      'restore',
      '--source=HEAD',
      '--staged',
      '--worktree',
      '--',
      '.',
    ], lazyNetwork: true);
    // Only an empty destination may be replaced. Preserve pending drafts.
    if (await _worktree.exists()) await _worktree.delete();
    await checkout.rename(_worktree.path);
  }

  Future<List<String>> _deckNames(String ref) async {
    final GitResult root;
    try {
      root = await _run(
        const ['rev-parse', '--verify', '--quiet'],
        operands: ['$ref:${GitRepoLayout.decksRoot}'],
      );
    } on GitCliException catch (error) {
      if (error.exitCode == 1) return const [];
      rethrow;
    }
    final tree = await _run(
      const ['ls-tree', '-z'],
      operands: [root.stdout.trim()],
    );
    return [
      for (final entry in tree.stdout.split('\u0000'))
        if (entry.startsWith('040000 tree ') && entry.contains('\t'))
          entry.substring(entry.indexOf('\t') + 1),
    ];
  }

  Future<void> _checkDeckTree(
    String ref, {
    List<String> additionalNames = const [],
  }) async {
    final names = [...await _deckNames(ref), ...additionalNames];
    for (final name in names) {
      if (GitRepoLayout.isWindowsDeviceDeckName(name)) {
        throw GitForgeException(
          GitForgeError.malformed,
          'Gereserveerde Windows-decknaam: $name. Hernoem de map in Git.',
        );
      }
    }
    final collision = GitRepoLayout.deckNameCollision(
      names.where(GitRepoLayout.isValidDeckName),
    );
    if (collision case (final first, final second)) {
      throw GitForgeException(
        GitForgeError.malformed,
        'Deckmappen $first en $second verschillen alleen in hoofdletters. '
        'Hernoem een van beide mappen in Git.',
      );
    }
  }

  /// Zorg dat de werkboom op [branch] staat: check hem uit als hij al bestaat
  /// (lokaal of op origin), maak hem anders af van [start]. De clone blíjft op de
  /// werkbranch achter — daar wordt verder aan gewerkt tot de ronde uitkomt.
  ///
  /// Aanmaken en uitchecken zijn twee stappen (`git branch` dan `git switch`),
  /// niet `checkout -b`: de gehardde runner schuift de branchnaam als operand
  /// achter `--end-of-options`, en `-b` eist zijn naam er juist pal naast.
  ///
  /// `switch` en niet `checkout`: checkout op git ≤ 2.43 (Ubuntu 24.04 LTS)
  /// kent `--end-of-options` niet en leest hem als pathspec — "pathspec did
  /// not match any file(s)". `switch` neemt alleen een branch en verstaat de
  /// markering wel; de CI-poort draait op 2.43 en bewaakt dit.
  Future<void> _ensureOnWorkBranch(String branch, String start) async {
    if (await _currentBranch() == branch) return;
    if (!await _refExists(branch)) {
      final from = await _refExists('origin/$branch')
          ? 'origin/$branch'
          : start;
      await _checkDeckTree(from);
      await _run(['branch'], operands: [branch, from]);
    }
    await _checkDeckTree(branch);
    await _run(['switch'], operands: [branch], lazyNetwork: true);
  }
}
