"""Controleer de installatierechten bij een ruime umask op de Linux-runner."""
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]


@unittest.skipUnless(sys.platform == 'linux', 'Linux packaging requires GNU install')
class LinuxInstallModesTest(unittest.TestCase):
    def test_installed_modes_and_symlinks(self):
        with tempfile.TemporaryDirectory() as tmp:
            subprocess.run(['bash', '-euc', '''
                umask 000
                source packaging/aur/PKGBUILD
                source <(sed -n '/^stage_fhs() {/,/^}/p' scripts/package_linux.sh)
                srcdir=$1
                pkgdir=$1/aur
                APP_ID=com.dewinter.ocideck
                DESKTOP=packaging/linux/$APP_ID.desktop
                BUNDLE_DIR=$1/ocideck-$pkgver
                ICON_SRC=$BUNDLE_DIR/data/icons/app_icon.png
                mkdir -p "$BUNDLE_DIR/data/icons"
                touch "$ICON_SRC" "$BUNDLE_DIR/ocideck" "$BUNDLE_DIR/helper" "$1/outside"
                chmod 0777 "$BUNDLE_DIR/ocideck"
                chmod 0700 "$BUNDLE_DIR/helper"
                ln -s "$1/outside" "$BUNDLE_DIR/link"
                stage_fhs "$1/fhs"
                package
            ''', 'test', tmp], cwd=ROOT, check=True)
            outside = Path(tmp) / 'outside'
            self.assertEqual(stat.S_IMODE(outside.stat().st_mode), 0o666)
            for package in ('fhs', 'aur'):
                root = Path(tmp) / package / 'usr'
                self.assertEqual((root / 'lib/ocideck/link').readlink(), outside)
                self.assertTrue((root / 'lib/ocideck/helper').is_file())
                for path in root.rglob('*'):
                    if path.is_symlink():
                        continue
                    executable = path.name in ('ocideck', 'helper')
                    expected = 0o755 if path.is_dir() or executable else 0o644
                    self.assertEqual(stat.S_IMODE(path.stat().st_mode), expected, path)


@unittest.skipUnless(sys.platform == 'linux' and shutil.which('dpkg-statoverride')
                     and os.geteuid() == 0, 'Debian packaging container as root')
class DebianUpgradeModesTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.base = self.root / 'ocideck'
        # Redirect only the test copy. Production takes no path from its caller.
        source = (ROOT / 'packaging/linux/preinst').read_text()
        self.assertIn('base=/usr/lib/ocideck\n', source)
        self.script = source.replace('base=/usr/lib/ocideck\n', 'base=$DPKG_ADMINDIR/ocideck\n')

    def preinst(self, action='upgrade', *, refused=False):
        result = subprocess.run(['sh', '-c', self.script, 'preinst', action, '0.7.32'],
                                env={'DPKG_ADMINDIR': str(self.root)}, capture_output=True)
        self.assertEqual(result.returncode, int(refused), result.stderr)

    def test_only_known_directories_tightened_before_unpack(self):
        self.preinst()
        self.assertFalse(self.base.exists())
        paths = [self.base / name for name in
                 ('.', 'data', 'data/icons', 'share', 'share/doc', 'share/doc/ocideck')]
        for path in paths:
            path.mkdir()
            path.chmod(0o777)
        other = self.base / 'other'
        other.mkdir()
        other.chmod(0o777)
        self.preinst('install')
        self.assertEqual(stat.S_IMODE(self.base.stat().st_mode), 0o777)
        self.preinst()
        for path in paths:
            self.assertEqual(stat.S_IMODE(path.stat().st_mode), 0o755, path)
        self.assertEqual(stat.S_IMODE(other.stat().st_mode), 0o777)
        self.base.chmod(0o700)
        self.preinst()
        self.assertEqual(stat.S_IMODE(self.base.stat().st_mode), 0o700)

    def test_refuses_symlinks_non_directories_and_foreign_owners(self):
        self.base.mkdir()
        data = self.base / 'data'
        outside = self.root / 'outside'
        data.symlink_to(outside)
        self.preinst(refused=True)
        outside.mkdir()
        outside.chmod(0o777)
        self.preinst(refused=True)
        self.assertEqual(stat.S_IMODE(outside.stat().st_mode), 0o777)
        data.unlink()
        data.touch()
        self.preinst(refused=True)
        data.unlink()
        data.mkdir()
        os.chown(data, 65534, 65534)
        self.preinst(refused=True)

    def test_respects_secure_overrides_and_refuses_unsafe_ones(self):
        self.base.mkdir()
        overrides = self.root / 'statoverride'
        overrides.write_text(f'root root 750 {self.base}\n')
        self.preinst()
        overrides.write_text(f'root root 777 {self.base}\n')
        self.preinst(refused=True)
