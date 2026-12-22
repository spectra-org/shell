//! A plugin's launcher commands (185 PX3): fixed in `plugin.toml`
//! (`[[commands]]`) or announced by its running program (`commands`). Each
//! is a row in the launcher's `>` mode and a keybind
//! `spectra:plugin:<name>:<id>`.

use serde::Deserialize;
use serde_json::Value;
use spectra_core::model::{CommandAction, PluginCommand};

/// `rows = true` (the program's menu rows) or a shell line printing rows.
#[derive(Deserialize, Clone, Debug, PartialEq)]
#[serde(untagged)]
pub enum Rows {
    Menu(bool),
    Line(String),
}

/// One `[[commands]]`: a name for the launcher and exactly one action.
#[derive(Deserialize, Clone, Debug, Default, PartialEq)]
#[serde(default, deny_unknown_fields)]
pub struct CommandSpec {
    pub id: String,
    pub name: String,
    pub description: String,
    pub icon: String,
    pub keywords: Vec<String>,
    /// A message to its program (as a look's `send`).
    pub send: Option<Value>,
    /// A shell line, run in the plugin's folder.
    pub exec: Option<String>,
    /// `window` or `popout`.
    pub open: Option<String>,
    /// A pick list.
    pub rows: Option<Rows>,
}

/// An id: lowercase letters, digits and `-` (the keybind's last part).
pub fn id_ok(id: &str) -> bool {
    !id.is_empty()
        && id
            .chars()
            .all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '-')
}

impl CommandSpec {
    pub fn action(&self) -> CommandAction {
        match (&self.send, &self.exec, self.open.as_deref(), &self.rows) {
            (_, Some(_), _, _) => CommandAction::Exec,
            (_, _, Some("window"), _) => CommandAction::Window,
            (_, _, Some(_), _) => CommandAction::Popout,
            (_, _, _, Some(_)) => CommandAction::Rows,
            _ => CommandAction::Send,
        }
    }

    pub fn view(&self, plugin: &str) -> PluginCommand {
        PluginCommand {
            plugin: plugin.to_string(),
            id: self.id.clone(),
            name: self.name.clone(),
            description: self.description.clone(),
            icon: self.icon.clone(),
            keywords: self.keywords.clone(),
            action: self.action(),
            state: String::new(),
        }
    }
}

/// What a plugin has, for the commands' checks.
pub struct Parts<'a> {
    pub program: bool,
    pub menu: bool,
    pub slots: &'a [&'a str],
}

/// `[[commands]]` are sound: ids, names, one action that the plugin can do.
pub fn validate(list: &[CommandSpec], has: &Parts) -> Result<(), String> {
    let mut seen = std::collections::HashSet::new();
    for c in list {
        let at = |why: &str| format!("commands.{}: {why}", c.id);
        if !id_ok(&c.id) {
            return Err(format!(
                "commands: id {:?} is lowercase letters, digits and -",
                c.id
            ));
        }
        if !seen.insert(c.id.as_str()) {
            return Err(at("the id is used twice"));
        }
        if c.name.trim().is_empty() {
            return Err(at("a command needs a name"));
        }
        let n = [
            c.send.is_some(),
            c.exec.is_some(),
            c.open.is_some(),
            c.rows.is_some(),
        ]
        .iter()
        .filter(|x| **x)
        .count();
        if n != 1 {
            return Err(at("exactly one of send, exec, open, rows"));
        }
        match (c.open.as_deref(), &c.rows) {
            (Some(o @ ("window" | "popout")), _) if !has.slots.contains(&o) => {
                return Err(at(&format!("open = \"{o}\" needs [look] {o}")));
            }
            (Some(o), _) if o != "window" && o != "popout" => {
                return Err(at("open is \"window\" or \"popout\""));
            }
            (_, Some(Rows::Menu(false))) => return Err(at("rows = true or a shell line")),
            (_, Some(Rows::Menu(true))) if !has.menu => {
                return Err(at("rows = true needs the program's menu"));
            }
            _ => {}
        }
        if c.send.is_some() && !has.program {
            return Err(at("send needs a [program]"));
        }
    }
    Ok(())
}

