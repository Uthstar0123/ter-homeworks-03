"""Логика обработчиков без реального MySQL; для интеграции см. README."""
import importlib.util
import os
import sys
import types
import unittest
from contextlib import contextmanager
from pathlib import Path
from unittest.mock import Mock, patch

if importlib.util.find_spec("mysql") is None:
    mysql = types.ModuleType("mysql")
    mysql.connector = types.ModuleType("mysql.connector")
    mysql.connector.Error = type("DriverError", (Exception,), {})
    mysql.connector.connect = Mock()
    sys.modules.update({"mysql": mysql, "mysql.connector": mysql.connector})
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import main


class Journal(unittest.TestCase):
    def test_write_and_commit(self):
        db, cur = Mock(), Mock(lastrowid=17)
        @contextmanager
        def fake():
            yield db, cur
        with patch.object(main, "database", fake):
            result = main.index("192.0.2.1")
        self.assertEqual(result["id"], 17)
        sql, params = cur.execute.call_args.args
        self.assertNotIn("192.0.2.1", sql)
        self.assertEqual(params[1], result["request_ip"])
        db.commit.assert_called_once()

    def test_db_failure(self):
        with patch.object(main, "db_options", return_value={}), patch.object(main.mysql.connector, "connect", side_effect=main.mysql.connector.Error("sensitive")):
            with self.assertRaises(main.HTTPException) as ex:
                main.health()
            self.assertEqual((ex.exception.status_code, ex.exception.detail), (503, "База данных недоступна"))

    def test_tls(self):
        with patch.dict(os.environ, dict(DB_HOST="host", DB_USER="user", DB_PASSWORD="example", DB_NAME="journal"), clear=True):
            with self.assertRaises(ValueError):
                main.db_options()
            os.environ["DB_SSL_CA"] = "/ca"
            self.assertTrue(main.db_options()["ssl_verify_identity"])
            self.assertTrue(main.db_options()["ssl_verify_cert"])

    def test_reject_invalid_ip(self):
        with self.assertRaises(main.HTTPException) as ex:
            main.index("not an ip")
        self.assertEqual(ex.exception.status_code, 400)
