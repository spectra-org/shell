//! `spectra game …`: the window list, marks and explanations. Plain
//! stdin/stdout; window titles are never asked for nor shown (009).

use std::io::{BufRead, IsTerminal, Write};
use std::path::Path;
use std::time::Duration;

use spectra_core::model::{GameExplain, GameMarks, GameSeen, GameWhy, GameWindows};
use spectra_core::rt::io::{AsyncWriteExt, NextLine};
use spectra_core::rt::time::timeout;

mod fps;

#[derive(clap::Subcommand)]
pub enum GameCmd {
    /// The open windows: app, class, game or not and why.
    Windows {
        #[arg(long)]
        json: bool,
    },
    /// Mark apps as games (a number is a window from `windows`).
    Mark {
        #[arg(required = true, value_name = "CLASS|NUMBER")]
        targets: Vec<String>,
    },
    /// Mark apps as not games (a number is a window from `windows`).
    Unmark {
        #[arg(required = true, value_name = "CLASS|NUMBER")]
        targets: Vec<String>,
    },
    /// Drop marks, back to the rules.
    Reset {
        #[arg(required = true, value_name = "CLASS")]
        classes: Vec<String>,
    },
    /// What is marked and unmarked.
    Marks {
        #[arg(long)]
        json: bool,
    },
    /// Which rule decides for a class, step by step.
    Why { class: String },
    /// The game on screen now.
    Status,
}

/// Without a subcommand: the interactive window list.
pub async fn run(path: &Path, cmd: Option<GameCmd>) -> anyhow::Result<()> {
    match cmd {
        None => interactive(path).await,
        Some(GameCmd::Windows { json }) => windows(path, json).await,
        Some(GameCmd::Mark { targets }) => mark(path, "mark", &targets).await,
        Some(GameCmd::Unmark { targets }) => mark(path, "unmark", &targets).await,
        Some(GameCmd::Reset { classes }) => mark(path, "reset", &classes).await,
        Some(GameCmd::Marks { json }) => marks(path, json).await,
        Some(GameCmd::Why { class }) => why(path, &class).await,
        Some(GameCmd::Status) => status(path).await,
    }
}

/// Sends `msg` on a fresh connection and returns the first reply of type
/// `want` (an `error` reply becomes `Err`).
pub(super) async fn request(
    path: &Path,
    msg: serde_json::Value,
    want: &str,
) -> anyhow::Result<String> {
    let (mut lines, mut w) = super::connect(path).await?;
    w.write_all(format!("{msg}\n").as_bytes()).await?;
    let tag = format!(r#""type":"{want}""#);
    timeout(Duration::from_secs(4), async {
        while let Some(l) = lines.next_line().await? {
            if l.starts_with(r#"{"type":"error""#) {
                let v: serde_json::Value = serde_json::from_str(&l)?;
                anyhow::bail!("{}", v["message"].as_str().unwrap_or("error"));
            }
            if l.contains(&tag) {
                return Ok(l);
            }
        }
        anyhow::bail!("daemon closed connection")
    })
    .await
    .map_err(|_| anyhow::anyhow!("daemon did not answer"))?
}

async fn fetch_windows(path: &Path) -> anyhow::Result<GameWindows> {
    let l = request(
        path,
        serde_json::json!({"type":"game_windows"}),
        "game_windows",
    )
    .await?;
    Ok(serde_json::from_str(&l)?)
}

async fn change(path: &Path, kind: &str, classes: &[String]) -> anyhow::Result<GameMarks> {
    let msg = serde_json::json!({"type": format!("game_{kind}"), "classes": classes});
    Ok(serde_json::from_str(
        &request(path, msg, "game_marks").await?,
    )?)
}

pub fn why_label(w: GameWhy) -> &'static str {
    match w {
        GameWhy::Unmark => "unmarked",
        GameWhy::Mark => "marked",
        GameWhy::NotGames => "not_games",
        GameWhy::ContentType => "content type",
        GameWhy::Steam => "steam",
        GameWhy::Pattern => "pattern",
        GameWhy::Desktop => "desktop file",
        GameWhy::Launcher => "launcher",
        GameWhy::None => "-",
    }
}

fn seen_line(g: &Option<GameSeen>) -> String {
    match g {
        Some(g) => format!(
            "game mode sees: {} on {} ({})\n",
            g.class,
            g.monitor,
            why_label(g.why)
        ),
        None => "game mode sees: no game\n".into(),
    }
}

