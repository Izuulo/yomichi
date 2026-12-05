pub mod answer;
pub mod error;
pub mod keys;
pub mod pipeline;
pub mod search;
pub mod settings;
pub mod store;
#[cfg(test)]
mod test_server;
mod theme;

use futures_util::future::{AbortHandle, AbortRegistration, Abortable};
use std::collections::{BTreeMap, HashMap};
use std::sync::Mutex;
use tauri::{AppHandle, Emitter, Manager};

fn provider(id: &str) -> Result<keys::Provider, String> {
    keys::Provider::from_id(id).ok_or_else(|| format!("Unknown provider {id}"))
}

/// Where each provider's key comes from. Never returns the keys themselves.
#[tauri::command]
fn key_status() -> BTreeMap<&'static str, keys::KeySource> {
    keys::Provider::ALL
        .into_iter()
        .map(|p| (p.id(), keys::resolve(&keys::SystemKeyring, p).1))
        .collect()
}

#[tauri::command]
fn set_key(provider_id: String, key: String) -> Result<(), String> {
    let key = keys::ApiKey::new(key).ok_or("The key is empty")?;
    keys::KeyStore::set(&keys::SystemKeyring, provider(&provider_id)?, &key)
        .map_err(|e| format!("Couldn't save to the system keyring: {e}"))
}

#[tauri::command]
fn clear_key(provider_id: String) -> Result<(), String> {
    keys::KeyStore::delete(&keys::SystemKeyring, provider(&provider_id)?)
        .map_err(|e| format!("Couldn't remove from the system keyring: {e}"))
}

#[tauri::command]
fn get_settings() -> settings::Settings {
    settings::load(&settings::path())
}

#[tauri::command]
fn set_settings(new: settings::Settings) -> Result<settings::Settings, String> {
    let new = new.sanitized();
    settings::save(&settings::path(), &new).map_err(|e| format!("Couldn't save settings: {e}"))?;
    Ok(new)
}

/// Perplexity Orchestrator models this key can call, with prices.
#[tauri::command]
async fn list_models() -> Result<Vec<answer::orchestrator::ModelInfo>, String> {
    let key = keys::resolve(&keys::SystemKeyring, keys::Provider::Perplexity)
        .0
        .ok_or("Add a Perplexity key first")?;
    answer::orchestrator::Orchestrator::new(reqwest::Client::new(), key)
        .list_models()
        .await
        .map_err(|e| e.to_string())
}

#[tauri::command]
fn get_theme() -> BTreeMap<String, String> {
    theme::load(&theme::watch::kitty_conf_path()).css_vars()
}

/// Turns in flight, so the window can stop one.
#[derive(Default)]
struct Turns {
    running: Mutex<HashMap<u64, AbortHandle>>,
}

/// The usage and history database, if it could be opened.
struct Db(Mutex<Option<rusqlite::Connection>>);

/// Orchestrator prices, fetched once per run for working out turn costs.
#[derive(Default)]
struct Prices(Mutex<Option<Vec<answer::orchestrator::ModelInfo>>>);

#[derive(Clone, serde::Serialize)]
struct TurnMessage {
    turn_id: u64,
    #[serde(flatten)]
    event: pipeline::TurnEvent,
}

fn key_for(p: keys::Provider) -> Result<keys::ApiKey, error::ProviderError> {
    keys::resolve(&keys::SystemKeyring, p)
        .0
        .ok_or(error::ProviderError::MissingKey(p.name()))
}

fn now() -> i64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_secs() as i64)
        .unwrap_or(0)
}

/// Runs `f` on the database, if it's open, logging failures as `what`.
fn with_db<T>(
    app: &AppHandle,
    what: &str,
    f: impl FnOnce(&mut rusqlite::Connection) -> rusqlite::Result<T>,
) -> Option<T> {
    let state = app.state::<Db>();
    let mut conn = state.0.lock().unwrap();
    match f(conn.as_mut()?) {
        Ok(v) => Some(v),
        Err(err) => {
            eprintln!("lumen: couldn't {what}: {err}");
            None
        }
    }
}

