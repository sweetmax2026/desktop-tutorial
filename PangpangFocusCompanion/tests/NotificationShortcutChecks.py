"""Exercise the shipped workflow logic without changing any macOS settings."""
import importlib.util
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location("helper_template", Path(__file__).parents[1] / "scripts/make-notification-shortcut.py")
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


def run(command, current, selected="Pang 专注"):
    workflow = module.build()
    values, stack, mutations = {}, [], []

    def resolve(token):
        v = token["Value"]
        result = command if v["Type"] == "ExtensionInput" else values.get(v["OutputUUID"])
        if v.get("Aggrandizements"):
            assert v["Aggrandizements"][0]["PropertyName"] == "Name"
        return result

    for action in workflow["WFWorkflowActions"]:
        kind = action["WFWorkflowActionIdentifier"].removeprefix("is.workflow.actions.")
        p = action["WFWorkflowActionParameters"]
        if kind == "conditional":
            if p["WFControlFlowMode"] == 2:
                stack.pop()
            else:
                c = p["WFConditions"]["Value"]["WFActionParameterFilterTemplates"][0]
                value = resolve(c["WFInput"]["Variable"])
                condition = (value == c.get("WFConditionalActionString")) if c["WFCondition"] == 4 else not value
                stack.append(condition and all(stack))
            continue
        if not all(stack):
            continue
        if kind == "dnd.getfocus":
            values[p["UUID"]] = current
        elif kind == "dnd.set":
            current = selected if p["Enabled"] else None
            mutations.append(current)
        elif kind == "output":
            return p["WFOutput"], current, mutations
        else:
            raise AssertionError("Unexpected shortcut action: " + kind)
    raise AssertionError("No terminal output")


class ShortcutTests(unittest.TestCase):
    def test_check_is_read_only(self):
        self.assertEqual(run("check", "工作"), ("PANG_READY", "工作", []))

    def test_start_and_end(self):
        self.assertEqual(run("start", None), ("PANG_STARTED", "Pang 专注", ["Pang 专注"]))
        self.assertEqual(run("end", "Pang 专注"), ("PANG_STOPPED", None, [None]))

    def test_existing_or_changed_mode_is_preserved(self):
        for mode in ["工作", "睡眠", "Pang 专注"]:
            self.assertEqual(run("start", mode), ("PANG_SKIPPED", mode, []))
        self.assertEqual(run("end", "工作"), ("PANG_SKIPPED", "工作", []))
        self.assertEqual(run("end", None), ("PANG_SKIPPED", None, []))

    def test_invalid_input_and_wrong_import_choice_cannot_pass_setup(self):
        self.assertEqual(run("unexpected", "工作"), ("PANG_INVALID_INPUT", "工作", []))
        self.assertEqual(run("start", None, selected="工作")[0], "PANG_WRONG_MODE")

    def test_one_import_question_and_no_unrelated_capabilities(self):
        d = module.build()
        self.assertEqual(len(d["WFWorkflowImportQuestions"]), 1)
        question = d["WFWorkflowImportQuestions"][0]
        self.assertEqual(question["ParameterKey"], "FocusModes")
        self.assertEqual(d["WFWorkflowActions"][question["ActionIndex"]]["WFWorkflowActionIdentifier"], "is.workflow.actions.dnd.set")
        self.assertEqual({a["WFWorkflowActionIdentifier"] for a in d["WFWorkflowActions"]}, {
            "is.workflow.actions.conditional", "is.workflow.actions.output",
            "is.workflow.actions.dnd.getfocus", "is.workflow.actions.dnd.set"})


if __name__ == "__main__":
    unittest.main()
