#!/usr/bin/env python3
"""Checks every database function the app calls against the functions the migrations define.

For each call in app/lib (supabase rpc calls and the repositories' own call helpers, which all take the
function name as the first string and a map of 'p_...' parameters), it reports:
- a function the migrations never define;
- a parameter the function does not take;
- a parameter the function needs (no default) that the call does not pass.
Usage: python3 tool/rpc_check.py [--list]   (from the repo root; --list prints every call it found)
Exit code 1 when something is wrong, so a workflow can run it.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APP = os.path.join(ROOT, 'app', 'lib')
MIGRATIONS = os.path.join(ROOT, 'supabase', 'migrations')


def sql_functions():
    """name -> list of (params as [(name, has_default)]) for every public function, latest definition wins
    per signature (several overloads may exist)."""
    funcs = {}
    head = re.compile(r'create\s+(?:or\s+replace\s+)?function\s+public\.([a-z_0-9]+)\s*\(', re.I)
    drop = re.compile(r'drop\s+function\s+(?:if\s+exists\s+)?public\.([a-z_0-9]+)\s*\(([^)]*)\)', re.I)
    for f in sorted(os.listdir(MIGRATIONS)):
        if not f.endswith('.sql'):
            continue
        text = open(os.path.join(MIGRATIONS, f), encoding='utf-8').read()
        events = []
        for m in head.finditer(text):
            events.append((m.start(), 'create', m))
        for m in drop.finditer(text):
            events.append((m.start(), 'drop', m))
        for _, kind, m in sorted(events, key=lambda e: e[0]):
            name = m.group(1).lower()
            if kind == 'drop':
                types = [t.strip().split()[-1].lower() for t in m.group(2).split(',') if t.strip()]
                funcs[name] = [sig for sig in funcs.get(name, []) if [t for _, _, t in sig] != types]
                continue
            # the parameter list: balanced parentheses from the opening one
            i = m.end()
            depth, j = 1, i
            while j < len(text) and depth:
                if text[j] == '(':
                    depth += 1
                elif text[j] == ')':
                    depth -= 1
                j += 1
            plist = text[i:j - 1]
            params = []
            for raw in split_top(plist):
                raw = raw.strip()
                if not raw:
                    continue
                words = raw.split()
                if words[0].lower() in ('in', 'inout', 'variadic'):
                    words = words[1:]
                if words[0].lower() == 'out':
                    continue
                pname = words[0].lower()
                has_default = bool(re.search(r'\bdefault\b|=', raw, re.I))
                ptype = re.split(r'\bdefault\b|=', ' '.join(words[1:]), flags=re.I)[0].strip().lower()
                params.append((pname, has_default, ptype))
            sigs = [s for s in funcs.get(name, []) if [t for _, _, t in s] != [t for _, _, t in params]]
            sigs.append(params)
            funcs[name] = sigs
    return funcs


def split_top(s):
    out, depth, cur = [], 0, ''
    for ch in s:
        if ch == '(':
            depth += 1
        elif ch == ')':
            depth -= 1
        if ch == ',' and depth == 0:
            out.append(cur)
            cur = ''
        else:
            cur += ch
    out.append(cur)
    return out


CALL = re.compile(r"""(?:\.rpc|\b_call|\b_rpc|\bcall|\brpc)\s*(?:<[^>]*>)?\(\s*'([a-z_0-9]+)'\s*(?:,\s*(?:params\s*:\s*)?)?""")


def app_calls():
    """(file, line, function, set of p_ keys, keys passed only sometimes) for every call found."""
    calls = []
    for root, _, files in os.walk(APP):
        for f in files:
            if not f.endswith('.dart'):
                continue
            path = os.path.join(root, f)
            text = open(path, encoding='utf-8').read()
            for m in CALL.finditer(text):
                name = m.group(1)
                # the map literal that follows, if any
                k = m.end()
                while k < len(text) and text[k] in ' \n\t':
                    k += 1
                keys = set()
                if k < len(text) and text[k] == '{':
                    depth, j = 0, k
                    while j < len(text):
                        if text[j] == '{':
                            depth += 1
                        elif text[j] == '}':
                            depth -= 1
                            if depth == 0:
                                break
                        j += 1
                    body = text[k:j + 1]
                    keys = set(re.findall(r"'(p_[a-z_0-9]+)'\s*:", body))
                line = text.count('\n', 0, m.start()) + 1
                calls.append((os.path.relpath(path, ROOT), line, name, keys))
    return calls


def main():
    funcs = sql_functions()
    calls = app_calls()
    problems = 0
    if '--list' in sys.argv:
        for f, line, name, keys in sorted(calls, key=lambda c: (c[2], c[0], c[1])):
            print(f'{name}({", ".join(sorted(keys))})  {f}:{line}')
        print()
    for f, line, name, keys in sorted(calls, key=lambda c: (c[0], c[1])):
        if not keys and name not in funcs and not name.startswith(('my_', 'lead_', 'job_', 'calls_', 'staff_', 'task_', 'needs_')):
            continue  # a string that only looks like a call
        sigs = funcs.get(name)
        if not sigs:
            print(f'MISSING FUNCTION {name}  ({f}:{line})')
            problems += 1
            continue
        fits = []
        for sig in sigs:
            names = {p for p, _, _ in sig}
            required = {p for p, d, _ in sig if not d}
            unknown = keys - names
            # parameters the call never passes but the function needs; a call that builds its map in steps
            # may pass them conditionally, so only report what is absent from the literal entirely
            missing = required - keys
            fits.append((len(unknown) + len(missing), unknown, missing, sig))
        best = min(fits, key=lambda x: x[0])
        if best[0]:
            problems += 1
            detail = []
            if best[1]:
                detail.append('unknown ' + ', '.join(sorted(best[1])))
            if best[2]:
                detail.append('not passed ' + ', '.join(sorted(best[2])))
            print(f'MISMATCH {name}: {"; ".join(detail)}  ({f}:{line})')
    print(f'{len(calls)} calls checked, {problems} problems')
    sys.exit(1 if problems else 0)


if __name__ == '__main__':
    main()