/// The numbered table plus what game mode sees.
pub fn format_windows(l: &GameWindows) -> String {
    let rows: Vec<[String; 6]> = l
        .windows
        .iter()
        .map(|w| {
            [
                w.number.to_string(),
                w.app.clone(),
                w.class.clone(),
                if w.game { "game" } else { "-" }.into(),
                why_label(w.why).into(),
                if w.on_screen { "<- game mode" } else { "" }.into(),
            ]
        })
        .collect();
    let head = ["#", "app", "class", "game", "why", ""].map(String::from);
    let mut width = [0usize; 6];
    for r in std::iter::once(&head).chain(&rows) {
        for (i, c) in r.iter().enumerate() {
            width[i] = width[i].max(c.chars().count());
        }
    }
    let mut out = String::new();
    for r in std::iter::once(&head).chain(&rows) {
        let mut line = format!("{:>w$}", r[0], w = width[0]);
        for (i, c) in r.iter().enumerate().skip(1) {
            line.push_str("  ");
            line.push_str(&format!("{c:<w$}", w = width[i]));
        }
        out.push_str(line.trim_end());
        out.push('\n');
    }
    if l.windows.is_empty() {
        out.push_str("(no windows)\n");
    }
    out.push_str(&seen_line(&l.game));
    out
}

pub fn format_marks(m: &GameMarks) -> String {
    if m.marked.is_empty() && m.unmarked.is_empty() {
        return "no marks\n".into();
    }
    let mut out = String::new();
    for c in &m.marked {
        out.push_str(&format!("game      {c}\n"));
    }
    for c in &m.unmarked {
        out.push_str(&format!("not game  {c}\n"));
    }
    out
}

pub fn format_why(x: &GameExplain) -> String {
    let verdict = if x.game { "game" } else { "not a game" };
    let mut out = format!(
        "{}: {verdict} ({}){}\n",
        x.class,
        why_label(x.why),
        if x.running { "" } else { ", not running" }
    );
    for s in &x.steps {
        let hit = match s.hit {
            Some(true) => "yes",
            Some(false) => "no",
            None => "-",
        };
        let decides = if s.rule == x.why && s.hit == Some(true) {
            "  <- decides"
        } else {
            ""
        };
        let line = format!("  {:<13} {hit:<3}  {}", why_label(s.rule), s.detail);
        out.push_str(line.trim_end());
        out.push_str(decides);
        out.push('\n');
    }
    out
}

/// Turns arguments into classes: all digits = a window number from `list`.
pub fn resolve(args: &[String], list: Option<&GameWindows>) -> anyhow::Result<Vec<String>> {
    let mut out: Vec<String> = Vec::new();
    for a in args {
        let class = if !a.is_empty() && a.bytes().all(|b| b.is_ascii_digit()) {
            let n: u32 = a.parse()?;
            list.and_then(|l| l.windows.iter().find(|w| w.number == n))
                .map(|w| w.class.clone())
                .ok_or_else(|| anyhow::anyhow!("no window {n}"))?
        } else {
            a.clone()
        };
        if !out.iter().any(|c| c.eq_ignore_ascii_case(&class)) {
            out.push(class);
        }
    }
    Ok(out)
}

fn has_number(args: &[String]) -> bool {
    args.iter()
        .any(|a| !a.is_empty() && a.bytes().all(|b| b.is_ascii_digit()))
}

pub async fn windows(path: &Path, json: bool) -> anyhow::Result<()> {
    if json {
        let l = request(
            path,
            serde_json::json!({"type":"game_windows"}),
            "game_windows",
        )
        .await?;
        println!("{l}");
    } else {
        print!("{}", format_windows(&fetch_windows(path).await?));
    }
    Ok(())
}

/// `kind` is `mark`, `unmark` or `reset`.
pub async fn mark(path: &Path, kind: &str, args: &[String]) -> anyhow::Result<()> {
    let list = if has_number(args) {
        Some(fetch_windows(path).await?)
    } else {
        None
    };
    let classes = resolve(args, list.as_ref())?;
    print!("{}", format_marks(&change(path, kind, &classes).await?));
    Ok(())
}

