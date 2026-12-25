"""Журнал запросов: Nginx передаёт адрес непосредственно подключённого клиента."""
import ipaddress
import logging
import os
from contextlib import contextmanager, closing
from datetime import datetime, timezone
from pathlib import Path

import mysql.connector
from fastapi import FastAPI, Header, HTTPException

app = FastAPI(title="Журнал запросов", docs_url=None, redoc_url=None, openapi_url=None)
log = logging.getLogger("uvicorn.error")
schema = Path(__file__).with_name("schema.sql").read_text(encoding="utf-8").strip()


def db_options():
    fields = {"host": "DB_HOST", "user": "DB_USER", "password": "DB_PASSWORD", "database": "DB_NAME"}
    options = {key: os.environ[var] for key, var in fields.items()}
    if not all(options.values()):
        raise ValueError("empty database setting")
    options.update(port=int(os.getenv("DB_PORT", "3306")), connection_timeout=4,
                   read_timeout=6, write_timeout=6, use_pure=True)
    ca = os.getenv("DB_SSL_CA")
    if ca:
        options.update(ssl_ca=ca, ssl_verify_cert=True, ssl_verify_identity=True)
    else:
        if os.getenv("DB_ALLOW_PLAINTEXT") != "1":
            raise ValueError("no database CA")
        options.update(ssl_disabled=True)
    return options


@contextmanager
def database():
    try:
        with closing(mysql.connector.connect(**db_options())) as db:
            with closing(db.cursor()) as cursor:
                yield db, cursor
    except (mysql.connector.Error, KeyError, ValueError, OSError):
        # Не журналируем DSN, пароль, параметры SQL или текст исключения драйвера.
        log.warning("Операция MySQL недоступна")
        raise HTTPException(503, "База данных недоступна") from None


@app.get("/health")
def health():
    with database() as (_, cur):
        cur.execute("SELECT 1")
        if cur.fetchone() != (1,):
            raise HTTPException(503, "Проверка базы не пройдена")
    return {"status": "ok"}


@app.get("/")
def index(x_real_ip: str | None = Header(default=None)):
    try:
        ip = str(ipaddress.ip_address(x_real_ip or ""))
    except ValueError:
        raise HTTPException(400, "Требуется запрос через Nginx") from None
    now = datetime.now(timezone.utc)
    with database() as (db, cur):
        try:
            insert(cur, now, ip)
        except mysql.connector.Error as e:
            if e.errno != 1146:  # Только отсутствие таблицы; не повторяем неоднозначную запись.
                raise
            cur.execute(schema)
            insert(cur, now, ip)
        row_id = cur.lastrowid
        db.commit()
    return {"id": row_id, "request_date": now.isoformat(), "request_ip": ip}


def insert(cur, now, ip):
    cur.execute("INSERT INTO requests (request_date, request_ip) VALUES (%s, %s)",
                (now.replace(tzinfo=None), ip))


@app.get("/requests")
def recent():
    with database() as (_, cur):
        try:
            cur.execute("SELECT id, request_date, request_ip FROM requests ORDER BY id DESC LIMIT 50")
        except mysql.connector.Error as e:
            if e.errno == 1146:
                return []
            raise
        return [{"id": n, "request_date": stamp.replace(tzinfo=timezone.utc).isoformat(),
                 "request_ip": ip} for n, stamp, ip in cur.fetchall()]
