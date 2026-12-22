"""Builds the three files that customers use from src/:

    AzLocal-NextNode.ps1          the parts of the script, one after the other
    README.md                     the guide for GitHub, from src/guide.md
    Azure-Local-Next-Node.html    the same guide as one web page, with the example screens in colour and the script inside

    python build.py               writes them
    python build.py --check       writes nothing, and fails when one of them does not fit src/

The guide is Markdown with a few marks of its own: {{kind}}, {{screen}}, {{code}}, {{script}}, {{portal-values}}, and
{{only readme}} or {{only html}} up to {{end}}. No package is needed.
"""
import html
import json
import pathlib
import re
import sys

VERSION, DATE, TESTS = "1.0.0", "22 December 2026", "162"
REPO = "https://github.com/iris-luca/azure-local-next-node"
RELEASE = REPO + "/releases/latest/download"
HERE = pathlib.Path(__file__).resolve().parent
SRC = HERE / "src"
PARTS = ["00-head", "01-part1", "02-part2", "03-part3", "04-part4", "05-part5", "06-part6", "07-start"]
KINDS = {"read": "Reads only", "change": "Changes the new node", "erase": "Erases drives", "azure": "Registers in Azure"}


def read(path):
    return path.read_text(encoding="utf-8-sig").replace("\r\n", "\n")


# ---------------------------------------------------------------- the script

def build_script():
    text = "\n\n".join(read(SRC / f"{name}.ps1").rstrip("\n") for name in PARTS) + "\n"
    for number, line in enumerate(text.split("\n"), 1):
        if any(ord(c) > 126 or ord(c) < 32 for c in line):
            sys.exit(f"the script must be plain ASCII: line {number}")
        if len(line) > 145:
            sys.exit(f"line {number} of the script has {len(line)} characters")
    if f"version {VERSION}, {DATE}" not in text:
        sys.exit("the script names another version")
    return text


# ---------------------------------------------------------------- what both guides share

def screen_rows(number):
    return json.loads(read(SRC / "screens" / f"part{number}.json"))


def fill(text):
    for name, value in {"version": VERSION, "date": DATE, "tests": TESTS, "release": RELEASE, "repo": REPO}.items():
        text = text.replace("{{" + name + "}}", value)
    return text


def only_for(text, target):
    """Keeps the blocks {{only readme}} or {{only html}} that are meant for this target."""
    def keep(match):
        return match.group(2) if match.group(1) == target else ""
    return re.sub(r"\{\{only (\w+)\}\}\n(.*?)\{\{end\}\}\n?", keep, text, flags=re.S)


# ---------------------------------------------------------------- the guide for GitHub

def fold(title, text):
    return f"<details>\n<summary>{title}</summary>\n\n```text\n{text}\n```\n\n</details>"


def readme_screen(match):
    lines = [row["text"] + (row["typed"] or "<Enter>" if row["typed"] is not None else "") for row in screen_rows(match.group(1))]
    return fold(f"What you will see in part {match.group(1)} (example)", "\n".join(lines).strip("\n"))


def build_readme():
    text = fill(only_for(read(SRC / "guide.md"), "readme"))
    text = re.sub(r"\{\{kind \w+\}\}\n\n", "", text)
    text = re.sub(r"\{\{screen (\d)\}\}", readme_screen, text)
    text = re.sub(r"\{\{code (\d)\}\}", r"The code of this part, with its comments: [src/0\1-part\1.ps1](src/0\1-part\1.ps1)", text)
    text = text.replace("{{portal-values}}", fold("The values for the portal (example)", read(SRC / "screens" / "portal-values.txt").strip("\n")))
    return "<!-- Built by build.py from src/guide.md. Change it there. -->\n" + text


# ---------------------------------------------------------------- the guide as a web page

def inline(text):
    """Bold, italic, code and links inside one line of text."""
    kept = []

    def keep(match):
        kept.append(f"<code>{html.escape(match.group(1), quote=False)}</code>")
        return f"\0{len(kept) - 1}\0"

    text = html.escape(re.sub(r"`([^`]+)`", keep, text), quote=False)
    text = re.sub(r"\[([^\]]+)\]\(([^)]+)\)", r'<a href="\2">\1</a>', text)
    text = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", text)
    text = re.sub(r"(?<![\w*])\*([^*]+)\*(?![\w*])", r"<em>\1</em>", text)
    return re.sub(r"\0(\d+)\0", lambda m: kept[int(m.group(1))], text)


def slug(title):
    """The anchor of a heading, made as GitHub makes it, so that the links in the guide work in both places."""
    return re.sub(r"[^\w\- ]", "", title.lower()).replace(" ", "-")


def table(rows):
    cells = [[cell.strip() for cell in row.strip().strip("|").split("|")] for row in rows]
    facts = not any(cells[0])
    out = ['<div class="scroll"><table class="facts">' if facts else '<div class="scroll"><table>']
    if not facts:
        out.append("<thead><tr>" + "".join(f'<th scope="col">{inline(c)}</th>' for c in cells[0]) + "</tr></thead>")
    out.append("<tbody>")
    for row in cells[2:]:
        first = f'<th scope="row">{inline(row[0].strip("*"))}</th>' if facts else f"<td>{inline(row[0])}</td>"
        out.append("<tr>" + first + "".join(f"<td>{inline(c)}</td>" for c in row[1:]) + "</tr>")
    return "".join(out) + "</tbody></table></div>"


