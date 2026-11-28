"""
DEMO SQL INJECTION (Người 3) — Chapter 30.4

Chạy:   python sqli_demo.py
Mở:     http://127.0.0.1:8000

Chỉ dùng thư viện chuẩn của Python (sqlite3 + http.server), không cần cài thêm gì.
Ứng dụng CỐ Ý có lỗ hổng, chỉ chạy trên máy cá nhân (127.0.0.1) để học.

Bốn chức năng, mỗi chức năng có bản LỖI và bản AN TOÀN:
  1. Đăng nhập      -> SQL manipulation: ' OR 'x'='x   (giống ví dụ 'jake' trong sách)
  2. Tìm nhân viên  -> UNION attack: lấy trộm bảng users
  3. Lọc đầu vào    -> thay ' bằng '' (cách phòng thủ "kém tin cậy" trong sách)
  4. Bản an toàn    -> bind variables / parameterized statement
"""

from __future__ import annotations

import html
import sqlite3
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import parse_qs, urlparse

HOST, PORT = "127.0.0.1", 8000


# ---------------------------------------------------------------------------
# CSDL mẫu (nằm trong RAM, mỗi lần chạy lại là sạch)
# ---------------------------------------------------------------------------
def make_db() -> sqlite3.Connection:
    db = sqlite3.connect(":memory:", check_same_thread=False)
    db.executescript(
        """
        CREATE TABLE users (username TEXT PRIMARY KEY, password TEXT, role TEXT);
        INSERT INTO users VALUES
            ('jake',  'jakespasswd',  'user'),
            ('admin', 'S3cret!Admin', 'admin'),
            ('mary',  'mary2026',     'user');

        CREATE TABLE employee (name TEXT, dept TEXT, phone TEXT);
        INSERT INTO employee VALUES
            ('John Smith',     'Research',       '0901-111-111'),
            ('Franklin Wong',  'Research',       '0901-222-222'),
            ('Alicia Zelaya',  'Administration', '0901-333-333'),
            ('Jennifer Wallace','Administration','0901-444-444'),
            ('James Borg',     'Headquarters',   '0901-555-555');
        """
    )
    return db


DB = make_db()


# ---------------------------------------------------------------------------
# 1. ĐĂNG NHẬP
# ---------------------------------------------------------------------------
def login_vulnerable(username: str, password: str):
    # SAI: ghép chuỗi người dùng nhập thẳng vào câu SQL
    sql = f"SELECT username, role FROM users WHERE username = '{username}' AND password = '{password}'"
    return sql, DB.execute(sql).fetchall()


def login_filtered(username: str, password: str):
    # Lọc đầu vào: thay ' thành ''  (chặn được ví dụ này nhưng không phải cách đáng tin)
    u = username.replace("'", "''")
    p = password.replace("'", "''")
    sql = f"SELECT username, role FROM users WHERE username = '{u}' AND password = '{p}'"
    return sql, DB.execute(sql).fetchall()


def login_safe(username: str, password: str):
    # ĐÚNG: bind variables. Dữ liệu được gửi RIÊNG, không bao giờ trở thành mã SQL
    sql = "SELECT username, role FROM users WHERE username = ? AND password = ?"
    return sql + f"      -- tham số: {[username, password]}", DB.execute(sql, (username, password)).fetchall()


# ---------------------------------------------------------------------------
# 2. TÌM KIẾM NHÂN VIÊN
# ---------------------------------------------------------------------------
def search_vulnerable(keyword: str):
    sql = f"SELECT name, dept, phone FROM employee WHERE name LIKE '%{keyword}%'"
    return sql, DB.execute(sql).fetchall()


def search_safe(keyword: str):
    sql = "SELECT name, dept, phone FROM employee WHERE name LIKE ?"
    return sql + f"      -- tham số: {['%' + keyword + '%']}", DB.execute(sql, (f"%{keyword}%",)).fetchall()


MODES = {
    "login": {"vuln": login_vulnerable, "filter": login_filtered, "safe": login_safe},
    "search": {"vuln": search_vulnerable, "safe": search_safe},
}

