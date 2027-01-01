# Nodes

One folder per node (195–198). Copy a skeleton below, not a neighbour.

## Every node folder
- `node.toml`: `name`, `provides`, `needs`, `process` (`daemon`, `qs` or `none`) and its `[[views]]`.
- `unit.toml`, `README.md` (what it provides, "How it works now"), `AGENTS.md` (rules, live test).
- **Views:** a bar view's id is its bar entry (`<node>`; a node's second bar view its own entry word, e.g. privacy's `sharing`), a popout's `<node>-popout`. The file is the id in PascalCase with its place: `<Node>Bar.qml`, `<Node>Popout.qml` (`TrayBar.qml`, `NetworkPopout.qml`, `SharingBar.qml`), so a page importing several node folders gets no clash. The parts a view uses are named freely.
- Pure helpers (`.js`) are named for what they hold (`volumeSteps.js`, `itemKeys.js`), never a bare `keys.js` or `utils.js`.

## A daemon node (Rust, `process = "daemon"`)
The code lives beside the module that owns the work (`crates/<module>/src/node/`); `crates/spectra/src/nodes.rs` lists the factory.

**A mirror of a module** (the module keeps the state and stays the one writer; brightness, modes, weather): implement `spectra_router::Mirror` and hand the bus to `mirror()`. It follows the bus, publishes the first state and every change, and publishes a command's bus event (an error refuses it).

```rust
#[derive(Default)]
struct Node;

impl Mirror for Node {
    type State = State; // the contract's state

    fn follow(state: &mut State, ev: &Event) -> bool {
        let Event::ModeStatesChanged(s) = ev else { return false };
        *state = listed(s);
        true
    }

    fn publish(&mut self, h: &NodeHandle, state: &State) -> anyhow::Result<()> {
        h.publish("modes@1", serde_json::to_value(state)?);
        Ok(())
    }

    fn command(&self, state: &State, _contract: &str, name: &str, args: Value) -> Result<Event, String> {
        let Command::Set { mode, setting } = spectra_router::parse_command(name, args)?;
        // … check it against `state`, return the module's event
    }
}

pub fn factory(bus: Bus) -> spectra_router::Factory {
    spectra_router::mirror::<Node>(bus) // before the modules start: the bus does not replay
}
```

**A node over its own port** (power, radios, pairing: it talks to the system itself): a `run(h, backend)` loop with a `select!` over its port and `h.next()`; commands parse with `spectra_router::parse_command::<Command>(name, args)`. Tests run the contract's suite (`spectra_contracts_test::suite::check`) against a fake port.

## A QML node (`process = "qs"`)
`Node.qml`'s root is the provider of its main contract; other contracts it provides or reads are properties. A command handler finds what it acts on with `need()`, which fails the reply when it is missing.

```qml
import QtQuick
import Spectra.Contracts

BluetoothProvider {
    id: root

    node: "bluetooth"
    state: ({ present: …, paired: … })

    readonly property IndicatorProvider indicator: IndicatorProvider {
        node: "bluetooth"
        state: ({ items: … })
    }

    function device(path: string, reply: int): var {
        return root.need(root.devices.find(d => d.dbusPath === path), reply, "no device " + path);
    }
    onConnectRequested: (device, reply) => root.device(device, reply)?.connect()
}
```

Views (`process = "none"` nodes ship only views) use design@1 (`Spectra.Design`) and contract objects; a minimal extra needs `extras = ["minimal"]` in the view's entry (198).
