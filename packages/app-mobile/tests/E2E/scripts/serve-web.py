import http.server
import gzip
import os
from pathlib import Path
import sys


class Handler(http.server.SimpleHTTPRequestHandler):
    def translate_path(self, path):
        filename = super().translate_path(path)
        self.compressed = False
        if 'gzip' in self.headers.get('Accept-Encoding', '') and Path(filename).suffix in ('.js', '.css', '.wasm') and os.path.isfile(filename + '.gz'):
            self.compressed = True
            return filename + '.gz'
        return filename

    def guess_type(self, path):
        return super().guess_type(path[:-3] if path.endswith('.gz') else path)

    def end_headers(self):
        self.send_header('Cross-Origin-Opener-Policy', 'same-origin')
        self.send_header('Cross-Origin-Embedder-Policy', 'require-corp')
        self.send_header('Cache-Control', 'no-cache')
        self.send_header('Vary', 'Accept-Encoding')
        if getattr(self, 'compressed', False):
            self.send_header('Content-Encoding', 'gzip')
        super().end_headers()


if __name__ == '__main__':
    os.chdir(sys.argv[1])
    for filename in Path('.').rglob('*'):
        if filename.is_file() and filename.suffix in ('.js', '.css', '.wasm'):
            with filename.open('rb') as source, gzip.open(str(filename) + '.gz', 'wb', compresslevel=6) as output:
                output.write(source.read())
    http.server.ThreadingHTTPServer(('0.0.0.0', 8088), Handler).serve_forever()