# ---------------------------------------------------------------------------
# Giao diện web
# ---------------------------------------------------------------------------
PAGE = """<!doctype html>
<html lang="vi"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Demo SQL Injection</title>
<style>
 body {{ font-family: system-ui, sans-serif; max-width: 960px; margin: 24px auto; padding: 0 16px; background:#f6f7f9; color:#1d2330 }}
 h1 {{ margin-bottom: 4px }} .sub {{ color:#5a6475; margin-top:0 }}
 .card {{ background:#fff; border:1px solid #dde1e7; border-radius:10px; padding:16px 20px; margin:16px 0 }}
 label {{ display:inline-block; min-width:90px }} input[type=text] {{ width: 340px; padding:6px; font-family: monospace }}
 select, button {{ padding:6px 10px }}
 pre {{ background:#111827; color:#e5e7eb; padding:12px; border-radius:8px; white-space:pre-wrap; word-break:break-all }}
 .ok {{ color:#0a7a32; font-weight:600 }} .bad {{ color:#b42318; font-weight:600 }}
 table {{ border-collapse:collapse }} td,th {{ border:1px solid #cfd5dd; padding:4px 10px }}
 code {{ background:#eef1f5; padding:1px 5px; border-radius:4px }}
 .hint li {{ margin:4px 0 }}
</style></head><body>
<h1>Demo SQL Injection</h1>
<p class="sub">Database Security, Chapter 30.4. Chỉ chạy trên máy cá nhân.</p>

<div class="card">
<h2>1. Đăng nhập</h2>
<form method="get" action="/login">
 <p><label>Username</label> <input type="text" name="u" value="{u}"></p>
 <p><label>Password</label> <input type="text" name="p" value="{p}"></p>
 <p><label>Phiên bản</label>
  <select name="mode">
   <option value="vuln" {sel_lv}>LỖI: ghép chuỗi</option>
   <option value="filter" {sel_lf}>Lọc đầu vào (thay ' bằng '')</option>
   <option value="safe" {sel_ls}>AN TOÀN: bind variables</option>
  </select> <button>Đăng nhập</button></p>
</form>
<ul class="hint"><li>Thử: user <code>jake</code>, password <code>' OR 'x'='x</code> (giống ví dụ trong sách)</li>
<li>Thử: user <code>admin' --</code>, password để trống</li></ul>
</div>

<div class="card">
<h2>2. Tìm nhân viên theo tên</h2>
<form method="get" action="/search">
 <p><label>Tên</label> <input type="text" name="q" value="{q}">
  <select name="mode">
   <option value="vuln" {sel_sv}>LỖI: ghép chuỗi</option>
   <option value="safe" {sel_ss}>AN TOÀN: bind variables</option>
  </select> <button>Tìm</button></p>
</form>
<ul class="hint"><li>Thử bình thường: <code>Wong</code></li>
<li>Tấn công UNION: <code>%' UNION SELECT username, password, role FROM users --</code></li>
<li>Dò cấu trúc CSDL (fingerprinting): <code>%' UNION SELECT name, type, sql FROM sqlite_master --</code></li></ul>
</div>

{result}
</body></html>"""


def render_result(sql: str, rows, error: str | None, kind: str) -> str:
    parts = ['<div class="card"><h2>Kết quả</h2><p>Câu SQL thực sự gửi tới CSDL:</p>',
             f"<pre>{html.escape(sql)}</pre>"]
    if error:
        parts.append(f'<p class="bad">Lỗi CSDL: {html.escape(error)}</p>'
                     "<p>(Thông báo lỗi chi tiết như thế này giúp kẻ tấn công dò ra cấu trúc CSDL.)</p>")
    elif kind == "login":
        if rows:
            # Ứng dụng kiểu "có dòng trả về là cho vào" và lấy dòng đầu tiên làm người dùng hiện tại
            parts.append(f'<p class="bad">ĐĂNG NHẬP THÀNH CÔNG, vào hệ thống với tư cách: '
                         f'{html.escape(rows[0][0])} ({html.escape(rows[0][1])})</p>'
                         f"<p>Câu truy vấn trả về {len(rows)} dòng: "
                         f"{html.escape(', '.join(r[0] for r in rows))}</p>")
        else:
            parts.append('<p class="ok">Đăng nhập thất bại: sai username hoặc password.</p>')
    else:
        parts.append(f"<p>{len(rows)} dòng:</p><table><tr><th>Cột 1</th><th>Cột 2</th><th>Cột 3</th></tr>")
        for r in rows:
            parts.append("<tr>" + "".join(f"<td>{html.escape(str(c))}</td>" for c in r) + "</tr>")
        parts.append("</table>")
    parts.append("</div>")
    return "".join(parts)


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        url = urlparse(self.path)
        qs = {k: v[0] for k, v in parse_qs(url.query, keep_blank_values=True).items()}
        kind = url.path.strip("/")
        mode = qs.get("mode", "vuln")
        result = ""

        if kind in MODES and mode in MODES[kind]:
            fn = MODES[kind][mode]
            args = (qs.get("u", ""), qs.get("p", "")) if kind == "login" else (qs.get("q", ""),)
            sql_shown, rows, err = "", [], None
            try:
                sql_shown, rows = fn(*args)
            except sqlite3.Error as e:
                err = str(e)
                # dựng lại câu SQL để hiển thị khi bị lỗi cú pháp
                sql_shown = (f"SELECT username, role FROM users WHERE username = '{args[0]}' AND password = '{args[1]}'"
                             if kind == "login" else
                             f"SELECT name, dept, phone FROM employee WHERE name LIKE '%{args[0]}%'")
            result = render_result(sql_shown, rows, err, kind)
            print(f"[{kind}/{mode}] {sql_shown}", file=sys.stderr)

        def sel(k, m):
            return "selected" if kind == k and mode == m else ""

        body = PAGE.format(
            u=html.escape(qs.get("u", "jake"), quote=True),
            p=html.escape(qs.get("p", ""), quote=True),
            q=html.escape(qs.get("q", ""), quote=True),
            sel_lv=sel("login", "vuln"), sel_lf=sel("login", "filter"), sel_ls=sel("login", "safe"),
            sel_sv=sel("search", "vuln"), sel_ss=sel("search", "safe"),
            result=result,
        ).encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):  # tắt log mặc định cho gọn
        pass


if __name__ == "__main__":
    print(f"Demo SQL Injection đang chạy tại http://{HOST}:{PORT}  (Ctrl+C để dừng)")
    HTTPServer((HOST, PORT), Handler).serve_forever()
