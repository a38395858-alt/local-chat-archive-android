from __future__ import annotations

import argparse
import json
import re
from datetime import datetime
from pathlib import Path


DATE_PATTERN = re.compile(
    r"^(?P<year>\d{4})年(?P<month>\d{2})月(?P<day>\d{2})日\s+"
    r"(?P<hour>\d{1,2}):(?P<minute>\d{2})$"
)

IMAGE_ASSETS = [
    "assets/chat_media/leiguangguang_extension_detail.png",
    "assets/chat_media/leiguangguang_extension_store.png",
    "assets/chat_media/leiguangguang_doubao_capture.png",
    "assets/chat_media/leiguangguang_qr_dialog.png",
    "assets/chat_media/leiguangguang_aliyun_notice.png",
]


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Convert a plain-text WeChat Word export to the app JSON schema."
    )
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--me", default="村长")
    parser.add_argument("--contact", default="雷光光")
    return parser.parse_args()


def parse_source(path: Path) -> list[dict[str, object]]:
    text = path.read_text(encoding="gb18030")
    blocks = re.split(r"(?:\r?\n){2,}", text.strip())
    messages: list[dict[str, object]] = []
    image_index = 0

    for block_index, block in enumerate(blocks, start=1):
        lines = block.splitlines()
        if len(lines) < 2:
            raise ValueError(f"Block {block_index} is incomplete: {block!r}")

        sender = lines[0].strip()
        match = DATE_PATTERN.match(lines[1].strip())
        if match is None:
            raise ValueError(f"Block {block_index} has an invalid date: {lines[1]!r}")

        occurred_at = datetime(
            int(match.group("year")),
            int(match.group("month")),
            int(match.group("day")),
            int(match.group("hour")),
            int(match.group("minute")),
        )
        content = "\n".join(lines[2:]).strip()
        message: dict[str, object] = {
            "sender": sender,
            "occurredAt": occurred_at,
            "content": content,
        }

        if not content:
            if image_index >= len(IMAGE_ASSETS):
                raise ValueError("The document contains more image records than expected")
            message.update(
                kind="image",
                content="图片",
                mediaAsset=IMAGE_ASSETS[image_index],
                detail="聊天记录中的图片",
            )
            image_index += 1
        elif content.startswith("[视频]"):
            message.update(
                kind="file",
                content=content.removeprefix("[视频]").strip(),
                detail="视频",
            )
        elif content.startswith("[文件]"):
            message.update(
                kind="file",
                content=content.removeprefix("[文件]").strip(),
                detail="文件",
            )
        elif content.startswith("[文件：") and content.endswith("]"):
            message.update(
                kind="file",
                content=content[4:-1].strip(),
                detail="文件",
            )
        else:
            message["kind"] = "text"

        messages.append(message)

    if image_index != len(IMAGE_ASSETS):
        raise ValueError(
            f"Expected {len(IMAGE_ASSETS)} image records, found {image_index}"
        )
    return messages


def time_label(value: datetime) -> str:
    return f"{value.year}年{value.month}月{value.day}日 {value.hour:02d}:{value.minute:02d}"


def build_archive(
    source_messages: list[dict[str, object]], me: str, contact: str
) -> dict[str, object]:
    chronological = list(reversed(source_messages))
    output_messages: list[dict[str, object]] = []
    previous_time: datetime | None = None
    message_number = 1
    system_number = 1

    for source in chronological:
        occurred_at = source["occurredAt"]
        assert isinstance(occurred_at, datetime)
        show_time = (
            previous_time is None
            or occurred_at.date() != previous_time.date()
            or (occurred_at - previous_time).total_seconds() >= 300
        )
        if show_time:
            output_messages.append(
                {
                    "id": f"leiguangguang-time-{system_number:03d}",
                    "time": time_label(occurred_at),
                    "kind": "system",
                    "content": "",
                    "isMine": False,
                }
            )
            system_number += 1

        message = {
            "id": f"leiguangguang-msg-{message_number:03d}",
            "time": occurred_at.strftime("%H:%M"),
            "kind": source["kind"],
            "content": source["content"],
            "isMine": source["sender"] == me,
        }
        if source["sender"] != me:
            message["senderName"] = source["sender"]
        if "detail" in source:
            message["detail"] = source["detail"]
        if "mediaAsset" in source:
            message["mediaAsset"] = source["mediaAsset"]
        output_messages.append(message)
        message_number += 1
        previous_time = occurred_at

    latest = source_messages[0]
    latest_time = latest["occurredAt"]
    assert isinstance(latest_time, datetime)
    return {
        "schemaVersion": 1,
        "source": "聊天记录.doc",
        "accountName": me,
        "conversations": [
            {
                "id": "contact-leiguangguang",
                "name": contact,
                "preview": latest["content"],
                "time": f"{latest_time.month}月{latest_time.day}日",
                "avatarColor": "#6D8F78",
                "avatarAsset": "assets/avatars/avatar_leiguangguang.jpg",
                "unread": 0,
                "messages": output_messages,
            }
        ],
    }


def main() -> None:
    args = parse_args()
    messages = parse_source(args.source)
    archive = build_archive(messages, args.me, args.contact)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(
        json.dumps(archive, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(
        json.dumps(
            {
                "sourceMessages": len(messages),
                "outputMessages": len(archive["conversations"][0]["messages"]),
                "images": len(IMAGE_ASSETS),
                "output": str(args.output),
            },
            ensure_ascii=False,
        )
    )


if __name__ == "__main__":
    main()
