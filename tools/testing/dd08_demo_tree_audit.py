#!/usr/bin/env python3
# Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
# STRICTLY CONFIDENTIAL & PROPRIETARY
"""Verify the actual constructed Demo's bounded DD-08 tree, not source guesses."""
import argparse
import collections
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

from dd08_native_xcb_scale import launch_xvfb, stop_owned

PAGES = (
    "OVERVIEW_PAGE", "BASICS_PAGE", "TEXT_EDITOR_PAGE", "SELECTION_PAGE",
    "PROGRESS_SCROLL_PAGE", "LIST_PAGE", "IMAGES_PAGE", "LAYOUTS_PAGE",
    "MENUS_DIALOGS_PAGE", "THEME_PAGE", "TAB_VIEW_PAGE", "FRAMEWORK_PAGE",
)
# Intentional exact Demo fixture, not an SDK admission or resource limit.
EXPECTED_COUNTS = (10, 20, 7, 33, 49, 7, 23, 56, 28, 66, 46, 20)
EXPECTED_TOTAL = 466
EXPECTED_VIEWPORTS = 7
MAX_AUDIT_NODES = 1024
# Deliberately pinned constructed-tree provenance, including tags/ordering.
EXPECTED_TREE_SHA256 = (
    "64e7f6b51986274d9ac092cac2e6808814d74dd15f154ac9536ce4d965096b67"
)


def parse_audit(text):
    roots = []
    axes = []
    pages = {}
    nodes = {}
    observed = []
    for line in text.splitlines():
        if line.startswith("DD08_ROOT|"):
            roots.append(tuple(int(v) for v in line.split("|")[1:]))
            observed.append(line)
        elif line.startswith("DD08_AXES|"):
            axes.append(tuple(int(v) for v in line.split("|")[1:]))
            observed.append(line)
        elif line.startswith("DD08_PAGE|"):
            _, page, count = line.split("|")
            if page in pages:
                raise ValueError(f"duplicate page {page}")
            pages[page] = int(count)
            observed.append(line)
        elif line.startswith("DD08_NODE|"):
            _, sid, parent, position, depth, page, visible, tag = line.split("|")
            node = {
                "id": int(sid), "parent": int(parent),
                "position": int(position), "depth": int(depth),
                "page": int(page), "visible": visible,
                "tag": tag,
            }
            if node["id"] in nodes or visible not in ("TRUE", "FALSE"):
                raise ValueError("duplicate node or invalid visibility")
            nodes[node["id"]] = node
            observed.append(line)
    if (len(roots) != 1 or axes != [(EXPECTED_VIEWPORTS, 14)] or
            set(pages) != set(PAGES)):
        raise ValueError("missing or duplicate root/page/guarded axes")
    total, depth = roots[0]
    if total != len(nodes) or total > MAX_AUDIT_NODES:
        raise ValueError("root count or audit ceiling mismatch")
    if list(nodes) != list(range(1, total + 1)):
        raise ValueError("noncontiguous or reordered traversal")
    sibling_positions = collections.defaultdict(list)
    page_roots = collections.defaultdict(list)
    for number, node in nodes.items():
        parent_id = node["parent"]
        if number == 1:
            if (parent_id, node["depth"], node["position"],
                    node["page"]) != (0, 0, 1, -1):
                raise ValueError("malformed root")
        else:
            if not 1 <= parent_id < number:
                raise ValueError("non-tree reference")
            parent = nodes[parent_id]
            if node["depth"] != parent["depth"] + 1:
                raise ValueError("invalid depth")
            if node["page"] != parent["page"]:
                if not 0 <= node["page"] < len(PAGES) or parent["page"] != -1:
                    raise ValueError("nested page or out-of-range page")
                if not parent["tag"].endswith(".LAYOUT.STACK.OBJECT"):
                    raise ValueError("page not owned by the content Stack")
                page_roots[node["page"]].append(number)
        sibling_positions[parent_id].append(node["position"])
    for positions in sibling_positions.values():
        if sorted(positions) != list(range(1, len(positions) + 1)):
            raise ValueError("noncontiguous child position")
    if max(n["depth"] for n in nodes.values()) != depth:
        raise ValueError("inconsistent maximum depth")
    if set(page_roots) != set(range(len(PAGES))) or any(
        len(items) != 1 for items in page_roots.values()
    ):
        raise ValueError("missing or duplicate page root")

    def path(number):
        parts = []
        while number != 0:
            node = nodes[number]
            parts.append(node["position"])
            number = node["parent"]
        return list(reversed(parts))

    inventories = []
    for i, page in enumerate(PAGES):
        descendants = [n for n in nodes.values() if n["page"] == i]
        if len(descendants) != EXPECTED_COUNTS[i] or len(descendants) != pages[page]:
            raise ValueError(
                f"{page} changed; review and update the Demo audit baseline"
            )
        root_node = nodes[page_roots[i][0]]
        if root_node["visible"] != ("TRUE" if i == 0 else "FALSE"):
            raise ValueError("unexpected selected Stack page")
        kind_counts = collections.Counter(n["tag"] for n in descendants)
        direct = sorted(
            (n for n in descendants if n["parent"] == root_node["id"]),
            key=lambda n: n["position"],
        )
        inventories.append({
            "page": page,
            "nodes": len(descendants),
            "max_relative_depth": (
                max(n["depth"] for n in descendants) - root_node["depth"]
            ),
            "direct_children": [n["tag"] for n in direct],
            "kinds": dict(sorted(kind_counts.items())),
            "viewport_paths": [
                path(n["id"]) for n in descendants
                if n["tag"].endswith(".SCROLL_VIEWPORT.OBJECT")
            ],
        })
    if total != EXPECTED_TOTAL:
        raise ValueError("Window size no longer matches measured Demo baseline")
    viewport_nodes = [
        n for n in nodes.values()
        if n["tag"].endswith(".SCROLL_VIEWPORT.OBJECT")
    ]
    if len(viewport_nodes) != EXPECTED_VIEWPORTS:
        raise ValueError("Viewport owner-pair count changed")
    shell_count = sum(n["page"] == -1 for n in nodes.values())
    if shell_count != 101 or sum(EXPECTED_COUNTS) + shell_count != total:
        raise ValueError("Window shell or page partition changed")
    return {
        "root_nodes": total, "shell_nodes": shell_count,
        "page_nodes": total - shell_count, "max_depth": depth,
        "maximum_direct_children": max(len(v) for v in sibling_positions.values()),
        "locally_visible": sum(n["visible"] == "TRUE" for n in nodes.values()),
        "viewport_pairs": len(viewport_nodes),
        "guarded_axes": 2 * len(viewport_nodes),
        "viewport_paths": [
            {"page": PAGES[n["page"]] if n["page"] >= 0 else "SHELL",
             "path": path(n["id"])} for n in viewport_nodes
        ],
        "root_tags": {
            "shell": dict(sorted(collections.Counter(
                n["tag"] for n in nodes.values() if n["page"] < 0
            ).items())),
        },
        "pages": inventories,
        "canonical_tree_sha256": hashlib.sha256(
            ("\n".join(observed) + "\n").encode("utf-8")
        ).hexdigest(),
    }