pub async fn marks(path: &Path, json: bool) -> anyhow::Result<()> {
    let l = request(path, serde_json::json!({"type":"game_marks"}), "game_marks").await?;
    if json {
        println!("{l}");
    } else {
        print!("{}", format_marks(&serde_json::from_str(&l)?));
    }
    Ok(())
}

pub async fn why(path: &Path, class: &str) -> anyhow::Result<()> {
    let msg = serde_json::json!({"type":"game_why","class":class});
    let x: GameExplain = serde_json::from_str(&request(path, msg, "game_why").await?)?;
    print!("{}", format_why(&x));
    Ok(())
}

pub async fn status(path: &Path) -> anyhow::Result<()> {
    #[derive(serde::Deserialize)]
    struct S {
        game: Option<GameSeen>,
    }
    let l = request(
        path,
        serde_json::json!({"type":"game_status"}),
        "game_status",
    )
    .await?;
    let s: S = serde_json::from_str(&l)?;
    match s.game {
        Some(g) => println!("{} on {} ({})", g.class, g.monitor, why_label(g.why)),
        None => println!("no game on screen"),
    }
    // The FPS source: from the state sent on connect.
    let (mut lines, _w) = super::connect(path).await?;
    let state: serde_json::Value = serde_json::from_str(&super::next_state(&mut lines).await?)?;
    print!("{}", fps::format(&state["stats"]));
    Ok(())
}

#[derive(Debug, PartialEq)]
pub enum Input {
    Quit,
    Refresh,
    Toggle(Vec<u32>),
}

/// `q` quits, `r` or an empty line refreshes, numbers (spaces or commas
/// between) toggle those windows.
pub fn parse_input(line: &str, max: u32) -> Result<Input, String> {
    let t = line.trim().to_lowercase();
    match t.as_str() {
        "q" | "quit" | "exit" => return Ok(Input::Quit),
        "" | "r" | "refresh" => return Ok(Input::Refresh),
        _ => {}
    }
    let mut nums = Vec::new();
    for part in t.split([' ', ',']).filter(|p| !p.is_empty()) {
        let n: u32 = part
            .parse()
            .map_err(|_| format!("not a number: {part} (numbers, r or q)"))?;
        if n == 0 || n > max {
            return Err(format!("no window {n}"));
        }
        if !nums.contains(&n) {
            nums.push(n);
        }
    }
    Ok(Input::Toggle(nums))
}

/// What toggling `nums` does: games get unmarked, the rest marked (by
/// class, each once). Returns (to mark, to unmark).
pub fn toggles(l: &GameWindows, nums: &[u32]) -> (Vec<String>, Vec<String>) {
    let (mut mark, mut unmark): (Vec<String>, Vec<String>) = (vec![], vec![]);
    for n in nums {
        let Some(w) = l.windows.iter().find(|w| w.number == *n) else {
            continue;
        };
        if mark.contains(&w.class) || unmark.contains(&w.class) {
            continue;
        }
        if w.game {
            unmark.push(w.class.clone());
        } else {
            mark.push(w.class.clone());
        }
    }
    (mark, unmark)
}

