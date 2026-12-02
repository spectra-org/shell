//! `spectra game …` requests: asked of the gaming module over the bus.

use std::sync::atomic::{AtomicU64, Ordering};

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{GameQuery, GameReply};
use spectra_core::protocol::{ClientMsg, ServerMsg};

static GAME_IDS: AtomicU64 = AtomicU64::new(1);

/// Empty or overlong (256+) classes are dropped, at most 64 are kept; none
/// left is an error.
fn classes(mut c: Vec<String>) -> Result<Vec<String>, String> {
    c.retain(|s| !s.is_empty() && s.len() <= 256);
    c.truncate(64);
    if c.is_empty() {
        return Err("no class given".into());
    }
    Ok(c)
}

/// The game query a client message asks, if it is one.
pub(super) fn query(m: &ClientMsg) -> Option<Result<GameQuery, String>> {
    Some(match m {
        ClientMsg::GameWindows => Ok(GameQuery::Windows),
        ClientMsg::GameMarks => Ok(GameQuery::Marks),
        ClientMsg::GameStatus => Ok(GameQuery::Status),
        ClientMsg::GameWhy { class } => {
            classes(vec![class.clone()]).map(|mut c| GameQuery::Why(c.remove(0)))
        }
        ClientMsg::GameMark { classes: c } => classes(c.clone()).map(GameQuery::Mark),
        ClientMsg::GameUnmark { classes: c } => classes(c.clone()).map(GameQuery::Unmark),
        ClientMsg::GameReset { classes: c } => classes(c.clone()).map(GameQuery::Reset),
        _ => return None,
    })
}

/// Asks the gaming module and waits up to 2 s for its answer.
pub(super) async fn ask(bus: &Bus, query: Result<GameQuery, String>) -> ServerMsg {
    let query = match query {
        Ok(q) => q,
        Err(message) => return ServerMsg::Error { message },
    };
    let id = GAME_IDS.fetch_add(1, Ordering::Relaxed);
    let mut rx = bus.subscribe();
    bus.publish(Event::GameQuery { id, query });
    let wait = async {
        loop {
            match rx.recv().await {
                Ok(Event::GameReply { id: got, reply }) if got == id => return Some(reply),
                Ok(_) | Err(spectra_core::rt::sync::broadcast::error::RecvError::Lagged(_)) => {}
                Err(spectra_core::rt::sync::broadcast::error::RecvError::Closed) => return None,
            }
        }
    };
    match spectra_core::rt::time::timeout(std::time::Duration::from_secs(2), wait).await {
        Ok(Some(r)) => match (*r).clone() {
            GameReply::Windows(w) => ServerMsg::GameWindows(w),
            GameReply::Marks(m) => ServerMsg::GameMarks(m),
            GameReply::Status(game) => ServerMsg::GameStatus { game },
            GameReply::Why(x) => ServerMsg::GameWhy(x),
        },
        _ => ServerMsg::Error {
            message: "game detection did not answer".into(),
        },
    }
}
