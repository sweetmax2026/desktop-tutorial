"""Build the local, auditable Shortcuts template. No user data or OS changes."""
import plistlib
import sys
import uuid
from pathlib import Path


def build():
    actions = []

    def action(name, **params):
        identifier = str(uuid.uuid4()).upper()
        params["UUID"] = identifier
        actions.append({"WFWorkflowActionIdentifier": "is.workflow.actions." + name,
                        "WFWorkflowActionParameters": params})
        return identifier

    def reference(identifier=None, name="Current Focus", shortcut_input=False, property_name=None):
        value = {"Type": "ExtensionInput"} if shortcut_input else {
            "Type": "ActionOutput", "OutputUUID": identifier, "OutputName": name}
        if property_name:
            value["Aggrandizements"] = [{"Type": "WFPropertyVariableAggrandizement",
                                         "PropertyName": property_name}]
        return {"Value": value, "WFSerializationType": "WFTextTokenAttachment"}

    def begin(variable, condition, text=None):
        group = str(uuid.uuid4()).upper()
        predicate = dict(WFCondition=condition, WFInput={"Type": "Variable", "Variable": variable})
        if text is not None:
            predicate["WFConditionalActionString"] = text
        params = dict(WFControlFlowMode=0, GroupingIdentifier=group,
                      WFConditions={"Value": {"WFActionParameterFilterPrefix": -1,
                                               "WFActionParameterFilterTemplates": [predicate]},
                                    "WFSerializationType": "WFContentPredicateTableTemplate"})
        action("conditional", **params)
        return group

    def close(group):
        action("conditional", WFControlFlowMode=2, GroupingIdentifier=group)

    def output(value):
        action("output", WFOutput=value, WFNoOutputSurfaceBehavior="Do Nothing")

    # Reading the installed version never changes Focus or requests private data.
    group = begin(reference(shortcut_input=True), 4, "check")
    output("PANG_READY")
    close(group)

    group = begin(reference(shortcut_input=True), 4, "start")
    current = action("dnd.getfocus")
    empty = begin(reference(current), 101)
    target_index = len(actions)
    action("dnd.set", Enabled=True, AssertionType="Turned Off")
    # Verify the selected mode so a mistaken import choice can't pass setup.
    changed = action("dnd.getfocus")
    correct = begin(reference(changed, property_name="Name"), 4, "Pang 专注")
    output("PANG_STARTED")
    close(correct)
    # Roll back only the exact mode this invocation just enabled. A manual
    # intervening switch must never be disabled, so leave recovery to the user.
    output("PANG_WRONG_MODE")
    close(empty)
    output("PANG_SKIPPED")
    close(group)

    group = begin(reference(shortcut_input=True), 4, "end")
    current = action("dnd.getfocus")
    dedicated = begin(reference(current, property_name="Name"), 4, "Pang 专注")
    action("dnd.set", Enabled=False, FocusModes=reference(current))
    output("PANG_STOPPED")
    close(dedicated)
    output("PANG_SKIPPED")
    close(group)
    output("PANG_INVALID_INPUT")
    return {
        "WFWorkflowName": "Pang 通知助手",
        "WFWorkflowActions": actions,
        "WFWorkflowClientVersion": "3036.0.4.2",
        "WFWorkflowMinimumClientVersion": 900,
        "WFWorkflowMinimumClientVersionString": "900",
        "WFWorkflowIcon": {"WFWorkflowIconStartColor": 2071128575, "WFWorkflowIconGlyphNumber": 59511},
        "WFWorkflowTypes": [],
        "WFWorkflowInputContentItemClasses": ["WFStringContentItem"],
        "WFWorkflowOutputContentItemClasses": ["WFStringContentItem"],
        "WFWorkflowHasOutputFallback": False,
        "WFWorkflowImportQuestions": [{"ActionIndex": target_index, "Category": "Parameter",
                                       "ParameterKey": "FocusModes",
                                       "Text": "选择刚创建的「Pang 专注」，请勿选择工作、睡眠等其他模式。"}],
    }


if __name__ == "__main__":
    destination = Path(sys.argv[1])
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_bytes(plistlib.dumps(build(), fmt=plistlib.FMT_XML, sort_keys=False))
    print("Created notification helper template:", destination)
