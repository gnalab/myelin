# children.py <shell.qml>: ShellRoot's first child is LockScreen (a hot reload
# keeps the lock only when LockScreen meets its old self) and Mains is one of
# them (prints the children's types in order)
import os, re, sys
sys.path.insert(0, os.path.join(os.environ["R"], "nix", "modules"))
sys.dont_write_bytecode = True
import gen

text = open(sys.argv[1]).read()
code = gen.strip(text)
m = re.search(r"^ShellRoot\s*\{", code, re.M)
# The children: a type name alone before a "{" at depth 1
kids, depth = [], 0
for i in range(m.end() - 1, len(code)):
    c = code[i]
    if c == "{":
        if depth == 1:
            t = re.search(r"([A-Z][\w.]*)\s*$", code[:i])
            # a child object, not a function body or a property's value
            line = code[code.rfind("\n", 0, i) + 1 : i]
            if t and re.match(r"\s*[A-Z][\w.]*\s*$", line):
                kids.append(t.group(1))
        depth += 1
    elif c == "}":
        depth -= 1
        if depth == 0:
            break
print(" ".join(kids))
sys.exit(0 if kids and kids[0] == "LockScreen" and "Mains" in kids else 1)
