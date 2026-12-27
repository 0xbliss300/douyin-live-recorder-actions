import os
import sys
from pathlib import Path


def main() -> None:
    recorder_dir = Path("recorder")
    config_path = recorder_dir / "config" / "config.ini"
    url_config_path = recorder_dir / "config" / "URL_config.ini"

    douyin_urls = os.environ.get("DOUYIN_URLS", "").strip()
    if not douyin_urls:
        print("::error::Missing DOUYIN_URLS secret. Add 1-2 Douyin live room URLs (one per line).")
        sys.exit(1)

    douyin_cookie = os.environ.get("DOUYIN_COOKIE", "").strip()
    segment_seconds = os.environ.get("SEGMENT_SECONDS", "1800").strip() or "1800"

    # Update config.ini line by line to preserve UTF-8 encoding and comments
    overrides = {
        "是否跳过代理检测(是/否)": "是",
        "是否使用代理ip(是/否)": "否",
        "同一时间访问网络的线程数": "2",
        "循环时间(秒)": "60",
        "视频保存格式ts|mkv|flv|mp4|mp3音频|m4a音频": "ts",
        "分段录制是否开启": "是",
        "视频分段时间(秒)": segment_seconds,
        "录制完成后自动转为mp4格式": "是",
        "mp4格式重新编码为h264": "否",
        "追加格式后删除原文件": "是",
        "是否显示循环秒数": "否",
        "是否显示直播源地址": "否",
        "录制空间剩余阈值(gb)": "1.5",
    }
    if douyin_cookie:
        overrides["抖音cookie"] = douyin_cookie

    raw_text = config_path.read_text(encoding="utf-8-sig")
    new_lines = []
    for line in raw_text.splitlines():
        stripped = line.strip()
        if "=" in line and not stripped.startswith("#") and not stripped.startswith("["):
            key, _ = line.split("=", 1)
            key_clean = key.strip()
            if key_clean in overrides:
                new_lines.append(f"{key_clean} = {overrides[key_clean]}")
                continue
        new_lines.append(line)

    config_path.write_text("\n".join(new_lines) + "\n", encoding="utf-8-sig")

    # Write URL_config.ini (only valid non-empty lines, max 2 rooms recommended)
    urls = [u.strip() for u in douyin_urls.splitlines() if u.strip() and not u.strip().startswith("#")]
    if not urls:
        print("::error::DOUYIN_URLS contains no valid URLs.")
        sys.exit(1)

    url_config_path.write_text("\n".join(urls) + "\n", encoding="utf-8-sig")
    print(f"Configured {len(urls)} Douyin room(s), segment={segment_seconds}s, custom_cookie={bool(douyin_cookie)}.")


if __name__ == "__main__":
    main()
