# Loads every .lua file of the addon with Lua 5.1 and reports syntax errors.
# A syntax error stops the whole file from loading in game: run this before each commit.
# Needs: pip install lupa. Usage: python3 tests/check_syntax.py
import glob, os, sys
import lupa.lua51 as L51

addon = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
check = L51.LuaRuntime().eval("function(src, name) local f, err = loadstring(src, name); return err end")
bad = 0
for path in sorted(glob.glob(os.path.join(addon, "**", "*.lua"), recursive=True)):
    with open(path, encoding="utf-8") as f:
        err = check(f.read(), os.path.relpath(path, addon))
    if err:
        bad += 1
        print("SYNTAX", err)
print("all files load" if not bad else f"{bad} file(s) with errors")
sys.exit(1 if bad else 0)
