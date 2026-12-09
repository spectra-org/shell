// Keyring step probe (KR1, 171): a finger match with the login keyring
// locked keeps the lock one step (the field asks for the keyring's
// password); Esc skips it, so does 10 s without a key; with the keyring
// open a finger unlocks at once. Off-screen, no PAM, no daemon.
// Run: tools/lock-motion-test/run.sh keyring
import Quickshell
import QtQuick
import "shell/modules/lock"

ShellRoot {
    id: root

    property int failures: 0

    function expect(what, ok) {
        if (!ok)
            failures += 1;
        console.log("LOCKKEY", ok ? "ok:" : "FAIL:", what);
    }

    function relock() {
        if (Lock.unlocking)
            Lock.finishUnlock();
        Lock.lock();
    }

    Component.onCompleted: {
        Lock.lock();
        expect("locked", Lock.locked && !Lock.keyringStep);
        Lock.keyringLocked = true;
        Lock.fingerUnlock();
        expect("keyring locked: the lock stays one step", Lock.keyringStep && Lock.locked && !Lock.unlocking);
        Lock.type("x");
        expect("the step takes the password", Lock.buffer === "x");
        Lock.dismiss();
        expect("Esc skips the step and unlocks", !Lock.keyringStep && (Lock.unlocking || !Lock.locked));
        expect("skipped: the keyring is still locked", Lock.keyringStillLocked);

        relock();
        expect("a new lock forgets the step", Lock.locked && !Lock.keyringStep && Lock.keyringLocked === null);
        Lock.keyringLocked = false;
        Lock.fingerUnlock();
        expect("keyring open: a finger unlocks at once", !Lock.keyringStep && (Lock.unlocking || !Lock.locked));

        relock();
        Lock.keyringLocked = true;
        Lock.fingerUnlock();
        expect("the step again", Lock.keyringStep);
        wait.start();
    }

    Timer {
        id: wait
        interval: 10500
        onTriggered: {
            root.expect("10 s without a key skip the step", !Lock.keyringStep && (Lock.unlocking || !Lock.locked));
            console.log(root.failures === 0 ? "LOCKKEY OK" : "LOCKKEY FAILED");
            Qt.quit();
        }
    }
}
