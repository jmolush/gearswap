"""Key binds move out of the gear files into the job files (job_binds() in src/jobs/<JOB>.lua): they were
the same on every character. A bind line is removed from a gear file only when the job file has the exact
same line, so a bind changed for one character stays in that character's gear file (and still wins: gear
files run after job_binds). The "-- Additional local binds" heading goes when nothing is left under it.
"""
import os
import re

FILES = '*_Gear.lua'
REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BIND = re.compile(r'''^\s*(--\s*)?send_command\(\s*(['"])bind\b''')
HEADING = re.compile(r'^\s*--\s*Additional local binds\w*\s*$')
_cache = {}


def job_binds(job):
    """The stripped lines of job_binds() in src/jobs/<JOB>.lua (empty set if it has none)."""
    if job not in _cache:
        path = os.path.join(REPO, 'src', 'jobs', job + '.lua')
        lines = set()
        if os.path.exists(path):
            text = open(path, encoding='utf-8', errors='surrogateescape').read().split('\n')
            inside = False
            for line in text:
                if line.startswith('function job_binds()'):
                    inside = True
                elif inside and re.match(r'^end\s*$', line):
                    break
                elif inside and line.strip():
                    lines.add(line.strip())
        _cache[job] = lines
    return _cache[job]


def migrate(text, path):
    m = re.search(r'_([A-Za-z]+)_Gear\.lua$', os.path.basename(path))
    if not m:
        return text
    known = job_binds(m.group(1).upper())
    if not known:
        return text
    lines = text.split('\n')
    try:
        start = next(i for i, l in enumerate(lines) if l.startswith('function character_user_job_setup'))
        end = next(i for i in range(start + 1, len(lines)) if re.match(r'^end\s*\r?$', lines[i]))
    except StopIteration:
        return text
    body = lines[start + 1:end]
    kept = [l for l in body if not (BIND.match(l) and l.strip() in known)]
    if len(kept) == len(body):
        return text
    if not any(BIND.match(l) and not l.strip().startswith('--') for l in kept):
        kept = [l for l in kept if not HEADING.match(l)]
    # Collapse the blank lines left behind (two or more in a row become one).
    out = []
    for l in kept:
        if not l.strip() and out and not out[-1].strip():
            continue
        out.append(l)
    return '\n'.join(lines[:start + 1] + out + lines[end:])
