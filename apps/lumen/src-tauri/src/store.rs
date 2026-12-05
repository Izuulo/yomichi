//! Local SQLite database at `~/.local/share/lumen/lumen.db`.
//! For now it holds the usage log; history tables join it later.

use rusqlite::{params, Connection};
use serde::Serialize;
use std::path::{Path, PathBuf};

/// One finished (or stopped, or failed) turn's spend. Not linked to history,
/// so clearing history never loses stats.
#[derive(Debug, Clone, PartialEq)]
pub struct UsageRow {
    /// Unix seconds.
    pub at: i64,
    pub is_follow_up: bool,
    pub search_provider: String,
    pub answer_provider: String,
    pub model: String,
    pub searches: u32,
    pub pages: u32,
    pub tokens_in: u64,
    pub tokens_out: u64,
    pub cached_tokens: u64,
    /// Token counts were guessed from text length (the answer was stopped early).
    pub estimated: bool,
    /// `None` when a price wasn't known.
    pub cost_usd: Option<f64>,
}

#[derive(Debug, Clone, Default, PartialEq, Serialize)]
pub struct Period {
    pub cost_usd: f64,
    pub searches: u64,
    /// Some rows in this period had no known price, so `cost_usd` is a floor.
    pub missing_prices: bool,
}

#[derive(Debug, Clone, Default, PartialEq, Serialize)]
pub struct Stats {
    pub today: Period,
    pub month: Period,
    pub all_time: Period,
    pub follow_ups: u64,
    pub tokens_in: u64,
    pub tokens_out: u64,
    pub estimated: bool,
    /// Searches per search provider, most first.
    pub by_provider: Vec<(String, u64)>,
}

pub fn path() -> PathBuf {
    dirs::data_dir()
        .unwrap_or_else(|| PathBuf::from("."))
        .join("lumen")
        .join("lumen.db")
}

pub fn open(path: &Path) -> rusqlite::Result<Connection> {
    if let Some(dir) = path.parent() {
        let _ = std::fs::create_dir_all(dir);
    }
    let conn = Connection::open(path)?;
    migrate(&conn)?;
    Ok(conn)
}

fn migrate(conn: &Connection) -> rusqlite::Result<()> {
    let version: i64 = conn.query_row("PRAGMA user_version", [], |r| r.get(0))?;
    if version < 1 {
        conn.execute_batch(
            "BEGIN;
             CREATE TABLE usage (
               id INTEGER PRIMARY KEY,
               at INTEGER NOT NULL,
               is_follow_up INTEGER NOT NULL,
               search_provider TEXT NOT NULL,
               answer_provider TEXT NOT NULL,
               model TEXT NOT NULL,
               searches INTEGER NOT NULL,
               pages INTEGER NOT NULL,
               tokens_in INTEGER NOT NULL,
               tokens_out INTEGER NOT NULL,
               cached_tokens INTEGER NOT NULL,
               estimated INTEGER NOT NULL,
               cost_usd REAL
             );
             CREATE INDEX usage_at ON usage(at);
             PRAGMA user_version = 1;
             COMMIT;",
        )?;
    }
    Ok(())
}

pub fn record(conn: &Connection, row: &UsageRow) -> rusqlite::Result<()> {
    conn.execute(
        "INSERT INTO usage (at, is_follow_up, search_provider, answer_provider, model, searches,
           pages, tokens_in, tokens_out, cached_tokens, estimated, cost_usd)
         VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12)",
        params![
            row.at,
            row.is_follow_up,
            row.search_provider,
            row.answer_provider,
            row.model,
            row.searches,
            row.pages,
            row.tokens_in as i64,
            row.tokens_out as i64,
            row.cached_tokens as i64,
            row.estimated,
            row.cost_usd
        ],
    )?;
    Ok(())
}

