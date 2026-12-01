import http.server, sys
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(s):
        b = s.rfile.read(int(s.headers.get('content-length', 0)))
        open('stats-events.jsonl', 'ab').write(b + b'\n')
        s.send_response(200); s.end_headers(); s.wfile.write(b'{}')
    def log_message(s, *a): pass
http.server.HTTPServer(('127.0.0.1', 8124), H).serve_forever()
