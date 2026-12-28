import importlib.machinery
import importlib.util
from collections import defaultdict
from pathlib import Path
import sys
import threading
import types
import unittest
from unittest.mock import patch


ROOT = Path(__file__).resolve().parents[2]
SDK = ROOT / "submodules" / "AfterGramPython" / "SDK"
PLUGIN = ROOT / "examples" / "plugins" / "aftergram_guide.plugin"


class Dialog:
    last = None

    def __init__(self, _):
        self.title = self.message = ""
        self.items = ()
        self.answer = self.positive = None

    def set_title(self, title):
        self.title = title
        return self

    def set_message(self, message):
        self.message = message
        return self

    def set_items(self, items, callback):
        self.items, self.answer = items, callback
        return self

    def set_positive_button(self, _, callback):
        self.positive = callback
        return self

    def set_negative_button(self, _):
        return self

    def show(self):
        Dialog.last = self
        return self


class GuideTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.host = types.SimpleNamespace(
            state_lock=threading.RLock(),
            settings=defaultdict(dict),
            save_settings=lambda: None,
        )
        host_module = types.ModuleType("aftergram_host")
        host_module.current = lambda: {"host": cls.host, "plugin": "aftergram_guide"}
        ui = types.ModuleType("ui")
        ui.__path__ = [str(SDK / "ui")]
        alert = types.ModuleType("ui.alert")
        alert.AlertDialogBuilder = Dialog
        cls.notices = []
        bulletin = types.ModuleType("ui.bulletin")
        bulletin.BulletinHelper = types.SimpleNamespace(
            show_info=cls.notices.append, show_success=cls.notices.append
        )
        client = types.ModuleType("client_utils")
        client.get_last_fragment = lambda: types.SimpleNamespace(
            getParentActivity=lambda: None
        )
        cls.modules = patch.dict(sys.modules, {
            "aftergram_host": host_module, "ui": ui, "ui.alert": alert,
            "ui.bulletin": bulletin, "client_utils": client,
        })
        cls.modules.start()
        sys.path.insert(0, str(SDK))
        loader = importlib.machinery.SourceFileLoader("guide_under_test", str(PLUGIN))
        spec = importlib.util.spec_from_loader(loader.name, loader)
        cls.module = importlib.util.module_from_spec(spec)
        loader.exec_module(cls.module)

    @classmethod
    def tearDownClass(cls):
        sys.path.remove(str(SDK))
        cls.modules.stop()

    def setUp(self):
        self.host.settings.clear()
        self.notices.clear()
        Dialog.last = None
        self.guide = self.module.AfterGramGuide()

    def test_lesson_navigation_and_progress(self):
        rows = self.guide.create_settings()
        links = [row for row in rows if row.create_sub_fragment]
        self.assertEqual(len(links), len(self.module.LESSONS))
        for row, lesson in zip(links, self.module.LESSONS):
            page = row.create_sub_fragment()
            self.assertEqual(page[0].text, lesson["title"])
        self.assertIn("0 из 4", rows[1].subtext)

    def test_quiz_saves_only_correct_answers(self):
        lesson = self.module.LESSONS[0]
        self.guide._quiz(lesson)
        Dialog.last.answer(Dialog.last, 0)
        self.assertFalse(self.guide._done(lesson))
        Dialog.last.answer(Dialog.last, lesson["correct"])
        self.assertTrue(self.guide._done(lesson))
        reopened = self.module.AfterGramGuide()
        self.assertTrue(reopened._done(lesson))
        self.assertIn("1 из 4", reopened.create_settings()[1].subtext)

    def test_reset_requires_confirmation(self):
        lesson = self.module.LESSONS[0]
        self.guide.set_setting("completed_" + lesson["id"], True)
        self.guide._confirm_reset(None)
        self.assertTrue(self.guide._done(lesson))
        Dialog.last.positive(Dialog.last, -1)
        self.assertFalse(self.guide._done(lesson))

    def test_all_quiz_answers_are_valid(self):
        for lesson in self.module.LESSONS:
            self.assertGreaterEqual(lesson["correct"], 0)
            self.assertLess(lesson["correct"], len(lesson["answers"]))
            self.guide._quiz(lesson)
            Dialog.last.answer(Dialog.last, lesson["correct"])
            self.assertTrue(self.guide._done(lesson))


if __name__ == "__main__":
    unittest.main()