/// Totals as of `now` (unix seconds). Today and this month follow local time.
pub fn stats(conn: &Connection, now: i64) -> rusqlite::Result<Stats> {
    let period = |filter: &str| -> rusqlite::Result<Period> {
        conn.query_row(
            &format!(
                "SELECT COALESCE(SUM(cost_usd), 0), COALESCE(SUM(searches), 0),
                        COALESCE(SUM(cost_usd IS NULL), 0) > 0
                 FROM usage WHERE {filter}"
            ),
            params![now],
            |r| {
                Ok(Period {
                    cost_usd: r.get(0)?,
                    searches: r.get::<_, i64>(1)? as u64,
                    missing_prices: r.get(2)?,
                })
            },
        )
    };
    let day = "date(at, 'unixepoch', 'localtime') = date(?1, 'unixepoch', 'localtime')";
    let month = "strftime('%Y-%m', at, 'unixepoch', 'localtime') = strftime('%Y-%m', ?1, 'unixepoch', 'localtime')";
    let mut stats = Stats {
        today: period(day)?,
        month: period(month)?,
        all_time: period("?1 = ?1")?,
        ..Stats::default()
    };
    (
        stats.follow_ups,
        stats.tokens_in,
        stats.tokens_out,
        stats.estimated,
    ) = conn.query_row(
        "SELECT COALESCE(SUM(is_follow_up), 0), COALESCE(SUM(tokens_in), 0),
                COALESCE(SUM(tokens_out), 0), COALESCE(MAX(estimated), 0)
         FROM usage",
        [],
        |r| {
            Ok((
                r.get::<_, i64>(0)? as u64,
                r.get::<_, i64>(1)? as u64,
                r.get::<_, i64>(2)? as u64,
                r.get(3)?,
            ))
        },
    )?;
    let mut by = conn.prepare(
        "SELECT search_provider, SUM(searches) AS n FROM usage
         GROUP BY search_provider ORDER BY n DESC, search_provider",
    )?;
    stats.by_provider = by
        .query_map([], |r| Ok((r.get(0)?, r.get::<_, i64>(1)? as u64)))?
        .collect::<Result<_, _>>()?;
    Ok(stats)
}

#[cfg(test)]
mod tests {
    use super::*;

    const DAY: i64 = 86_400;

    fn row(at: i64, cost: Option<f64>) -> UsageRow {
        UsageRow {
            at,
            is_follow_up: false,
            search_provider: "perplexity".into(),
            answer_provider: "perplexity".into(),
            model: "m".into(),
            searches: 1,
            pages: 4,
            tokens_in: 100,
            tokens_out: 20,
            cached_tokens: 0,
            estimated: false,
            cost_usd: cost,
        }
    }

    #[test]
    fn empty_database_has_zero_stats() {
        let dir = tempfile::tempdir().unwrap();
        let conn = open(&dir.path().join("sub/lumen.db")).unwrap();
        assert_eq!(stats(&conn, 1_000_000).unwrap(), Stats::default());
    }

    #[test]
    fn migration_runs_once() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("lumen.db");
        record(&open(&p).unwrap(), &row(5, Some(0.001))).unwrap();
        let conn = open(&p).unwrap();
        assert_eq!(stats(&conn, 5).unwrap().all_time.searches, 1);
    }

    #[test]
    fn sums_by_period_and_provider() {
        let dir = tempfile::tempdir().unwrap();
        let conn = open(&dir.path().join("db")).unwrap();
        // Midday, so "today" doesn't depend on the test machine's timezone.
        let now = 1_796_000_000 - 1_796_000_000 % DAY + DAY / 2;
        record(&conn, &row(now, Some(0.001))).unwrap();
        record(
            &conn,
            &UsageRow {
                is_follow_up: true,
                estimated: true,
                ..row(now - 60, None)
            },
        )
        .unwrap();
        record(&conn, &row(now - 400 * DAY, Some(0.5))).unwrap();
        record(
            &conn,
            &UsageRow {
                search_provider: "exa".into(),
                ..row(now - 400 * DAY, Some(0.25))
            },
        )
        .unwrap();

        let s = stats(&conn, now).unwrap();
        assert_eq!(
            s.today,
            Period {
                cost_usd: 0.001,
                searches: 2,
                missing_prices: true
            }
        );
        assert_eq!(s.month.searches, 2);
        assert_eq!(s.all_time.searches, 4);
        assert!((s.all_time.cost_usd - 0.751).abs() < 1e-9);
        assert_eq!(
            (s.follow_ups, s.tokens_in, s.tokens_out, s.estimated),
            (1, 400, 80, true)
        );
        assert_eq!(
            s.by_provider,
            vec![("perplexity".into(), 3), ("exa".into(), 1)]
        );
    }
}
