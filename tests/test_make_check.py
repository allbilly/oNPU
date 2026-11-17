import shutil
from pathlib import Path

from make_check import clock_faults, local_scoreboard_decode_ratio, local_scoreboard_ratios, tier0, tier1


def create_valid_sysfs(root):
  for name, frequency in (("fdab0000.npu", "1000000000"),
                          ("dmc", "2112000000"),
                          ("fb000000.gpu", "1000000000")):
    directory = root/"class/devfreq"/name
    directory.mkdir(parents=True)
    for field in ("min_freq", "max_freq"):
      (directory/field).write_text(frequency)
  for policy, maximum in (("policy0", "1800000"),
                          ("policy4", "2256000"),
                          ("policy6", "2256000")):
    directory = root/"devices/system/cpu/cpufreq"/policy
    directory.mkdir(parents=True)
    for field, value in (("scaling_governor", "performance"),
                         ("scaling_cur_freq", maximum),
                         ("scaling_max_freq", maximum),
                         ("cpuinfo_max_freq", maximum)):
      (directory/field).write_text(value)
  for core in range(8):
    disable = root/f"devices/system/cpu/cpu{core}/cpuidle/state1/disable"
    disable.parent.mkdir(parents=True)
    disable.write_text("1")


def test_tier0_missing_receipts_fails_instead_of_skipping(tmp_path, capsys):
  assert tier0(tmp_path) is False
  output = capsys.readouterr().out
  assert "FAIL  missing required artifact" in output
  assert "SKIP" not in output


def test_tier1_missing_tree_fails_instead_of_skipping(tmp_path, capsys):
  assert tier1(str(tmp_path)) is False
  output = capsys.readouterr().out
  assert "FAIL  required tinygrad tree not present" in output
  assert "SKIP" not in output


def test_clock_preflight_accepts_pinned_synthetic_sysfs(tmp_path):
  create_valid_sysfs(tmp_path)
  assert clock_faults(tmp_path) == (True, [])


def test_clock_preflight_rejects_bad_governor_domain_and_cpuidle(tmp_path):
  create_valid_sysfs(tmp_path)
  (tmp_path/"class/devfreq/fdab0000.npu/min_freq").write_text("800000000")
  (tmp_path/"devices/system/cpu/cpufreq/policy6/scaling_governor").write_text("ondemand")
  (tmp_path/"devices/system/cpu/cpu7/cpuidle/state1/disable").write_text("0")
  has_npu, faults = clock_faults(tmp_path)
  assert has_npu
  assert any("NPU min_freq" in fault for fault in faults)
  assert any("policy6 governor" in fault for fault in faults)
  assert any("cpu7 cpuidle" in fault for fault in faults)


def test_clock_preflight_missing_npu_is_failure():
  assert clock_faults("/no-such-sysfs") == (False, ["no Rockchip NPU on this machine"])


def test_local_scoreboard_ratio_parser_reads_displayed_cells():
  markdown = """
## 3. Local-level scoreboard
| model | local rival | local oNPU | pref x | dec x | source |
|---|---|---|---:|---:|---|
| ChatGLM3-6B | 1352.1 / 5.0630 | **1123.5 / 5.1212** | **1.203** | **1.0115** | soak |

## 4. Quality status
"""
  assert local_scoreboard_ratios(markdown, "ChatGLM3-6B") == (1.203, 1.0115)


def test_local_scoreboard_ratio_parser_rejects_missing_model():
  assert local_scoreboard_ratios("## 3. Local-level scoreboard\n| model | pref x | dec x |", "ChatGLM3-6B") is None


def test_local_scoreboard_decode_ratio_parser_reads_decode_only_row():
  markdown = """
## 3. Local-level scoreboard
| model | local rival | local oNPU | pref x | dec x | source |
|---|---|---|---:|---:|---|
| MiniCPM3-4B exact shipped decode | 5.8260 tok/s | 6.0195 tok/s | — | **1.0389 paired median** | soak |
"""
  assert local_scoreboard_decode_ratio(markdown, "MiniCPM3-4B exact shipped decode") == 1.0389


def test_tier0_fails_if_scoreboard_ratio_drifted_from_receipt(tmp_path, capsys):
  source = Path(__file__).resolve().parents[1]
  scorecard = source/"analysis/scoreboard-20261113/SCOREBOARD.md"
  target = tmp_path/"analysis/scoreboard-20261113"
  target.mkdir(parents=True)
  text = scorecard.read_text()
  text = text.replace("| **1.203** | **1.0115** |", "| **1.999** | **1.0115** |", 1)
  text = text.replace("| — | **1.0389 paired median** |", "| — | **1.999 paired median** |", 1)
  (target/"SCOREBOARD.md").write_text(text)

  receipts = target/"receipts"
  receipts.mkdir()
  (receipts/"soak-v18-chatglm3.json").symlink_to(
    source/"analysis/scoreboard-20261113/receipts/soak-v18-chatglm3.json")
  (tmp_path/"analysis/minicpm3").mkdir(parents=True)
  (tmp_path/"analysis/minicpm3/prefill").symlink_to(
    source/"analysis/minicpm3/prefill", target_is_directory=True)
  (tmp_path/"analysis/minicpm3/recorded_reference.json").symlink_to(
    source/"analysis/minicpm3/recorded_reference.json")
  (tmp_path/"analysis/session3").mkdir(parents=True)
  (tmp_path/"analysis/session3/minicpm3-hb-soak").symlink_to(
    source/"analysis/session3/minicpm3-hb-soak", target_is_directory=True)
  patches = tmp_path/"patches"
  patches.mkdir()
  (patches/"tg-decode-all-20261110-session4").symlink_to(
    source/"patches/tg-decode-all-20261110-session4", target_is_directory=True)

  assert tier0(tmp_path) is False
  output = capsys.readouterr().out
  assert "FAIL  ChatGLM3-6B SCOREBOARD local prefill ratio matches receipt" in output
  assert "FAIL  MiniCPM3 exact shipped decode SCOREBOARD ratio matches receipt" in output
