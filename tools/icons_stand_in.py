#!/usr/bin/env python3
# The sites Vaector fetches icons from, stood in for on this machine with a few
# icons of each, so that no test reaches a network. Vaector asks it when
# VAECTOR_ICONS_AT says http://127.0.0.1:PORT, for /HOST/PATH.
#   tools/icons_stand_in.py LOG    prints its port; LOG gets a line a request
import http.server
import json
import sys

PATHS = {
    "lucide.dev/api/tags": {"ambulance": ["emergency"], "siren": ["ambulance"], "truck": ["van"]},
    "lucide.dev/api/icon-nodes": {
        "ambulance": [["path", {"d": "M10 10H6"}], ["path", {"d": "M8 8v4"}], ["circle", {"cx": "17", "cy": "18", "r": "2"}]],
        "siren": [["path", {"d": "M7 18v-6a5 5 0 1 1 10 0v6"}]],
        "truck": [["path", {"d": "M14 18V6a2 2 0 0 0-2-2H4"}]]},
    "raw.githubusercontent.com/feathericons/feather/main/src/tags.json": {"truck": ["lorry"]},
    "cdn.jsdelivr.net/npm/feather-icons@4/dist/icons.json": {"truck": "<rect x=\"1\" y=\"3\" width=\"15\" height=\"13\"></rect>"},
    "cdn.jsdelivr.net/npm/css.gg@2.1.1/icons/icons.json": {"bot": [[{"name": "bot", "svg_path": "<svg viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M5 5H19V19H5Z\" fill=\"currentColor\"/></svg>"}]]},
    "raw.githubusercontent.com/simple-icons/simple-icons/develop/data/simple-icons.json":
        [{"title": "GitHub", "hex": "181717", "source": "https://github.example"}, {"title": "Gone", "hex": "000000", "source": "x"}],
    "raw.githubusercontent.com/simple-icons/simple-icons/develop/slugs.md": "| `GitHub` | `github` |\n| `Gone` | `gone` |\n",
    "raw.githubusercontent.com/devicons/devicon/master/devicon.json":
        [{"name": "github", "tags": ["version-control"], "versions": {"svg": ["original"]}}],
    "edent.github.io/SuperTinyIcons/": "<div data-name=\"github\"><strong>GitHub</strong></div>",
    "cdn.simpleicons.org/github": "<svg viewBox=\"0 0 24 24\"><title>GitHub</title><path d=\"M2 2H22V22H2Z\"/></svg>",
    "raw.githubusercontent.com/devicons/devicon/master/icons/github/github-original.svg":
        "<svg viewBox=\"0 0 128 128\"><g fill=\"#181616\"><path d=\"M9 9H99V99H9Z\"/></g></svg>",
    "edent.github.io/SuperTinyIcons/images/svg/github.svg":
        "<svg viewBox=\"0 0 512 512\"><path d=\"m0 0H512V512H0\" fill=\"#181717\"/></svg>",
}


class Site(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        with open(sys.argv[1], "a") as log:
            log.write(self.path + "\n")
        found = PATHS.get(self.path[1:])
        body = b"no" if found is None else (found if isinstance(found, str) else json.dumps(found)).encode()
        self.send_response(404 if found is None else 200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *_args):
        pass


server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Site)
print(server.server_address[1], flush=True)
server.serve_forever()
