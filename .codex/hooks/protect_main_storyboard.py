import json
import re
import shlex
import sys
from pathlib import PurePosixPath


PROTECTED_NAME = "Main.storyboard"
PATCH_PATH_HEADER = re.compile(r"^\*\*\* (?:Add File|Update File|Delete File|Move to): (.+)$")
SHELL_REFERENCE = re.compile(r"(?<![\w.-])Main\.storyboard(?![\w.-])", re.IGNORECASE)
SHELL_OPERATORS = re.compile(r"[\r\n;&|<>`$()]")


def patch_touches_storyboard(patch):
    for line in patch.splitlines():
        header = PATCH_PATH_HEADER.fullmatch(line)
        if header and PurePosixPath(header[1].strip()).name.casefold() == PROTECTED_NAME.casefold():
            return True
    return False


def shell_touches_storyboard(command):
    try:
        arguments = shlex.split(command)
    except ValueError:
        arguments = []

    # Check both forms to catch literal paths in scripts and shell-escaped filenames.
    if not SHELL_REFERENCE.search(command) and not any(
        SHELL_REFERENCE.search(argument) for argument in arguments
    ):
        return False

    # Permit a plain read while rejecting redirections, substitutions, and chained commands.
    if arguments and arguments[0] in {"cat", "/bin/cat"} and not SHELL_OPERATORS.search(command):
        return False
    return True


def main():
    event = json.load(sys.stdin)
    tool = event.get("tool_name")
    command = event.get("tool_input", {}).get("command", "")
    if tool == "apply_patch":
        blocked = patch_touches_storyboard(command)
    elif tool == "Bash":
        blocked = shell_touches_storyboard(command)
    else:
        return

    if blocked:
        print(json.dumps({
            "hookSpecificOutput": {
                "hookEventName": "PreToolUse",
                "permissionDecision": "deny",
                "permissionDecisionReason": (
                    "Main.storyboard는 지정 담당자만 수정합니다. "
                    "필요한 화면이나 탭 연결을 정리해 담당자에게 전달하세요."
                ),
            },
        }, ensure_ascii=False))


if __name__ == "__main__":
    main()
