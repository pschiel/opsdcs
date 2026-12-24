#!/usr/bin/env python3
"""Search DCS PDF manuals through a local SQLite full-text index. Indexing requires pypdfium2.

index      add new and changed manuals, and drop deleted ones
search     find pages; returns paths, page numbers, and snippets
page       print the full text of indexed pages
summarize  print excerpts around matches, for summarizing and citing
list       list indexed manuals

Scope: English manuals under Doc/ and Mods/{aircraft,tech}/*/Doc*/ in $DCS_GAME_ROOT and Saved Games;
campaign documents and translations are excluded (--all-languages adds translations). Add other
documents with index --pdf PATH or index --root FOLDER.
Database: opsdcs/pdf_index.sqlite under %LOCALAPPDATA% (Windows) or $XDG_CACHE_HOME/~/.cache
(Linux); --db overrides it. Run index when it does not exist or a command warns that PDFs changed;
unchanged manuals are skipped.
Queries use SQLite FTS5 syntax (OR, NEAR(a b, 5), "phrase"); plain words also work. page --path must
match exactly one PDF. Scan/image-only PDFs need OCR before indexing.
"""

import argparse
from datetime import datetime, timezone
import os
from pathlib import Path
import re
import sqlite3
import sys

CACHE_ROOT = Path(os.environ.get("LOCALAPPDATA") or os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache")
DEFAULT_DB = CACHE_ROOT / "opsdcs" / "pdf_index.sqlite"
MANUAL_PATTERNS = (
    "[Dd]oc*/*.pdf",
    "Mods/aircraft/*/[Dd]oc*/*.pdf",
    "Mods/tech/*/[Dd]oc*/*.pdf",
)
TRANSLATED = re.compile(r"[ _-](CN|CS|CZ|DE|ES|FR|IT|JP|KO|PL|PT|RU)(?=[ _.-])")
SCHEMA = """
CREATE TABLE IF NOT EXISTS docs (
    id INTEGER PRIMARY KEY,
    path TEXT NOT NULL UNIQUE,
    mtime_ns INTEGER NOT NULL,
    size_bytes INTEGER NOT NULL,
    page_count INTEGER NOT NULL,
    indexed_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS pages (
    id INTEGER PRIMARY KEY,
    doc_id INTEGER NOT NULL REFERENCES docs(id) ON DELETE CASCADE,
    page_no INTEGER NOT NULL,
    text TEXT NOT NULL,
    UNIQUE(doc_id, page_no)
);
CREATE VIRTUAL TABLE IF NOT EXISTS pages_fts USING fts5(
    text, content='pages', content_rowid='id', tokenize='unicode61'
);
"""


def connect(db, create=False):
    if not create and not db.exists():
        raise SystemExit(f"{db} does not exist; run the index command first")
    db.parent.mkdir(parents=True, exist_ok=True)
    connection = sqlite3.connect(db)
    connection.row_factory = sqlite3.Row
    connection.execute("PRAGMA foreign_keys = ON")
    connection.executescript(SCHEMA)
    return connection


def extract_pages(pdf):
    try:
        import pypdfium2
    except ImportError:
        raise SystemExit("indexing needs pypdfium2; run: python -m pip install pypdfium2")
    document = pypdfium2.PdfDocument(str(pdf))
    try:
        pages = []
        for index in range(len(document)):
            page = document[index]
            text_page = page.get_textpage()
            pages.append(text_page.get_text_bounded().replace("\r\n", "\n").replace("￾\n", ""))
            text_page.close()
            page.close()
        return pages
    finally:
        document.close()


def default_roots():
    profile = os.environ.get("USERPROFILE") or str(Path.home())
    roots = [Path(profile) / "Saved Games" / "DCS"]
    if os.environ.get("DCS_GAME_ROOT"):
        roots.insert(0, Path(os.environ["DCS_GAME_ROOT"]))
    return roots


def find_manuals(roots, all_languages):
    found = set()
    for root in roots:
        for pattern in MANUAL_PATTERNS:
            found.update(path.resolve() for path in root.glob(pattern) if path.is_file())
    return sorted(path for path in found if all_languages or not TRANSLATED.search(path.name))


def index_pdf(connection, pdf):
    """Index a PDF if it is new or changed. Return whether it was indexed."""
    stat = pdf.stat()
    known = connection.execute("SELECT mtime_ns, size_bytes FROM docs WHERE path = ?",
                               (pdf.as_posix(),)).fetchone()
    if known and (known["mtime_ns"], known["size_bytes"]) == (stat.st_mtime_ns, stat.st_size):
        return False
    pages = extract_pages(pdf)
    connection.execute("DELETE FROM docs WHERE path = ?", (pdf.as_posix(),))
    cursor = connection.execute(
        "INSERT INTO docs(path, mtime_ns, size_bytes, page_count, indexed_at) VALUES(?, ?, ?, ?, ?)",
        (pdf.as_posix(), stat.st_mtime_ns, stat.st_size, len(pages),
         datetime.now(timezone.utc).isoformat()),
    )
    connection.executemany("INSERT INTO pages(doc_id, page_no, text) VALUES(?, ?, ?)",
                           ((cursor.lastrowid, number, text) for number, text in enumerate(pages, 1)))
    return True


def cmd_index(args):
    connection = connect(args.db, create=True)
    manuals = [path.resolve() for path in args.pdf]
    if args.root or not args.pdf:
        manuals += find_manuals(args.root or default_roots(), args.all_languages)
    if not manuals:
        raise SystemExit("no PDFs found; set DCS_GAME_ROOT or pass --root or --pdf")

    indexed = failed = 0
    for pdf in manuals:
        try:
            changed = index_pdf(connection, pdf)
        except Exception as error:
            print(f"[error] {pdf}: {error}", flush=True)
            failed += 1
            continue
        if changed:
            indexed += 1
            print(f"[indexed] {pdf}", flush=True)

    removed = 0
    for row in connection.execute("SELECT path FROM docs").fetchall():
        if not Path(row["path"]).exists():
            connection.execute("DELETE FROM docs WHERE path = ?", (row["path"],))
            removed += 1
            print(f"[removed] {row['path']}", flush=True)

    if indexed or removed:
        connection.execute("INSERT INTO pages_fts(pages_fts) VALUES('rebuild')")
    connection.commit()
    print(f"indexed={indexed} removed={removed} errors={failed} unchanged={len(manuals) - indexed - failed}")
    return 1 if failed else 0


def warn_if_stale(connection):
    stale = 0
    for row in connection.execute("SELECT path, mtime_ns, size_bytes FROM docs"):
        try:
            stat = os.stat(row["path"])
        except OSError:
            stale += 1
            continue
        stale += (stat.st_mtime_ns, stat.st_size) != (row["mtime_ns"], row["size_bytes"])
    if stale:
        print(f"warning: {stale} indexed PDFs changed or moved; run the index command", file=sys.stderr)


def find_hits(connection, query, path, limit):
    sql = """
        SELECT d.path, p.page_no, p.text, snippet(pages_fts, 0, '[', ']', ' ... ', 22) AS snippet
        FROM pages_fts
        JOIN pages p ON p.id = pages_fts.rowid
        JOIN docs d ON d.id = p.doc_id
        WHERE pages_fts MATCH ? AND d.path LIKE '%' || ? || '%'
        ORDER BY bm25(pages_fts)
        LIMIT ?
    """
    try:
        return connection.execute(sql, (query, path or "", limit)).fetchall()
    except sqlite3.OperationalError:
        # Plain text such as F-16C is invalid FTS syntax; search for its words literally.
        literal = " ".join('"' + word.replace('"', '""') + '"' for word in query.split())
        return connection.execute(sql, (literal, path or "", limit)).fetchall()


def cmd_search(args):
    connection = connect(args.db)
    warn_if_stale(connection)
    hits = find_hits(connection, args.query, args.path, args.limit)
    if not hits:
        print("No matches.")
        return 1
    for number, hit in enumerate(hits, 1):
        print(f"{number}. {hit['path']}#page={hit['page_no']}")
        print("   " + " ".join(hit["snippet"].split()))
    return 0


def excerpt(text, query, context):
    words = [word for word in re.findall(r"[\w/-]+", query)
             if len(word) >= 3 and word not in ("AND", "OR", "NOT", "NEAR")]
    lines = [line.rstrip() for line in text.splitlines()]
    if not words:
        return "\n".join(lines[:12])
    pattern = re.compile("|".join(map(re.escape, words)), re.IGNORECASE)
    matches = [index for index, line in enumerate(lines) if pattern.search(line)][:6]
    if not matches:
        return "\n".join(lines[:12])
    keep = sorted({line for match in matches
                   for line in range(max(0, match - context), min(len(lines), match + context + 1))})
    output = []
    for previous, line in zip([None, *keep], keep):
        if previous is not None and line != previous + 1:
            output.append("...")
        output.append(lines[line])
    return "\n".join(output)


def cmd_summarize(args):
    connection = connect(args.db)
    warn_if_stale(connection)
    hits = find_hits(connection, args.query, args.path, args.limit)
    if not hits:
        print("No matches.")
        return 1
    for number, hit in enumerate(hits, 1):
        print(f"\n[{number}] {hit['path']}#page={hit['page_no']}")
        print(excerpt(hit["text"], args.query, args.context_lines))
    return 0


def cmd_page(args):
    connection = connect(args.db)
    warn_if_stale(connection)
    docs = connection.execute("SELECT id, path, page_count FROM docs WHERE path LIKE '%' || ? || '%'",
                              (args.path,)).fetchall()
    if len(docs) != 1:
        matches = "\n".join(f"  {doc['path']}" for doc in docs) or "  none"
        raise SystemExit(f"--path must match one indexed PDF; it matched:\n{matches}")
    first = args.page
    last = args.to or first
    rows = connection.execute(
        "SELECT page_no, text FROM pages WHERE doc_id = ? AND page_no BETWEEN ? AND ? ORDER BY page_no",
        (docs[0]["id"], first, last),
    ).fetchall()
    if not rows:
        raise SystemExit(f"{docs[0]['path']} has pages 1-{docs[0]['page_count']}")
    for row in rows:
        print(f"--- {docs[0]['path']}#page={row['page_no']}")
        print(row["text"])
    return 0


def cmd_list(args):
    connection = connect(args.db)
    docs = connection.execute(
        "SELECT path, page_count, indexed_at FROM docs WHERE path LIKE '%' || ? || '%' ORDER BY path",
        (args.path or "",),
    ).fetchall()
    for doc in docs:
        print(f"{doc['path']} ({doc['page_count']} pages, indexed {doc['indexed_at'][:10]})")
    print(f"Indexed PDFs: {len(docs)}")
    warn_if_stale(connection)
    return 0


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")

    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--db", type=Path, default=DEFAULT_DB, help="default: %(default)s")
    commands = parser.add_subparsers(dest="command", required=True)

    index = commands.add_parser("index", help="default: English manuals under the DCS install and Saved Games")
    index.add_argument("--pdf", type=Path, action="append", default=[], help="index one PDF (repeatable)")
    index.add_argument("--root", type=Path, action="append", help="scan this folder for manuals (repeatable)")
    index.add_argument("--all-languages", action="store_true", help="include translated manuals")
    index.set_defaults(handler=cmd_index)

    search = commands.add_parser("search", help="query uses FTS5 syntax, or plain words")
    search.add_argument("query")
    search.add_argument("--path", help="only PDFs whose path contains this text")
    search.add_argument("--limit", type=int, default=10)
    search.set_defaults(handler=cmd_search)

    summarize = commands.add_parser("summarize")
    summarize.add_argument("query")
    summarize.add_argument("--path", help="only PDFs whose path contains this text")
    summarize.add_argument("--limit", type=int, default=8)
    summarize.add_argument("--context-lines", type=int, default=2)
    summarize.set_defaults(handler=cmd_summarize)

    page = commands.add_parser("page")
    page.add_argument("--path", required=True, help="text matching exactly one indexed PDF path")
    page.add_argument("--page", type=int, required=True)
    page.add_argument("--to", type=int, help="last page of a range")
    page.set_defaults(handler=cmd_page)

    listing = commands.add_parser("list")
    listing.add_argument("--path", help="only PDFs whose path contains this text")
    listing.set_defaults(handler=cmd_list)

    args = parser.parse_args()
    return args.handler(args)


if __name__ == "__main__":
    sys.exit(main())
