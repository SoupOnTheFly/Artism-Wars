#!/usr/bin/env python3
"""Builds the ChatGPT art prompts from art/prompts/.

    python3 tools/art_prompts.py OUT_DIR

Writes OUT_DIR/index.html (the page with the Copy buttons), OUT_DIR/all_art_prompts.txt
and art/PROMPTS_NEW_LOOKS.md (which picture belongs to which file). Names of
creatures, towers and families come from data/presentation, so they always
match the game.

families_*.txt holds one family per block: "# id CODE | short style", the look,
then 20 lines in this order: tank, support, DPS and siege (tiers 1, 2, 3 and 6
each), melee hero, ranged hero, tower, and the scenes of the four paintings.
A line starting with "^" is the same character as the tier before, bigger.
[walk], [fly] or [roll] at the end overrides how it moves; {g} and {b} ask for a
green or blue background. {g} after the look does so for the whole family.
other.json holds every other job, ready to copy.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "art/prompts"
ROLES = ["tank", "support", "dps", "siege"]
TIERS = ["1", "2", "3", "prime"]
ROLE_WORD = {"tank": "tank", "support": "support", "dps": "DPS", "siege": "siege"}
# Order of the codes in every family job, as (role, tier index).
ORDER = [("tank", 0), ("dps", 0), ("support", 0), ("siege", 0), "melee", "ranged"] + [
    (r, t) for t in (1, 2, 3) for r in ("tank", "dps", "support", "siege")]
BACK = {"g": " Background: bright green (#00FF00).", "b": " Background: pure blue (#0000FF)."}
SETS = {1: "first", 2: "second", 3: "third"}

GROUPS = {
    "build": "Towers and buildings",
    "first": "Creatures: the first families",
    "second": "Creatures: the families of December 26",
    "third": "Creatures: the newest families",
    "artist": "Artist skins", "map": "Maps", "menu": "Menus and buttons",
    "done": "Already in the game",
}

HOW = """Please make {n} separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all {n} clearly belong together.
- Draw what the entry says and nothing extra: no added machine parts, gadgets, jewels or decorations. Don't carry anything over from earlier chats or pictures."""
OLD_HOW = HOW.rsplit("\n", 1)[0]

AI = """It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows."""

RULES = """- Each creature is one square sprite sheet: the same single character drawn 6 times, in 3 columns and 2 rows, with wide empty gaps between the drawings.
- Top row, 3 frames of moving. [walk]: left foot forward, feet together, right foot forward. [fly]: hovering, bobbing slightly up and down, nothing touches the ground. [roll]: rolling or trundling forward, wheels or legs turned a little each time.
- Bottom row, 3 frames of attacking: getting ready to strike, hit, follow-through. The three poses must be clearly different, even when seen very small.
- Every drawing faces RIGHT, seen from the side and slightly above. Same character, same size and same colors all 6 times. Whole body visible, nothing cut off, all drawings in a row standing at the same level.
- Draw only the character and what it holds, wears or rides. No flying shots, trails, sound waves, sparks, smoke or impact effects: the game adds those.
- The background is one flat solid color, {back}, unless the entry names another color. Crisp edge around the character. No ground, no cast shadow, no scenery, no grid lines.
- Write the entry's code (such as {code}01) once, small, in plain black letters in the very top left corner of the background, well away from the drawings. No other text anywhere.
- In the game each creature is about 60 pixels tall. Use one big, simple silhouette, 3 or 4 main colors, and an oversized head, hands and weapon. Detail only in the face and the weapon. Don't make a whole character red or blue unless the entry says so.
- "Upgraded" and "final form" mean: clearly the same character as the earlier entry, but bigger and grander. Every tier looks stronger than the one before.
- The tower and the four paintings near the end of the list have a layout of their own, given in their entries."""

TOWER = ("This one is different: a building instead of a creature. The same tower three times, in 3 columns and 1 row with "
         "wide gaps, growing from left to right: small, taller, tallest and richest. Seen from the front and slightly above, "
         "standing upright, whole, all three on the same level. Big simple shapes, painted in THE LOOK. ")
PAINTINGS = ("This one is different: 4 finished paintings instead of 6 drawings, in 2 columns and 2 rows with wide gaps. "
             "Each is a framed picture standing on a simple wooden easel, seen from the front and slightly above, all four the "
             "same size. The easel and frame are plain hand-painted wood; only the picture inside uses THE LOOK. ")