/// Runs one turn of a conversation, emitting `turn` events, and saves it to
/// history: as `streaming` when it starts, then however it ended.
async fn run_turn(
    app: AppHandle,
    turn_id: u64,
    chat: ChatPlace,
    question: String,
    history: Vec<pipeline::PastTurn>,
    stop: AbortRegistration,
) {
    let row = with_db(&app, "save the turn", |c| {
        store::begin_turn(c, chat.conversation_id, chat.position, &question, now())
    });
    let mut transcript = pipeline::Transcript::default();
    let mut emit = |event: pipeline::TurnEvent| {
        transcript.observe(&event);
        let _ = app.emit("turn", TurnMessage { turn_id, event });
    };
    answer_turn(&app, &question, &history, stop, &mut emit).await;
    let Some(row) = row else { return };
    let (error_kind, error_message) = transcript.error.clone().unzip();
    let end = store::TurnEnd {
        answer: transcript.text.clone(),
        sources_json: serde_json::to_string(&transcript.sources).unwrap_or_else(|_| "[]".into()),
        status: transcript.status(),
        error_kind,
        error_message,
    };
    with_db(&app, "save the answer", |c| {
        store::finish_turn(c, row, &end)
    });
}

/// Answers with the providers chosen in settings, then logs what it used,
/// whether it finished, failed or was stopped.
async fn answer_turn(
    app: &AppHandle,
    question: &str,
    history: &[pipeline::PastTurn],
    stop: AbortRegistration,
    emit: &mut (dyn FnMut(pipeline::TurnEvent) + Send),
) {
    let s = settings::load(&settings::path());
    let unbuilt = |what: &str| pipeline::TurnEvent::Error {
        kind: "not_built".into(),
        message: format!("{what} isn't built yet — pick Perplexity in settings"),
        action: Some("settings".into()),
    };
    if s.search_provider != "perplexity" {
        return emit(unbuilt("Exa search"));
    }
    if s.answer_provider != "perplexity" {
        return emit(unbuilt("Gemini answers"));
    }
    let key = match key_for(keys::Provider::Perplexity) {
        Ok(key) => key,
        Err(err) => return emit(pipeline::TurnEvent::from_error(&err)),
    };
    let client = reqwest::Client::new();
    let search = search::perplexity::PerplexitySearch::new(client.clone(), key.clone());
    let answer = answer::orchestrator::Orchestrator::new(client, key);
    let config = pipeline::TurnConfig {
        model: &s.perplexity_model,
        results: s.results,
        depth: if s.depth == "deep" {
            search::Depth::Deep
        } else {
            search::Depth::Fast
        },
    };
    let mut record = pipeline::TurnRecord::default();
    let turn = pipeline::run_turn(
        &search,
        &answer,
        &config,
        history,
        question,
        &mut record,
        emit,
    );
    let _ = Abortable::new(turn, stop).await;

    if !record.searched {
        return;
    }
    let usage = record.usage_or_estimate();
    let answer_cost = match &usage {
        None => Some(0.0),
        Some((u, _)) => price_of(app, &answer, &s.perplexity_model)
            .await
            .and_then(|m| answer::orchestrator::cost(u, &m)),
    };
    let (u, estimated) = usage.unwrap_or_default();
    let row = store::UsageRow {
        at: now(),
        is_follow_up: !history.is_empty(),
        search_provider: s.search_provider.clone(),
        answer_provider: s.answer_provider.clone(),
        model: s.perplexity_model.clone(),
        searches: 1,
        pages: record.pages,
        tokens_in: u.tokens_in,
        tokens_out: u.tokens_out,
        cached_tokens: u.cached_tokens,
        estimated,
        cost_usd: record.search_cost.zip(answer_cost).map(|(a, b)| a + b),
    };
    with_db(app, "log usage", |c| store::record(c, &row));
}

/// The model's prices, fetching the catalogue once if it isn't cached yet.
async fn price_of(
    app: &AppHandle,
    answer: &answer::orchestrator::Orchestrator,
    model: &str,
) -> Option<answer::orchestrator::ModelInfo> {
    let find =
        |list: &Vec<answer::orchestrator::ModelInfo>| list.iter().find(|m| m.id == model).cloned();
    if let Some(list) = app.state::<Prices>().0.lock().unwrap().as_ref() {
        return find(list);
    }
    let list = answer.list_models().await.ok()?;
    let found = find(&list);
    *app.state::<Prices>().0.lock().unwrap() = Some(list);
    found
}

