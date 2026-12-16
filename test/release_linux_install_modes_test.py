"""Controleer de installatierechten bij een ruime umask op de Linux-runner."""
from pathlib import Path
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
