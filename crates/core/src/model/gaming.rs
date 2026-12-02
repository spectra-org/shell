use serde::{Deserialize, Serialize};

use crate::game::{Fps, GameSession, GpuDetail, StatsHistory};

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Game {
    pub class: String,
    pub monitor: String,
}

/// Which rule decides whether a window is a game. Also names the
/// rules in a `GameExplain`.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum GameWhy {
    Unmark,
    Mark,
    NotGames,
    ContentType,
    Steam,
    Pattern,
    Desktop,
    Launcher,
    /// No rule says game.
    None,
}

impl GameWhy {
    /// The rules that make something a game (the others make it not one).
    pub fn says_game(self) -> bool {
        !matches!(self, GameWhy::Unmark | GameWhy::NotGames | GameWhy::None)
    }
}

/// Classes marked as games and as not games, as the user gave them.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct GameMarks {
    pub marked: Vec<String>,
    pub unmarked: Vec<String>,
}

/// One open window, classified. No title (009).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct GameWindow {
    /// 1-based, in the order of the list.
    pub number: u32,
    /// The desktop file's name, else the class.
    pub app: String,
    pub class: String,
    pub monitor: String,
    pub game: bool,
    pub why: GameWhy,
    /// This is the window game mode sees.
    pub on_screen: bool,
}

/// The game on screen, with the rule that made it one.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct GameSeen {
    pub class: String,
    pub monitor: String,
    pub why: GameWhy,
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct GameWindows {
    pub windows: Vec<GameWindow>,
    pub game: Option<GameSeen>,
}

/// One rule checked for a class: `hit` None = not checked (needs a running
/// window, or no data).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct GameStep {
    pub rule: GameWhy,
    pub hit: Option<bool>,
    pub detail: String,
}

/// Every rule for a class in order of precedence; the first hit decides.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct GameExplain {
    pub class: String,
    /// A window of this class is open (its process was looked at).
    pub running: bool,
    pub game: bool,
    pub why: GameWhy,
    pub steps: Vec<GameStep>,
}

/// A client's question or change for the gaming module.
#[derive(Clone, Debug, PartialEq)]
pub enum GameQuery {
    Windows,
    Marks,
    Status,
    Why(String),
    Mark(Vec<String>),
    Unmark(Vec<String>),
    Reset(Vec<String>),
}

#[derive(Clone, Debug, PartialEq)]
pub enum GameReply {
    Windows(GameWindows),
    /// Also the answer to `Mark`, `Unmark` and `Reset`.
    Marks(GameMarks),
    Status(Option<GameSeen>),
    Why(GameExplain),
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Stats {
    pub monitor: String,
    pub cpu: Option<f32>,
    pub ram: Option<f32>,
    pub gpu: Option<f32>,
    /// False while the game session is away: the panel hides, the
    /// session and history stay.
    pub shown: bool,
    /// The game session these stats belong to; `None` for a manual
    /// game mode without a game.
    pub session: Option<GameSession>,
    /// The last samples, oldest first, one per stats tick.
    pub history: StatsHistory,
    /// The game's frame rate; `None` without MangoHud logging.
    pub fps: Option<Fps>,
    /// GPU temperature, clock, power, VRAM.
    pub gpu_detail: Option<GpuDetail>,
}

crate::part!(Option<Stats> = "stats");
