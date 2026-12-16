import glob
import io
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..", "server", "bot", "logs", "cluster")
TARGET = os.path.join(HERE, "..", "..", "scripts", "integration", "scenarios", "brain", "state", "chain.lua")
ANSI = re.compile(r"\x1b\[[0-9;]*m")
MALE = {"검황의심장": "검황의영혼", "귀검의심장": "귀검의영혼", "현인의심장": "현인의영혼", "진인의심장": "진인의영혼", "파란색여자통옷": "파란색장삼"}
CLASSES = {"WARRIOR": "전사", "ROGUE": "도적", "MAGE": "주술사", "POET": "도사"}


def main():
    run = sys.argv[1]
    found = []
    for path in sorted(glob.glob(os.path.join(ROOT, run + "-rel-*.log"))):
        with open(path, "rb") as handle:
            for raw in handle:
                line = ANSI.sub("", raw.decode("utf-8", "replace"))
                if "[crew:state] " in line:
                    found.append(line.split("[crew:state] ", 1)[1].strip())
    profiles = []
    for index, text in enumerate(found, 1):
        klass = re.search(r'class = "([A-Z]+)"', text).group(1)
        level = int(re.search(r"level = (\d+)", text).group(1))
        name = "chain%d_%s%d" % (level, klass.lower(), index)
        text = re.sub(r'name = "[^"]*"', 'name = "%s"' % name, text, count=1)
        text = text.replace('class = "%s"' % klass, 'class = "%s"' % CLASSES.get(klass, klass), 1)
        for female, male in MALE.items():
            text = text.replace('"%s"' % female, '"%s"' % male)
        text = re.sub(r'"([^"]*)여자([^"]*)"', r'"\1남자\2"', text)
        profiles.append((name, text))
    with io.open(TARGET, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("return {\n")
        for _, text in profiles:
            handle.write("    " + text + ",\n")
        handle.write("}\n")
    print("\n".join(name for name, _ in profiles))


if __name__ == "__main__":
    main()
