import concurrent.futures
import json
import threading
import unittest
from urllib.error import HTTPError
from urllib.request import urlopen

from score_fixture import make_server


class ScoreFixtureTests(unittest.TestCase):
    def setUp(self):
        self.server = make_server(0)
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()
        self.base = f"http://127.0.0.1:{self.server.server_port}"

    def tearDown(self):
        self.server.shutdown()
        self.server.server_close()
        self.thread.join()

    def body(self, path):
        with urlopen(self.base + path, timeout=5) as response:
            return json.load(response)

    def test_newer_http_response_precedes_older_response(self):
        with concurrent.futures.ThreadPoolExecutor() as pool:
            old = pool.submit(self.body, "/score/demo/A")
            self.assertEqual(self.body("/score/demo/B"), {"points": 45, "total": 60, "image": "dusk"})
            self.assertFalse(old.done())
            self.body("/release/demo")
            self.assertEqual(old.result(), {"points": 3, "total": 4, "image": "dawn"})

    def test_invalid_payload_and_no_cross_session_release(self):
        self.assertEqual(self.body("/score/demo/C")["total"], 0)
        with self.assertRaises(HTTPError) as error:
            self.body("/score/demo/Z")
        self.assertEqual(error.exception.code, 404)
        with concurrent.futures.ThreadPoolExecutor() as pool:
            old = pool.submit(self.body, "/score/demo/A")
            self.body("/release/other")
            self.assertFalse(old.done())
            self.body("/release/demo")
            old.result()

    def test_refresh_fixture_boundaries_travel_over_http(self):
        self.assertEqual(self.body("/score/edge/D")["points"], 1)
        self.assertEqual(self.body("/score/edge/E")["points"], 149)
        self.assertNotIn("total", self.body("/score/edge/G"))
        self.assertIs(self.body("/score/edge/H")["points"], True)
        with self.assertRaises(HTTPError) as error:
            self.body("/score/edge/F")
        self.assertEqual(error.exception.code, 503)
