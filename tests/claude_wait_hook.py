#!/usr/bin/env python3
"""Runs the foreground-wait hook as the harness does: JSON in, a decision or nothing out."""

import json
import pathlib
import subprocess
import unittest

HOOK = pathlib.Path(__file__).parent.parent / "home/.local/bin/claude-wait-hook"


def denied(command, agent_id=None, **tool_input):
    event = {"tool_name": "Bash", "tool_input": {"command": command, **tool_input}}
    if agent_id:
        event["agent_id"] = agent_id
    out = subprocess.run([HOOK], input=json.dumps(event), capture_output=True, text=True, check=True).stdout
    return bool(out) and json.loads(out)["hookSpecificOutput"]["permissionDecision"] == "deny"


class WaitHook(unittest.TestCase):
    def test_denies_waits(self):
        for command in [
            "until grep -q done /tmp/x.log; do sleep 5; done",
            "while pgrep -f 'cargo test' >/dev/null; do sleep 10; done; tail /tmp/x.log",
            "for i in $(seq 1 60); do curl -sf localhost:1 && break; sleep 2; done",
            "for i in {1..40}; do\n  gh pr checks 1\n  sleep 30\ndone",
            "sleep 300; tail -5 /tmp/x.log",
            "cd /tmp && sleep 2m && ls",
            "for i in $(seq 1 12); do grep -q done log && break; /bin/sleep 20; done",
            "gh pr checks 12 --watch",
            "gh run watch 123 --exit-status",
        ]:
            with self.subTest(command):
                self.assertTrue(denied(command))

    def test_allows_short_or_harmless(self):
        for command in [
            "sleep 5; curl localhost:8080",
            "for i in $(seq 1 10); do curl -sf localhost:1 && break; sleep 1; done",
            "for f in a b c; do echo $f; sleep 1; done",
            "for pr in $PRS; do gh pr view $pr; sleep 2; done",
            "cat ids | while read -r id; do curl -s localhost/$id; sleep 1; done",
            "while read -r line; do echo \"$line\"; done < file",
            "(while true; do sleep 60; done) &",
            "sleep 600 &\necho started",
            "cat > watch.sh <<'EOF'\nuntil false; do sleep 5; done\nEOF\nchmod +x watch.sh",
            "git commit -m 'stop the until loop; sleep 300'",
            "echo ok  # sleep 900",
            "timeout 45 sh -c 'until nc -z localhost 1; do sleep 1; done'",
            "ssh host 'sleep 900'",
        ]:
            with self.subTest(command):
                self.assertFalse(denied(command))

    def test_allows_background_subagents_and_short_tool_timeouts(self):
        loop = "until false; do sleep 5; done"
        self.assertFalse(denied(loop, run_in_background=True))
        self.assertFalse(denied(loop, agent_id="a1"))
        self.assertFalse(denied(loop, timeout=30_000))
        self.assertTrue(denied(loop, timeout=600_000))

    def test_bad_input_is_allowed(self):
        done = subprocess.run([HOOK], input="not json", capture_output=True, text=True)
        self.assertEqual((done.returncode, done.stdout), (0, ""))


if __name__ == "__main__":
    unittest.main()