/// A running program's `commands` message: the ones with a usable id and
/// a name; each is sent back as `command {id}` when picked.
pub fn announced(plugin: &str, v: &Value) -> Vec<PluginCommand> {
    let list = v
        .get("commands")
        .and_then(Value::as_array)
        .cloned()
        .unwrap_or_default();
    let s = |c: &Value, k: &str| {
        c.get(k)
            .and_then(Value::as_str)
            .unwrap_or_default()
            .to_string()
    };
    list.iter()
        .filter(|c| id_ok(&s(c, "id")) && !s(c, "name").is_empty())
        .map(|c| PluginCommand {
            plugin: plugin.to_string(),
            id: s(c, "id"),
            name: s(c, "name"),
            description: s(c, "description"),
            icon: s(c, "icon"),
            keywords: serde_json::from_value(c.get("keywords").cloned().unwrap_or_default())
                .unwrap_or_default(),
            action: CommandAction::Send,
            state: s(c, "state"),
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn specs(toml: &str) -> Vec<CommandSpec> {
        #[derive(Deserialize)]
        struct W {
            commands: Vec<CommandSpec>,
        }
        toml::from_str::<W>(toml).unwrap().commands
    }

    const ALL: Parts = Parts {
        program: true,
        menu: true,
        slots: &["bar", "popout", "window"],
    };

    #[test]
    fn reads_each_action() {
        let c = specs(
            "[[commands]]\nid = \"open\"\nname = \"Open\"\nopen = \"window\"\n\
             [[commands]]\nid = \"go\"\nname = \"Go\"\nsend = { connect = \"Work\" }\n\
             [[commands]]\nid = \"now\"\nname = \"Now\"\nexec = \"./x now\"\n\
             [[commands]]\nid = \"pick\"\nname = \"Pick…\"\nrows = true\n",
        );
        validate(&c, &ALL).unwrap();
        let acts: Vec<_> = c.iter().map(CommandSpec::action).collect();
        use CommandAction::*;
        assert_eq!(acts, [Window, Send, Exec, Rows]);
        assert_eq!(c[1].view("vpn").plugin, "vpn");
    }

    #[test]
    fn refuses_what_the_plugin_cant_do() {
        let bad = |t: &str, has: &Parts| validate(&specs(t), has).unwrap_err();
        let none = Parts {
            program: false,
            menu: false,
            slots: &["bar"],
        };
        assert_eq!(
            bad(
                "[[commands]]\nid = \"w\"\nname = \"W\"\nopen = \"window\"\n",
                &none
            ),
            "commands.w: open = \"window\" needs [look] window"
        );
        assert_eq!(
            bad("[[commands]]\nid = \"s\"\nname = \"S\"\nsend = 1\n", &none),
            "commands.s: send needs a [program]"
        );
        assert_eq!(
            bad(
                "[[commands]]\nid = \"x\"\nname = \"X\"\nsend = 1\nexec = \"y\"\n",
                &ALL
            ),
            "commands.x: exactly one of send, exec, open, rows"
        );
        assert_eq!(
            bad(
                "[[commands]]\nid = \"Big\"\nname = \"B\"\nexec = \"y\"\n",
                &ALL
            ),
            "commands: id \"Big\" is lowercase letters, digits and -"
        );
        assert_eq!(
            bad(
                "[[commands]]\nid = \"r\"\nname = \"R\"\nrows = true\n",
                &none
            ),
            "commands.r: rows = true needs the program's menu"
        );
    }

    #[test]
    fn reads_a_programs_commands() {
        let v = json!({"type": "commands", "commands": [
            {"id": "connect-home", "name": "Connect Home", "state": "on", "keywords": ["vpn"]},
            {"id": "Bad Id", "name": "x"},
            {"id": "off"}
        ]});
        let c = announced("vpn", &v);
        assert_eq!(c.len(), 1);
        assert_eq!(
            (c[0].id.as_str(), c[0].state.as_str()),
            ("connect-home", "on")
        );
        assert_eq!(c[0].keywords, ["vpn"]);
    }
}
