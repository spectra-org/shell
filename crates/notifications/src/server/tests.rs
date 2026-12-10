use super::*;
use spectra_core::model::Urgency;
use zbus::Variant;

fn hints(pairs: Vec<(&str, Variant<'static>)>) -> HashMap<String, OwnedVariant> {
    pairs
        .into_iter()
        .map(|(k, v)| (k.to_string(), OwnedVariant::try_from(v).unwrap()))
        .collect()
}

fn inc(h: &HashMap<String, OwnedVariant>, actions: Vec<&str>) -> Incoming {
    incoming(
        "app".into(),
        0,
        "icon".into(),
        "s".into(),
        "b".into(),
        actions.into_iter().map(String::from).collect(),
        h,
        -1,
    )
}

#[test]
fn hints_capped() {
    let h = hints(vec![
        ("desktop-entry", Variant::from("é".repeat(300))),
        ("category", Variant::from("c".repeat(300))),
    ]);
    let i = inc(&h, vec![]);
    let d = i.desktop_entry.unwrap();
    assert!(d.len() <= 256 && d.starts_with('é'));
    assert_eq!(i.category.unwrap().len(), 256);
}

#[test]
fn hints_mapped() {
    let h = hints(vec![
        ("urgency", Variant::U8(2)),
        ("transient", Variant::Bool(true)),
        ("image-path", Variant::from("/a.png")),
    ]);
    let i = inc(&h, vec!["default", "Open", "x", "Close"]);
    assert_eq!(i.urgency, Urgency::Critical);
    assert!(i.transient);
    assert_eq!(i.image.as_deref(), Some("/a.png"));
    assert_eq!(i.actions.len(), 2);
    assert_eq!(i.actions[1].key, "x");
    assert_eq!(i.actions[1].label, "Close");
}

#[test]
fn hints_defaults_and_alias() {
    let i = inc(&hints(vec![]), vec!["odd"]);
    assert_eq!(i.urgency, Urgency::Normal);
    assert!(!i.transient);
    assert_eq!(i.image, None);
    assert!(i.actions.is_empty());
    let h = hints(vec![
        ("urgency", Variant::U8(0)),
        ("image_path", Variant::from("/b.png")),
    ]);
    let i = inc(&h, vec![]);
    assert_eq!(i.urgency, Urgency::Low);
    assert_eq!(i.image.as_deref(), Some("/b.png"));
}

fn img_variant(data: Vec<u8>) -> Variant<'static> {
    Variant::from((2i32, 1i32, 8i32, true, 8i32, 4i32, data))
}

#[test]
fn hints_desktop_entry_category() {
    let h = hints(vec![
        ("desktop-entry", Variant::from("firefox")),
        ("category", Variant::from("email.arrived")),
    ]);
    let i = inc(&h, vec![]);
    assert_eq!(i.desktop_entry.as_deref(), Some("firefox"));
    assert_eq!(i.category.as_deref(), Some("email.arrived"));
    let h = hints(vec![
        ("desktop-entry", Variant::from("")),
        ("category", Variant::from("")),
    ]);
    let i = inc(&h, vec![]);
    assert_eq!(i.desktop_entry, None);
    assert_eq!(i.category, None);
}

#[test]
fn image_data_parsed() {
    let h = hints(vec![
        ("image-data", img_variant(vec![1, 2, 3, 4, 5, 6, 7, 8])),
        ("image-path", Variant::from("/a.png")),
    ]);
    let i = inc(&h, vec![]);
    let raw = i.image_data.unwrap();
    assert_eq!((raw.width, raw.height, raw.rowstride), (2, 1, 8));
    assert!(raw.has_alpha);
    assert_eq!((raw.bits, raw.channels), (8, 4));
    assert_eq!(raw.data, vec![1, 2, 3, 4, 5, 6, 7, 8]);
    assert_eq!(i.image.as_deref(), Some("/a.png"));
}

#[test]
fn image_data_alias_icon_data() {
    let h = hints(vec![("icon_data", img_variant(vec![9; 8]))]);
    assert_eq!(inc(&h, vec![]).image_data.unwrap().data, vec![9; 8]);
    let h = hints(vec![("image_data", img_variant(vec![7; 8]))]);
    assert_eq!(inc(&h, vec![]).image_data.unwrap().data, vec![7; 8]);
}

#[test]
fn image_data_wrong_type_none() {
    let h = hints(vec![("image-data", Variant::from("nope"))]);
    assert_eq!(inc(&h, vec![]).image_data, None);
    let h = hints(vec![("image-data", Variant::from((1i32, 2i32)))]);
    assert_eq!(inc(&h, vec![]).image_data, None);
}

fn inc_text(summary: String, body: String) -> Incoming {
    incoming(
        "app".into(),
        0,
        String::new(),
        summary,
        body,
        vec![],
        &hints(vec![]),
        -1,
    )
}

#[test]
fn body_capped_on_char_boundary() {
    // 'é' is 2 bytes: it starts at byte 8191 and straddles the cap.
    let body = format!("{}étail", "a".repeat(BODY_CAP - 1));
    let i = inc_text(String::new(), body);
    assert_eq!(i.body.len(), BODY_CAP - 1);
    assert!(i.body.chars().all(|c| c == 'a'));
    let exact = inc_text(String::new(), "b".repeat(BODY_CAP));
    assert_eq!(exact.body.len(), BODY_CAP);
}

#[test]
fn summary_capped() {
    let i = inc_text("s".repeat(SUMMARY_CAP + 50), String::new());
    assert_eq!(i.summary.len(), SUMMARY_CAP);
}

#[test]
fn name_taken_decision() {
    assert!(acquired(Ok(RequestNameReply::PrimaryOwner)));
    assert!(acquired(Ok(RequestNameReply::AlreadyOwner)));
    assert!(!acquired(Ok(RequestNameReply::Exists)));
    assert!(!acquired(Ok(RequestNameReply::InQueue)));
    assert!(!acquired(Err(zbus::Error::Failure("x".into()))));
}

#[test]
fn reply_placeholder_hint() {
    let h = hints(vec![
        (
            "x-kde-reply-placeholder-text",
            Variant::from("Reply to Mara…"),
        ),
        ("x-kde-reply-submit-button-icon-name", Variant::from("")),
    ]);
    let i = inc(&h, vec!["inline-reply", "Reply"]);
    assert_eq!(i.reply_placeholder.as_deref(), Some("Reply to Mara…"));
    assert_eq!(i.actions[0].key, "inline-reply");
    assert_eq!(inc(&hints(vec![]), vec![]).reply_placeholder, None);
}

#[test]
fn inline_reply_is_a_capability_only_when_on() {
    assert!(capabilities(true).contains(&"inline-reply".to_string()));
    assert!(!capabilities(false).contains(&"inline-reply".to_string()));
    assert!(capabilities(false).contains(&"actions".to_string()));
}

#[test]
fn kde_connect_names_the_device() {
    let mut h = HashMap::new();
    h.insert(
        "x-kdeconnect-source-device".to_string(),
        OwnedVariant::try_from(Variant::from("Pixel 8")).unwrap(),
    );
    let i = incoming(
        "KDE Connect".into(),
        0,
        String::new(),
        "Mara".into(),
        "Friday?".into(),
        Vec::new(),
        &h,
        -1,
    );
    assert_eq!(i.origin.as_deref(), Some("Pixel 8"));
    let i = incoming(
        "x".into(),
        0,
        String::new(),
        String::new(),
        String::new(),
        Vec::new(),
        &HashMap::new(),
        -1,
    );
    assert_eq!(i.origin, None);
}
