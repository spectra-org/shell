# shell node

Today's QML modules (bar entries, panels, settings, welcome) as one consumer node, so they can use contract objects (`Network {}`) with commands before each becomes a node of its own. `always`: it is a root of the graph, so what it `needs` starts. The shell's qs registers it on its router connection (`shell/core/Router.qml`, `shellNode`); there is no QML file to load. A consumer object's default `node` is `shell`.
