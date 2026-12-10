//! Notification rules: the first rule whose keys all match decides.
//! Keys are exact and case-sensitive; there is no text matching (027/020).

use serde::Deserialize;
use spectra_core::model::Urgency;

use crate::store::{Incoming, RuleAction};

#[derive(Deserialize, Debug, Clone, PartialEq, schemars::JsonSchema)]
#[serde(deny_unknown_fields)]
pub struct Rule {
    /// The app name the notification carries (exact, case-sensitive).
    #[serde(default)]
    pub app: Option<String>,
    /// The `desktop-entry` hint (exact desktop id).
    #[serde(default)]
    pub desktop_entry: Option<String>,
    /// The `category` hint (exact, e.g. `email.arrived`).
    #[serde(default)]
    pub category: Option<String>,
    /// The notification's urgency.
    #[serde(default)]
    pub urgency: Option<Urgency>,
    pub action: RuleAction,
}

impl Rule {
    /// Every key set must equal the incoming value. A rule with no keys
    /// matches nothing: a mistake must not swallow everything.
    fn matches(&self, inc: &Incoming) -> bool {
        let any = self.app.is_some()
            || self.desktop_entry.is_some()
            || self.category.is_some()
            || self.urgency.is_some();
        any && self.app.as_ref().is_none_or(|a| *a == inc.app)
            && self
                .desktop_entry
                .as_ref()
                .is_none_or(|d| inc.desktop_entry.as_ref() == Some(d))
            && self
                .category
                .as_ref()
                .is_none_or(|c| inc.category.as_ref() == Some(c))
            && self.urgency.is_none_or(|u| u == inc.urgency)
    }
}

/// The action of the first matching rule; `Default` when none match.
pub fn decide(rules: &[Rule], inc: &Incoming) -> RuleAction {
    rules
        .iter()
        .find(|r| r.matches(inc))
        .map_or(RuleAction::Default, |r| r.action)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn inc(app: &str) -> Incoming {
        Incoming {
            app: app.into(),
            replaces_id: 0,
            icon: String::new(),
            summary: String::new(),
            body: String::new(),
            actions: vec![],
            urgency: Urgency::Normal,
            image: None,
            transient: false,
            desktop_entry: None,
            origin: None,
            category: None,
            image_data: None,
            expire_timeout: -1,
            pid: None,
            sender: None,
            reply_placeholder: None,
        }
    }

    fn rule(action: RuleAction) -> Rule {
        Rule {
            app: None,
            desktop_entry: None,
            category: None,
            urgency: None,
            action,
        }
    }

    #[test]
    fn first_match_wins() {
        let rules = [
            Rule {
                app: Some("a".into()),
                ..rule(RuleAction::Ignore)
            },
            Rule {
                app: Some("a".into()),
                ..rule(RuleAction::KeepAll)
            },
        ];
        assert_eq!(decide(&rules, &inc("a")), RuleAction::Ignore);
    }

    #[test]
    fn all_keys_must_match() {
        let rules = [Rule {
            app: Some("a".into()),
            category: Some("im".into()),
            ..rule(RuleAction::Ignore)
        }];
        let mut i = inc("a");
        assert_eq!(decide(&rules, &i), RuleAction::Default);
        i.category = Some("im".into());
        assert_eq!(decide(&rules, &i), RuleAction::Ignore);
        i.app = "A".into();
        assert_eq!(decide(&rules, &i), RuleAction::Default);
    }

    #[test]
    fn empty_rule_matches_nothing() {
        assert_eq!(
            decide(&[rule(RuleAction::Ignore)], &inc("a")),
            RuleAction::Default
        );
    }

    #[test]
    fn urgency_match() {
        let rules = [Rule {
            urgency: Some(Urgency::Low),
            ..rule(RuleAction::PopupOnly)
        }];
        let mut i = inc("a");
        assert_eq!(decide(&rules, &i), RuleAction::Default);
        i.urgency = Urgency::Low;
        assert_eq!(decide(&rules, &i), RuleAction::PopupOnly);
    }

    #[test]
    fn no_rules_default() {
        assert_eq!(decide(&[], &inc("a")), RuleAction::Default);
    }
}