def load(path):
    return json.loads((ROOT / path).read_text(encoding="utf-8"))


def lower_first(s):
    return s[0].lower() + s[1:]


def family_jobs():
    main = load("data/presentation/default.json")
    rules = load("data/rules/buildings.json")
    jobs = []
    for number in (1, 2, 3):
        text = (SRC / f"families_{number}.txt").read_text(encoding="utf-8")
        for block in re.split(r"(?m)^# ", text)[1:]:
            lines = block.strip().split("\n")
            if len(lines) != 22:
                raise SystemExit(f"{lines[0]}: {len(lines)} lines instead of 22")
            head, look = lines[0], lines[1]
            ids, style = [x.strip() for x in head.split("|")]
            fam, code = ids.split()
            all_green = look.endswith(" {g}")
            look = look.removesuffix(" {g}")
            jobs.append(family_job(fam, code, style, look, lines[2:], all_green, SETS[number], main, rules))
    return jobs


def family_job(fam, code, style, look, lines, all_green, group, main, buildings):
    if fam == "army":
        show, tower_name = main, main["structures"]["tower_army"]["name"]
        info = main["families"]["army"]
        painting = {b["role"]: (i, b) for i, b in buildings["workshops"].items() if b.get("families") == ["army"]}
        line, paintings = {}, []
        for role in ROLES:
            bid, b = painting[role]
            unit, chain = b["root"], []
            while unit:
                chain.append(unit)
                unit = (b["tree"].get(unit) or [None])[0]
            line[role], paintings = chain, paintings + [bid]
        heroes = {"melee": "hall_monitor", "ranged": "static_kid"}
        flying = set()
    else:
        show = load(f"data/presentation/families/{fam}.json")
        rule = load(f"data/rules/families/{fam}.json")
        tower_name, info = show["tower"]["name"], show["family"]
        line = {r: [f"{fam}_{r}_{t}" for t in TIERS] for r in ROLES}
        heroes = {s: f"{fam}_hero_{s}" for s in ("melee", "ranged")}
        paintings = [f"{fam}_{r}" for r in ROLES]
        flying = {i for i, u in rule["units"].items() if u.get("flying")}
    name = lambda i: show["units"][i]["name"]
    raw = {(r, t): lines[ri * 4 + t] for ri, r in enumerate(ROLES) for t in range(4)}
    raw["melee"], raw["ranged"] = lines[16], lines[17]
    items, files = [], []
    for n, slot in enumerate(ORDER, 1):
        text, back = raw[slot], ""
        m = re.search(r" \{([gb])\}$", text)
        if m:
            back, text = BACK[m[1]], text[:m.start()]
        if all_green:
            back = ""
        m = re.search(r" \[(walk|fly|roll)\]$", text)
        move = m[1] if m else None
        text = text[:m.start()] if m else text
        if isinstance(slot, str):
            unit, label = heroes[slot], f"{slot} hero"
            text += " Bigger and bolder than the other creatures, with one unmistakable feature."
        else:
            role, tier = slot
            unit = line[role][tier]
            label = f"tier {(1, 2, 3, 6)[tier]} {ROLE_WORD[role]}"
            if tier:
                before = name(line[role][tier - 1])
                before = before if before.lower().startswith("the ") else "the " + before
                same = text.startswith("^ ")
                text = text.removeprefix("^ ")
                if same and tier == 3:
                    text = f"The final form of {before}: {lower_first(text)}"
                elif same:
                    text = f"{before[0].upper()}{before[1:]}, upgraded: {lower_first(text)}"
                else:
                    text += f" Clearly bigger and stronger than {before}."
            elif text.startswith("^"):
                raise SystemExit(f"{unit}: tier 1 has nothing to upgrade")
            move = move or ("roll" if role == "siege" else "walk")
        if unit in flying:
            move = "fly"
        if " Attack: " not in text:
            raise SystemExit(f"{unit}: no attack")
        items.append([f"{code}{n:02}", name(unit), label, f"{text} [{move or 'walk'}]{back}"])
        files.append(unit)
    text = lines[18]
    title, what = text.split(": ", 1)
    if title.removeprefix("The ") != tower_name.removeprefix("The "):
        raise SystemExit(f"{fam}: the tower is called {tower_name}, not {title}")
    items.append([f"{code}19", tower_name, "tower", TOWER + what[0].upper() + what[1:]])
    files.append(", ".join(f"tower_{fam}_{k}" for k in (1, 2, 3)))
    scenes = lines[19].split(" / ")
    assert len(scenes) == 4, fam
    items.append([f"{code}20", "The four paintings", "buildings", PAINTINGS + " ".join(
        f"{where}: {scene}." for where, scene in zip(("Top left", "Top right", "Bottom left", "Bottom right"), scenes))])
    files.append(", ".join(paintings))
    back = "bright green (#00FF00)" if all_green else "bright magenta (#FF00FF)"
    return {"k": "scifi" if fam == "army" else fam, "n": info["name"], "c": info["color"], "s": style, "l": look,
            "r": RULES.format(code=code, back=back), "g": group, "i": items, "f": files, "how": HOW}


