from demo_talker.talker import format_message


def test_format_message_includes_the_count() -> None:
    assert format_message(3) == "Hello from the workspace: 3"