def validate_tree(raw):
    result = parse_audit(raw)
    if result["canonical_tree_sha256"] != EXPECTED_TREE_SHA256:
        raise ValueError("Demo tree changed; review measured page composition")
    return result


def verify_mutation_guards(raw):
    damaged = [
        raw.replace("DD08_ROOT| 466| 9", "DD08_ROOT| 512| 9", 1),
        raw.replace("DD08_AXES| 7| 14", "DD08_AXES| 7| 12", 1),
        raw.replace("DD08_NODE| 466|", "DD08_NODE| 1|", 1),
        raw.replace("DD08_PAGE|OVERVIEW_PAGE| 10",
                    "DD08_PAGE|OVERVIEW_PAGE| 11", 1),
        raw.replace("SCROLL_VIEWPORT.OBJECT", "LABEL.OBJECT", 1),
        raw.replace("GUIYOM.WIDGET.LABEL.OBJECT",
                    "GUIYOM.WIDGET.BUTTON.OBJECT", 1),
        "\n".join(line for line in raw.splitlines()
                  if not line.startswith("DD08_PAGE|BASICS_PAGE|")),
    ]
    for i, value in enumerate(damaged, 1):
        if value == raw:
            raise ValueError(f"mutation {i} did not change the fixture")
        try:
            validate_tree(value)
        except ValueError:
            continue
        raise ValueError(f"invalid inventory {i} passed verification")
    return len(damaged)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--binary", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--profile", choices=("debug", "release"), required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    binary = args.binary.resolve(strict=True)
    output = args.output / f"{args.profile}-audit.log"
    with (args.output / f"{args.profile}-xvfb.log").open("wb") as xvfb:
        server, display = launch_xvfb(xvfb)
        try:
            env = dict(os.environ)
            env["DISPLAY"] = display
            env["XDG_SESSION_TYPE"] = "x11"
            env.pop("WAYLAND_DISPLAY", None)
            with output.open("wb") as log:
                try:
                    result = subprocess.run(
                        [str(binary), "--dd08-tree-audit"],
                        env=env, stdout=log, stderr=subprocess.STDOUT,
                        timeout=75, check=False,
                    )
                    exit_code = result.returncode
                except subprocess.TimeoutExpired:
                    exit_code = 124
        finally:
            xvfb_exit = stop_owned(server)
    if exit_code != 0 or xvfb_exit != 0:
        raise RuntimeError(
            f"demo exit={exit_code}, owned Xvfb exit={xvfb_exit}; see {output}"
        )
    if output.stat().st_size > 256 * 1024:
        raise ValueError("unbounded Demo audit output")
    raw = output.read_text(encoding="utf-8")
    result = validate_tree(raw)
    result["invalid_inputs_rejected"] = verify_mutation_guards(raw)
    other_profile = "release" if args.profile == "debug" else "debug"
    other_receipt = args.output / f"{other_profile}-inventory.json"
    if other_receipt.exists():
        other = json.loads(other_receipt.read_text(encoding="utf-8"))
        if result["canonical_tree_sha256"] != other["canonical_tree_sha256"]:
            raise ValueError("Debug/Release Demo tree differs")
    result["profile"] = args.profile
    result["demo_sha256"] = hashlib.sha256(binary.read_bytes()).hexdigest()
    result["raw_log_sha256"] = hashlib.sha256(output.read_bytes()).hexdigest()
    receipt = args.output / f"{args.profile}-inventory.json"
    receipt.write_text(
        json.dumps(result, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(
        f"DD08_DEMO_INVENTORY_PASS profile={args.profile} "
        f"nodes={result['root_nodes']} shell={result['shell_nodes']} "
        f"pages={len(result['pages'])} viewports={result['viewport_pairs']} "
        f"depth={result['max_depth']} negative={result['invalid_inputs_rejected']} "
        f"tree_sha256={result['canonical_tree_sha256']}"
    )


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError, ValueError) as error:
        print(f"DD08_DEMO_INVENTORY_FAIL: {error}", file=sys.stderr)
        sys.exit(1)
