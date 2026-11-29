"""Demo SQL Injection tối giản, chỉ dùng thư viện chuẩn Python.

Chạy: python sqli_demo.py
Mở: http://127.0.0.1:8000
Tài khoản mẫu: jake / jakespasswd
Cố ý ghép chuỗi SQL để học SQL Injection; chỉ chạy trên máy cá nhân.
"""

import html
import sqlite3
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import parse_qs

HOST, PORT = "127.0.0.1", 8000
DB = sqlite3.connect(":memory:")
DB.executescript("""
    CREATE TABLE users (username TEXT, password TEXT, role TEXT);
    INSERT INTO users VALUES
        ('jake', 'jakespasswd', 'user'),
        ('admin', 'S3cret!Admin', 'admin'),
        ('mary', 'mary2026', 'user');
""")

PAGE = """<!doctype html>
<html lang="vi">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Demo SQL Injection</title>
<style>
body {{ font-family: Arial, sans-serif; max-width: 600px; margin: 40px auto; padding: 0 16px; }}
label {{ display: block; margin: 12px 0; }}
input {{ display: block; padding: 6px; margin-top: 4px; }}
button {{ padding: 6px 12px; }}
pre {{ white-space: pre-wrap; overflow-wrap: anywhere; background: #f3f3f3; padding: 12px; }}
table {{ border-collapse: collapse; }}
th, td {{ border: 1px solid #aaa; padding: 6px 12px; text-align: left; }}
</style>
</head>
<body>
<h1>Demo SQL Injection</h1>
<form method="post" action="/login">
<label>Username<input name="username" value="{username}"></label>
<label>Password<input type="password" name="password"></label>
<button type="submit">Đăng nhập</button>
</form>
<h2>Kết quả truy vấn</h2>
{result}
</body>
</html>
"""


class Handler(BaseHTTPRequestHandler):
    def show_page(self, username="", result="<p>Chưa có truy vấn.</p>"):
        body = PAGE.format(username=html.escape(username, quote=True), result=result).encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        self.show_page()

    def do_POST(self):
        if self.path != "/login":
            self.send_error(404)
            return
        data = self.rfile.read(int(self.headers.get("Content-Length", 0))).decode("utf-8")
        fields = parse_qs(data, keep_blank_values=True)
        username = fields.get("username", [""])[0]
        password = fields.get("password", [""])[0]

        # Cố ý ghép trực tiếp đầu vào để minh họa SQL Injection.
        sql = f"SELECT username, role FROM users WHERE username = '{username}' AND password = '{password}'"
        result = f"<pre>{html.escape(sql)}</pre>"
        try:
            rows = DB.execute(sql).fetchall()
            if rows:
                result += "<table><tr><th>username</th><th>role</th></tr>"
                for row in rows:
                    result += "<tr>" + "".join(f"<td>{html.escape(str(value))}</td>" for value in row) + "</tr>"
                result += "</table>"
            else:
                result += "<p>0 dòng trả về.</p>"
        except sqlite3.Error as error:
            result += f"<p>Lỗi SQL: {html.escape(str(error))}</p>"
        self.show_page(username, result)

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    print(f"Mở http://{HOST}:{PORT} (Ctrl+C để dừng)")
    HTTPServer((HOST, PORT), Handler).serve_forever()