/// Where a turn goes in history: its conversation (chosen by the window,
/// created on its first turn) and its index there.
struct ChatPlace {
    conversation_id: i64,
    position: u32,
}

/// Starts a turn under the window-chosen `turn_id`; progress arrives as `turn` events.
/// The turn is saved at `position` in `conversation_id`, replacing any turns from there on.
#[tauri::command]
fn ask(
    app: AppHandle,
    turns: tauri::State<'_, Turns>,
    turn_id: u64,
    conversation_id: i64,
    position: u32,
    question: String,
    history: Vec<pipeline::PastTurn>,
) {
    let (handle, stop) = AbortHandle::new_pair();
    turns.running.lock().unwrap().insert(turn_id, handle);
    let chat = ChatPlace {
        conversation_id,
        position,
    };
    tauri::async_runtime::spawn(async move {
        run_turn(app.clone(), turn_id, chat, question, history, stop).await;
        app.state::<Turns>()
            .running
            .lock()
            .unwrap()
            .remove(&turn_id);
    });
}

/// Stops a turn. Text already streamed stays in the window; usage so far is logged.
#[tauri::command]
fn cancel(turns: tauri::State<'_, Turns>, turn_id: u64) {
    if let Some(handle) = turns.running.lock().unwrap().remove(&turn_id) {
        handle.abort();
    }
}

/// Runs `f` on the database for a command, turning failures into a message for the window.
fn db_call<T>(
    db: &tauri::State<'_, Db>,
    what: &str,
    f: impl FnOnce(&rusqlite::Connection) -> rusqlite::Result<T>,
) -> Result<T, String> {
    let conn = db.0.lock().unwrap();
    let conn = conn.as_ref().ok_or("The database couldn't be opened")?;
    f(conn).map_err(|e| format!("Couldn't {what}: {e}"))
}

#[tauri::command]
fn get_stats(db: tauri::State<'_, Db>) -> Result<store::Stats, String> {
    db_call(&db, "read usage", |c| store::stats(c, now()))
}

/// Saved conversations, most recently active first.
#[tauri::command]
fn list_conversations(db: tauri::State<'_, Db>) -> Result<Vec<store::Conversation>, String> {
    db_call(&db, "read history", store::list_conversations)
}

#[tauri::command]
fn load_conversation(db: tauri::State<'_, Db>, id: i64) -> Result<Vec<store::SavedTurn>, String> {
    db_call(&db, "open the chat", |c| store::load_conversation(c, id))
}

/// Deletes a conversation. Its usage stays in stats.
#[tauri::command]
fn delete_conversation(db: tauri::State<'_, Db>, id: i64) -> Result<(), String> {
    db_call(&db, "delete the chat", |c| {
        store::delete_conversation(c, id)
    })
}

#[tauri::command]
fn rename_conversation(db: tauri::State<'_, Db>, id: i64, title: String) -> Result<(), String> {
    db_call(&db, "rename the chat", |c| {
        store::rename_conversation(c, id, &title)
    })
}

pub fn run() {
    tauri::Builder::default()
        .invoke_handler(tauri::generate_handler![
            get_theme,
            key_status,
            set_key,
            clear_key,
            get_settings,
            set_settings,
            list_models,
            ask,
            cancel,
            get_stats,
            list_conversations,
            load_conversation,
            delete_conversation,
            rename_conversation
        ])
        .plugin(tauri_plugin_opener::init())
        .manage(Turns::default())
        .manage(Prices::default())
        .manage(Db(Mutex::new(match store::open(&store::path()) {
            Ok(conn) => Some(conn),
            Err(err) => {
                eprintln!("lumen: no history or usage stats, couldn't open the database: {err}");
                None
            }
        })))
        .setup(|app| {
            let handle = app.handle().clone();
            match theme::watch::watch(theme::watch::kitty_conf_path(), move |vars| {
                let _ = handle.emit("theme", vars);
            }) {
                Ok(watcher) => {
                    app.manage(theme::watch::ThemeWatcher::new(watcher));
                }
                Err(err) => eprintln!("lumen: not watching kitty colours: {err}"),
            }
            Ok(())
        })
        .run(tauri::generate_context!())
        .expect("error while running Lumen");
}
