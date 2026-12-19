"""Protect the reserved Linux build without moving ordinary PRs or consumers."""
from pathlib import Path
import unittest


class BuildRunnerTest(unittest.TestCase):
    def test_build_only_on_own_opt_in_pr_or_frozen_dispatch(self):
        workflows = Path(__file__).resolve().parents[1] / '.forgejo/workflows'
        workflow = (workflows / 'linux-start-smoke.yml').read_text()
        self.assertIn('options: [docker, ocideck-build]\n        default: docker', workflow)
        own = "github.repository == 'LibreKAT/Ocideck'"
        pr = ("github.event_name == 'pull_request' && github.event.pull_request.head.repo.full_name == github.repository"
              " && startsWith(github.event.pull_request.head.ref, 'codex/release-bouw-')")
        frozen = ("github.event_name == 'workflow_dispatch' && startsWith(github.ref, 'refs/heads/codex/release-candidate-v')"
                  " && endsWith(github.ref, format('-{0}', github.sha)) && inputs.build_runner == 'ocideck-build'")
        selector = own + ' && ((' + pr + ') || (' + frozen + ")) && 'ocideck-build' || 'docker'"
        build, sessions = workflow.split('\n  desktop-session:\n')
        self.assertIn('runs-on: ${{ ' + selector + ' }}', build)
        frozen_pool = frozen.split(' && inputs.build_runner')[0]
        pool = (own + ' && ((' + pr + ') || (' + frozen_pool +
                ")) && (vars.OCIDECK_RELEASE_POOL == 'fifth' || vars.OCIDECK_RELEASE_POOL == 'enabled') && 'ocideck-release-pool' || 'docker'")
        for consumer in (sessions, (workflows / 'web-gate.yml').read_text()):
            self.assertIn('runs-on: ${{ ' + pool + ' }}', consumer)
        self.assertNotIn('ocideck-build', sessions)
        self.assertNotIn('ocideck-build', (workflows / 'release-channel.yml').read_text())
        self.assertIn('persist-credentials: false', build)