/// `spectra game`: list, toggle, repeat.
pub async fn interactive(path: &Path) -> anyhow::Result<()> {
    let tty = std::io::stdout().is_terminal();
    let mut note = String::new();
    let mut list = fetch_windows(path).await?;
    loop {
        let mut out = std::io::stdout().lock();
        if tty {
            write!(out, "\x1b[H\x1b[2J")?;
        }
        write!(out, "{}", format_windows(&list))?;
        if !note.is_empty() {
            write!(out, "{note}")?;
        }
        write!(out, "toggle (numbers), r refresh, q quit> ")?;
        out.flush()?;
        drop(out);
        let mut line = String::new();
        if std::io::stdin().lock().read_line(&mut line)? == 0 {
            println!();
            return Ok(());
        }
        let max = u32::try_from(list.windows.len()).unwrap_or(u32::MAX);
        note.clear();
        match parse_input(&line, max) {
            Ok(Input::Quit) => return Ok(()),
            Ok(Input::Refresh) => {}
            Ok(Input::Toggle(nums)) => {
                let (mark, unmark) = toggles(&list, &nums);
                if !mark.is_empty() {
                    change(path, "mark", &mark).await?;
                    note.push_str(&format!("marked as game: {}\n", mark.join(", ")));
                }
                if !unmark.is_empty() {
                    change(path, "unmark", &unmark).await?;
                    note.push_str(&format!("marked as not a game: {}\n", unmark.join(", ")));
                }
            }
            Err(e) => note = format!("{e}\n"),
        }
        list = fetch_windows(path).await?;
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::{GameStep, GameWindow};

    fn w(n: u32, app: &str, class: &str, game: bool, why: GameWhy, on: bool) -> GameWindow {
        GameWindow {
            number: n,
            app: app.into(),
            class: class.into(),
            monitor: "DP-1".into(),
            game,
            why,
            on_screen: on,
        }
    }

    fn list() -> GameWindows {
        GameWindows {
            windows: vec![
                w(1, "kitty", "kitty", false, GameWhy::None, false),
                w(
                    2,
                    "Vintage Story",
                    "Vintagestory",
                    true,
                    GameWhy::Desktop,
                    true,
                ),
                w(3, "kitty", "kitty", false, GameWhy::None, false),
            ],
            game: Some(GameSeen {
                class: "Vintagestory".into(),
                monitor: "DP-1".into(),
                why: GameWhy::Desktop,
            }),
        }
    }

    #[test]
    fn table_lines() {
        assert_eq!(
            format_windows(&list()),
            "#  app            class         game  why\n\
             1  kitty          kitty         -     -\n\
             2  Vintage Story  Vintagestory  game  desktop file  <- game mode\n\
             3  kitty          kitty         -     -\n\
             game mode sees: Vintagestory on DP-1 (desktop file)\n"
        );
        assert_eq!(
            format_windows(&GameWindows::default()),
            "#  app  class  game  why\n(no windows)\ngame mode sees: no game\n"
        );
    }

    #[test]
    fn input_parsing() {
        assert_eq!(parse_input("q\n", 3), Ok(Input::Quit));
        assert_eq!(parse_input(" R ", 3), Ok(Input::Refresh));
        assert_eq!(parse_input("\n", 3), Ok(Input::Refresh));
        assert_eq!(parse_input("1 3,1", 3), Ok(Input::Toggle(vec![1, 3])));
        assert_eq!(parse_input("4", 3), Err("no window 4".into()));
        assert_eq!(parse_input("0", 3), Err("no window 0".into()));
        assert!(
            parse_input("x", 3)
                .unwrap_err()
                .starts_with("not a number: x")
        );
    }

    #[test]
    fn toggle_flips_by_class_once() {
        let (m, u) = toggles(&list(), &[1, 2, 3, 9]);
        assert_eq!(m, vec!["kitty".to_string()]);
        assert_eq!(u, vec!["Vintagestory".to_string()]);
    }

    #[test]
    fn resolve_numbers_and_classes() {
        let a = |v: &[&str]| v.iter().map(|s| s.to_string()).collect::<Vec<_>>();
        assert_eq!(
            resolve(&a(&["2", "foo", "Foo", "1"]), Some(&list())).unwrap(),
            a(&["Vintagestory", "foo", "kitty"])
        );
        assert_eq!(
            resolve(&a(&["7"]), Some(&list())).unwrap_err().to_string(),
            "no window 7"
        );
        assert!(!has_number(&a(&["steam_app_1"])));
        assert!(has_number(&a(&["12"])));
    }

    #[test]
    fn marks_and_why_text() {
        assert_eq!(format_marks(&GameMarks::default()), "no marks\n");
        let m = GameMarks {
            marked: vec!["a".into()],
            unmarked: vec!["steam".into()],
        };
        assert_eq!(format_marks(&m), "game      a\nnot game  steam\n");
        let x = GameExplain {
            class: "steam".into(),
            running: false,
            game: false,
            why: GameWhy::NotGames,
            steps: vec![
                GameStep {
                    rule: GameWhy::Mark,
                    hit: Some(false),
                    detail: String::new(),
                },
                GameStep {
                    rule: GameWhy::NotGames,
                    hit: Some(true),
                    detail: "(?i)^steam$".into(),
                },
                GameStep {
                    rule: GameWhy::Steam,
                    hit: None,
                    detail: "not running".into(),
                },
            ],
        };
        assert_eq!(
            format_why(&x),
            "steam: not a game (not_games), not running\n\
             \x20 marked        no\n\
             \x20 not_games     yes  (?i)^steam$  <- decides\n\
             \x20 steam         -    not running\n"
        );
    }
}
