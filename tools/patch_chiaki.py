"""给 chiaki-ng 打两个补丁，解决 PS5 注册搜索失败（ECONNREFUSED / 时间窗太短）：

1. 搜索包长度：strlen(src) + 1  (5 字节 "SRC3\\0")
                -> strlen(src) + 4  (7 字节，实测 PS5 才会应答 RES3)
2. 收到 ECONNREFUSED / 空包时不再直接放弃，而是在 3 秒窗口内重发搜索包继续等。

用法：python tools/patch_chiaki.py <chiaki-ng 目录>
"""

import sys
from pathlib import Path

OLD_SEND_LEN = "strlen(src) + 1"
NEW_SEND_LEN = "strlen(src) + 4"

OLD_FAIL = """			else
				CHIAKI_LOGE(regist->log, "Regist failed to receive search response");
			err = CHIAKI_ERR_NETWORK;
			goto done;
		}"""

NEW_FAIL = """			else
				CHIAKI_LOGE(regist->log, "Regist failed to receive search response");
			// patched: keep retrying inside the 3s window instead of giving up
			{
				int rr;
				if(regist->info.broadcast)
					rr = sendto_broadcast(regist->log, sock, src, strlen(src) + 4, 0, (struct sockaddr *)&send_addr, send_addr_len);
				else
					rr = send(sock, src, strlen(src) + 4, 0);
				(void)rr;
			}
			err = CHIAKI_ERR_SUCCESS;
			continue;
		}"""


OLD_SEARCH_TIMEOUT = "#define REGIST_SEARCH_TIMEOUT_MS 3000"
NEW_SEARCH_TIMEOUT = "#define REGIST_SEARCH_TIMEOUT_MS 60000"


def main() -> int:
    root = Path(sys.argv[1])
    path = root / "lib" / "src" / "regist.c"
    text = path.read_text(encoding="utf-8", errors="replace")

    changed = 0
    count = text.count(OLD_SEND_LEN)
    if count == 0:
        print("!! send length pattern not found")
        return 1
    text = text.replace(OLD_SEND_LEN, NEW_SEND_LEN)
    changed += count
    print(f"patched send length occurrences: {count}")

    if OLD_SEARCH_TIMEOUT in text:
        text = text.replace(OLD_SEARCH_TIMEOUT, NEW_SEARCH_TIMEOUT)
        changed += 1
        print("patched search timeout: 3000 -> 60000 ms")
    else:
        print("!! search timeout define not found")

    if OLD_FAIL not in text:
        print("!! retry block pattern not found (source layout changed?)")
        return 1
    text = text.replace(OLD_FAIL, NEW_FAIL, 1)
    changed += 1
    print("patched retry-on-refused block: 1")

    path.write_text(text, encoding="utf-8")
    print(f"total edits: {changed}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
