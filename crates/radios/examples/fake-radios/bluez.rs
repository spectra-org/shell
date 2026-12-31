//! The fake BlueZ: hci0, paired headphones, a new keyboard whose Pair()
//! asks the caller's agent to confirm a code, a new car kit that asks it
//! for a PIN (0000 pairs it; a speaker comes in reach 2 s after it asks).

use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};

use zbus::object_server::SignalEmitter;
use zbus::{ObjectPath, OwnedObjectPath};

use super::path;

pub const HCI: &str = "/org/bluez/hci0";
pub const PHONES: &str = "/org/bluez/hci0/dev_02_00_00_00_00_0A";
pub const KEYBOARD: &str = "/org/bluez/hci0/dev_02_00_00_00_00_0B";
pub const CARKIT: &str = "/org/bluez/hci0/dev_02_00_00_00_00_0C";
/// Comes in reach 2 s after the car kit asks for its PIN.
pub const SPEAKER: &str = "/org/bluez/hci0/dev_02_00_00_00_00_0D";
/// The car kit's PIN.
pub const PIN: &str = "0000";

pub type AgentSlot = Arc<Mutex<Option<(String, OwnedObjectPath)>>>;

pub struct AgentManager(pub AgentSlot);

#[zbus::interface(name = "org.bluez.AgentManager1")]
impl AgentManager {
    fn register_agent(
        &self,
        #[zbus(header)] h: zbus::message::Header<'_>,
        agent: ObjectPath<'_>,
        cap: String,
    ) {
        let sender = h.sender().map(|s| s.to_string()).unwrap_or_default();
        eprintln!("fake-radios: agent {agent} ({cap})");
        *self.0.lock().unwrap() = Some((sender, agent.into()));
    }
    fn unregister_agent(&self, _agent: ObjectPath<'_>) {
        self.0.lock().unwrap().take();
    }
}

pub struct Adapter {
    pub powered: bool,
    pub discovering: bool,
}

#[zbus::interface(name = "org.bluez.Adapter1")]
impl Adapter {
    async fn start_discovery(&mut self, #[zbus(signal_emitter)] e: SignalEmitter<'_>) {
        eprintln!("fake-radios: discovery on");
        self.discovering = true;
        let _ = self.discovering_changed(&e).await;
    }
    async fn stop_discovery(&mut self, #[zbus(signal_emitter)] e: SignalEmitter<'_>) {
        eprintln!("fake-radios: discovery off");
        self.discovering = false;
        let _ = self.discovering_changed(&e).await;
    }
    fn remove_device(&self, d: ObjectPath<'_>) {
        eprintln!("fake-radios: forget {d}");
    }
    #[zbus(property)]
    fn alias(&self) -> String {
        "fake laptop".into()
    }
    #[zbus(property)]
    fn address(&self) -> String {
        "02:00:00:00:00:00".into()
    }
    #[zbus(property)]
    fn powered(&self) -> bool {
        self.powered
    }
    #[zbus(property)]
    fn set_powered(&mut self, on: bool) {
        eprintln!("fake-radios: Bluetooth {}", if on { "on" } else { "off" });
        self.powered = on;
    }
    #[zbus(property)]
    fn power_state(&self) -> String {
        if self.powered { "on" } else { "off" }.into()
    }
    #[zbus(property)]
    fn discoverable(&self) -> bool {
        false
    }
    #[zbus(property)]
    fn discoverable_timeout(&self) -> u32 {
        180
    }
    #[zbus(property)]
    fn discovering(&self) -> bool {
        self.discovering
    }
    #[zbus(property)]
    fn pairable(&self) -> bool {
        true
    }
    #[zbus(property)]
    fn pairable_timeout(&self) -> u32 {
        0
    }
}

/// What a device's Pair() asks the agent.
#[derive(Clone, Copy)]
pub enum Asks {
    Confirm(u32),
    Pin,
}

pub struct BtDevice {
    pub name: &'static str,
    pub address: &'static str,
    pub asks: Asks,
    pub icon: &'static str,
    pub paired: AtomicBool,
    pub connected: AtomicBool,
    pub agent: AgentSlot,
}