def message(job):
    how = job["how"]
    if len(job["i"]) == 1:
        how = how.replace("{n} separate images", "one image").replace(", so that all {n} clearly belong together", "")
    return (how.replace("{n}", str(len(job["i"]))) + f"\n\nTHE RULES\n{job['r']}\n\nTHE LOOK\n{job['l']}\n\n{AI}\n\nTHE LIST\n"
            + "\n".join(f"{i[0]} - {i[1]}: {i[3]}" for i in job["i"]) + f"\n\nStart now with {job['i'][0][0]}.")


def main():
    out = pathlib.Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    jobs = family_jobs()
    for job in json.loads((SRC / "other.json").read_text(encoding="utf-8")):
        job["how"] = OLD_HOW if job["g"] == "done" else HOW
        jobs.append(job)
    jobs.sort(key=lambda j: list(GROUPS).index(j["g"]))
    codes = [i[0] for j in jobs for i in j["i"]]
    assert len(codes) == len(set(codes)), "a code is used twice"
    count = sum(len(j["i"]) for j in jobs if j["g"] != "done")
    todo = sum(j["g"] != "done" for j in jobs)

    data = {"jobs": [{k: v for k, v in j.items() if k != "f"} for j in jobs], "ai": AI, "groups": GROUPS}
    page = (SRC / "page.html").read_text(encoding="utf-8")
    dumped = json.dumps(data, ensure_ascii=False).replace("</", "<\\/")
    (out / "index.html").write_text(page.replace("/*DATA*/", dumped), encoding="utf-8")

    bar = "=" * 70
    (out / "all_art_prompts.txt").write_text(
        f"ALL ART PROMPTS: {todo} jobs, {count} pictures. Each job is one message for a new ChatGPT chat.\n\n"
        + "\n\n".join(f"{bar}\n{GROUPS[j['g']].upper()} - {j['n']}\n{bar}\n\n{message(j)}" for j in jobs if j["g"] != "done") + "\n",
        encoding="utf-8")

    md = ["# ChatGPT art prompts", "",
          f"{todo} jobs, {count} images still to make. Generated by `tools/art_prompts.py`: edit the texts in",
          "`art/prompts/`, never this file. The prompts themselves are on the page with the Copy buttons that the",
          "tool writes, one message per ChatGPT chat.", "",
          "**Telling pictures apart:** sheets carry their code (FAN01) in the top left corner, which",
          "`tools/slice_sheet.gd` removes. Pictures without one (ground textures, wide menu pictures) go by the look",
          "and by the time in the file name, which follows the list order. The tables give the file of every code.", "",
          "**Cutting:** creatures are 3 x 2, a family's tower 3 x 1, its four paintings 2 x 2, Artist skins 3 x 3",
          "(`art/workers/<id>.png`; `classic` replaces `artist.png`), everything else as the entry says (`--cols`,",
          "`--rows`). Map sets fill the slots of `art/skins/<skin>/`. Ground textures are never perfectly seamless:",
          "offset and blend the edges.", "",
          "Never call an attack pose the \"wind-up\": ChatGPT draws the word and puts clockwork on creatures."]
    group = ""
    for j in jobs:
        if j["g"] != group:
            group = j["g"]
            md += ["", f"## {GROUPS[group]}"]
        md += ["", f"### {j['n']}", "", "| Code | Name | File |", "|---|---|---|"]
        md += [f"| {i[0]} | {i[1]} | {f} |" for i, f in zip(j["i"], j["f"])]
    (ROOT / "art/PROMPTS_NEW_LOOKS.md").write_text("\n".join(md) + "\n", encoding="utf-8")
    print(f"{todo} jobs, {count} images to make, {len(codes) - count} already in the game")


if __name__ == "__main__":
    main()
