#!/usr/bin/env python3
"""Unit tests for task_manager.py ID deduplication, normalization, and self-healing."""

import io
import json
import os
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parent.parent
SERVICES_DIR = REPO_ROOT / "Asura-shell" / "Shell" / "quickshell" / "Services"
sys.path.insert(0, str(SERVICES_DIR))

import task_manager


class TaskManagerTestCase(unittest.TestCase):
    def test_deduplicate_task_ids_preserves_both_tasks_and_normalizes_state(self) -> None:
        tasks = [
            {
                "id": 1794685906658,
                "text": "Sombra projetada na barra (toggle)",
                "done": False,
                "column": "todo",
                "subtasks": [],
            },
            {
                "id": 1794685906658,
                "text": "Atividade de arquitetura",
                "done": True,
                "column": "done",
                "subtasks": [],
            },
            {
                "id": 999,
                "text": "Inconsistent done/column",
                "done": False,
                "column": "done",
                "subtasks": [],
            },
        ]

        deduped, changed = task_manager.deduplicate_task_ids(tasks)
        self.assertTrue(changed)
        self.assertEqual(len(deduped), 3)
        ids = [t["id"] for t in deduped]
        self.assertEqual(len(set(ids)), 3)
        self.assertEqual(deduped[0]["id"], 1794685906658)
        self.assertEqual(deduped[0]["column"], "todo")
        self.assertFalse(deduped[0]["done"])
        self.assertNotEqual(deduped[1]["id"], 1794685906658)
        self.assertEqual(deduped[1]["column"], "done")
        self.assertTrue(deduped[1]["done"])
        # column="done" forces done=True
        self.assertEqual(deduped[2]["column"], "done")
        self.assertTrue(deduped[2]["done"])

    def test_parse_markdown_deduplicates_repeated_id_comments(self) -> None:
        md = (
            "## 📋 To Do (1)\n"
            "- [ ] Task A <!-- id: 42 -->\n\n"
            "## ✅ Completed (2)\n"
            "- [x] Task B <!-- id: 42 -->\n"
            "- [x] Task C\n"
            "- [x] Task D\n"
        )
        existing = [
            {"id": 42, "text": "Task A", "done": False, "column": "todo", "subtasks": []},
        ]
        parsed = task_manager.parse_markdown(md, existing)
        self.assertEqual(len(parsed), 4)
        ids = [t["id"] for t in parsed]
        self.assertEqual(len(set(ids)), 4)
        self.assertEqual(parsed[0]["id"], 42)
        self.assertEqual(parsed[0]["column"], "todo")
        self.assertEqual(parsed[1]["column"], "done")
        self.assertNotEqual(parsed[1]["id"], 42)

    def test_cmd_load_self_heals_duplicate_ids_on_disk(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            cfg_dir = td
            tasks_json = os.path.join(cfg_dir, "tasks.json")
            todo_md = os.path.join(cfg_dir, "TODO.md")
            hash_file = os.path.join(cfg_dir, ".todo_md_hash")

            corrupted = [
                {"id": 1001, "text": "Todo item", "done": False, "column": "todo", "subtasks": []},
                {"id": 1001, "text": "Done item", "done": True, "column": "done", "subtasks": []},
            ]
            with open(tasks_json, "w", encoding="utf-8") as f:
                json.dump(corrupted, f)

            buf = io.StringIO()
            with mock.patch.object(task_manager, "CONFIG_DIR", cfg_dir), \
                 mock.patch.object(task_manager, "TASKS_JSON", tasks_json), \
                 mock.patch.object(task_manager, "TODO_MD", todo_md), \
                 mock.patch.object(task_manager, "HASH_FILE", hash_file), \
                 redirect_stdout(buf):
                task_manager.cmd_load()

            loaded = json.loads(buf.getvalue())
            self.assertEqual(len(loaded), 2)
            self.assertEqual(len({t["id"] for t in loaded}), 2)

            # Confirm repaired data was persisted atomically to tasks.json and TODO.md
            with open(tasks_json, "r", encoding="utf-8") as f:
                persisted = json.load(f)
            self.assertEqual(len({t["id"] for t in persisted}), 2)
            self.assertTrue(os.path.exists(todo_md))
            self.assertTrue(os.path.exists(hash_file))


if __name__ == "__main__":
    unittest.main()

