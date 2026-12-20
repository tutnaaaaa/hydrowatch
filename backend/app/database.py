from contextlib import contextmanager
from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool
from app.config import settings

pool = ConnectionPool(
    conninfo=settings.database_url,
    min_size=0,
    max_size=10,
    timeout=20.0,
    kwargs={
        "row_factory": dict_row,
        "prepare_threshold": None,
        "connect_timeout": 15,
    },
)


@contextmanager
def get_db():
    with pool.connection() as conn:
        try:
            yield conn
            conn.commit()
        except Exception:
            conn.rollback()
            raise