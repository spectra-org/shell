import QtQuick

// Lock and unlock motion on one monitor. "blur": the desktop blurs
// and dims into the lock, the wallpaper fades over it, the column rises in.
// "push": the desktop shrinks back with round corners and darkens, the
// wallpaper fills in, the column slides up from below. The unlock plays each
// backwards. Curves and durations are the shared ones in motion/. The
// column (content) mirrors itself: the unlock moves it down by riseBy and
// fades it with ExitAnim (accelerate), the lock-in brings it up from that
// offset with EnterAnim (decelerate, its time mirror), same distance and
// duration, once the backdrop is coming in.
// Off the input monitor the column stays put and fades with the backdrop
// (LockView), so `columnTo` is its resting state there.
QtObject {
    id: motion

    required property Item desk
    required property Item backdrop
    required property Item column
    // "blur" | "push"
    property string look: "blur"
    // Where the column starts and ends (rise in px, opacity) when it moves.
    property real riseBy: 0
    property bool moves: true
    // When the column starts its lock-in (ms after playIn): as the backdrop
    // comes in (blur at 150 ms, push at 300 ms).
    readonly property int columnDelay: look === "push" ? 200 : 250

    signal inDone
    signal outDone

    readonly property bool running: blurIn.running || pushIn.running || blurOut.running || pushOut.running
    readonly property bool runningIn: blurIn.running || pushIn.running

    function playIn() {
        stop();
        (look === "push" ? pushIn : blurIn).start();
    }

    function playOut() {
        stop();
        (look === "push" ? pushOut : blurOut).start();
    }

    function stop() {
        blurIn.stop();
        pushIn.stop();
        blurOut.stop();
        pushOut.stop();
    }

    readonly property ParallelAnimation blurIn: ParallelAnimation {
        LargeAnim {
            target: motion.desk
            property: "blur"
            to: 1
        }
        LargeAnim {
            target: motion.desk
            property: "dim"
            to: 0.4
        }
        SequentialAnimation {
            PauseAnimation {
                duration: 150
            }
            LargeAnim {
                target: motion.backdrop
                property: "opacity"
                to: 1
            }
        }
        SequentialAnimation {
            PauseAnimation {
                duration: motion.columnDelay
            }
            ParallelAnimation {
                EnterAnim {
                    target: motion.column
                    property: "rise"
                    to: 0
                }
                EnterAnim {
                    target: motion.column
                    property: "opacity"
                    to: 1
                }
            }
        }
        onFinished: motion.inDone()
    }

    readonly property ParallelAnimation pushIn: ParallelAnimation {
        LargeAnim {
            target: motion.desk
            property: "scale"
            to: 0.88
        }
        LargeAnim {
            target: motion.desk
            property: "radius"
            to: Look.radiusLarge * 2
        }
        LargeAnim {
            target: motion.desk
            property: "dim"
            to: 0.55
        }
        LargeAnim {
            target: motion.desk
            property: "blur"
            to: 0.4
        }
        SequentialAnimation {
            PauseAnimation {
                duration: 300
            }
            LargeAnim {
                target: motion.backdrop
                property: "opacity"
                to: 1
            }
        }
        SequentialAnimation {
            PauseAnimation {
                duration: motion.columnDelay
            }
            ParallelAnimation {
                EnterAnim {
                    target: motion.column
                    property: "rise"
                    to: 0
                }
                EnterAnim {
                    target: motion.column
                    property: "opacity"
                    to: 1
                }
            }
        }
        onFinished: motion.inDone()
    }

    readonly property ParallelAnimation blurOut: ParallelAnimation {
        ExitAnim {
            target: motion.column
            property: "rise"
            to: motion.moves ? motion.riseBy : 0
        }
        ExitAnim {
            target: motion.column
            property: "opacity"
            to: motion.moves ? 0 : 1
        }
        SequentialAnimation {
            PauseAnimation {
                duration: 100
            }
            ParallelAnimation {
                LargeAnim {
                    target: motion.backdrop
                    property: "opacity"
                    to: 0
                }
                LargeAnim {
                    target: motion.desk
                    property: "blur"
                    to: 0
                }
                LargeAnim {
                    target: motion.desk
                    property: "dim"
                    to: 0
                }
            }
        }
        onFinished: motion.outDone()
    }

    readonly property ParallelAnimation pushOut: ParallelAnimation {
        ExitAnim {
            target: motion.column
            property: "rise"
            to: motion.moves ? motion.riseBy : 0
        }
        ExitAnim {
            target: motion.column
            property: "opacity"
            to: motion.moves ? 0 : 1
        }
        SequentialAnimation {
            PauseAnimation {
                duration: 100
            }
            SmallAnim {
                target: motion.backdrop
                property: "opacity"
                to: 0
            }
        }
        SequentialAnimation {
            PauseAnimation {
                duration: 150
            }
            ParallelAnimation {
                SpatialAnim {
                    target: motion.desk
                    property: "scale"
                    to: 1
                }
                LargeAnim {
                    target: motion.desk
                    property: "radius"
                    to: 0
                }
                LargeAnim {
                    target: motion.desk
                    property: "dim"
                    to: 0
                }
                LargeAnim {
                    target: motion.desk
                    property: "blur"
                    to: 0
                }
            }
        }
        onFinished: motion.outDone()
    }
}