#[zbus::interface(name = "org.bluez.Device1")]
impl BtDevice {
    async fn pair(
        &self,
        #[zbus(connection)] conn: &zbus::Connection,
        #[zbus(header)] h: zbus::message::Header<'_>,
        #[zbus(signal_emitter)] e: SignalEmitter<'_>,
    ) -> zbus::fdo::Result<()> {
        let agent = self.agent.lock().unwrap().clone();
        let caller = h.sender().map(|s| s.to_string()).unwrap_or_default();
        let Some((owner, at)) = agent.filter(|(o, _)| *o == caller) else {
            return Err(zbus::fdo::Error::Failed("no agent of the caller".into()));
        };
        let me = h.path().map(|p| p.to_owned()).expect("a path");
        let rejected =
            |e: zbus::Error| zbus::fdo::Error::Failed(format!("AuthenticationRejected: {e}"));
        match self.asks {
            Asks::Confirm(code) => {
                conn.call_method(
                    Some(owner.as_str()),
                    &at,
                    Some("org.bluez.Agent1"),
                    "RequestConfirmation",
                    &(&me, code),
                )
                .await
                .map_err(rejected)?;
            }
            Asks::Pin => {
                // A speaker comes in reach while the PIN is typed: the
                // shell's device list changes under the open field, which
                // must keep its text.
                let c = conn.clone();
                let agent = self.agent.clone();
                spectra_core::rt::spawn(async move {
                    spectra_core::rt::time::sleep(std::time::Duration::from_secs(2)).await;
                    let speaker = BtDevice {
                        name: "Flip Speaker",
                        address: "02:00:00:00:00:0D",
                        asks: Asks::Confirm(482915),
                        icon: "audio-card",
                        paired: AtomicBool::new(false),
                        connected: AtomicBool::new(false),
                        agent,
                    };
                    match c.object_server().at(SPEAKER, speaker).await {
                        Ok(_) => eprintln!("fake-radios: a speaker came in reach"),
                        Err(e) => eprintln!("fake-radios: no speaker: {e}"),
                    }
                });
                let reply = conn
                    .call_method(
                        Some(owner.as_str()),
                        &at,
                        Some("org.bluez.Agent1"),
                        "RequestPinCode",
                        &(&me,),
                    )
                    .await
                    .map_err(rejected)?;
                let pin: String = reply.body().deserialize().map_err(rejected)?;
                eprintln!(
                    "fake-radios: PIN for {} {}",
                    self.name,
                    if pin == PIN { "right" } else { "wrong" }
                );
                if pin != PIN {
                    return Err(zbus::fdo::Error::Failed("AuthenticationFailed".into()));
                }
            }
        }
        self.paired.store(true, Ordering::SeqCst);
        self.paired_changed(&e).await?;
        eprintln!("fake-radios: paired {}", self.name);
        Ok(())
    }
    fn cancel_pairing(&self) {
        eprintln!("fake-radios: pairing cancelled");
    }
    async fn connect(&self, #[zbus(signal_emitter)] e: SignalEmitter<'_>) -> zbus::fdo::Result<()> {
        eprintln!("fake-radios: connect {}", self.name);
        self.connected.store(true, Ordering::SeqCst);
        self.connected_changed(&e).await?;
        Ok(())
    }
    async fn disconnect(
        &self,
        #[zbus(signal_emitter)] e: SignalEmitter<'_>,
    ) -> zbus::fdo::Result<()> {
        eprintln!("fake-radios: disconnect {}", self.name);
        self.connected.store(false, Ordering::SeqCst);
        self.connected_changed(&e).await?;
        Ok(())
    }
    #[zbus(property)]
    fn address(&self) -> String {
        self.address.into()
    }
    #[zbus(property)]
    fn name(&self) -> String {
        self.name.into()
    }
    #[zbus(property)]
    fn alias(&self) -> String {
        self.name.into()
    }
    #[zbus(property)]
    fn icon(&self) -> String {
        self.icon.into()
    }
    #[zbus(property)]
    fn connected(&self) -> bool {
        self.connected.load(Ordering::SeqCst)
    }
    #[zbus(property)]
    fn paired(&self) -> bool {
        self.paired.load(Ordering::SeqCst)
    }
    #[zbus(property)]
    fn bonded(&self) -> bool {
        self.paired.load(Ordering::SeqCst)
    }
    #[zbus(property)]
    fn trusted(&self) -> bool {
        self.paired.load(Ordering::SeqCst)
    }
    #[zbus(property)]
    fn set_trusted(&self, _t: bool) {}
    #[zbus(property)]
    fn blocked(&self) -> bool {
        false
    }
    #[zbus(property)]
    fn wake_allowed(&self) -> bool {
        false
    }
    #[zbus(property)]
    fn adapter(&self) -> OwnedObjectPath {
        path(HCI)
    }
}

pub struct Battery(pub u8);

#[zbus::interface(name = "org.bluez.Battery1")]
impl Battery {
    #[zbus(property)]
    fn percentage(&self) -> u8 {
        self.0
    }
}