def screen_html(number):
    lines = []
    for row in screen_rows(number):
        text = html.escape(row["text"], quote=False)
        if row["typed"] is not None:
            typed = html.escape(row["typed"], quote=False) or "Enter"
            text += f'<b class="{"typed" if row["typed"] else "enter"}">{typed}</b>'
        lines.append(f'<span class="{row["color"].lower()}">{text}</span>' if row["color"] else text)
    body = "\n".join(lines).strip("\n")
    return f'<details class="screen"><summary>What you will see (example)</summary><pre class="terminal">{body}</pre></details>'


def code_html(number):
    """The code of one part, with its comments in another colour."""
    out = []
    for line in read(SRC / f"0{number}-part{number}.ps1").rstrip("\n").split("\n"):
        shown = html.escape(line, quote=False)
        if re.match(r"\s*#", line):
            shown = f"<i>{shown}</i>"
        else:
            shown = re.sub(r"^(.*?\S)( {2,}# .*)$", r"\1<i>\2</i>", shown)
        out.append(shown)
    return (f'<details class="code"><summary>Read the code of part {number}, with its comments</summary>'
            f'<pre>{chr(10).join(out)}</pre></details>')


def command(text, count=[0]):
    count[0] += 1
    name = f"command-{count[0]}"
    return (f'<div class="command"><pre id="{name}">{html.escape(text, quote=False)}</pre>'
            f'<button type="button" data-copy="{name}">Copy</button></div>')


def script_html(script):
    return ('<p><button type="button" class="big" data-copy="whole-script">Copy the whole script</button></p>'
            '<textarea id="whole-script" readonly spellcheck="false" wrap="off" rows="24" aria-label="The whole script">'
            f"\n{html.escape(script, quote=False)}</textarea>")


def blocks(text, script):
    """Markdown to HTML, for the few forms that the guide uses."""
    lines, out, i, open_section = text.split("\n"), [], 0, False
    while i < len(lines):
        line = lines[i]
        if not line.strip():
            i += 1
        elif line.startswith("```"):
            end = lines.index("```", i + 1)
            out.append(command("\n".join(lines[i + 1:end])))
            i = end + 1
        elif line.startswith("## "):
            title = line[3:]
            kind = re.match(r"\{\{kind (\w+)\}\}", lines[i + 2]) if i + 2 < len(lines) else None
            out.append(("</section>" if open_section else "") + f'<section class="{"part " + kind.group(1) if kind else "plain"}" id="{slug(title)}">')
            out.append(f"<h2>{inline(title)}</h2>" + (f'<p class="tag">{KINDS[kind.group(1)]}</p>' if kind else ""))
            open_section, i = True, i + (3 if kind else 1)
        elif line.startswith("|"):
            end = next((k for k in range(i, len(lines)) if not lines[k].startswith("|")), len(lines))
            out.append(table(lines[i:end]))
            i = end
        elif re.match(r"(- |\d+\. )", line):
            mark = "ul" if line.startswith("- ") else "ol"
            end = next((k for k in range(i, len(lines)) if not re.match(r"(- |\d+\. )", lines[k])), len(lines))
            items = "".join(f"<li>{inline(re.sub(r'^(- |[0-9]+[.] )', '', item))}</li>" for item in lines[i:end])
            out.append(f"<{mark}>{items}</{mark}>")
            i = end
        elif line.startswith("{{"):
            name, _, value = line.strip("{}").partition(" ")
            out.append({"screen": lambda: screen_html(value), "code": lambda: code_html(value), "script": lambda: script_html(script),
                        "portal-values": lambda: '<details class="screen"><summary>The values for the portal (example)</summary><pre class="terminal">'
                        + html.escape(read(SRC / "screens" / "portal-values.txt").strip("\n"), quote=False) + "</pre></details>"}[name]())
            i += 1
        else:
            out.append(f"<p>{inline(line)}</p>")
            i += 1
    return "\n".join(out) + ("</section>" if open_section else "")


def build_page(script):
    text = fill(only_for(read(SRC / "guide.md"), "html"))
    title, _, rest = text.partition("\n")
    head, _, body = rest.partition("\n## ")
    links = re.findall(r"^## (.+)$", text, flags=re.M)
    nav = "".join(f'<a href="#{slug(name)}">{inline(name.split(":")[0])}</a>' for name in links)
    page = read(SRC / "page.html")
    for name, value in {"title": title[2:], "head": blocks(head, script), "nav": nav, "body": blocks("## " + body, script),
                        "version": f"Version {VERSION}, {DATE}"}.items():
        page = page.replace("<!--" + name + "-->", value)
    return page


def main():
    script = build_script()
    files = {"AzLocal-NextNode.ps1": script.replace("\n", "\r\n"), "README.md": build_readme(), "Azure-Local-Next-Node.html": build_page(script)}
    for name, text in files.items():
        left = re.search(r"\{\{[^}]*\}\}", text) if name != "AzLocal-NextNode.ps1" else None
        if left:
            sys.exit(f"{name} still holds the mark {left.group(0)}")
        path, data = HERE / name, text.encode("utf-8")
        if "--check" not in sys.argv:
            path.write_bytes(data)
        elif not path.exists() or path.read_bytes().replace(b"\r\n", b"\n") != data.replace(b"\r\n", b"\n"):
            sys.exit(f"{name} does not fit src/. Run python build.py")
        print(f"{name}: {len(data):,} bytes")


if __name__ == "__main__":
    main()
